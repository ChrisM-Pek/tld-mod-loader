#!/usr/bin/env bash
# Tests automatiques de installer/install.sh (TLD Vibe-Loader, Linux).
#
# Ne touche ni au jeu ni au dossier utilisateur reel : tous les essais se font dans
# un dossier temporaire (mktemp -d), avec HOME/XDG_DATA_HOME rediriges pour les tests
# de detection automatique.

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
INSTALL="$SCRIPT_DIR/install.sh"
MOD_LOADER_LINE='ModLoader="*user://mod_loader/mod_loader.gd"'

PASS=0
FAIL=0
TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/tld-vibe-loader-test.XXXXXX")"
trap 'rm -rf -- "$TMP_ROOT"' EXIT

ok() {
    PASS=$(( PASS + 1 ))
}

ko() {
    FAIL=$(( FAIL + 1 ))
    printf 'ECHEC : %s\n' "$1" >&2
}

assert_eq() { # $1 description, $2 attendu, $3 obtenu
    if [[ "$2" == "$3" ]]; then ok; else ko "$1 (attendu: [$2], obtenu: [$3])"; fi
}

assert_true() { # $1 description, $2 commande...
    local desc="$1"; shift
    if "$@"; then ok; else ko "$desc"; fi
}

assert_false() { # $1 description, $2 commande...
    local desc="$1"; shift
    if "$@"; then ko "$desc"; else ok; fi
}

assert_exists() { # $1 description, $2 chemin
    if [[ -e "$2" ]]; then ok; else ko "$1 (absent: $2)"; fi
}

assert_absent() { # $1 description, $2 chemin
    if [[ ! -e "$2" ]]; then ok; else ko "$1 (present: $2)"; fi
}

assert_same_file() { # $1 description, $2 attendu, $3 obtenu
    if cmp -s -- "$2" "$3"; then ok; else ko "$1 (contenu different de $2)"; fi
}

assert_output_contains() { # $1 description, $2 sortie, $3 motif
    if [[ "$2" == *"$3"* ]]; then ok; else ko "$1 (motif absent: $3)"; fi
}

run_install() { # lance l'installateur, capture OUT et STATUS
    OUT="$("$INSTALL" "$@" 2>&1)"
    STATUS=$?
}

new_root() {
    local d="$TMP_ROOT/$1"
    mkdir -p -- "$d"
    printf '%s' "$d"
}

# ---------------------------------------------------------------------------
# 1. Installation neuve, reinstallation idempotente
# ---------------------------------------------------------------------------

R1="$(new_root root1)"
run_install --root "$R1"
assert_eq "install neuve : code 0" "0" "$STATUS"
assert_same_file "install neuve : loader copie" "$REPO_ROOT/loader/mod_loader.gd" "$R1/mod_loader/mod_loader.gd"
assert_exists "install neuve : dossier mods" "$R1/mods"
assert_exists "install neuve : dossier logs" "$R1/logs"
printf '[autoload_prepend]\r\n%s\r\n' "$MOD_LOADER_LINE" > "$TMP_ROOT/expected_fresh.cfg"
assert_same_file "install neuve : override.cfg cree (CRLF comme install.ps1)" "$TMP_ROOT/expected_fresh.cfg" "$R1/override.cfg"
assert_absent "install neuve : pas de .bak" "$R1/override.cfg.bak"

run_install --root "$R1"
assert_eq "reinstall : code 0" "0" "$STATUS"
assert_same_file "reinstall : override.cfg inchange" "$TMP_ROOT/expected_fresh.cfg" "$R1/override.cfg"
assert_absent "reinstall : pas de .bak" "$R1/override.cfg.bak"
assert_output_contains "reinstall : message deja present" "$OUT" "contient deja la ligne ModLoader"

# ---------------------------------------------------------------------------
# 2. override.cfg existant : contenu preserve, CRLF, section existante, .bak
# ---------------------------------------------------------------------------

R2="$(new_root root2)"
printf '[video]\r\nfps_limit_enabled=false\r\n\r\n[autoload_prepend]\r\nOther="*res://other.gd"\r\n\r\n[audio]\r\nmaster_volume=0.5\r\n' > "$R2/override.cfg"
cp -- "$R2/override.cfg" "$TMP_ROOT/r2_before.cfg"
run_install --root "$R2"
assert_eq "override existant : code 0" "0" "$STATUS"
printf '[video]\r\nfps_limit_enabled=false\r\n\r\n[autoload_prepend]\r\nOther="*res://other.gd"\r\n%s\r\n\r\n[audio]\r\nmaster_volume=0.5\r\n' "$MOD_LOADER_LINE" > "$TMP_ROOT/expected_r2.cfg"
assert_same_file "override existant : ligne inseree apres Other, CRLF conserve" "$TMP_ROOT/expected_r2.cfg" "$R2/override.cfg"
assert_same_file "override existant : sauvegarde .bak = original" "$TMP_ROOT/r2_before.cfg" "$R2/override.cfg.bak"
assert_output_contains "override existant : message sauvegarde" "$OUT" "Sauvegarde de l'ancien override.cfg"

