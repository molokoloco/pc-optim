# Changelog — pc-optim

## v1.2.2 — 2026-11-18

### Ajouté

- **§1.6 Temp par famille de noms.** Run du 2026-11-18 : C: à 8,4 GB libres, Temp à 19,6 GB, mais le top 10
  (320 MB au plus) ne désignait aucune cause. Les 19,3 GB tenaient en 1 467 dossiers de quatre familles
  laissées par des outils de rendu (`remotion-v*-assets*`, `remotion-webpack-bundle-*`, `react-motion-render*`,
  `puppeteer_dev_chrome_profile-*`), un dossier par exécution, jamais supprimés. Le scan regroupe désormais
  les sous-dossiers du Temp par nom sans suffixe aléatoire (champ `temp_families` du JSON) ; le rapport
  affiche ce tableau avant le top 10. Suites de 4 chiffres et plus remplacées par `#` (`HeadlessChrome*` :
  64 dossiers, `scoped_dir#_*` : 47, sur le Temp du même jour, après purge) ; noms en GUID réunis sous `<guid>`.

## v1.2.1 — 2026-10-09

Fusion de la v1.1.2 (correctif du même jour, resté local) dans la v1.2.0 publiée.

### Corrigé

- **Noms d'outils jamais résolus (colonne « Outil »).** Le builder rangeait le mapping parsé dans
  `$mapping`, soit le paramètre `[string]$Mapping` (PowerShell ignore la casse) : l'objet JSON
  redevenait une chaîne et `Get-ToolName` renvoyait la clé brute (`memorycleaner`, `oem`…).
  L'objet vit désormais dans `$toolMap` ; le rapport affiche le champ `name` de `tools-mapping.json`.
  Les deux tableaux concernés de `examples/example-report.md` (§1.3 et « Quick wins ») sont corrigés
  à la main : l'exemple reste le run anonymisé du 2026-06-12, il n'a pas été régénéré.

## v1.2.0 — 2026-10-05

Constats du run du 2026-10-04, sur un C: de 238,5 GB rempli à **99,9 %** (0,2 GB libres) : le
rapport concluait « Rien d'urgent à signaler », §1 « 🟢 propre », gain total 2,32 GB.

### Corrigé

- **Verdict aveugle au taux de remplissage.** Le score de §1 et le Top 3 ne dépendaient que du
  gain identifié. Au-delà de `$DISK_FULL_PCT` (90 %, `_build_report.ps1`), §1 sort
  « 🔴 disque plein » et le Top 3 s'ouvre sur une alerte ; « Rien d'urgent » n'est plus possible.
- **Chemins du skill faux dans `SKILL.md` §7 et §9.** `~/.claude/skills/pc-optim/pc-optim.sh`
  remplacé par l'emplacement réel, `D:/Google Drive/_Claude/skills/pc-optim/pc-optim.sh` (tier
  workspace).

### Ajouté

- **§1.5 Fichiers > 100 MB à la racine de C:** (`Get-ChildItem C:\ -Force -File`) —
  `pagefile.sys` (17,2 GB) et `hiberfil.sys` (6,4 GB) étaient invisibles. Listés hors gain.
- **§1.6 Top 10 des sous-dossiers du Temp utilisateur.** Le total seul masquait 4,5 GB de
  `remotion-webpack-bundle-*` (928 Mo pièce) et `remotion-v4.0.528-assets*` laissés par des rendus
  Remotion.
- **§1.7 Détail `AppData`** : `Local` / `LocalLow` / `Roaming`, puis top 10 de chacun (69,27 GB
  tenaient en une ligne). Coût : `AppData` est mesuré une seconde fois ; la limite de
  sous-comptage de la v1.1.0 s'y applique.
- Champs `root_files`, `temp_top`, `appdata_detail` dans `_scan_disk_usage.json` ; paramètre
  `-DetailTopN` (défaut 10) sur `scan_disk_usage.ps1`. Un JSON antérieur est rendu avec la
  mention « scan antérieur à la v1.2.0 ».

### Documenté

- **C: plein** : lancer avec `SKIP_UPGRADE=1` (`winget upgrade` écrit sur C:) et depuis un cwd
  hors C: (`SKILL.md` §7 et §8).
- **Tier workspace** : `/pc-optim` manquait dans le tableau « Skills workspace — trigger » du
  `CLAUDE.md` du workspace ; ligne ajoutée.

## v1.1.1 — 2026-09-21

Défauts de chiffrage et de rendu relevés sur le run du 2026-09-21. Le gain « §1 Espace disque »
annonçait **8,03 GB** pour **3,4 GB** réellement récupérables.

### Corrigé

- **Dossier Temp compté deux fois.** `$env:TEMP` et `$env:LOCALAPPDATA\Temp` désignent le même
  dossier (3,39 GB) : deux lignes en §1.3, deux fois dans le gain. Les zones temp sont dédupliquées
  par chemin résolu (nouveau helper `_Resolve-LongPath` : nom long, `$env:TEMP` arrive souvent
  en 8.3). Le builder déduplique aussi, donc un JSON produit par un scan antérieur est rendu juste.
- **Zone 🔴 additionnée au gain.** `C:\Windows\Installer` (1,24 GB, risque `red` / `manual`)
  entrait dans `recoverable_temp_gb`. Une zone 🔴 reste listée, avec une note, mais sort du gain ;
  son poids est exposé à part dans `totals.manual_review_gb`.
