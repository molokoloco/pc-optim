# scan_disk_usage.ps1 — top dossiers C:\, temp système, archives volumineuses, gros fichiers racine, détail Temp/AppData
# Sortie : JSON unique sur stdout
# Read-only : aucune écriture, aucune modif système
param(
    [int]$TopN = 50,
    [int]$DetailTopN = 10
)

. "$PSScriptRoot\_common.ps1"

_Write-Phase "scan_disk_usage : drive info"
$drive = _Get-DriveInfo -DriveLetter 'C'
$machine = _Get-MachineInfo

_Write-Phase "scan_disk_usage : top dossiers profil utilisateur"
$userTop = _Get-TopFolders -ParentPath $env:USERPROFILE -TopN $TopN

_Write-Phase "scan_disk_usage : temp système & cache Windows"
$tempZones = @(
    @{ label = 'Windows Temp';                path = "$env:WINDIR\Temp";                                   risk = 'green';  tool = 'windows-builtin' }
    @{ label = 'Windows SoftwareDistribution'; path = "$env:WINDIR\SoftwareDistribution\Download";          risk = 'green';  tool = 'windows-builtin' }
    @{ label = 'Windows Installer cache';     path = "$env:WINDIR\Installer";                              risk = 'red';    tool = 'manual' }
    @{ label = 'User Temp';                   path = $env:TEMP;                                            risk = 'green';  tool = 'ccleaner' }
    @{ label = 'LocalAppData Temp';           path = "$env:LOCALAPPDATA\Temp";                             risk = 'green';  tool = 'ccleaner' }
    @{ label = 'Recycle Bin';                 path = 'C:\$Recycle.Bin';                                    risk = 'green';  tool = 'windows-builtin' }
)
# $env:TEMP et $env:LOCALAPPDATA\Temp pointent en général sur le MÊME dossier : dédup par
# chemin résolu, sinon il est mesuré et compté deux fois dans le gain.
$seenTemp = @{}
$tempFindings = @(foreach ($z in $tempZones) {
    if (-not $z.path) { continue }
    $real = _Resolve-LongPath $z.path
    if ($seenTemp.ContainsKey($real.ToLowerInvariant())) { continue }
    $seenTemp[$real.ToLowerInvariant()] = $true
    $size = _Get-FolderSize -Path $real -TimeoutSeconds 60
    if ($size -gt 0) {
        $reco = if ($z.risk -eq 'red') { "Information seule — ne pas vider à la main, hors gain potentiel" }
                else { "Récupérable {0}" -f (_Format-Size $size) }
        _New-Finding -Category 'temp' -Label $z.label -Path $real -SizeBytes $size `
            -Risk $z.risk -ToolHint $z.tool -Recommendation $reco
    }
})
# Une zone 🔴 (C:\Windows\Installer) est listée mais n'entre JAMAIS dans le gain potentiel.
$tempRecoverable = @($tempFindings | Where-Object { $_.risk -ne 'red' })

_Write-Phase "scan_disk_usage : fichiers > 100 MB à la racine de C:\"
# pagefile.sys / hiberfil.sys / swapfile.sys : cachés + système, invisibles sans -Force.
$rootFiles = @(Get-ChildItem -LiteralPath 'C:\' -Force -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Length -gt 100MB } | Sort-Object Length -Descending | ForEach-Object {
        [PSCustomObject]@{
            path       = $_.FullName
            size_bytes = $_.Length
            size_human = _Format-Size $_.Length
            size_gb    = _To-GB $_.Length
        }
    })

_Write-Phase "scan_disk_usage : détail Temp utilisateur (top $DetailTopN)"
$tempAll = @(_Get-TopFolders -ParentPath (_Resolve-LongPath "$env:LOCALAPPDATA\Temp") -TopN ([int]::MaxValue))
$tempTop = @($tempAll | Select-Object -First $DetailTopN)

# Familles : un outil qui crée un dossier par exécution (Remotion, puppeteer…) en laisse des centaines de
# petits, invisibles au top 10. Run du 2026-11-18 : 19,3 GB répartis sur 1 467 dossiers, le plus gros à 320 MB.
# Famille = nom sans son suffixe aléatoire final (HeadlessChrome<n>, scoped_dir<pid>_<n> : suites de 4 chiffres
# et plus remplacées par #) ; les noms en GUID forment la famille <guid> ; un nom réduit à rien reste le sien.
$tempFamilies = @($tempAll | Group-Object {
        $n = Split-Path -Leaf $_.path
        if ($n -match '^[0-9a-fA-F-]{8,}$' -and $n -match '-') { '<guid>'; return }
        $f = ($n -replace '[A-Za-z0-9_]{5,}(\.tmp)?$', '') -replace '[-_.][0-9a-fA-F-]{6,}.*$', ''
        if (-not $f -and $n -match '^(.+?)\d{5,}$') { $f = $Matches[1] }
        if ($f) { "$($f -replace '\d{4,}', '#')*" } else { $n }
    } | ForEach-Object {
        $sum = [long](($_.Group | Measure-Object size_bytes -Sum).Sum)
        [PSCustomObject]@{
            family     = $_.Name
            count      = $_.Count
            size_bytes = $sum
            size_human = _Format-Size $sum
            size_gb    = _To-GB $sum
        }
    } | Sort-Object size_bytes -Descending | Select-Object -First $DetailTopN)

_Write-Phase "scan_disk_usage : détail AppData (Local / LocalLow / Roaming, top $DetailTopN)"
# Un niveau de plus sous AppData, sinon le plus gros poste du profil tient en une seule ligne.
# Total = somme des sous-dossiers (fichiers posés à la racine du niveau non comptés).
$appDataDetail = @(foreach ($sub in 'Local','LocalLow','Roaming') {
    $p = "$env:USERPROFILE\AppData\$sub"
    if (-not (Test-Path -LiteralPath $p)) { continue }
    $all = @(_Get-TopFolders -ParentPath $p -TopN ([int]::MaxValue))
    $sum = [long](($all | Measure-Object size_bytes -Sum).Sum)
    [PSCustomObject]@{
        path       = $p
        size_bytes = $sum
        size_human = _Format-Size $sum
        size_gb    = _To-GB $sum
        top        = @($all | Select-Object -First $DetailTopN)
    }
})

_Write-Phase "scan_disk_usage : archives > 500 MB (dossiers de stockage utilisateur)"
$archiveExts = '*.zip','*.rar','*.7z','*.iso','*.tar','*.tar.gz','*.tgz','*.dmg','*.vhd','*.vhdx'
# Scan limité aux dossiers de stockage habituels (pas AppData, pas tout le profil)
$archiveZones = @(
    "$env:USERPROFILE\Downloads"
    "$env:USERPROFILE\Documents"
    "$env:USERPROFILE\Desktop"
    "$env:USERPROFILE\Pictures"
    "$env:USERPROFILE\Videos"
    "$env:USERPROFILE\Music"
) | Where-Object { Test-Path -LiteralPath $_ }

$archives = foreach ($zone in $archiveZones) {
    foreach ($ext in $archiveExts) {
        Get-ChildItem -LiteralPath $zone -Filter $ext -Recurse -File -Force `
            -ErrorAction SilentlyContinue -Depth 5 | Where-Object {
                $_.Length -gt 500MB -and ($_.Attributes -notmatch 'Offline|RecallOnOpen|RecallOnDataAccess')
            }
    }
}
$archiveFindings = @($archives | Sort-Object Length -Descending | Select-Object -First $TopN | ForEach-Object {
    _New-Finding -Category 'archive' -Label $_.Extension.TrimStart('.') -Path $_.FullName `
        -SizeBytes $_.Length -Risk 'yellow' -ToolHint '7zip' `
        -Recommendation "Archive lourde — vérifier si encore utile, sinon extraire ou supprimer"
})

_Report-ScanStats

$output = [PSCustomObject]@{
    category    = 'disk_usage'
    machine     = $machine
    drive       = $drive
    top_folders = $userTop
    temp_zones  = $tempFindings
    archives    = $archiveFindings
    root_files  = $rootFiles
    temp_top    = $tempTop
    temp_families = $tempFamilies
    appdata_detail = $appDataDetail
    totals     = [PSCustomObject]@{
        recoverable_temp_gb = [math]::Round((($tempRecoverable | Measure-Object size_bytes -Sum).Sum / 1GB), 2)
        manual_review_gb    = [math]::Round((($tempFindings | Where-Object { $_.risk -eq 'red' } | Measure-Object size_bytes -Sum).Sum / 1GB), 2)
        archives_count      = ($archiveFindings | Measure-Object).Count
        archives_total_gb   = [math]::Round((($archiveFindings | Measure-Object size_bytes -Sum).Sum / 1GB), 2)
    }
}

_Emit-Json $output -Depth 8