# Reinstall : ne doit rien changer et ne pas ecraser .bak
printf 'marqueur-bak\n' > "$R2/override.cfg.bak"
run_install --root "$R2"
assert_eq "override existant : reinstall code 0" "0" "$STATUS"
assert_same_file "override existant : reinstall ne change pas override.cfg" "$TMP_ROOT/expected_r2.cfg" "$R2/override.cfg"
assert_eq "override existant : reinstall ne touche pas .bak" "marqueur-bak" "$(cat "$R2/override.cfg.bak")"

# Desinstallation : retire seulement notre ligne, garde la section (Other) et [audio]
run_install --root "$R2" --uninstall
assert_eq "desinstall override existant : code 0" "0" "$STATUS"
printf '[video]\r\nfps_limit_enabled=false\r\n\r\n[autoload_prepend]\r\nOther="*res://other.gd"\r\n\r\n[audio]\r\nmaster_volume=0.5\r\n' > "$TMP_ROOT/expected_r2_after.cfg"
assert_same_file "desinstall override existant : contenu restaure (CRLF)" "$TMP_ROOT/expected_r2_after.cfg" "$R2/override.cfg"
assert_absent "desinstall : dossier mod_loader supprime" "$R2/mod_loader"
assert_exists "desinstall : mods conserves" "$R2/mods"
assert_exists "desinstall : logs conserves" "$R2/logs"
assert_eq "desinstall : .bak intact" "marqueur-bak" "$(cat "$R2/override.cfg.bak")"

# ---------------------------------------------------------------------------
# 3. Fichier LF sans saut de ligne final, doublons, section vide, fichier vide
# ---------------------------------------------------------------------------

R3="$(new_root root3)"
printf '[video]\nfps=1' > "$R3/override.cfg"
run_install --root "$R3"
assert_eq "fichier sans saut final : code 0" "0" "$STATUS"
printf '[video]\nfps=1\n\n[autoload_prepend]\n%s\n' "$MOD_LOADER_LINE" > "$TMP_ROOT/expected_r3.cfg"
assert_same_file "fichier sans saut final : LF conserve, section ajoutee" "$TMP_ROOT/expected_r3.cfg" "$R3/override.cfg"
run_install --root "$R3" --uninstall
printf '[video]\nfps=1\n' > "$TMP_ROOT/expected_r3_after.cfg"
assert_same_file "desinstall : section vide retiree, blancs finaux nettoyes" "$TMP_ROOT/expected_r3_after.cfg" "$R3/override.cfg"

# Doublons de la ligne ModLoader : nettoyes, une seule conservee
R4="$(new_root root4)"
printf '[autoload_prepend]\n%s\n%s\nOther=1\n' "$MOD_LOADER_LINE" "$MOD_LOADER_LINE" > "$R4/override.cfg"
run_install --root "$R4"
assert_eq "doublons : code 0" "0" "$STATUS"
printf '[autoload_prepend]\n%s\nOther=1\n' "$MOD_LOADER_LINE" > "$TMP_ROOT/expected_r4.cfg"
assert_same_file "doublons : nettoyes" "$TMP_ROOT/expected_r4.cfg" "$R4/override.cfg"

# Uninstall : section devenue vide -> entete retiree ; fichier vide -> supprime
R5="$(new_root root5)"
run_install --root "$R5" --uninstall >/dev/null 2>&1
assert_absent "desinstall sans override : rien a faire" "$R5/override.cfg"
assert_absent "desinstall sans override : pas de mod_loader" "$R5/mod_loader"

R6="$(new_root root6)"
run_install --root "$R6" >/dev/null 2>&1
run_install --root "$R6" --uninstall
assert_eq "desinstall fichier neuf : code 0" "0" "$STATUS"
assert_absent "desinstall fichier neuf : override.cfg supprime" "$R6/override.cfg"
assert_output_contains "desinstall fichier neuf : message" "$OUT" "override.cfg supprime"

