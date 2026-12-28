# Menu Mods natif et pages de réglages — test en jeu

> **Résultat (28/12/2026)** : test réel du **menu « Mods » natif** de TLD Vibe-Loader **0.2.0** et de
> **Grip Menu 1.1.0** : 4 runs — FULL headless **61/61**, FULL fenêtré 3440×1440 **64/64**, EMPTY
> headless **23/23**, EMPTY fenêtré **25/25** — soit **173 vérifications PASS, 0 FAIL** ; aucune ligne
> `SCRIPT ERROR`, `Parse Error` ni `ERROR` dans les `godot.log` (seuls les 3 `WARNING` d'UID
> `car04_*` habituels). Sanity finale sans mod de test : `2 mod(s) chargé(s) sur 2` (Grip Menu
> v1.1.0, Attach Everything v1.3.4), page native « Mods » ajoutée, page Grip enregistrée, 0 `ERROR` /
> 0 `WARN` dans `mod_loader.log`. État final : loader 0.2.0 + Grip Menu 1.1.0 installés, aucun mod
> de test, `saves\` (20/20), `settings.cfg` et `override.cfg` identiques octet pour octet au backup.

Test réel de la fonctionnalité **menu « Mods » natif et pages de réglages** (`loader\mod_loader.gd`
0.2.0) avec **Grip Menu 1.1.0** (`mods\grip_menu\`), dans *The Long Drive* (Godot 4.8-stable,
exe sandbox), exécuté le **28/12/2026** de 21:56:21 à 21:59:13 : FULL headless 21:56:25 → 21:56:40,
FULL fenêtré 21:56:47 → 21:57:10, EMPTY headless 21:57:24 → 21:57:39, EMPTY fenêtré 21:57:43 →
21:58:04, restauration + installation finale 21:58:14, sanity finale 21:58:25 → 21:58:52. Rapport
brut de la passe : `E:\godot\work\mods_ev\test_report.md` ; preuves : `docs\evidence\mods_ev\`
(32 fichiers).

## Objectif

1. **Page native « Mods »** : vérifier que le loader 0.2.0 ajoute au menu du jeu une entrée `mods`
   (« Mods », ordre `20`, masque `3` = menu principal + menu pause), sans bouton `grip` direct, et
   que la page native n'est **pas** un mod (`get_mods()`, `get_mod_count()`, `mod_loader.log`).
2. **Page `ModsPage`** : liste des pages enregistrées (titre, ligne d'info, compteur), état vide
   (`ModsEmpty`, intro masquée), ouverture d'une page de mod dans le hub (« ← Retour », titre,
   `ModPageHost`), fermeture/réouverture (page reconstruite), navigation menu pause et menu principal.
3. **Grip Menu 1.1.0 dans le hub** : « Grip & surfaces » listée et ouverte dans `ModPageHost`
   (`GripPage` recréée à chaque ouverture), 3 onglets, curseur `grip/surf/sand/grip` 0.85 appliqué
   immédiatement à `Settings` et `VehicleSurfaces.info("sand").grip`, puis remis à 0.36 par le reset.
4. **API de registre** : refus (mod inconnu, builder vide), enregistrement/désenregistrement,
   `get_mod_pages()` (champs, tri, copies), signal `mod_pages_changed`, reconstruction de la liste,
   page de test, retrait à chaud pendant que la page est ouverte (retour automatique à la liste).
5. **Captures** : capturer la page Mods (liste, page Grip, page de test, état vide) en 3440×1440.
6. **Nettoyage** : restaurer `%APPDATA%\TLD`, installer le loader 0.2.0 + Grip Menu 1.1.0 définitifs
   (sans mod de test), vérifier par un lancement de contrôle (sanity) et consigner les hashes finaux.

## Environnement

- **Machine** : DESKTOP-DIMEU6N (Windows), PowerShell 5.1.26100.10248.
- **Jeu** : copie sandbox `C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe`
  (Godot 4.8-stable official, build sandbox), dossier utilisateur `%APPDATA%\TLD`.
- **Repo** : `E:\godot\tld-mod-loader` (inchangé par les essais ; seule addition : `docs\evidence\mods_ev\`).
- **Fenêtre** (modes fenêtrés) : 3440×1440.
- **Mods dans `%APPDATA%\TLD\mods`** : `attach_everything` v1.3.4 (permanent, intact) +
  `grip_menu` 1.1.0 (FULL) ou parqué (EMPTY) + mod de test temporaire `mods_menu_test`
  (`load_order: 100`, source `E:\godot\work\mods_ev\test_mod\`, modes FULL / EMPTY).
- **Démarrage direct** : `[game] skip_main_menu=true` ajouté temporairement à `settings.cfg` par
  `set_skip.ps1` pour les 4 runs (retiré par la restauration ; absent de la sanity).
- **Sauvegarde préalable** : `E:\godot\work\mods_ev\backup\` (`saves\` 20 fichiers, `settings.cfg`,
  `override.cfg`, `manifest_saves.sha256`, `state_before.txt`, `mod_loader_before\`, `mods_before\`).

### Fichiers sous test (hashes du dépôt)

| Fichier | SHA-256 | Taille | Lignes |
|---|---|---|---|
| `loader\mod_loader.gd` (0.2.0) | `1fe493774ee4a3aee8f786a0522bab3aba45d19f2fdb8a7d6e37c7c872020dee` | 37 616 o | 1 002 |
| `mods\grip_menu\main.gd` (1.1.0) | `d792165e06d3881776f39db180cd6217da8e843244ed8b6e2086bd6d33d56c6f` | 32 228 o | 973 |
| `mods\grip_menu\mod.json` (1.1.0) | `2b45d97ed087562fa8cad2bfe0a0ba8c14fdb55d4685f8376998411bb539d47b` | 585 o | 9 |
| `mods\grip_menu\mod.pck` (inchangé) | `c7315c746b969d3422c5ba15b86449053822b90f5640a90355751b74263d3ed3` | 106 764 o | — |

`mods\attach_everything\` (6 fichiers) : hashes inchangés avant/après. Le gestionnaire
(`manager\`, 0.2.0, 30 tests Rust) a été reconstruit séparément : il ne fait pas partie de cette
passe en jeu.

### État initial de `%APPDATA%\TLD` (21:56:21, avant toute écriture)

| Élément | SHA-256 | Taille |
|---|---|---|
| `override.cfg` | `84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a` | 65 o |
| `settings.cfg` | `40a4bc3a4e1468dd397a5e1e4847e24d3f0c4581c445d8bcf542562bf0c636cc` | 636 o |
| `mod_loader\mod_loader.gd` (0.1.0) | `cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a` | 23 691 o |
| `mods\grip_menu\main.gd` (1.0.0) | `1bace72603016f472508c8921349758a6d2dfbe3395585d563036d8c2b37c793` | 31 230 o |
| `mods\grip_menu\mod.json` (1.0.0) | `a165dce3bf775985ba0b2d37d9ad5505950795101e9273c5cb70aabba384e85c` | 499 o |
| `mods\grip_menu\mod.pck` | `c7315c746b969d3422c5ba15b86449053822b90f5640a90355751b74263d3ed3` | 106 764 o |
| `mods\grip_menu.zip` (préexistant) | `8cc487375cde2036ee3fa73d9e52503d4960d3b711e2936e2a2bab150d440828` | 115 822 o |
| `saves\` | 20 fichiers (manifeste `backup\manifest_saves.sha256`) | — |

Aucun processus `TheLongDrive` ni Manager ne tournait avant le premier lancement.

## Méthode

- **Mod de test temporaire `mods_menu_test`** (`extends Node`, `process_mode = PROCESS_MODE_ALWAYS`,
  `load_order: 100`) : journal `user://logs/mods_test.txt` (lignes `PASS` / `FAIL` / `INFO`, puis
  `RESULT: … PASS, 0 FAIL` et `DONE`). Deux modes, choisis par la présence de marqueurs dans
  `user://mods` :
  - **FULL** : `grip_menu` et `attach_everything` chargés avec le mod de test (3 mods) ;
  - **EMPTY** : `grip_menu` et `attach_everything` parqués dans `work\mods_ev\parked\`, seul
    `mods_menu_test` est chargé (1 mod) : la page Mods est vide, puis le mod de test enregistre sa
    propre page, l'ouvre, la retire.
- **Harnais** (`E:\godot\work\mods_ev\`) : `backup.ps1`, `set_skip.ps1` (ajoute
  `skip_main_menu=true`), `install_staging.ps1` (copie loader 0.2.0 + grip 1.1.0 + mod de test ;
  `-Empty` parque les deux mods définitifs), `run.ps1` (lance l'exe sandbox `--headless` ou fenêtré,
  attend `DONE` dans `mods_test.txt` — poll 1 s —, laisse 3 s, ferme la fenêtre puis `Stop-Process`,
  copie `godot.log`, `mod_loader.log`, `mods_test.txt`, `stdout`/`stderr` et les `mods_ev_*.png`
  vers `out\<préfixe>_*`), `restore.ps1`, `install_final.ps1`, `sanity.ps1`.

```powershell
E:\godot\work\mods_ev\install_staging.ps1                      # loader 0.2.0 + grip 1.1.0 + mods_menu_test
E:\godot\work\mods_ev\set_skip.ps1                             # skip_main_menu=true
E:\godot\work\mods_ev\run.ps1 -Mode headless -Prefix full_headless -TimeoutSec 240
E:\godot\work\mods_ev\run.ps1 -Mode windowed -Prefix full_windowed -TimeoutSec 240
E:\godot\work\mods_ev\install_staging.ps1 -Empty              # parque grip_menu + attach_everything
E:\godot\work\mods_ev\run.ps1 -Mode headless -Prefix empty_headless -TimeoutSec 240
E:\godot\work\mods_ev\run.ps1 -Mode windowed -Prefix empty_windowed -TimeoutSec 240
E:\godot\work\mods_ev\install_final.ps1                        # restore.ps1 puis loader 0.2.0 + grip 1.1.0
E:\godot\work\mods_ev\sanity.ps1 -Seconds 24
```

## Résultats

### Vue d'ensemble des lancements

| Essai | Préfixe | Début (28/12/2026) | Fin | Attente `DONE` | Checks | Résultat | Erreurs journaux |
|---|---|---|---|---|---|---|---|
| FULL headless | `full_headless` | 21:56:25.5 | 21:56:40.7 | 9,1 s | 61 | **61/61 PASS, 0 FAIL** | 0 erreur, 3 `WARNING` UID |
| FULL fenêtré 3440×1440 | `full_windowed` | 21:56:47.2 | 21:57:10.4 | 16,2 s | 64 | **64/64 PASS, 0 FAIL** (3 captures) | 0 erreur, 3 `WARNING` UID |
| EMPTY headless | `empty_headless` | 21:57:24.0 | 21:57:39.2 | 9,1 s | 23 | **23/23 PASS, 0 FAIL** | 0 erreur, 3 `WARNING` UID |
| EMPTY fenêtré 3440×1440 | `empty_windowed` | 21:57:43.4 | 21:58:04.6 | 14,2 s | 25 | **25/25 PASS, 0 FAIL** (2 captures) | 0 erreur, 3 `WARNING` UID |
| Sanity finale | `final_sanity` | 21:58:25.28 | 21:58:52.3 | 24 s (arrêt forcé) | — | `2 mod(s) chargé(s) sur 2` | 0 erreur, 0 `WARN` loader ; 3 `WARNING` UID godot |

- **Décompte** : chaque run compte 1 check `boot` + 2 checks communs (`api.version`, `api.consts`) ;
  d'où FULL = 61 (headless) / 64 (fenêtré, +3 captures `i1–i3`) et EMPTY = 23 / 25 (+2 captures
  `i1–i2`). **Total : 61 + 64 + 23 + 25 = 173 checks PASS, 0 FAIL.** Dernières lignes de chaque
  `mods_test.txt` : `RESULT: 61/61 PASS, 0 FAIL`, `RESULT: 64/64 PASS, 0 FAIL`,
  `RESULT: 23/23 PASS, 0 FAIL`, `RESULT: 25/25 PASS, 0 FAIL`, suivies de `DONE`.
- **`godot.log`** de chaque run : 0 `SCRIPT ERROR`, 0 `Parse Error`, 0 `ERROR:` ; uniquement les 3
  `WARNING` d'UID `car04_*` connus (`car04_bal`, `car04_jobb`, `car04_kmh`).
- **`mod_loader.log`** (FULL, 3 mods) : `TLD Vibe-Loader 0.2.0`, chargement de `grip_menu` 1.1.0,
  `attach_everything` 1.3.4 et `mods_menu_test`, ligne `Menu du jeu : page native « Mods » ajoutée
  (id 'mods', ordre 20, menu principal + pause)`, `3 mod(s) chargé(s) sur 3 dossier(s)`, ligne
  d'enregistrement `Mod 'grip_menu' : page de réglages 'Grip & surfaces' enregistrée pour le menu
  Mods` ; aucune ligne `Mod 'mods'`.

### Vérifications — FULL (`full_headless` 61/61 ; `full_windowed` 64/64 = +3 captures)

| Groupe | Checks | Contenu vérifié (extraits) |
|---|---|---|
| Boot / API | 3 | Scène `TldWorld`, autoloads Menu/Settings/ModLoader ; `LOADER_VERSION == "0.2.0"` ; `MODS_MENU_ID="mods"`, `MODS_MENU_TITLE="Mods"`, `MODS_MENU_ORDER=20`, signal `mod_pages_changed` présent. |
| `a1–a6` | 6 | `get_mods()` = `[grip_menu, attach_everything, mods_menu_test]` (Grip Menu v1.1.0, Attach Everything v1.3.4, Mods Menu Test v1.0.0) ; aucun mod `mods` ; `get_mod_count() == 3` ; `get_mod_pages()` = 1 page (`grip_menu`, « Grip & surfaces », order 15, 6 clés). |
| `b1–b2` | 2 | Entrée `Menu._entry("mods")` : order 20, menus 3, page `Callable` valide ; `_entry("grip")` vide. |
| `c1–c10` | 10 | `Menu.open()`, nav en jeu avec un bouton `mods` « Mods » et **aucun** bouton `grip` ; après pression : `current_page() == "mods"`, `ModsPage` > `ModsListView` > `ModListScroll` > `ModList`, `ModPageView` cachée ; `ModsIntro` visible ; `ModsCount` = « 1 mod(s) avec réglages sur 3 chargé(s) » ; `Entry_grip_menu` = « Grip & surfaces » ; `EntryInfo_grip_menu` = « Grip Menu v1.1.0 — Grip des surfaces, fermeté du sable, dérive au gaz, véhicules et pneus. » ; une seule entrée, pas de `ModsEmpty`. |
| `d1–d8` | 8 | Ouverture de la page Grip dans le hub (`ModPageView` visible, liste cachée) ; titre « Grip & surfaces », `BackButton` « ← Retour » ; `ModPageHost` a pour unique enfant `GripPage` ; `Tabs` = 3 onglets ; curseur `grip_surf_sand_grip` = 0.85 → `Settings.get_value("grip/surf/sand/grip") == 0.85` et `VehicleSurfaces.info("sand").grip == 0.85` ; `Settings.reset` → 0.36 / 0.36 ; `current_page()` reste `mods`. |
| `e1–e5` | 5 | « ← Retour » → liste visible, `ModPageView` cachée, `ModPageHost` vide, `Entry_grip_menu` recréée ; réouverture → **nouvelle** instance `GripPage` ; retour → liste. |
| `f1–f18` | 18 | API : refus d'un id inconnu (`inconnu_xyz`) et d'un `Callable()` vide sans changer les pages ; enregistrement de la page de test (« Réglages de test », order 90, description « Page de test du menu Mods ») → `true` + signal ; 2 pages triées (grip 15, test 90), champs complets, copies isolées ; liste reconstruite (`Entry_mods_menu_test`, « 2 mod(s) avec réglages sur 3 chargé(s) ») ; ouverture de la page de test (`TestPage` / `TestPageLabel` = `PAGE_TEST_OK`) ; « ← Retour » ; désenregistrement (`true`, 2e appel `false`), liste revenue à 1 entrée / « 1 mod(s) … sur 3 chargé(s) » ; ré-enregistrement + ouverture + **désenregistrement pendant que la page est ouverte** → retour automatique à la liste (hôte vidé, entrée retirée, `current_page()` = `mods`) ; 4 émissions de `mod_pages_changed` ; état final : 1 page (grip). |
| `g1–g5` | 5 | `Menu.open_main_menu()` → ouvert, `is_main_menu()` vrai, nav avec `mods` (« Mods »), `settings`, `start`, sans `grip` ; pression `mods` → `ModsPage` avec `Entry_grip_menu` ; `Menu.close(false)` → fermé, `_main` faux, layout caché, arbre non en pause ; réouverture en jeu → nav `mods` sans `start`. |
| `h1–h4` | 4 | `mod_loader.log` contient « TLD Vibe-Loader 0.2.0 », « page native », « Mod 'grip_menu' » ; aucune ligne `Mod 'mods'`. |
| `i1–i3` | 0 / 3 | Captures fenêtrées (fenêtré uniquement) : 3 PNG 3440×1440. |

### Vérifications — EMPTY (`empty_headless` 23/23 ; `empty_windowed` 25/25 = +2 captures)

| Groupe | Checks | Contenu vérifié (extraits) |
|---|---|---|
| Boot / API | 3 | `LOADER_VERSION == "0.2.0"`, constantes et signal présents. |
| `m1–m4` | 4 | `get_mods()` = `[mods_menu_test]` seul ; aucun mod `mods` ; `get_mod_count() == 1` ; `get_mod_pages()` vide, `has_mod_page("grip_menu")` / `("mods_menu_test")` faux ; `_entry("mods")` valide (order 20, menus 3, page `Callable`), `_entry("grip")` vide. |
| `m5–m10` | 6 | Nav en jeu avec `mods` (« Mods »), pas de `grip` ; page `ModsPage` ; `ModsEmpty` présent (« Aucun mod avec des réglages pour le moment. … ») ; `ModsIntro` **caché** ; `ModsCount` = « 0 mod(s) avec réglages sur 1 chargé(s) » ; aucun bouton d'entrée. |
| `m11–m16` | 6 | Enregistrement de la page de test → `true` + signal + 1 page (order 90, Mods Menu Test v1.0.0) ; liste mise à jour (`Entry_mods_menu_test` « Réglages de test », `ModsEmpty` disparue, `ModsIntro` visible, « 1 mod(s) avec réglages sur 1 chargé(s) ») ; ouverture (`PAGE_TEST_OK`) ; « ← Retour » ; désenregistrement (`true`, signal, 2e appel `false`, 0 page) → retour à l'état vide (`ModsEmpty`, `ModsIntro` caché, « 0 mod(s) … sur 1 chargé(s) »). |
| `m17–m19` | 3 | `Menu.close(false)` ferme et dépause ; simulation menu principal : nav `mods` → page vide ; `close(false)` → fermé, `_main` faux, layout caché. |
| `m20` | 1 | `mod_loader.log` : 0.2.0, « Mod 'mods_menu_test' », « page native », aucune ligne `Mod 'mods'` ni `Mod 'grip_menu'`. |
| `i1–i2` | 0 / 2 | Captures fenêtrées (fenêtré uniquement) : `mods_ev_empty.png` et `mods_ev_test.png`. |

### Captures d'écran (3440×1440, viewport réel)

| Fichier (`docs\evidence\mods_ev\`) | Taille | Contenu observé |
|---|---|---|
| `full_windowed_mods_ev_list.png` | 1 983 327 o | Menu pause en jeu à gauche (Resume, Maps, Settings, Multiplayer, **Mods** en vert, Save / Load, Main menu, Quit), aucun bouton racine « Grip » ; page « Mods » : « Choisissez un mod pour ouvrir ses réglages. », bouton **Grip & surfaces**, « Grip Menu v1.1.0 — Grip des surfaces, fermeté du sable, dérive au gaz, véhicules et pneus. », pied « 1 mod(s) avec réglages sur 3 chargé(s) ». |
| `full_windowed_mods_ev_grip.png` | 2 111 580 o | Page « Grip & surfaces » **dans le hub Mods** : « ← Retour », titre, onglets « Surfaces \| Sable & dérive \| Véhicules & pneus », Surface = Sable, 5 curseurs (Grip 0.36, Grip latéral 1.2, Grip en patinage 0.93, Résistance au roulement 0.035, Projection (spray) 1.0), bouton « Réinitialiser Grip », note « Appliqué immédiatement · sauvegardé dans settings.cfg ». |
| `full_windowed_mods_ev_test.png` | 1 893 509 o | Hub Mods avec la page de test : « ← Retour », titre « Réglages de test », libellé « PAGE_TEST_OK ». |
| `empty_windowed_mods_ev_empty.png` | 1 911 985 o | Hub Mods en état vide : « Aucun mod avec des réglages pour le moment. Les mods qui ajoutent une page de réglages via ModLoader.register_mod_page() apparaissent ici automatiquement. », pied « 0 mod(s) avec réglages sur 1 chargé(s) », aucun bouton d'entrée, pas de ligne d'intro. |
| `empty_windowed_mods_ev_test.png` | 1 889 577 o | Hub Mods avec la page de test : « ← Retour », « Réglages de test », « PAGE_TEST_OK ». |

Les captures FULL (3) et EMPTY (2) sont conservées sous leurs préfixes respectifs dans `out\` et dans
`docs\evidence\mods_ev\` (les PNG du run EMPTY windowed écrasent ceux du FULL windowed dans
`%APPDATA%\TLD\logs\`, puis sont supprimés par `restore.ps1`).

### Restauration, installation finale et sanity

- **`restore.ps1`** (`verification_restore_avant_install.txt`) : supprime `mods\mods_menu_test` et
  `logs\mods_test.txt`, dé-parque `attach_everything` et `grip_menu`, supprime les captures
  `mods_ev_*.png` et `mods_test.txt` des logs ; `saves` 20/20 identiques SHA-256 au backup ;
  `settings.cfg` = `40a4bc3a…` (636 o, sans `skip_main_menu`, sans `[grip]`) ; `override.cfg` =
  `84b7b48d…` (65 o) ; `parked` vide ; 0 processus `TheLongDrive`.
- **`install_final.ps1`** (21:58:14) : `mod_loader\mod_loader.gd` = `1fe49377…` (0.2.0 du dépôt) ;
  `mods\grip_menu\` = `mod.json` `2b45d97e…`, `main.gd` `d792165e…`, `mod.pck` `c7315c74…` (1.1.0
  du dépôt) ; `attach_everything` intact ; `mods\grip_menu.zip` conservé (`8cc48737…`).
- **Sanity finale** (`sanity.ps1 -Seconds 24`, headless, sans mod de test, sans `skip_main_menu`,
  21:58:25.28 → 21:58:52.3) : `final_sanity_mod_loader.log` (1 791 o) —
  `TLD Vibe-Loader 0.2.0 — Godot 4.8-stable (official)`, `Mod 'grip_menu' (Grip Menu v1.1.0) chargé
  [1/2]`, `Mod 'attach_everything' (Attach Everything v1.3.4) chargé [2/2]`, `Menu du jeu : page
  native « Mods » ajoutée (id 'mods', ordre 20, menu principal + pause)`, `2 mod(s) chargé(s) sur
  2 dossier(s)`, `Mod 'grip_menu' : page de réglages 'Grip & surfaces' enregistrée pour le menu
  Mods` ; 0 ligne `[ERROR]`, 0 ligne `[WARN]` (seule ligne hors INFO : `Entrée ignorée dans
  user://mods : 'grip_menu.zip' n'est pas un dossier`, comportement préexistant du loader).
  `final_sanity_godot.log` (2 780 o, 29 lignes) : 0 `SCRIPT ERROR`, 0 `Parse Error`, 0 `ERROR:`,
  3 `WARNING` d'UID connus. Après le sanity : `settings.cfg`, `override.cfg` et `saves` (20/20)
  identiques au backup ; loader et grip aux hashes du dépôt.

