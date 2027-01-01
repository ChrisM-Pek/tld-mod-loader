# TLD Vibe-Loader Manager

Compagnon graphique Windows et Linux (Rust + eframe/egui 0.38) du chargeur de mods **TLD Vibe-Loader** pour *The Long Drive* (Godot 4.8). Il lit la racine utilisateur du jeu (`%APPDATA%\TLD` sous Windows, préfixe Proton `compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD` ou `~/.local/share/TLD` sous Linux, soit `user://`) et reproduit la logique du loader (`loader/mod_loader.gd`) pour montrer ce qui sera réellement chargé au prochain démarrage.

![Fenêtre du gestionnaire](evidence/manager-windowed.png)

*Capture réelle (build 0.1.0, 28/12/2026) sur une racine brouillon (`root2`, `--root`) : loader actif (embarqué), `demo_override` (Chargé #2, PCK auto), `hello_menu` (Désactivé) et `hello_world` (Chargé #1, entrée `main.gd`) ; ligne « Loader actif (embarqué v0.1.0). » et boutons Réinstaller / Désinstaller. Le gestionnaire 0.2.1 affiche « Loader actif (embarqué v0.2.1). ».*

## Lancement

- Double-cliquer `dist\TLD-Vibe-Loader-Manager.exe` : application fenêtrée, sans console ni installation.
- Linux : `chmod +x dist/TLD-Vibe-Loader-Manager-0.2.1-x86_64.AppImage` puis double-clic (ou exécution directe). Sans FUSE : `./TLD-Vibe-Loader-Manager-0.2.1-x86_64.AppImage --appimage-extract-and-run`.
- `--root <dossier>` remplace la racine par défaut (fenêtre et CLI) : `mods/`, `mod_loader/mod_loader.gd`, `override.cfg`, `logs/mod_loader.log` et `vibe_manager.json` sont lus/écrits sous cette racine.
- L'exécutable est **autonome** et peut vivre n'importe où sur le disque : le loader (`loader\mod_loader.gd`) et les trois mods d'exemple (`hello_world`, `hello_menu`, `demo_override`) sont **embarqués dans l'exécutable** (`include_bytes!`). Aucune recherche d'`install.ps1` ni appel à PowerShell n'est nécessaire pour installer, réinstaller ou désinstaller le loader, ni pour installer les mods d'exemple.

## Fonctionnement

1. **Analyse** `<racine>\mods` : un sous-dossier = un mod (id = nom du dossier) ; fichiers isolés et entrées commençant par `.` ignorés comme dans le loader ; dossier `mods` absent = liste vide + message d'aide.
2. **Lecture tolérante de `mod.json`** (mêmes règles que le loader) : clés toutes optionnelles ; type inattendu → avertissement + défaut. `name` = id, `version` = `0.0.0`, `enabled` = `true` ; `load_order` = `0` (chaîne numérique type `"3.5"` convertie, décimales acceptées) ; `dependencies` non-tableau = `[]` (entrées trimées, vides/non-chaînes ignorées, doublons retirés) ; `pck` absent/vide/mauvais type = découverte auto des `*.pck` à la racine du mod (triés) ; `entry` absent ou mauvais type = `main.gd` s'il existe (`""` = aucune entrée). `mod.json` manquant, illisible, JSON invalide ou non-objet = carte rouge.
3. **Ordre effectif** (miroir du loader) : candidats = mods valides et activés triés par `(load_order, id)` ; on prend répétitivement le premier dont toutes les dépendances sont déjà placées ; les restants sont ignorés avec leur raison (manifeste invalide, dépendance manquante / désactivée / en échec, cycle).
4. **Affichage** : badges loader / jeu / compteurs (`X mods — Y activés`, plus `Z chargés` et `N invalides` si besoin) ; pour un mod désactivé, note « Si activé : serait chargé / serait ignoré (raison) ».

## Contrôles de l'interface

| Zone | Contrôle | Effet |
|---|---|---|
| Haut | **Rafraîchir** | Relit mods, loader, jeu et journal depuis le disque. |
| Haut | **Ouvrir le dossier des mods** / **Ouvrir les logs** | Ouvre `<racine>/mods` ou `<racine>/logs` dans l'Explorateur (Windows) ou avec `xdg-open` (Linux). |
| Haut | **Installer le loader** | Bandeau orange, affiché tant que le loader est inactif : le loader étant embarqué, le bouton est toujours disponible. Écrit `<racine>\mod_loader\mod_loader.gd`, crée `mods\` et `logs\`, met à jour `override.cfg` ; rapport dans « Sortie de la dernière installation ». |
| Haut | **Réinstaller le loader** | Affiché quand le loader est actif (à côté de la ligne discrète « Loader actif (embarqué v0.2.1). ») : réécrit le loader embarqué et met à jour `override.cfg` (idempotent). |
| Haut | **Désinstaller le loader** | Affiché quand le loader est actif : retire la ligne `ModLoader` de `override.cfg` et supprime `mod_loader\` ; conserve `mods\` et `logs\`. |
| Haut | **Installer les mods d'exemple** | Affiché dans l'état « Aucun mod installé » : installe (ou remplace) `mods\hello_world`, `mods\hello_menu` et `mods\demo_override` depuis les copies embarquées. |
| Haut | **Sortie de la dernière installation** | Panneau de rapport texte (masquable) de la dernière opération : installation ou réinstallation du loader, désinstallation, installation des mods d'exemple. |
| Carte | Case **Activé** | Écrit `enabled` dans `mod.json`, puis réanalyse. |
| Carte | **−** / **+** | `load_order` −1 / +1 (écriture immédiate dans `mod.json`, puis réanalyse). |
| Carte | Statut | Vert `Chargé (#n)`, gris `Désactivé`, orange `Ignoré : <raison>` ; puis entrée, PCK (auto), dépendances, avertissements. |
| Carte rouge | mod invalide | Nom du dossier + erreur (`mod.json` manquant / invalide / non-objet), sans case à cocher. |
| Bas | **Lancer The Long Drive** | Windows : lance `TheLongDrive.exe` (cwd = dossier du jeu). Linux : lance directement un binaire natif, ou demande le lancement du build Windows à Steam (`steam://rungameid/1017180`, Proton gère le préfixe). Désactivé si jeu introuvable ou en cours ; pour un lancement direct : roue + « Jeu en cours (PID …) », bouton réactivé à la sortie. |
| Bas | **Via Steam** | Windows : `cmd /C start "" "steam://rungameid/1017180"` (si `steam.exe` trouvé et jeu non lancé par le gestionnaire). Linux : `xdg-open steam://rungameid/1017180` (repli : commande `steam`). |
| Bas | Champ chemin + **Enregistrer** / **Effacer** | Affiché si le jeu est introuvable : écrit/retire `game_exe` dans `<racine>\vibe_manager.json` puis relance la détection. |
| Bas | **Journal du loader (mod_loader.log)** | Section repliable : 15 dernières lignes de `logs\mod_loader.log` (monospace ; `ERROR` rouge, `WARN` orange, `INFO` gris), bouton « Rafraîchir le journal », relecture après chaque action. |
| Bas | Barre d'état | Résultat de la dernière action (vert / orange / rouge). |

## Options en ligne de commande

```
TLD-Vibe-Loader-Manager.exe [--root <dossier>]
TLD-Vibe-Loader-Manager.exe --root <dossier> --selftest [--out <fichier>]
TLD-Vibe-Loader-Manager.exe --root <dossier> --launch-game [--out <fichier>]
TLD-Vibe-Loader-Manager.exe --root <dossier> --install-loader [--with-examples] [--out <fichier>]
TLD-Vibe-Loader-Manager.exe --root <dossier> --uninstall-loader [--purge] [--out <fichier>]
TLD-Vibe-Loader-Manager.exe --version [--out <fichier>]
```

- `--root <dossier>` : racine utilisateur (défaut Windows `%APPDATA%\TLD` ; défaut Linux : préfixe Proton `compatdata/1017180` pour le build Windows, `${XDG_DATA_HOME:-~/.local/share}/TLD` pour un build natif).
- `--selftest [--out <fichier>]` : autotest sans fenêtre. Analyse la racine, liste chaque mod et son statut, puis bascule `enabled` du premier mod valide (et le restaure) et décale `load_order` de +10 (et le restaure) en vérifiant disque, ordre des clés et statuts. **À réserver à une copie brouillon** (le `mod.json` de ce mod est réécrit). Une ligne `PASS`/`FAIL` par contrôle + résumé ; code 0 si tout passe, 1 sinon.
- `--launch-game [--out <fichier>]` : même routine que le bouton « Lancer The Long Drive » (détection puis lancement détaché), sans attendre le jeu ; écrit `LAUNCHED pid=<pid> exe=<chemin>` ou `ERREUR : …` ; code 0/1.
- `--install-loader [--with-examples] [--out <fichier>]` : même action que le bouton « Installer le loader » (loader embarqué) ; `--with-examples` installe en plus les mods d'exemple embarqués (`hello_world`, `hello_menu`, `demo_override`). Rapport texte, code 0/1.
- `--uninstall-loader [--purge] [--out <fichier>]` : même action que le bouton « Désinstaller le loader » (retire la ligne `ModLoader` de `override.cfg`, supprime `mod_loader\`, conserve `mods\` et `logs\`) ; `--purge` supprime en plus `mods\` et `logs\mod_loader.log`. Rapport texte, code 0/1.
- `--with-examples` n'est accepté qu'avec `--install-loader`, et `--purge` qu'avec `--uninstall-loader`.
- Les modes principaux `--selftest`, `--launch-game`, `--install-loader` et `--uninstall-loader` sont exclusifs entre eux.
- `--version` : `tld-vibe-loader-manager 0.2.1`. `--out <fichier>` écrit aussi la sortie dans un fichier pour tous les modes CLI (utile sans console) ; la sortie standard reste utilisée.
- Argument inconnu, valeur manquante, option mal placée ou modes principaux combinés → message clair + code 2.

Exemples :

```powershell
TLD-Vibe-Loader-Manager.exe --root <dossier> --install-loader --with-examples --out <log>
TLD-Vibe-Loader-Manager.exe --root <dossier> --uninstall-loader --purge --out <log>
```

## Édition de `mod.json`

Seules `enabled` (booléen) et `load_order` (entier JSON si la valeur est entière, ex. `10`, sinon décimal, ex. `2.5`) sont modifiées. Le fichier est relu en objet JSON ordonné, la clé concernée est remplacée (ou ajoutée en fin si absente), puis réécrit en JSON indenté de 2 espaces, UTF-8 sans BOM, saut de ligne final, via un fichier temporaire `.mod.json.tmp-<pid>` + renommage atomique. Toutes les autres clés (inconnues comprises), leur ordre et leurs valeurs sont préservés ; un `mod.json` illisible ou non-objet est refusé sans être touché. Effet de bord : un fichier d'origine non indenté ou en CRLF est reformaté.

## Détection du jeu, lancement, Steam

Windows — ordre de détection de `TheLongDrive.exe` : (1) `game_exe` de `<racine>\vibe_manager.json` s'il existe ; (2) `C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe` ; (3) `SteamPath` du registre (`HKCU\Software\Valve\Steam`, via `reg query`) → même chemin relatif ; (4) chaque `"path"` de `<steam>\steamapps\libraryfolders.vdf` → même chemin relatif. Le lancement fait `Command::new(exe).current_dir(dossier_du_jeu).spawn()` et garde l'enfant pour sonder `try_wait()`.

Linux — ordre de détection : (1) `game_exe` de `<racine>/vibe_manager.json` (fichier exécutable, ou dossier du jeu) ; (2) bibliothèques Steam : `~/.steam/steam`, `~/.steam/root`, `${XDG_DATA_HOME:-~/.local/share}/Steam`, Flatpak (`~/.var/app/com.valvesoftware.Steam/data/Steam`) puis chaque `"path"` des `libraryfolders.vdf` (`steamapps/` ou `config/`) → `<bibliothèque>/steamapps/common/The Long Drive`. Le binaire choisi est le binaire natif Linux (`TheLongDrive.x86_64`, `TheLongDrive`, `TheLongDrive.sh`, `TheLongDrive.x86_64.sh`) s'il existe, sinon `TheLongDrive.exe`. Un binaire natif est lancé directement (`spawn()` + `try_wait()`) ; `TheLongDrive.exe` (build Windows) est lancé via Steam (`xdg-open steam://rungameid/1017180`, repli commande `steam`), sans suivi de PID. La racine `user://` par défaut est détectée par `game::default_root()` : si le jeu est un build Windows et que `<steamapps>/compatdata/1017180/pfx` existe → `.../drive_c/users/steamuser/AppData/Roaming/TLD` (ou `$STEAM_COMPAT_DATA_PATH/pfx/...`) ; si build natif → `${XDG_DATA_HOME:-~/.local/share}/TLD` ; jeu introuvable → préfixe Proton standard s'il existe, sinon `~/.local/share/TLD`. `detect_steam_exe()` cherche le binaire `steam` dans le `PATH`, sinon une racine Steam.

## Statut du loader et installation

Loader **actif** si `<racine>\override.cfg` contient une ligne `ModLoader = "...user://mod_loader/mod_loader.gd..."` (tolérante aux espaces, guillemets, commentaires et sections supplémentaires) **et** si `<racine>\mod_loader\mod_loader.gd` existe ; la version vient de `const LOADER_VERSION` (« Actif v0.2.2 » ; le gestionnaire 0.2.2 embarque le loader 0.2.2). Sinon un bandeau orange explique ce qui manque et propose **Installer le loader**.

L'installateur est **intégré au gestionnaire** : le script `loader\mod_loader.gd` et les mods d'exemple `hello_world`, `hello_menu` et `demo_override` sont embarqués dans l'exécutable (`include_bytes!`). Le gestionnaire ne lit ni n'exécute `installer\install.ps1` et n'appelle **jamais PowerShell** (aucune dépendance à un script ou à un interpréteur externe, où que soit l'exécutable).

- **Installer / réinstaller le loader** : écrit `<racine>\mod_loader\mod_loader.gd` depuis la copie embarquée, crée `mods\` et `logs\` s'ils n'existent pas, puis met à jour `<racine>\override.cfg` selon les mêmes règles que `install.ps1` : section `[autoload_prepend]`, ligne `ModLoader="*user://mod_loader/mod_loader.gd"` (ajoutée dans la section existante, ou section ajoutée à la fin si absente) ; **tout le reste du fichier est préservé** (sections, clés, commentaires) ; sauvegarde `override.cfg.bak` de l'ancien fichier avant la première modification ; réécriture en **UTF-8 sans BOM** avec conservation des fins de ligne d'origine ; **idempotent** (relancer ne duplique jamais la ligne). Réinstaller écrase `mod_loader.gd` par la version embarquée.
- **Désinstaller le loader** : retire la ligne `ModLoader` de `override.cfg` (en-tête `[autoload_prepend]` retiré s'il devient vide ; fichier supprimé s'il n'a plus de contenu ; `override.cfg.bak` jamais touchée) et supprime `mod_loader\`. Avec `--purge`, supprime en plus `mods\` et `logs\mod_loader.log` (depuis l'interface, `mods\` et `logs\` sont conservés).
- **Installer les mods d'exemple** (état « Aucun mod installé », ou `--install-loader --with-examples`) : installe/remplace `mods\hello_world`, `mods\hello_menu` et `mods\demo_override` depuis les copies embarquées.
- Chaque opération produit un rapport texte affiché dans le panneau « Sortie de la dernière installation » (ou sur la sortie standard / `--out` en CLI), puis tout est réanalysé.

Captures de l'installeur embarqué (exécutable seul copié dans un dossier isolé, racines brouillon sous `--root`) :

![Bandeau « Loader inactif »](evidence/manager-install-banner.png)

*Avant installation (racine vide) : bandeau orange « Loader inactif », bouton « Installer le loader » et mention « Loader embarqué v0.1.0 : écrit … » — aucune référence à `install.ps1`.*

![Après « Installer le loader »](evidence/manager-after-install.png)

*Après le clic : badge « Loader : actif v0.1.0 », ligne « Loader actif (embarqué v0.1.0). », boutons Réinstaller / Désinstaller, panneau « Sortie de la dernière installation » (lignes `[OK]`), « Aucun mod installé » et bouton « Installer les mods d'exemple ».*

![Après « Installer les mods d'exemple »](evidence/manager-after-examples.png)

*Après le clic : `demo_override` (Chargé #3), `hello_menu` (Chargé #1) et `hello_world` (Chargé #2), badge « 3 mods — 3 activés », barre d'état « Mods d'exemple installés : hello_world, hello_menu, demo_override. » (panneau de sortie masqué avec « Masquer »).*

## Reconstruction

```powershell
cd E:\godot\tld-mod-loader\manager
cargo test                        # 31 tests unitaires
cargo build --release             # target\release\tld-vibe-loader-manager.exe
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1   # build + copie vers ..\dist
```

`build.ps1` (PowerShell 5.1, ASCII) compile en release et copie vers `dist\TLD-Vibe-Loader-Manager.exe`. Dépendances : `eframe 0.38` (fonctionnalités par défaut, rendu wgpu), `serde` (derive), `serde_json` (`preserve_order`). Aucune boîte de dialogue native : les chemins se saisissent dans le champ texte.

Linux :

```bash
cd manager
cargo test --locked
./build_appimage.sh   # build release + AppDir + AppImage -> ../dist/TLD-Vibe-Loader-Manager-0.2.1-x86_64.AppImage (+ .sha256)
```

`build_appimage.sh` (bash) compile en release (`cargo build --release --locked`), prépare l'AppDir (binaire `usr/bin/tld-vibe-loader-manager`, `.desktop`, icônes hicolor 32→512 depuis `assets/tld-vibe-loader-manager.svg` via `rsvg-convert`), lance `linuxdeploy` (bibliothèques partagées, `AppRun`) puis `appimagetool` ; ces deux outils sont téléchargés au premier lancement dans `manager/target/appimage-tools/` (surchargeables par `LINUXDEPLOY` / `APPIMAGETOOL`). Le binaire Rust ne lie que `libc`/`libm`/`libgcc_s` (le reste — fenêtrage X11/Wayland et rendu OpenGL/Vulkan — est chargé à l'exécution depuis le système), l'AppImage contient donc le binaire, le `.desktop`, les icônes et l'`AppRun`.

## Linux et AppImage (2026-12-29)

- **Portage** : `game.rs` a des variantes `#[cfg(windows)]` / `#[cfg(not(windows))]` pour la détection du jeu, la racine par défaut, Steam, le lancement et l'ouverture des dossiers ; `ui.rs` utilise le séparateur de chemin de la plateforme, charge une police système Linux (Noto/DejaVu/Liberation, repli polices egui) et adapte les textes (chemin, lancement) ; `main.rs` : horodatage local réel (`date`), aide CLI et valeur par défaut de `--root` adaptées. Le comportement Windows est inchangé.
- **Tests** : `cargo test --locked` → **31 réussis, 0 échec** (30 existants + `linux_proton_root_and_game_binary_detection` ; le test registre/VDF est séparé en variantes Windows/Linux).
- **AppImage** : `manager/build_appimage.sh` → `dist/TLD-Vibe-Loader-Manager-0.2.1-x86_64.AppImage`, **8 899 064 octets**, SHA-256 `84ff6a606e19b4f0812701022fed6e5b2f5da2095c1bcab9af5c5205d7b404b6` (fichier `.sha256` à côté).
- **Vérifications CLI dans l'AppImage** : `--version` → `tld-vibe-loader-manager 0.2.1` (code 0) ; `--help` ; `--selftest` sur une copie brouillon de la racine Proton (3 mods : `grip_menu`, `attach_everything`, `hello_world`) → **20/20 PASS**, jeu détecté via `bibliothèque Steam (/home/chris/.steam/steam)` → `.../common/The Long Drive/TheLongDrive.exe` ; `--install-loader --with-examples` puis `--uninstall-loader` sur racine temporaire → codes 0, fichiers attendus créés/supprimés.
- **Fenêtre** : lancement de l'AppImage sur le bureau KDE Wayland (sans argument) → détection automatique du préfixe Proton `compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD`, badges « Loader : actif v0.2.1 », « Jeu : The Long Drive/TheLongDrive.exe », 0 mod, boutons « Lancer The Long Drive » / « Via Steam », accents corrects ; capture `PrintWindow`/Spectacle (hors dépôt) ; aucun message d'erreur, arrêt propre.
- **Non testé** : clic réel sur « Lancer The Long Drive »/« Via Steam » (lancerait le jeu), build Windows (inchangé, non recompilé ici), exécution sur une autre distribution Linux que CachyOS/KDE.

## Preuves de test (2026-12-28, brouillon `E:\godot\work\mgr_test\`)

- **cargo test** : 30 réussis, 0 échec (17 dans `mods.rs` : défauts/tolérance de types, statuts, ordre, dépendances, cycles, PCK auto triés, `entry`, préservation clés/ordre à l'écriture, entier vs décimal ; 13 dans `game.rs` : override, version, registre/VDF, config, statut loader, et tests de l'installateur embarqué : présence des ressources embarquées, ajout/retrait de la ligne `ModLoader`, texte `override.cfg`, installation, idempotence et sauvegarde `override.cfg.bak`, exemples, désinstallation / purge).
- **Installateur embarqué (2026-12-28)** : tests unitaires `game::tests` (installation, idempotence, sauvegarde `override.cfg.bak`, désinstallation / purge, exemples embarqués, textes `override.cfg`, UTF-8 sans BOM et fins de ligne préservées) + vérifications CLI sur racines temporaires : `--install-loader --with-examples --out` (code 0 ; `mod_loader\mod_loader.gd`, `mods\`, `logs\`, `override.cfg` et les 3 mods d'exemple créés), réinstallation (idempotente, ligne `ModLoader` non dupliquée), `--uninstall-loader --purge --out` (code 0 ; `override.cfg`, `mod_loader\`, `mods\` supprimés), combinaisons invalides (`--with-examples` seul, `--purge` seul, `--install-loader --uninstall-loader`, `--selftest --install-loader`) → code 2.
- **Interface — installeur embarqué (2026-12-28)** : `dist\TLD-Vibe-Loader-Manager.exe` (32 892 636 octets, SHA-256 `138E014C…`) copié **seul** dans un dossier isolé (sans `installer\` ni autre fichier), racines brouillon sous `C:\Users\Chris\AppData\Local\Temp\opencode\tld_ui_test\` via `--root`, clics réels par UI Automation (`InvokePattern` sur les boutons exposés par AccessKit) — script `E:\godot\work\mgr_test\ui_installer_test.ps1` (114 PASS / 0 FAIL, rapport `ui_installer_test_report.txt`). « Installer le loader » → `mod_loader\mod_loader.gd` identique octet pour octet à `loader\mod_loader.gd`, `override.cfg` = `[autoload_prepend]\r\nModLoader="*user://mod_loader/mod_loader.gd"\r\n` (UTF-8 sans BOM), `mods\` et `logs\` créés, badge « Loader : actif v0.1.0 », ligne « Loader actif (embarqué v0.1.0). », panneau « Sortie de la dernière installation » avec lignes `[OK]`, barre d'état « Loader installé : actif v0.1.0. », bouton « Installer les mods d'exemple », aucune mention `install.ps1`. « Installer les mods d'exemple » → `hello_world`, `hello_menu` et `demo_override` identiques aux sources du dépôt, statuts Chargé #1/#2/#3, badge « 3 mods — 3 activés ». « Désinstaller le loader » → `mod_loader\` et `override.cfg` supprimés (plus de contenu), `mods\` (3 exemples intacts) et `logs\` conservés, bandeau « Loader inactif » et bouton « Installer le loader » de retour, barre d'état « Loader désinstallé (mods et logs conservés). ». Captures : `docs/evidence/manager-install-banner.png`, `manager-after-install.png`, `manager-after-examples.png` et `manager-windowed.png` (remplacée : `root2`, loader actif embarqué, `hello_menu` désactivé, 2 mods chargés) ; hors dépôt : `E:\godot\work\mgr_test\ui_after_uninstall.png` et `ui_after_examples_with_panel.png`. Fermeture par `CloseMainWindow` (code 0), aucun processus gestionnaire résiduel, dossier temporaire supprimé.
- **`--selftest`** sur `root1` (mods réels copiés + `broken_mod` JSON invalide + `dep_mod` dépendant de `hello_world` avec `load_order = -1` + faux loader + `override.cfg` + journal) : sortie 0, **20 PASS / 0 FAIL** — ordre `hello_world #1`, `dep_mod #2`, `demo_override #3`, `broken_mod` ignoré ; bascule de `demo_override` désactivé puis restauré à l'identique (clés, ordre, valeurs) ; `load_order` 10 → 20 → 10. Rapport : `E:\godot\work\mgr_test\selftest.txt`.
- **`--launch-game`** : sortie 0 en 0,11 s, `LAUNCHED pid=24184` ; processus `TheLongDrive` présent, fenêtre `TLD` (hwnd 1837360) à t+1,7 s, fermée par `CloseMainWindow` (sortie propre), 0 processus restant.
- **Fenêtre** : lancement sur la vraie racine `%APPDATA%\TLD` sans aucun clic ; titre « TLD Vibe-Loader Manager », 1056×779 (client 1040×740) ; capture `PrintWindow(PW_RENDERFULLCONTENT=2)` → `docs/evidence/manager-windowed.png` (144 047 octets, luminance moyenne 34,6, aucune zone noire) ; fermeture propre (code 0). Accents `é è à ç` et ligature `œ` corrects (Segoe UI chargée depuis `C:\Windows\Fonts\segoeui.ttf`, repli sur les polices egui sinon). Les états annexes (bandeau « Loader inactif », carte rouge invalide, cartes orange ignorées, carte grise désactivée, avertissement PCK introuvable) ont été vérifiés par capture sur les racines brouillon `root1`, `root_states` et `root_y`. Le bouton « Installer le loader » a été cliqué dans la fenêtre sur une racine vide (`root_click`) : `install.ps1` exécuté, `override.cfg` et `mod_loader.gd` créés, badge « Loader : actif v0.1.0 », sortie affichée, barre d'état « Loader installé (code 0) ».
- **Intégrité de la vraie racine** : SHA-256 identiques avant/après pour `mods\hello_world\mod.json`, `main.gd`, `mods\demo_override\mod.json`, `mod.pck`, `src\…\humans.gd`, `mod_loader\mod_loader.gd` et `override.cfg`. Seul `mods\hello_world\loaded_marker.txt` change : il est réécrit par le mod lui-même quand le jeu démarre pendant le test `--launch-game`. Aucun processus `TheLongDrive` ou gestionnaire résiduel.

## Limites connues

- Pas de désinstallation ni de suppression des mods individuels : le gestionnaire gère le loader (installation, réinstallation, désinstallation) et les mods d'exemple ; pour les autres mods, copier ou supprimer leur dossier dans `mods\`.
- Pas d'activation automatique des dépendances ni de correction des cycles : le gestionnaire montre ce que le loader fera, il ne réordonne ni ne répare les manifestes.
- L'édition reformate `mod.json` (2 espaces, LF, UTF-8 sans BOM) ; seules clés, ordre et valeurs sont garantis.
- Un PCK déclaré mais absent est signalé par un avertissement non bloquant ; un PCK présent mais corrompu n'est pas prédit (le journal réel du loader fait foi).
- Windows et Linux : le workflow `.github/workflows/release.yml` construit et publie l'AppImage Linux (`TLD-Vibe-Loader-Manager-<version>-x86_64.AppImage` + `.sha256`) sur la release du tag en plus des assets Windows (`TLD-Vibe-Loader-v<version>.zip`, `TLD-Vibe-Loader-Manager.exe`, `SHA256SUMS.txt`).
- Sous Linux, le lancement du build Windows passe par Steam/Proton : pas de PID suivi ni de bouton désactivé pendant la partie (contrairement au lancement direct d'un binaire natif ou de Windows).
- L'AppImage ne contient pas les bibliothèques graphiques/fenêtrage (X11, Wayland, OpenGL, Vulkan) : elles sont chargées à l'exécution depuis le système, comme sur tout bureau Linux. Sans FUSE, utiliser `--appimage-extract-and-run`.
- Rendu wgpu par défaut d'eframe 0.38 (DirectX 12 / Vulkan) ; en cas d'échec d'initialisation, l'erreur est écrite dans `%TEMP%\tld-vibe-loader-manager-error.log` (ou `$TMPDIR` sous Linux).