- **`npm-cache` non détecté.** Cherché dans `%APPDATA%\npm-cache` alors que npm >= 7 l'écrit dans
  `%LOCALAPPDATA%\npm-cache` (0,5 GB manqués). Les deux emplacements sont testés.
- **Docker « non détecté » avec Docker Desktop installé.** Le scan ne connaissait que
  `docker system df`, qui échoue daemon arrêté. Il distingue désormais `installed` de `available`,
  mesure `%LOCALAPPDATA%\Docker\wsl` (disque virtuel) et le rapport signale que le détail
  récupérable n'a pas pu être lu. Ce poids reste **hors gain** : un `.vhdx` ne rétrécit pas sans
  `docker system prune` + compactage.
- **Lignes vides dans les tableaux §1.4, §2.2, §3.3.** Sous PowerShell 5.1 un pipeline vide se
  sérialise en `{}`, relu comme un objet sans propriété → ligne `| (vide) |  | ⚪ |`. Les scans
  émettent des tableaux (`@(...)`) et le builder filtre les objets vides (`Get-Items`) : le
  message « _(aucun…)_ » prévu s'affiche.

## v1.1.0 — 2026-08-31

Trois bugs qui rendaient le skill inutilisable en l'état, découverts en le lançant sur un
poste réel à 0,9 GB libres. Chacun échouait **silencieusement** : aucun code retour non nul.

### Corrigé

- **JSON invalide dès qu'un nom de fichier sort de l'ASCII.** La redirection `> _scan_*.json`
  du wrapper Bash passe par la codepage console : un MP3 nommé avec des guillemets pleine chasse
  (`U+FF02`) était translittéré en `"` droits **non échappés**, cassant le JSON et faisant échouer
  l'assemblage. `ConvertTo-Json` n'était pas en cause. Nouveau helper `_Emit-Json` : la sortie est
  ré-échappée en `\uXXXX`, donc ASCII pur et immunisée à la codepage. Logs stderr passés en UTF-8
  au passage (fini les `skipp?s`).
- **`templates/PC-OPTIM-template.md` absent du dépôt.** La règle `.gitignore` `pc-optim-*.md`,
  destinée aux rapports générés, matchait aussi le template — git est **case-insensitive sous
  Windows**. Jamais commité, donc absent au clone : le skill ne pouvait pas produire de rapport
  chez un tiers. Template restauré, règle réancrée en `/pc-optim-20*.md` (racine + datée).
- **Dossiers volumineux rapportés à 0 B.** `_Get-FolderSize` collectait l'arborescence entière
  dans une variable *avant* d'entrer dans la boucle qui teste le deadline. Sur un gros dossier
  l'énumération dépassait déjà le délai à la première itération → `break` immédiat → **0 B**.
  Un `AppData` de 82 GB était rapporté vide, et le plus gros poste du disque disparaissait du
  rapport. L'énumération streame désormais dans le pipeline, et un total tronqué est annoncé
  comme **partiel** au lieu d'être rendu comme un chiffre exact.

### Ajouté

- `PC_OPTIM_FOLDER_TIMEOUT` — timeout de mesure par dossier, défaut relevé de **60 s à 240 s**
  (`AppData` seul dépasse 120 s sur un profil chargé).

### Limite connue (non corrigée)

- **Sous-comptage sur les arborescences protégées.** `Get-ChildItem -Recurse` abandonne toute une
  branche au premier `AccessDenied` au lieu de poursuivre. Mesuré : `AppData` ressort à **28,9 GB**
  contre **82,3 GB** réels (14 refus, surtout `Local\Packages` UWP et `Local\Docker`). Sur un
  sous-arbre sans refus le helper est exact au byte près. Recouper toute grosse valeur avec
  `robocopy <dir> C:\__nx__ /L /S /NJH /BYTES /NC /NDL /XJ /R:0 /W:0` — en gardant à l'esprit que
  robocopy, lui, compte les placeholders OneDrive/Drive à leur taille logique.

## Première run — 2026-06-12

- Run validé sur un poste de test (laptop i7 de 2014, Win10 Pro, C:\ 95.5 %) : **16.89 GB récupérables** identifiés, read-only confirmé.
- Piège confirmé : scan disque lent (>10 min) en présence de Google Drive Stream / OneDrive (recall placeholders).

## v1.0.0 — 2026-06-12

- Création du skill `pc-optim`
- 6 scans PowerShell read-only : disk / ai_models / dev_caches / duplicates / apps_installed / network_security
- Wrapper Bash `pc-optim.sh` (Git Bash / MSYS) avec flags SKIP_* et PC_OPTIM_TOPN
- Helpers partagés `_common.ps1` (_Format-Size, _Get-FolderSize, _New-Finding, _Get-Risk, _Test-IsAdmin)
- Assembleur `_build_report.ps1` : JSON pivot → Markdown via template + tools-mapping
- Template rapport `PC-OPTIM-template.md` (10 sections + Quick wins → outils Julien)
- Mapping outils `tools-mapping.json` (SpaceSniffer, CCleaner, 7-Zip, WingetUI, Memory Cleaner, OEM)
- Howto `execution-policy` + `defender-exclusions`
- Article hub de référence : `Julienweb.fr/content/articles-publies/2024-12-02_nettoyer-optimiser-et-mettre-a-jour-votre-windows-10-11.md`