# override.cfg = dossier -> erreur
R7="$(new_root root7)"
mkdir -p "$R7/override.cfg"
run_install --root "$R7"
assert_eq "override.cfg dossier : code 1" "1" "$STATUS"
assert_output_contains "override.cfg dossier : message ERREUR" "$OUT" "ERREUR :"

# ---------------------------------------------------------------------------
# 4. Purge, exemples, mods inclus
# ---------------------------------------------------------------------------

R8="$(new_root root8)"
run_install --root "$R8" --with-examples --with-bundled
assert_eq "install exemples + inclus : code 0" "0" "$STATUS"
assert_exists "exemple hello_world" "$R8/mods/hello_world/mod.json"
assert_exists "exemple hello_menu" "$R8/mods/hello_menu/main.gd"
assert_exists "exemple demo_override" "$R8/mods/demo_override/mod.pck"
assert_exists "mod inclus grip_menu" "$R8/mods/grip_menu/mod.pck"
assert_exists "mod inclus attach_everything" "$R8/mods/attach_everything/mod.pck"
assert_exists "mod inclus rocket_uzi" "$R8/mods/rocket_uzi/mod.pck"
assert_output_contains "resume : mods detectes 6" "$OUT" "Mods detectes                 : 6"

# Reinstallation des exemples : remplace le dossier existant
printf 'stale' > "$R8/mods/hello_world/stale.txt"
run_install --root "$R8" --with-examples >/dev/null 2>&1
assert_absent "exemples : ancien dossier remplace" "$R8/mods/hello_world/stale.txt"
assert_exists "exemples : hello_world reinstalle" "$R8/mods/hello_world/main.gd"

# Purge
printf 'log' > "$R8/logs/mod_loader.log"
printf 'godot' > "$R8/logs/godot.log"
run_install --root "$R8" --uninstall --purge
assert_eq "purge : code 0" "0" "$STATUS"
assert_absent "purge : mods supprimes" "$R8/mods"
assert_absent "purge : mod_loader.log supprime" "$R8/logs/mod_loader.log"
assert_exists "purge : godot.log conserve" "$R8/logs/godot.log"
assert_absent "purge : mod_loader supprime" "$R8/mod_loader"
assert_absent "purge : override.cfg supprime" "$R8/override.cfg"

R9="$(new_root root9)"
run_install --root "$R9" --purge
assert_eq "--purge seul : code 1" "1" "$STATUS"
assert_output_contains "--purge seul : message" "$OUT" "--purge s'utilise uniquement avec --uninstall"
assert_absent "--purge seul : rien installe" "$R9/mod_loader"

# ---------------------------------------------------------------------------
# 5. Options, chemins avec espaces, erreurs
# ---------------------------------------------------------------------------

R10="$TMP_ROOT/root with spaces"
mkdir -p -- "$R10"
run_install --root="$R10"
assert_eq "--root= avec espaces : code 0" "0" "$STATUS"
assert_exists "--root= avec espaces : override.cfg" "$R10/override.cfg"
assert_exists "--root= avec espaces : mod_loader" "$R10/mod_loader/mod_loader.gd"

run_install --root /
assert_eq "--root / refuse : code 1" "1" "$STATUS"
run_install --option-inconnue
assert_eq "option inconnue : code 1" "1" "$STATUS"
run_install --uninstall --root "$TMP_ROOT/does-not-exist"
assert_eq "uninstall dossier inexistant : code 0" "0" "$STATUS"

# ---------------------------------------------------------------------------
# 6. Detection automatique : Proton (build Windows), natif Linux, libraryfolders
# ---------------------------------------------------------------------------

make_fake_home() {
    local h="$1"
    mkdir -p -- "$h/.local/share/Steam/steamapps"
    printf '%s' "$h"
}

# 6a. Build Windows + prefixe Proton dans le Steam par defaut, detection sans argument
H1="$(make_fake_home "$TMP_ROOT/home1")"
SA1="$H1/.local/share/Steam/steamapps"
GAME1="$SA1/common/The Long Drive"
TLD1="$SA1/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD"
mkdir -p -- "$GAME1" "$TLD1"
: > "$GAME1/TheLongDrive.exe"
OUT="$(env HOME="$H1" XDG_DATA_HOME="$H1/.local/share" STEAM_COMPAT_DATA_PATH= "$INSTALL" 2>&1)"
STATUS=$?
assert_eq "detection Proton : code 0" "0" "$STATUS"
assert_exists "detection Proton : override.cfg dans le prefixe" "$TLD1/override.cfg"
assert_exists "detection Proton : loader dans le prefixe" "$TLD1/mod_loader/mod_loader.gd"
assert_absent "detection Proton : pas de dossier natif" "$H1/.local/share/TLD"
assert_output_contains "detection Proton : type affiche" "$OUT" "Proton"

