#!/usr/bin/env bash
# TLD Vibe-Loader - installateur / desinstallateur Linux (The Long Drive, Godot 4.8)
#
# Equivalent Linux (bash) de installer/install.ps1 (Windows PowerShell 5.1).
#
# Mode installation (par defaut) :
#   - copie le contenu de ../loader/ vers <Root>/mod_loader/
#   - cree <Root>/mods et <Root>/logs si besoin
#   - ajoute l'autoload "ModLoader" dans <Root>/override.cfg, section [autoload_prepend]
#     (le reste du fichier est preserve ; une sauvegarde override.cfg.bak est creee avant modification)
#   - avec --with-examples : copie aussi les mods d'exemple hello_world, hello_menu et demo_override
#   - avec --with-bundled  : copie aussi les mods inclus grip_menu, attach_everything et rocket_uzi
#
# Mode desinstallation (--uninstall) :
#   - retire la ligne ModLoader de <Root>/override.cfg et supprime <Root>/mod_loader/
#   - avec --purge : supprime aussi <Root>/mods et <Root>/logs/mod_loader.log
#
# Aucun fichier du jeu (dossier Steam) n'est modifie.
# Le dossier <Root> par defaut (user:// du jeu) est detecte :
#   - build Windows lance via Proton : <steamapps>/compatdata/1017180/pfx/drive_c/users/steamuser/AppData/Roaming/TLD
#   - build Linux natif              : ${XDG_DATA_HOME:-~/.local/share}/TLD
#   (config/use_custom_user_dir=true, custom_user_dir_name="TLD" dans project.godot)

set -u

SCRIPT_PATH="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/$(basename -- "${BASH_SOURCE[0]}")"
PACKAGE_ROOT="$(cd -- "$(dirname -- "$SCRIPT_PATH")/.." && pwd -P)"

APP_ID="1017180"
GAME_DIR_NAME="The Long Drive"

MOD_LOADER_LINE='ModLoader="*user://mod_loader/mod_loader.gd"'
MOD_LOADER_RE='^[[:space:]]*ModLoader[[:space:]]*=[[:space:]]*"\*user://mod_loader/mod_loader\.gd"[[:space:]]*$'
SECTION_NAME='autoload_prepend'
SECTION_HEADER_RE='^[[:space:]]*\[autoload_prepend\][[:space:]]*(;.*)?$'
ANY_SECTION_RE='^[[:space:]]*\[[^][]+[[:space:]]*\][[:space:]]*(;.*)?$'
BLANK_RE='^[[:space:]]*$'

# --- Affichage --------------------------------------------------------------------------

if [[ -t 1 ]]; then
    C_CYAN=$'\033[36m'
    C_GREEN=$'\033[32m'
    C_YELLOW=$'\033[33m'
    C_RED=$'\033[31m'
    C_RESET=$'\033[0m'
else
    C_CYAN=''
    C_GREEN=''
    C_YELLOW=''
    C_RED=''
    C_RESET=''
fi

write_title() {
    printf '\n%s%s%s\n\n' "$C_CYAN" "$1" "$C_RESET"
}

write_ok() {
    printf '  %s[OK]%s %s\n' "$C_GREEN" "$C_RESET" "$1"
}

write_info() {
    printf '  [i]  %s\n' "$1"
}

write_warn() {
    printf '  %s[!]%s  %s\n' "$C_YELLOW" "$C_RESET" "$1"
}

die() {
    printf '\n%sERREUR : %s%s\n\n' "$C_RED" "$1" "$C_RESET"
    exit 1
}

