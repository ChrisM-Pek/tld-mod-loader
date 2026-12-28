# Outil d'empaquetage PCK (`pack_mod.ps1`)

`E:\godot\tld-mod-loader\tools\pack_mod.ps1` construit un mod PCK pour *The Long Drive*
(Godot 4.8.stable, PCK embarque), destine a **TLD Vibe-Loader**, le chargeur de mods au
demarrage. TLD Vibe-Loader monte ensuite le PCK avec
`ProjectSettings.load_resource_pack(chemin, true)` dans `_init()` de l'autoload `ModLoader`,
avant le chargement des autoloads du jeu : tout fichier du PCK remplace le fichier de jeu
ayant le meme chemin `res://`.

## Prerequis

- Windows PowerShell 5.1 (source du script 100 % ASCII, sans BOM).
- Godot 4.8 console : `E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe`
  (surchargeable par `-GodotPath` ou la variable d'environnement `TLD_GODOT`).
- GDRE Tools v2.8.0-beta.2 : `E:\godot\tools\gdre\gdre_tools.exe`
  (surchargeable par `-GdrePath` ou `TLD_GDRE`), utile seulement si la compilation est active.
- `pck_packer.gd` (helper GDScript, `extends SceneTree`) doit rester a cote de `pack_mod.ps1`.

## Utilisation

```powershell
# Depuis n'importe quel dossier (les chemins relatifs partent du dossier courant PowerShell)
E:\godot\tld-mod-loader\tools\pack_mod.ps1 -Src <dossier_source> -Out <mod.pck> [-NoCompile]

# Reconstruire le mod d'exemple demo_override
E:\godot\tld-mod-loader\tools\pack_mod.ps1 `
    -Src E:\godot\tld-mod-loader\examples\demo_override\src `
    -Out E:\godot\tld-mod-loader\examples\demo_override\mod.pck

# Emballer tel quel un dossier deja compile (aucune compilation, aucun remap ajoute)
.\pack_mod.ps1 -Src .\src -Out .\mon_mod.pck -NoCompile
```

Parametres optionnels : `-GodotPath`, `-GdrePath`, `-Bytecode` (defaut `4.8.0`).
Le dossier parent de `-Out` est cree si besoin ; un `mod.pck` existant est remplace.
En cas d'erreur, le script affiche `[pack_mod] ERROR: ...` et sort avec le code 1
(succes : code 0).

## Deroulement

1. **Copie de travail** : `-Src` est copie dans `%TEMP%\tld_pack_<guid>\src` (nettoye a la fin,
   meme en cas d'erreur). Le dossier source n'est jamais modifie.
2. **Compilation des scripts** (sauf `-NoCompile`) : pour chaque `*.gd` du dossier copie,
   GDRE est lance avec `--headless --compile=<fichier.gd> --bytecode=4.8.0 --output=<son dossier>`.
   Le script verifie le code retour, l'existence, la taille et la fraicheur du `.gdc` produit
   (GDRE renvoie 0 meme quand la compilation echoue : c'est la presence du `.gdc` qui fait foi).
   Le `.gd` source est supprime de la copie de travail (jamais embarque) et remplace par :
   - `<nom>.gdc` au meme chemin relatif ;
   - `<nom>.gd.remap`, UTF-8 sans BOM, fins de ligne LF, contenu exact :
     `[remap]\n\npath="res://<chemin_relatif>.gdc"\n`.
   Le remap est identique a celui du jeu pour une surcharge (ex. `addons/alapok_human/humans.gdc`) ;
   il est indispensable pour un script inedit afin que `load("res://nouveau.gd")` resolve vers le `.gdc`.
3. **Empaquetage** : `godot --headless --script pck_packer.gd -- --src <copie> --out <mod.pck>`.
   Le helper parcourt le dossier (fichiers caches inclus, chemins tries, separateur `/`),
   appelle `PCKPacker.pck_start(out, 32)`, `add_file("res://" + rel, chemin_absolu)`, `flush()`,
   puis affiche `PACK_OK files=N size=S out=...`. Le script verifie ce marqueur et le fichier.
4. **Resume** : mode, nombre de scripts compiles, nombre de fichiers, taille, liste des `res://`.

## Ce que l'outil peut emballer

- **N'importe quel fichier** : son chemin relatif dans `-Src` devient son chemin `res://`
  (texte, JSON, images, donnees, `.gdc` deja compiles, etc.).
- **Les scripts `.gd`** : compiles en `.gdc` + `.gd.remap` (mode par defaut).
- **Les scripts deja compiles** (`.gdc` + `.gd.remap` fournis) : via `-NoCompile`, ou en les
  laissant tels quels dans `-Src` (le mode par defaut ne touche qu'aux `*.gd`).
- Exemple livre : `examples/demo_override/` (`src/addons/alapok_human/humans.gd` -> `mod.pck`
  avec `res://addons/alapok_human/humans.gdc` et `res://addons/alapok_human/humans.gd.remap`).

## Limites actuelles

- **Pas de conversion de ressources** : scenes `.tscn`, ressources `.tres`, textures, shaders
  ou imports `.import` sont emballes octet pour octet ; l'outil ne compile pas les scenes.
- **Scenes exportees** : dans le jeu, `res://addons/alapok_human/human_player.tscn` n'existe pas ;
  son `.tscn.remap` pointe vers `res://.godot/exported/<id>/export-<hash>-human_player.scn`.
  Surcharger une scene exigerait de fournir le `.scn` exporte au chemin cible **et** un
  `<chemin>.tscn.remap` adequat (ou de remplacer le `.scn` exporte lui-meme) : non automatise.
- **Pas de chiffrement** de PCK, pas de fusion avec le PCK du jeu, pas de verification des
  chemins `res://` en double ni des fichiers indesirables (ex. `.git`, `mod.json` place dans `src`).
- **Pas de chargement a chaud** : un PCK surchargeant un script est pris en compte au montage ;
  les scripts deja charges ou en cache dans `ResourceLoader` ne sont pas recharges.
- Le helper Godot 4.8 est requis pour ecrire le PCK ; GDRE n'est requis que pour compiler.

## Notes GDRE / bytecode

- Les scripts du jeu sont des `.gdc` (magie `GDSC`, revision `ebc36a7` = 4.5.0-stable, zstd).
  GDRE les compile avec `--bytecode=4.8.0` (detection auto -> `ebc36a7`) ; le bytecode produit
  tourne sur le moteur 4.8.stable officiel.
- Decompilation : `gdre_tools.exe --headless --decompile=<fichier.gdc> --bytecode=4.8.0 --output=<dossier>`
  (sans `--output`, GDRE ecrit a cote ou dans le dossier courant : toujours passer `--output`).
- Compilation : `--headless --compile=<fichier.gd> --bytecode=4.8.0 --output=<dossier>`
  (arguments `--compile=...` en un seul jeton ; GDRE code retour 0 meme en cas d'echec, lire la sortie).

## Preuves de test (projet mock Godot 4.8.stable, dossier E:\godot\work\pack_test)

- **Outil** : `pack_mod.ps1` teste sur un dossier mixte (2 scripts + donnees, espaces et
  sous-dossiers) : `src1.pck` 8 fichiers, 2620 octets ; `gdre_tools --list-files` liste
  `res://...gdc` et `res://...gd.remap` ; `--extract` verifie les 6 fichiers sans erreur ;
  remap extrait = 53 octets `[remap]\n\npath="res://addons/alapok_human/humans.gdc"\n`, sans BOM ;
  `.gdc` commence par `GDSC`. Echec script invalide : code 1, message GDRE, aucun PCK produit.
  Source absente : code 1. `-NoCompile` : 4 fichiers bruts (.gd inclus), aucun remap. Aucun
  dossier `tld_pack_*` residuel dans `%TEMP%`.
- **Mock 1 (remap + surcharges)** : projet `mock_proj` (scripts du projet deja au format
  `.gdc` + `.gd.remap`), monte `src1.pck` puis `gdre_rt.pck` avec `load_resource_pack(p, true)` :
  28 PASS / 0 FAIL (`logs/mock_test.log`). Verifie : `load("res://scripts/brand_new.gd")` -> `.gdc`
  (greeting/add OK), `.gd` brut absent du PCK, `data/hello.txt` et `scripts/local_script.gd`
  (LOCAL -> PCK) surcharges, fichier projet seul toujours lisible.
- **Scripts de jeu recompiles** : `addons/alapok_core/math_util.gd` et `format_util.gd`
  (decompiles du jeu, recompiles par GDRE, emballes dans `gdre_rt.pck`) charges et executes
  sur le moteur 4.8.stable : `remap_clamped`, `damp`, `damp_angle`, `seed_from_text`,
  `random_seed_text`, `thousands`, `distance`, `round_to` -> resultats attendus (12 PASS).
- **Aller-retour demo_override** : `mod.pck` (1656 octets, 2 fichiers) extrait par GDRE
  (2 fichiers verifies), `humans.gdc` (1303 octets) redecompile -> `humans.gd` 45 lignes
  identiques a la source, aucune difference de ligne, sortie identique apres suppression des
  espaces (1087 octets), ligne `print("[demo_override] ...")` presente.
- **Mock 2 (demo_override)** : projet `mock_override_proj` avec autoload `Settings` et classes
  `CharacterController`, `HumanModel`, `NodeUtil` factices ; montage de `demo_override/mod.pck`,
  `load("res://addons/alapok_human/humans.gd")` OK, `_ready()` affiche
  `[demo_override] humans.gd surcharge par le mod via PCK`, et l'ajout d'un
  `CharacterController` factice declenche bien la creation de `HumanModel` (`logs/override_test.log`).
- **Non teste ici** : lancement de `TheLongDrive.exe` (interdit dans cette tache ; verification
  d'integration faite par l'orchestrateur), surcharge de scenes exportees.