### État final (relevé 21:59:13)

| Élément | État / SHA-256 |
|---|---|
| `mods\attach_everything\` | 6 fichiers, hashes = backup (non touché) |
| `mods\grip_menu\` | `mod.json` `2b45d97e…` (585 o), `main.gd` `d792165e…` (32 228 o), `mod.pck` `c7315c74…` (106 764 o) = dépôt 1.1.0 |
| `mods\grip_menu.zip` | `8cc48737…` (115 822 o), fichier préexistant conservé |
| `mods\mods_menu_test` | absent (mod de test supprimé) |
| `mod_loader\mod_loader.gd` | `1fe49377…` (37 616 o) = dépôt 0.2.0 |
| `settings.cfg` / `override.cfg` | `40a4bc3a…` (636 o) / `84b7b48d…` (65 o) = backup |
| `saves\` | 20 fichiers, 20/20 identiques SHA-256 au backup |
| `logs\` | `godot.log` (2 780 o, sanity) + rotations `godot2026-12-28T21.56.47.log` (FULL fenêtré), `21.57.24.log` (EMPTY headless), `21.57.43.log` (EMPTY fenêtré), `21.58.25.log` (sanity) ; `mod_loader.log` (1 791 o, sanity) ; ni `mods_test.txt` ni capture `mods_ev_*.png` |
| Processus | 0 `TheLongDrive`, aucun Manager |

Détail complet : `final_hashes.txt` et `state_after.txt` (`docs\evidence\mods_ev\`).

## Limites et observations

- **Aucun bug** du loader 0.2.0 ni de Grip Menu 1.1.0 exposé : tous les checks sont PASS du premier
  coup, aucun correctif du harnais n'a été nécessaire pendant l'exécution.
- **Portée** : la page de test (`Réglages de test`, order 90) n'existe que pendant les runs — le mod
  `mods_menu_test` est supprimé à la restauration ; le registre des pages est reconstruit à chaque
  lancement (voir `docs\mods-menu.md`, § Limites). La passe ne couvre pas le gestionnaire (reconstruit
  0.2.0 séparément, 30 tests Rust).
- Le fichier préexistant `mods\grip_menu.zip` est resté en place pendant tout le harnais (le loader
  journalise « Entrée ignorée » comme avant 0.2.0 ; `restore.ps1` ne touche pas à la racine de
  `mods\`). Les `godot.log` des runs restent dans `%APPDATA%\TLD\logs\` en rotations par le jeu
  (seuls les logs du sanity sont copiés dans l'évidence).

## Preuves (`docs\evidence\mods_ev\`, 32 fichiers, identiques à `work\mods_ev\out\`)

| Groupe | Fichiers |
|---|---|
| FULL (`full_headless_`, `full_windowed_`) | pour chaque préfixe : `mods_test.txt`, `godot.log`, `mod_loader.log`, `stdout.txt`, `stderr.txt` ; captures `full_windowed_mods_ev_list.png`, `full_windowed_mods_ev_grip.png`, `full_windowed_mods_ev_test.png` |
| EMPTY (`empty_headless_`, `empty_windowed_`) | pour chaque préfixe : `mods_test.txt`, `godot.log`, `mod_loader.log`, `stdout.txt`, `stderr.txt` ; captures `empty_windowed_mods_ev_empty.png`, `empty_windowed_mods_ev_test.png` |
| Sanity (`final_sanity_`) | `mod_loader.log`, `godot.log`, `stdout.txt`, `stderr.txt` |
| Restauration / état | `verification_restore_avant_install.txt`, `final_hashes.txt`, `state_after.txt` |

Harnais (hors dépôt) : `E:\godot\work\mods_ev\` — `test_mod\{main.gd,mod.json}`, `backup.ps1`,
`set_skip.ps1`, `install_staging.ps1`, `run.ps1`, `restore.ps1`, `install_final.ps1`, `sanity.ps1`,
`backup\`, `out\`, `test_report.md`.

Documentation associée : `docs\mods-menu.md` (menu Mods natif et pages de réglages),
`docs\grip-menu.md` / `docs\grip-menu-test.md` (mod Grip Menu), `docs\loader-tests.md` (tests
unitaires du loader).