# 6b. --game-dir avec un prefixe initialise (chemin avec espaces)
H2="$(make_fake_home "$TMP_ROOT/home2")"
GAME2="$H2/.local/share/Steam/steamapps/common/The Long Drive"
TLD2="$H2/.local/share/Steam/steamapps/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD"
mkdir -p -- "$GAME2"
: > "$GAME2/TheLongDrive.exe"
# Prefixe non initialise : erreur explicite
OUT="$(env HOME="$H2" XDG_DATA_HOME="$H2/.local/share" STEAM_COMPAT_DATA_PATH= "$INSTALL" --game-dir "$GAME2" 2>&1)"
STATUS=$?
assert_eq "prefixe absent : code 1" "1" "$STATUS"
assert_output_contains "prefixe absent : message" "$OUT" "Prefixe Proton introuvable"
mkdir -p -- "$TLD2"
OUT="$(env HOME="$H2" XDG_DATA_HOME="$H2/.local/share" STEAM_COMPAT_DATA_PATH= "$INSTALL" --game-dir="$GAME2" 2>&1)"
STATUS=$?
assert_eq "--game-dir : code 0" "0" "$STATUS"
assert_exists "--game-dir : override.cfg dans le prefixe" "$TLD2/override.cfg"

# 6c. Build Linux natif -> XDG_DATA_HOME/TLD
H3="$(make_fake_home "$TMP_ROOT/home3")"
GAME3="$H3/games/The Long Drive"
mkdir -p -- "$GAME3"
: > "$GAME3/TheLongDrive.x86_64"
OUT="$(env HOME="$H3" XDG_DATA_HOME="$H3/xdgdata" STEAM_COMPAT_DATA_PATH= "$INSTALL" --game-dir "$GAME3" 2>&1)"
STATUS=$?
assert_eq "detection natif : code 0" "0" "$STATUS"
assert_exists "detection natif : override.cfg dans XDG_DATA_HOME/TLD" "$H3/xdgdata/TLD/override.cfg"
assert_output_contains "detection natif : type affiche" "$OUT" "Linux natif"

# 6d. libraryfolders.vdf : jeu et prefixe dans une seconde bibliotheque
H4="$(make_fake_home "$TMP_ROOT/home4")"
LIB4="$H4/second-lib"
SA4="$LIB4/steamapps"
GAME4="$SA4/common/The Long Drive"
TLD4="$SA4/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD"
mkdir -p -- "$GAME4" "$TLD4" "$H4/.local/share/Steam/steamapps"
: > "$GAME4/TheLongDrive.exe"
printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' "$LIB4" > "$H4/.local/share/Steam/steamapps/libraryfolders.vdf"
OUT="$(env HOME="$H4" XDG_DATA_HOME="$H4/.local/share" STEAM_COMPAT_DATA_PATH= "$INSTALL" 2>&1)"
STATUS=$?
assert_eq "libraryfolders : code 0" "0" "$STATUS"
assert_exists "libraryfolders : override.cfg dans la 2e bibliotheque" "$TLD4/override.cfg"

# 6e. STEAM_COMPAT_DATA_PATH prioritaire
H5="$(make_fake_home "$TMP_ROOT/home5")"
GAME5="$H5/.local/share/Steam/steamapps/common/The Long Drive"
PROTON5="$H5/custom-compat"
TLD5="$PROTON5/pfx/drive_c/users/steamuser/AppData/Roaming/TLD"
mkdir -p -- "$GAME5" "$TLD5"
: > "$GAME5/TheLongDrive.exe"
OUT="$(env HOME="$H5" XDG_DATA_HOME="$H5/.local/share" STEAM_COMPAT_DATA_PATH="$PROTON5" "$INSTALL" 2>&1)"
STATUS=$?
assert_eq "STEAM_COMPAT_DATA_PATH : code 0" "0" "$STATUS"
assert_exists "STEAM_COMPAT_DATA_PATH : override.cfg dans le prefixe custom" "$TLD5/override.cfg"

# ---------------------------------------------------------------------------

printf '\n%d test(s) OK, %d echec(s)\n' "$PASS" "$FAIL"
if (( FAIL > 0 )); then
    exit 1
fi
exit 0