usage() {
    cat <<EOF
TLD Vibe-Loader - installateur Linux (The Long Drive, Godot 4.8)

Usage : $0 [options]

Options :
  --root <dossier>      Dossier utilisateur du jeu (user://). Par defaut : detection
                        automatique (prefixe Proton du jeu, ou ~/.local/share/TLD natif).
  --game-dir <dossier>  Dossier d'installation du jeu (Steam), par exemple
                        ".../steamapps/common/The Long Drive". Sert a localiser le
                        prefixe Proton (compatdata/$APP_ID). Detecte automatiquement
                        dans les bibliotheques Steam si absent.
  --with-examples       A l'installation : copie aussi les mods d'exemple
                        hello_world, hello_menu et demo_override dans <Root>/mods.
  --with-bundled        A l'installation : copie aussi les mods inclus
                        grip_menu, attach_everything et rocket_uzi dans <Root>/mods.
  --uninstall           Desinstalle le loader au lieu de l'installer.
  --purge               Avec --uninstall : supprime aussi <Root>/mods et
                        <Root>/logs/mod_loader.log.
  -h, --help            Affiche cette aide.

Exemples :
  $0 --with-examples
  $0 --game-dir "/home/chris/.local/share/Steam/steamapps/common/The Long Drive"
  $0 --uninstall
  $0 --uninstall --purge
EOF
}

# --- Chemins ----------------------------------------------------------------------------

expand_tilde() {
    local p="$1"
    if [[ "$p" == "~" ]]; then
        printf '%s' "$HOME"
    elif [[ "$p" == "~/"* ]]; then
        printf '%s/%s' "$HOME" "${p#\~/}"
    else
        printf '%s' "$p"
    fi
}

# Resout --root dans RESOLVED_ROOT (pas de sous-shell : die() doit arreter le script).
resolve_root_path() {
    local input
    input="$(expand_tilde "$1")"
    if [[ -z "${input//[[:space:]]/}" ]]; then
        die "Le parametre --root est vide."
    fi
    local full
    full="$(realpath -m -- "$input" 2>/dev/null)" || die "Chemin --root invalide : $1"
    if [[ "$full" == "/" ]]; then
        die "Refus d'utiliser la racine du systeme comme dossier --root : /"
    fi
    RESOLVED_ROOT="$full"
}

# --- Manipulation de override.cfg (texte) -----------------------------------------------

# Lit tout le contenu brut d'un fichier dans RAW_TEXT (fins de ligne comprises).
# Un eventuel BOM UTF-8 est retire (comme ReadAllText en PowerShell 5.1).
read_file_raw() {
    RAW_TEXT=""
    IFS= read -r -d '' RAW_TEXT < "$1" || true
    RAW_TEXT="${RAW_TEXT#$'\xef\xbb\xbf'}"
}

# Choisit le style de fin de ligne (meme logique que install.ps1) dans EOL.
set_eol() {
    local text="$1"
    EOL=$'\r\n'
    if [[ -z "$text" ]]; then
        EOL=$'\r\n'
    elif [[ "$text" == *$'\n'* ]]; then
        if [[ "$text" == *$'\r\n'* ]]; then EOL=$'\r\n'; else EOL=$'\n'; fi
    else
        EOL=$'\r\n'
    fi
}

# Decoupe une chaine (sans \n final ajoute) en LINES (equivalent Get-LineList).
split_lines() {
    local s="$1"
    LINES=()
    while :; do
        if [[ "$s" == *$'\n'* ]]; then
            LINES+=("${s%%$'\n'*}")
            s="${s#*$'\n'}"
        else
            LINES+=("$s")
            break
        fi
    done
}

# Normalise le texte (CRLF/CR -> LF, retire un \n final) puis remplit LINES.
text_to_lines() {
    local text="$1"
    local norm="${text//$'\r\n'/$'\n'}"
    norm="${norm//$'\r'/$'\n'}"
    if [[ -z "$text" ]]; then
        LINES=()
        return
    fi
    if [[ "$norm" == *$'\n' ]]; then
        norm="${norm%$'\n'}"
    fi
    split_lines "$norm"
}

# Reconstruit JOINED_TEXT depuis LINES avec EOL et un saut de ligne final si non vide.
join_lines() {
    local n=${#LINES[@]}
    if (( n == 0 )); then
        JOINED_TEXT=""
        return
    fi
    local out="${LINES[0]}" i
    for (( i = 1; i < n; i++ )); do
        out+="$EOL${LINES[$i]}"
    done
    JOINED_TEXT="${out}${EOL}"
}

# Localise la premiere section [autoload_prepend] : SEC_START, SEC_END (exclu).
# Retourne 1 si absente.
find_section() {
    local n=${#LINES[@]} i
    SEC_START=-1
    SEC_END=-1
    for (( i = 0; i < n; i++ )); do
        if [[ "${LINES[$i]}" =~ $SECTION_HEADER_RE ]]; then
            SEC_START=$i
            break
        fi
    done
    if (( SEC_START < 0 )); then
        return 1
    fi
    SEC_END=$n
    for (( i = SEC_START + 1; i < n; i++ )); do
        if [[ "${LINES[$i]}" =~ $ANY_SECTION_RE ]]; then
            SEC_END=$i
            break
        fi
    done
    return 0
}

insert_line_at() {
    local idx="$1" val="$2"
    LINES=("${LINES[@]:0:$idx}" "$val" "${LINES[@]:$idx}")
}

remove_line_at() {
    local idx="$1"
    local left=() right=()
    if (( idx > 0 )); then left=("${LINES[@]:0:$idx}"); fi
    if (( idx + 1 < ${#LINES[@]} )); then right=("${LINES[@]:$((idx + 1))}"); fi
    LINES=("${left[@]}" "${right[@]}")
}

# Ajoute la ligne ModLoader dans [autoload_prepend] (cree la section au besoin).
# Ne duplique pas la ligne si elle existe deja ; nettoie d'eventuels doublons.
# Entree : $1 = texte. Sortie : RES_TEXT, RES_CHANGED (0/1).
add_modloader_to_text() {
    local text="$1"
    set_eol "$text"
    text_to_lines "$text"
    local changed=0
    local i

    if find_section; then
        local start=$SEC_START end=$SEC_END
        local hits=()
        for (( i = start + 1; i < end; i++ )); do
            if [[ "${LINES[$i]}" =~ $MOD_LOADER_RE ]]; then
                hits+=("$i")
            fi
        done
        if (( ${#hits[@]} == 0 )); then
            # Inserer apres la derniere ligne non vide de la section (ou juste apres l'entete).
            local insert_after=$start
            for (( i = end - 1; i > start; i-- )); do
                if [[ ! "${LINES[$i]}" =~ $BLANK_RE ]]; then
                    insert_after=$i
                    break
                fi
            done
            insert_line_at $(( insert_after + 1 )) "$MOD_LOADER_LINE"
            changed=1
        elif (( ${#hits[@]} > 1 )); then
            # Nettoyer d'eventuels doublons de notre propre ligne (garder la premiere).
            for (( i = ${#hits[@]} - 1; i >= 1; i-- )); do
                remove_line_at "${hits[$i]}"
            done
            changed=1
        fi
    else
        # Pas de section [autoload_prepend] : l'ajouter a la fin du fichier.
        local n=${#LINES[@]}
        if (( n > 0 )); then
            if [[ ! "${LINES[$((n - 1))]}" =~ $BLANK_RE ]]; then
                LINES+=("")
            fi
        fi
        LINES+=("[$SECTION_NAME]" "$MOD_LOADER_LINE")
        changed=1
    fi

    join_lines
    RES_TEXT="$JOINED_TEXT"
    RES_CHANGED=$changed
}

# Retire la ligne ModLoader de [autoload_prepend]. Si la section devient vide (lignes
# blanches uniquement), retire aussi son entete.
# Entree : $1 = texte. Sortie : RES_TEXT, RES_CHANGED (0/1), RES_SECTION_REMOVED (0/1).
remove_modloader_from_text() {
    local text="$1"
    set_eol "$text"
    text_to_lines "$text"
    local changed=0
    local section_removed=0
    local original_count=${#LINES[@]}
    local i

    if find_section; then
        local start=$SEC_START end=$SEC_END
        local removed=0
        for (( i = end - 1; i > start; i-- )); do
            if [[ "${LINES[$i]}" =~ $MOD_LOADER_RE ]]; then
                remove_line_at "$i"
                removed=$(( removed + 1 ))
            fi
        done
        if (( removed > 0 )); then
            changed=1
            local end_after=$(( end - removed ))
            local has_content=0
            for (( i = start + 1; i < end_after; i++ )); do
                if [[ ! "${LINES[$i]}" =~ $BLANK_RE ]]; then
                    has_content=1
                    break
                fi
            done
            if (( has_content == 0 )); then
                local left=() right=()
                if (( start > 0 )); then left=("${LINES[@]:0:$start}"); fi
                if (( end_after < ${#LINES[@]} )); then right=("${LINES[@]:$end_after}"); fi
                LINES=("${left[@]}" "${right[@]}")
                section_removed=1
                # Si la section etait en fin de fichier, retirer les lignes blanches finales orphelines.
                if (( end == original_count )); then
                    while (( ${#LINES[@]} > 0 )); do
                        local last=$(( ${#LINES[@]} - 1 ))
                        if [[ "${LINES[$last]}" =~ $BLANK_RE ]]; then
                            remove_line_at "$last"
                        else
                            break
                        fi
                    done
                fi
            fi
        fi
    fi

    join_lines
    RES_TEXT="$JOINED_TEXT"
    RES_CHANGED=$changed
    RES_SECTION_REMOVED=$section_removed
}

# --- Detection du dossier utilisateur (user://) et du jeu -------------------------------

is_windows_game_dir() {
    [[ -f "$1/TheLongDrive.exe" ]]
}

is_native_game_dir() {
    local d="$1" f
    for f in "TheLongDrive.x86_64" "TheLongDrive" "TheLongDrive.sh" "TheLongDrive.x86_64.sh"; do
        if [[ -f "$d/$f" ]]; then
            return 0
        fi
    done
    return 1
}

# Emet les dossiers "steamapps" candidats (Steam natif, ~/.steam, Flatpak, libraryfolders.vdf).
find_steamapps_dirs() {
    local home_dir="${HOME:-/tmp}"
    local xdg_data="${XDG_DATA_HOME:-$home_dir/.local/share}"
    local roots=()
    local r
    for r in "$home_dir/.steam/steam" "$home_dir/.steam/root" "$xdg_data/Steam" "$home_dir/.var/app/com.valvesoftware.Steam/data/Steam"; do
        if [[ -d "$r" ]]; then
            roots+=("$r")
        fi
    done

    local -A seen=()
    local sa
    for r in "${roots[@]}"; do
        sa="$r/steamapps"
        if [[ -d "$sa" && -z "${seen[$sa]:-}" ]]; then
            seen[$sa]=1
            printf '%s\n' "$sa"
        fi
    done

    for r in "${roots[@]}"; do
        local vdf="$r/steamapps/libraryfolders.vdf"
        if [[ ! -f "$vdf" ]]; then
            vdf="$r/config/libraryfolders.vdf"
        fi
        [[ -f "$vdf" ]] || continue
        local p
        while IFS= read -r p; do
            [[ -n "$p" ]] || continue
            sa="$p/steamapps"
            if [[ -d "$sa" && -z "${seen[$sa]:-}" ]]; then
                seen[$sa]=1
                printf '%s\n' "$sa"
            fi
        done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$vdf")
    done
}

# Detecte le dossier d'installation du jeu ; ecrit le chemin et retourne 0 si trouve.
find_game_dir() {
    local sa
    while IFS= read -r sa; do
        [[ -n "$sa" ]] || continue
        local d="$sa/common/$GAME_DIR_NAME"
        if [[ -d "$d" ]]; then
            printf '%s' "$d"
            return 0
        fi
    done < <(find_steamapps_dirs)
    return 1
}

# Cherche le dossier user:// TLD dans le prefixe Proton du jeu.
# $1 = dossier steamapps. Sortie : PROTON_TLD, retourne 0 si le prefixe existe.
find_proton_user_tld() {
    local steamapps_dir="$1"
    local compat=""
    if [[ -n "${STEAM_COMPAT_DATA_PATH:-}" && -d "${STEAM_COMPAT_DATA_PATH}/pfx" ]]; then
        compat="$STEAM_COMPAT_DATA_PATH"
    else
        compat="$steamapps_dir/compatdata/$APP_ID"
    fi
    [[ -d "$compat/pfx" ]] || return 1
    local users_dir="$compat/pfx/drive_c/users"
    [[ -d "$users_dir" ]] || return 1
    local roaming="$users_dir/steamuser/AppData/Roaming"
    if [[ ! -d "$roaming" ]]; then
        local u
        for u in "$users_dir"/*; do
            [[ -d "$u" ]] || continue
            if [[ "$(basename -- "$u")" == "Public" ]]; then
                continue
            fi
            if [[ -d "$u/AppData/Roaming" ]]; then
                roaming="$u/AppData/Roaming"
                break
            fi
        done
    fi
    [[ -d "$roaming" ]] || return 1
    PROTON_TLD="$roaming/TLD"
    return 0
}

# Detection automatique de la racine user:// du jeu.
# Sortie : DETECTED_ROOT, DETECTED_KIND.
resolve_default_root() {
    local home_dir="${HOME:-/tmp}"
    local xdg_data="${XDG_DATA_HOME:-$home_dir/.local/share}"
    local game_dir="${GAME_DIR:-}"
    local auto_detected=0

    if [[ -z "$game_dir" ]]; then
        game_dir="$(find_game_dir 2>/dev/null || true)"
        auto_detected=1
    fi

    if [[ -n "$game_dir" ]]; then
        if [[ ! -d "$game_dir" ]]; then
            die "Dossier de jeu introuvable : $game_dir"
        fi
        if ! is_windows_game_dir "$game_dir" && ! is_native_game_dir "$game_dir"; then
            die "Aucun executable The Long Drive reconnu dans : $game_dir (TheLongDrive.exe ou binaire Linux attendu)."
        fi
        local steamapps_dir
        steamapps_dir="$(dirname -- "$(dirname -- "$game_dir")")"

        if is_windows_game_dir "$game_dir"; then
            if find_proton_user_tld "$steamapps_dir"; then
                DETECTED_ROOT="$PROTON_TLD"
                DETECTED_KIND="Proton (build Windows, prefixe compatdata/$APP_ID)"
                return 0
            fi
            if is_native_game_dir "$game_dir"; then
                DETECTED_ROOT="$xdg_data/TLD"
                DETECTED_KIND="Linux natif (dossier XDG_DATA_HOME/TLD)"
                return 0
            fi
            if (( auto_detected == 0 )); then
                die "Prefixe Proton introuvable pour The Long Drive ($steamapps_dir/compatdata/$APP_ID/pfx). Lancez le jeu une fois via Steam/Proton pour creer le prefixe, ou indiquez --root <dossier>."
            fi
        elif is_native_game_dir "$game_dir"; then
            DETECTED_ROOT="$xdg_data/TLD"
            DETECTED_KIND="Linux natif (dossier XDG_DATA_HOME/TLD)"
            return 0
        fi
    fi

    # Jeu non detecte : utiliser le prefixe Proton standard s'il existe deja.
    local sa
    while IFS= read -r sa; do
        [[ -n "$sa" ]] || continue
        if [[ ! -d "$sa/common/$GAME_DIR_NAME" ]] && find_proton_user_tld "$sa"; then
            DETECTED_ROOT="$PROTON_TLD"
            DETECTED_KIND="Proton (prefixe compatdata/$APP_ID)"
            return 0
        fi
    done < <(find_steamapps_dirs)

    DETECTED_ROOT="$xdg_data/TLD"
    DETECTED_KIND="Linux natif (jeu non detecte)"
    return 0
}

# --- Copie de mods ----------------------------------------------------------------------

join_list() { # $@ = elements ; resultat dans JOINED_LIST ("a, b, c")
    JOINED_LIST=""
    local item
    for item in "$@"; do
        if [[ -n "$JOINED_LIST" ]]; then
            JOINED_LIST+=", "
        fi
        JOINED_LIST+="$item"
    done
}

copy_mod_dir() { # $1 = source, $2 = destination
    local src="$1" dest="$2"
    if [[ -e "$dest" ]]; then
        rm -rf -- "$dest" || die "Impossible de supprimer : $dest"
    fi
    mkdir -p -- "$(dirname -- "$dest")" || die "Impossible de creer : $(dirname -- "$dest")"
    cp -R -- "$src" "$dest" || die "Impossible de copier : $src -> $dest"
}

# Liste (tries) les identifiants de mods presents dans $1 (sous-dossiers avec mod.json).
list_mod_ids() {
    local mods_dir="$1" d id
    if [[ -d "$mods_dir" ]]; then
        for d in "$mods_dir"/*/; do
            [[ -d "$d" ]] || continue
            if [[ -f "${d}mod.json" ]]; then
                id="$(basename -- "${d%/}")"
                printf '%s\n' "$id"
            fi
        done | LC_ALL=C sort
    fi
}

# --- Installation -----------------------------------------------------------------------

invoke_install() {
    write_title '=== TLD Vibe-Loader - installation (The Long Drive) ==='

    # 1. Copier le loader depuis ../loader
    local source="$PACKAGE_ROOT/loader"
    if [[ ! -d "$source" ]]; then
        die "Dossier source du loader introuvable : $source"
    fi

    if [[ ! -d "$ROOT_DIR" ]]; then
        mkdir -p -- "$ROOT_DIR" || die "Impossible de creer le dossier utilisateur : $ROOT_DIR"
        write_ok "Dossier utilisateur cree : $ROOT_DIR"
    fi

    local mod_loader_dir="$ROOT_DIR/mod_loader"
    mkdir -p -- "$mod_loader_dir" || die "Impossible de creer : $mod_loader_dir"
    if ! cp -R -f -- "$source"/. "$mod_loader_dir"/; then
        die "Impossible de copier le loader vers $mod_loader_dir"
    fi
    local copied
    copied="$(find "$source" -type f | wc -l | tr -d '[:space:]')"
    if [[ "$copied" == "0" ]]; then
        write_warn "Le dossier source du loader est vide : $source"
    fi
    if [[ ! -f "$mod_loader_dir/mod_loader.gd" ]]; then
        write_warn "mod_loader.gd est absent de $mod_loader_dir : Godot ne pourra pas charger le loader."
    fi
    write_ok "Loader copie : $source -> $mod_loader_dir ($copied fichier(s))"

    # 2. Dossiers mods et logs
    local mods_dir="$ROOT_DIR/mods"
    local logs_dir="$ROOT_DIR/logs"
    local dir
    for dir in "$mods_dir" "$logs_dir"; do
        if [[ ! -d "$dir" ]]; then
            mkdir -p -- "$dir" || die "Impossible de creer : $dir"
            write_ok "Dossier cree : $dir"
        else
            write_info "Dossier deja present : $dir"
        fi
    done

    # 3. override.cfg
    local override_path="$ROOT_DIR/override.cfg"
    local backup_path="$override_path.bak"
    if [[ -f "$override_path" ]]; then
        read_file_raw "$override_path"
        add_modloader_to_text "$RAW_TEXT"
        if (( RES_CHANGED )); then
            cp -f -- "$override_path" "$backup_path" || die "Impossible de creer la sauvegarde : $backup_path"
            write_ok "Sauvegarde de l'ancien override.cfg : $backup_path"
            if ! printf '%s' "$RES_TEXT" > "$override_path"; then
                die "Impossible d'ecrire : $override_path"
            fi
            write_ok "Ligne ModLoader ajoutee dans $override_path (section [autoload_prepend])"
        else
            write_info "override.cfg contient deja la ligne ModLoader : aucune modification ($override_path)"
        fi
    elif [[ -e "$override_path" ]]; then
        die "Impossible de modifier $override_path : ce chemin existe mais n'est pas un fichier."
    else
        add_modloader_to_text ""
        if ! printf '%s' "$RES_TEXT" > "$override_path"; then
            die "Impossible d'ecrire : $override_path"
        fi
        write_ok "override.cfg cree : $override_path (section [autoload_prepend])"
    fi

    # 4. Mods d'exemple (--with-examples)
    local examples_installed=()
    if (( WITH_EXAMPLES )); then
        local name src optional dest
        while IFS='|' read -r name optional src; do
            [[ -n "$name" ]] || continue
            if [[ -d "$src" ]]; then
                dest="$mods_dir/$name"
                copy_mod_dir "$src" "$dest"
                examples_installed+=("$name")
                write_ok "Exemple installe : $name -> $dest"
            elif [[ "$optional" == "1" ]]; then
                write_info "Exemple optionnel absent du paquet, ignore : $name ($src)"
            else
                write_warn "Exemple introuvable dans le paquet, ignore : $name ($src)"
            fi
        done <<EOF
hello_world|0|$PACKAGE_ROOT/mods/hello_world
hello_menu|1|$PACKAGE_ROOT/mods/hello_menu
demo_override|1|$PACKAGE_ROOT/examples/demo_override
EOF
    fi

    # 5. Mods inclus (--with-bundled)
    local bundled_installed=()
    if (( WITH_BUNDLED )); then
        local name src dest
        for name in grip_menu attach_everything rocket_uzi; do
            src="$PACKAGE_ROOT/mods/$name"
            if [[ -d "$src" ]]; then
                dest="$mods_dir/$name"
                copy_mod_dir "$src" "$dest"
                bundled_installed+=("$name")
                write_ok "Mod inclus installe : $name -> $dest"
            else
                write_warn "Mod inclus introuvable dans le paquet, ignore : $name ($src)"
            fi
        done
    fi

    # 6. Resume
    local mods=()
    local id
    while IFS= read -r id; do
        [[ -n "$id" ]] && mods+=("$id")
    done < <(list_mod_ids "$mods_dir")

    printf '\n%sResume de l'\''installation%s\n' "$C_CYAN" "$C_RESET"
    printf '  Dossier utilisateur (user://) : %s\n' "$ROOT_DIR"
    printf '  Loader                        : %s\n' "$mod_loader_dir"
    printf '  Mods                          : %s\n' "$mods_dir"
    printf '  Journaux                      : %s\n' "$logs_dir"
    printf '  Configuration                 : %s\n' "$override_path"
    if (( WITH_EXAMPLES )); then
        if (( ${#examples_installed[@]} > 0 )); then
            join_list "${examples_installed[@]}"
            printf '  Exemples copies               : %s\n' "$JOINED_LIST"
        else
            printf '  Exemples copies               : aucun\n'
        fi
    fi
    if (( WITH_BUNDLED )); then
        if (( ${#bundled_installed[@]} > 0 )); then
            join_list "${bundled_installed[@]}"
            printf '  Mods inclus copies            : %s\n' "$JOINED_LIST"
        else
            printf '  Mods inclus copies            : aucun\n'
        fi
    fi
    printf '  Mods detectes                 : %d\n' "${#mods[@]}"
    local m
    for m in "${mods[@]}"; do
        printf '    - %s\n' "$m"
    done
    printf '\n%sProchaines etapes :%s\n' "$C_CYAN" "$C_RESET"
    printf '  1. Lancez le jeu normalement depuis Steam : TLD Vibe-Loader demarre avant les autoloads du jeu.\n'
    printf '     Aucun fichier du jeu (dossier Steam) n'\''est modifie.\n'
    printf '  2. Consultez les journaux : %s et %s\n' "$logs_dir/mod_loader.log" "$logs_dir/godot.log"
    printf '  3. Desinstallation : "%s" --uninstall\n' "$SCRIPT_PATH"
    printf '     (ajoutez --purge pour supprimer aussi mods/ et logs/mod_loader.log)\n'
    printf '\n'
}

# --- Desinstallation --------------------------------------------------------------------

invoke_uninstall() {
    write_title '=== TLD Vibe-Loader - desinstallation (The Long Drive) ==='

    if [[ ! -d "$ROOT_DIR" ]]; then
        write_info "Le dossier $ROOT_DIR n'existe pas : rien a desinstaller."
        return 0
    fi

    # 1. override.cfg : retirer la ligne ModLoader
    local override_path="$ROOT_DIR/override.cfg"
    local backup_path="$override_path.bak"
    if [[ -f "$override_path" ]]; then
        read_file_raw "$override_path"
        remove_modloader_from_text "$RAW_TEXT"
        if (( ! RES_CHANGED )); then
            write_info "Aucune ligne ModLoader dans $override_path : rien a retirer."
        elif [[ -z "${RES_TEXT//[[:space:]]/}" ]]; then
            rm -f -- "$override_path" || die "Impossible de supprimer : $override_path"
            write_ok "Ligne ModLoader retiree et override.cfg supprime (plus aucun contenu) : $override_path"
        else
            if ! printf '%s' "$RES_TEXT" > "$override_path"; then
                die "Impossible d'ecrire : $override_path"
            fi
            if (( RES_SECTION_REMOVED )); then
                write_ok "Ligne ModLoader retiree de $override_path (section [autoload_prepend] vide supprimee)"
            else
                write_ok "Ligne ModLoader retiree de $override_path"
            fi
        fi
        if [[ -f "$backup_path" ]]; then
            write_info "Sauvegarde conservee : $backup_path"
        fi
    elif [[ -e "$override_path" ]]; then
        write_warn "$override_path existe mais n'est pas un fichier : ignore."
    else
        write_info "override.cfg absent : rien a retirer ($override_path)"
    fi

    # 2. Dossier mod_loader
    local mod_loader_dir="$ROOT_DIR/mod_loader"
    if [[ -e "$mod_loader_dir" ]]; then
        rm -rf -- "$mod_loader_dir" || die "Impossible de supprimer : $mod_loader_dir"
        write_ok "Dossier du loader supprime : $mod_loader_dir"
    else
        write_info "Dossier du loader deja absent : $mod_loader_dir"
    fi

    # 3. --purge : mods et journal du loader
    local mods_dir="$ROOT_DIR/mods"
    local loader_log="$ROOT_DIR/logs/mod_loader.log"
    if (( PURGE )); then
        if [[ -e "$mods_dir" ]]; then
            rm -rf -- "$mods_dir" || die "Impossible de supprimer : $mods_dir"
            write_ok "Dossier des mods supprime (--purge) : $mods_dir"
        else
            write_info "Dossier des mods deja absent : $mods_dir"
        fi
        if [[ -f "$loader_log" ]]; then
            rm -f -- "$loader_log" || die "Impossible de supprimer : $loader_log"
            write_ok "Journal du loader supprime (--purge) : $loader_log"
        else
            write_info "Journal du loader deja absent : $loader_log"
        fi
        write_info "Les autres journaux du jeu (logs/godot.log, etc.) ne sont pas touches."
    fi

    # 4. Resume
    printf '\n%sResume de la desinstallation%s\n' "$C_CYAN" "$C_RESET"
    printf '  Dossier utilisateur : %s\n' "$ROOT_DIR"
    printf '  Loader              : %s (supprime)\n' "$mod_loader_dir"
    printf '  override.cfg        : %s\n' "$override_path"
    if (( PURGE )); then
        printf '  --purge             : mods/ et logs/mod_loader.log supprimes\n'
    else
        printf '  Conserves           : %s et %s\n' "$mods_dir" "$ROOT_DIR/logs"
        printf '  (relancez avec --uninstall --purge pour les supprimer aussi)\n'
    fi
    printf '\n'
    return 0
}

# --- Point d'entree ---------------------------------------------------------------------

ROOT_ARG=""
GAME_DIR=""
UNINSTALL=0
PURGE=0
WITH_EXAMPLES=0
WITH_BUNDLED=0

while (( $# > 0 )); do
    case "$1" in
        --root)
            (( $# >= 2 )) || die "Option --root : dossier manquant."
            ROOT_ARG="$2"
            shift 2
            ;;
        --root=*)
            ROOT_ARG="${1#--root=}"
            shift
            ;;
        --game-dir)
            (( $# >= 2 )) || die "Option --game-dir : dossier manquant."
            GAME_DIR="$2"
            shift 2
            ;;
        --game-dir=*)
            GAME_DIR="${1#--game-dir=}"
            shift
            ;;
        --uninstall)
            UNINSTALL=1
            shift
            ;;
        --purge)
            PURGE=1
            shift
            ;;
        --with-examples)
            WITH_EXAMPLES=1
            shift
            ;;
        --with-bundled)
            WITH_BUNDLED=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Option inconnue : $1 (voir --help)"
            ;;
    esac
done

if (( PURGE && ! UNINSTALL )); then
    die "--purge s'utilise uniquement avec --uninstall."
fi

if [[ -n "$GAME_DIR" ]]; then
    GAME_DIR="$(expand_tilde "$GAME_DIR")"
    GAME_DIR="$(realpath -m -- "$GAME_DIR" 2>/dev/null)" || die "Chemin --game-dir invalide."
fi

if [[ -n "$ROOT_ARG" ]]; then
    RESOLVED_ROOT=""
    resolve_root_path "$ROOT_ARG"
    ROOT_DIR="$RESOLVED_ROOT"
    DETECTED_KIND="--root"
else
    resolve_default_root
    ROOT_DIR="$DETECTED_ROOT"
    write_info "Dossier utilisateur detecte ($DETECTED_KIND) : $ROOT_DIR"
fi

if (( UNINSTALL )); then
    invoke_uninstall && exit 0
else
    invoke_install && exit 0
fi
