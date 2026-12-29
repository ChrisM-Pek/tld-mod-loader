//! Détection du jeu The Long Drive, lancement, statut du loader et configuration du gestionnaire.

use serde_json::{Map, Value};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};

pub const APP_VERSION: &str = env!("CARGO_PKG_VERSION");
pub const STEAM_APP_ID: &str = "1017180";
pub const GAME_DIR_NAME: &str = "The Long Drive";
#[cfg(windows)]
pub const DEFAULT_STEAM_DIR: &str = r"C:\Program Files (x86)\Steam";
#[cfg(windows)]
pub const DEFAULT_GAME_EXE: &str = r"C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe";
#[cfg(windows)]
const GAME_REL: &str = r"steamapps\common\The Long Drive\TheLongDrive.exe";
const CONFIG_FILE: &str = "vibe_manager.json";

/// Masque la fenêtre de console des outils lancés en arrière-plan (reg, cmd, powershell).
#[cfg(windows)]
fn hide_console(cmd: &mut Command) {
	use std::os::windows::process::CommandExt;
	const CREATE_NO_WINDOW: u32 = 0x0800_0000;
	cmd.creation_flags(CREATE_NO_WINDOW);
}

// ---------------------------------------------------------------------------
// Configuration du gestionnaire (<root>\vibe_manager.json)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Default, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct ManagerConfig {
	/// Chemin explicite vers TheLongDrive.exe (prioritaire sur la détection automatique).
	#[serde(default, skip_serializing_if = "Option::is_none")]
	pub game_exe: Option<String>,
}

/// Lit <root>\vibe_manager.json. Fichier absent ou invalide => configuration par défaut.
pub fn load_config(root: &Path) -> ManagerConfig {
	let path = root.join(CONFIG_FILE);
	let Ok(text) = fs::read_to_string(&path) else {
		return ManagerConfig::default();
	};
	let Ok(mut cfg) = serde_json::from_str::<ManagerConfig>(&text) else {
		return ManagerConfig::default();
	};
	cfg.game_exe = cfg
		.game_exe
		.map(|s| s.trim().to_string())
		.filter(|s| !s.is_empty());
	cfg
}

/// Enregistre <root>\vibe_manager.json (JSON 2 espaces, UTF-8 sans BOM, saut de ligne final,
/// écriture atomique). Les autres clés éventuelles du fichier sont préservées.
pub fn save_config(root: &Path, cfg: &ManagerConfig) -> Result<(), String> {
	fs::create_dir_all(root).map_err(|e| format!("Impossible de créer {} : {}", root.display(), e))?;
	let path = root.join(CONFIG_FILE);
	let mut map = match fs::read_to_string(&path).ok().and_then(|t| serde_json::from_str::<Value>(&t).ok()) {
		Some(Value::Object(m)) => m,
		_ => Map::new(),
	};
	match &cfg.game_exe {
		Some(exe) if !exe.trim().is_empty() => {
			map.insert("game_exe".to_string(), Value::String(exe.trim().to_string()));
		}
		_ => {
			map.remove("game_exe");
		}
	}
	let mut text = serde_json::to_string_pretty(&map).map_err(|e| format!("Sérialisation impossible : {}", e))?;
	text.push('\n');
	crate::mods::write_atomic(&path, text.as_bytes()).map_err(|e| format!("Écriture impossible de {} : {}", path.display(), e))
}

// ---------------------------------------------------------------------------
// Détection du jeu
// ---------------------------------------------------------------------------

#[derive(Debug, Clone)]
pub struct GameDetection {
	pub exe: Option<PathBuf>,
	/// Méthode de détection (libellé français), vide si introuvable.
	pub method: String,
	/// Chemins essayés (pour le message d'erreur).
	pub tried: Vec<String>,
}

#[cfg(windows)]
fn normalize_win_path(p: &str) -> PathBuf {
	let trimmed = p.trim().trim_matches('"');
	let mut s = trimmed.replace('/', "\\");
	while s.ends_with('\\') && s.len() > 3 {
		s.pop();
	}
	PathBuf::from(s)
}

/// Normalise un chemin de bibliothèque Steam sur Linux (séparateur '/', sans convertir en '\').
#[cfg(not(windows))]
fn normalize_win_path(p: &str) -> PathBuf {
	let trimmed = p.trim().trim_matches('"');
	let mut s = trimmed.replace('\\', "/");
	while s.ends_with('/') && s.len() > 1 {
		s.pop();
	}
	PathBuf::from(s)
}

/// Extrait SteamPath de la sortie de "reg query HKCU\Software\Valve\Steam /v SteamPath".
#[cfg(windows)]
pub fn parse_steam_path_from_reg_query(text: &str) -> Option<PathBuf> {
	for line in text.lines() {
		let t = line.trim();
		let Some(rest) = t.strip_prefix("SteamPath") else {
			continue;
		};
		let rest = rest.trim_start();
		let Some(after) = rest.strip_prefix("REG_SZ") else {
			continue;
		};
		let value = after.trim();
		if !value.is_empty() {
			return Some(normalize_win_path(value));
		}
	}
	None
}

#[cfg(windows)]
fn registry_steam_dir() -> Option<PathBuf> {
	let mut cmd = Command::new("reg");
	cmd.args(["query", r"HKCU\Software\Valve\Steam", "/v", "SteamPath"]);
	hide_console(&mut cmd);
	let out = cmd.output().ok()?;
	if !out.status.success() {
		return None;
	}
	parse_steam_path_from_reg_query(&String::from_utf8_lossy(&out.stdout))
}

/// Extrait les valeurs "path" d'un fichier libraryfolders.vdf (Steam).
pub fn parse_library_folders(text: &str) -> Vec<PathBuf> {
	let mut out: Vec<PathBuf> = Vec::new();
	for line in text.lines() {
		let strings = quoted_strings(line);
		if strings.len() == 2 && strings[0].eq_ignore_ascii_case("path") {
			let p = normalize_win_path(&strings[1]);
			if !p.as_os_str().is_empty() && !out.iter().any(|x| x == &p) {
				out.push(p);
			}
		}
	}
	out
}

fn quoted_strings(line: &str) -> Vec<String> {
	let mut out = Vec::new();
	let mut chars = line.chars();
	while let Some(c) = chars.next() {
		if c == '"' {
			let mut s = String::new();
			let mut esc = false;
			for c2 in chars.by_ref() {
				if esc {
					s.push(c2);
					esc = false;
				} else if c2 == '\\' {
					esc = true;
				} else if c2 == '"' {
					break;
				} else {
					s.push(c2);
				}
			}
			out.push(s);
		}
	}
	out
}

#[cfg(windows)]
fn steam_dir_for_libraries() -> Option<PathBuf> {
	match registry_steam_dir() {
		Some(d) => Some(d),
		None => {
			let d = PathBuf::from(DEFAULT_STEAM_DIR);
			if d.is_dir() {
				Some(d)
			} else {
				None
			}
		}
	}
}

/// Détection de TheLongDrive.exe (Windows) :
/// 1) game_exe de <root>\vibe_manager.json s'il existe ;
/// 2) C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe ;
/// 3) SteamPath du registre HKCU\Software\Valve\Steam ;
/// 4) chaque "path" de <steam>\steamapps\libraryfolders.vdf.
#[cfg(windows)]
pub fn detect_game_exe(root: &Path) -> GameDetection {
	let mut tried: Vec<String> = Vec::new();

	// 1) chemin configuré
	if let Some(configured) = load_config(root).game_exe {
		let p = PathBuf::from(&configured);
		tried.push(format!("vibe_manager.json : {}", configured));
		if p.is_file() {
			return GameDetection {
				exe: Some(p),
				method: "chemin configuré (vibe_manager.json)".to_string(),
				tried,
			};
		}
	}

	// 2) dossier Steam par défaut
	let default_exe = PathBuf::from(DEFAULT_GAME_EXE);
	tried.push(default_exe.display().to_string());
	if default_exe.is_file() {
		return GameDetection {
			exe: Some(default_exe),
			method: "dossier Steam par défaut".to_string(),
			tried,
		};
	}

	// 3) registre Steam
	let mut steam_dir: Option<PathBuf> = None;
	if let Some(dir) = registry_steam_dir() {
		let exe = dir.join(GAME_REL);
		tried.push(format!("registre Steam : {}", exe.display()));
		if exe.is_file() {
			return GameDetection {
				exe: Some(exe),
				method: "registre Steam".to_string(),
				tried,
			};
		}
		steam_dir = Some(dir);
	}

	// 4) bibliothèques Steam (libraryfolders.vdf)
	let vdf_dir = steam_dir.or_else(steam_dir_for_libraries);
	if let Some(dir) = vdf_dir {
		let vdf = dir.join("steamapps").join("libraryfolders.vdf");
		if let Ok(text) = fs::read_to_string(&vdf) {
			for lib in parse_library_folders(&text) {
				let exe = lib.join(GAME_REL);
				tried.push(format!("bibliothèque Steam : {}", exe.display()));
				if exe.is_file() {
					return GameDetection {
						exe: Some(exe),
						method: format!("bibliothèque Steam ({})", lib.display()),
						tried,
					};
				}
			}
		} else {
			tried.push(format!("libraryfolders.vdf illisible : {}", vdf.display()));
		}
	}

	GameDetection {
		exe: None,
		method: String::new(),
		tried,
	}
}

// ---------------------------------------------------------------------------
// Détection du jeu, du dossier user:// et de Steam sur Linux
// ---------------------------------------------------------------------------

/// Dossier personnel de l'utilisateur ($HOME).
#[cfg(not(windows))]
fn linux_home() -> Option<PathBuf> {
	std::env::var_os("HOME").filter(|v| !v.is_empty()).map(PathBuf::from)
}

/// Dossier de données XDG (${XDG_DATA_HOME:-$HOME/.local/share}).
#[cfg(not(windows))]
fn linux_xdg_data(home: &Path) -> PathBuf {
	match std::env::var_os("XDG_DATA_HOME") {
		Some(v) if !v.is_empty() => PathBuf::from(v),
		_ => home.join(".local/share"),
	}
}

/// Racines Steam candidates sur Linux (dossiers contenant steamapps/).
#[cfg(not(windows))]
fn linux_steam_roots(home: &Path, xdg_data: &Path) -> Vec<PathBuf> {
	vec![
		home.join(".steam/steam"),
		home.join(".steam/root"),
		xdg_data.join("Steam"),
		home.join(".var/app/com.valvesoftware.Steam/data/Steam"),
	]
}

/// Bibliothèques Steam sur Linux : racines candidates + chemins "path" des libraryfolders.vdf.
#[cfg(not(windows))]
fn linux_steam_libraries(home: &Path, xdg_data: &Path) -> Vec<PathBuf> {
	let mut libs: Vec<PathBuf> = Vec::new();
	let mut vdfs: Vec<PathBuf> = Vec::new();
	for root in linux_steam_roots(home, xdg_data) {
		if root.join("steamapps").is_dir() && !libs.contains(&root) {
			libs.push(root.clone());
		}
		vdfs.push(root.join("steamapps").join("libraryfolders.vdf"));
		vdfs.push(root.join("config").join("libraryfolders.vdf"));
	}
	for vdf in vdfs {
		if let Ok(text) = fs::read_to_string(&vdf) {
			for lib in parse_library_folders(&text) {
				if !libs.contains(&lib) {
					libs.push(lib);
				}
			}
		}
	}
	libs
}

/// Binaire natif Linux du jeu dans un dossier (TheLongDrive.x86_64, etc.).
#[cfg(not(windows))]
fn find_native_game_binary(dir: &Path) -> Option<PathBuf> {
	for name in ["TheLongDrive.x86_64", "TheLongDrive", "TheLongDrive.sh", "TheLongDrive.x86_64.sh"] {
		let p = dir.join(name);
		if p.is_file() {
			return Some(p);
		}
	}
	None
}

/// Binaire du jeu dans un dossier : natif Linux prioritaire, sinon TheLongDrive.exe (Proton).
#[cfg(not(windows))]
fn find_game_binary_in_dir(dir: &Path) -> Option<PathBuf> {
	if let Some(native) = find_native_game_binary(dir) {
		return Some(native);
	}
	let exe = dir.join("TheLongDrive.exe");
	if exe.is_file() {
		Some(exe)
	} else {
		None
	}
}

/// Dossier user:// TLD du jeu dans le préfixe Proton (<steamapps>/compatdata/1017180/pfx/...).
/// Retourne None si le préfixe Proton n'existe pas encore.
#[cfg(not(windows))]
pub fn proton_tld_dir(steamapps_dir: &Path) -> Option<PathBuf> {
	let compat = match std::env::var_os("STEAM_COMPAT_DATA_PATH") {
		Some(v) if !v.is_empty() && PathBuf::from(&v).join("pfx").is_dir() => PathBuf::from(v),
		_ => steamapps_dir.join("compatdata").join(STEAM_APP_ID),
	};
	let pfx = compat.join("pfx");
	if !pfx.is_dir() {
		return None;
	}
	let users = pfx.join("drive_c").join("users");
	if !users.is_dir() {
		return None;
	}
	let mut roaming = users.join("steamuser").join("AppData").join("Roaming");
	if !roaming.is_dir() {
		let mut found: Option<PathBuf> = None;
		if let Ok(entries) = fs::read_dir(&users) {
			let mut dirs: Vec<PathBuf> = entries.flatten().map(|e| e.path()).collect();
			dirs.sort();
			for dir in dirs {
				if dir.file_name().map(|n| n == "Public").unwrap_or(false) {
					continue;
				}
				let candidate = dir.join("AppData").join("Roaming");
				if candidate.is_dir() {
					found = Some(candidate);
					break;
				}
			}
		}
		match found {
			Some(r) => roaming = r,
			None => return None,
		}
	}
	Some(roaming.join("TLD"))
}

/// Détection du jeu sur Linux :
/// 1) game_exe de <root>/vibe_manager.json (fichier exécutable, ou dossier du jeu) ;
/// 2) bibliothèques Steam : ~/.steam/steam, ~/.steam/root, ${XDG_DATA_HOME:-~/.local/share}/Steam,
///    Flatpak, puis chemins "path" des libraryfolders.vdf.
/// Le binaire retourné est le binaire natif Linux s'il existe, sinon TheLongDrive.exe (Proton).
#[cfg(not(windows))]
pub fn detect_game_exe(root: &Path) -> GameDetection {
	let mut tried: Vec<String> = Vec::new();

	// 1) chemin configuré
	if let Some(configured) = load_config(root).game_exe {
		let p = PathBuf::from(&configured);
		tried.push(format!("vibe_manager.json : {}", configured));
		let candidate = if p.is_file() {
			Some(p.clone())
		} else if p.is_dir() {
			find_game_binary_in_dir(&p)
		} else {
			None
		};
		if let Some(exe) = candidate {
			return GameDetection {
				exe: Some(exe),
				method: "chemin configuré (vibe_manager.json)".to_string(),
				tried,
			};
		}
	}

	// 2) bibliothèques Steam
	if let Some(home) = linux_home() {
		let xdg = linux_xdg_data(&home);
		for lib in linux_steam_libraries(&home, &xdg) {
			let game_dir = lib.join("steamapps").join("common").join(GAME_DIR_NAME);
			tried.push(format!("bibliothèque Steam : {}", game_dir.display()));
			if let Some(exe) = find_game_binary_in_dir(&game_dir) {
				return GameDetection {
					exe: Some(exe),
					method: format!("bibliothèque Steam ({})", lib.display()),
					tried,
				};
			}
		}
	}

	GameDetection {
		exe: None,
		method: String::new(),
		tried,
	}
}

/// Dossier user:// par défaut sur Linux :
/// - build Windows + préfixe Proton existant : <steamapps>/compatdata/1017180/pfx/drive_c/users/.../AppData/Roaming/TLD ;
/// - build Linux natif : ${XDG_DATA_HOME:-$HOME/.local/share}/TLD ;
/// - jeu introuvable : préfixe Proton standard s'il existe, sinon ${XDG_DATA_HOME:-$HOME/.local/share}/TLD.
#[cfg(not(windows))]
pub fn default_root() -> Result<PathBuf, String> {
	let home = linux_home().ok_or_else(|| "variable d'environnement HOME introuvable".to_string())?;
	let xdg = linux_xdg_data(&home);
	let libs = linux_steam_libraries(&home, &xdg);
	let mut any_game = false;

	for lib in &libs {
		let steamapps = lib.join("steamapps");
		let game_dir = steamapps.join("common").join(GAME_DIR_NAME);
		if !game_dir.is_dir() {
			continue;
		}
		any_game = true;
		let has_win = game_dir.join("TheLongDrive.exe").is_file();
		let has_native = find_native_game_binary(&game_dir).is_some();
		if has_win {
			if let Some(tld) = proton_tld_dir(&steamapps) {
				return Ok(tld);
			}
		}
		if has_native {
			return Ok(xdg.join("TLD"));
		}
	}
	if any_game {
		return Err(format!(
			"préfixe Proton introuvable (compatdata/{}/pfx). Lancez le jeu une fois via Steam/Proton, ou utilisez --root <dossier>.",
			STEAM_APP_ID
		));
	}
	for lib in &libs {
		if let Some(tld) = proton_tld_dir(&lib.join("steamapps")) {
			return Ok(tld);
		}
	}
	Ok(xdg.join("TLD"))
}

/// Steam sur Linux : binaire "steam" du PATH, sinon racine Steam détectée.
#[cfg(not(windows))]
pub fn detect_steam_exe() -> Option<PathBuf> {
	if let Some(paths) = std::env::var_os("PATH") {
		for dir in std::env::split_paths(&paths) {
			let p = dir.join("steam");
			if p.is_file() {
				return Some(p);
			}
		}
	}
	if let Some(home) = linux_home() {
		let xdg = linux_xdg_data(&home);
		for root in linux_steam_roots(&home, &xdg) {
			if root.join("steamapps").is_dir() {
				return Some(root);
			}
		}
	}
	None
}

/// steam.exe : dossier Steam du registre, sinon dossier Steam par défaut.
#[cfg(windows)]
pub fn detect_steam_exe() -> Option<PathBuf> {
	if let Some(dir) = registry_steam_dir() {
		let exe = dir.join("steam.exe");
		if exe.is_file() {
			return Some(exe);
		}
	}
	let exe = PathBuf::from(DEFAULT_STEAM_DIR).join("steam.exe");
	if exe.is_file() {
		Some(exe)
	} else {
		None
	}
}

/// Dossier user:// par défaut sous Windows : %APPDATA%\TLD.
#[cfg(windows)]
pub fn default_root() -> Result<PathBuf, String> {
	match std::env::var_os("APPDATA") {
		Some(v) if !v.is_empty() => Ok(PathBuf::from(v).join("TLD")),
		_ => Err("variable d'environnement APPDATA introuvable".to_string()),
	}
}

// ---------------------------------------------------------------------------
// Lancement
// ---------------------------------------------------------------------------

/// Résultat d'un lancement : processus enfant suivi (jeu natif ou Windows), ou demande envoyée à Steam.
pub enum LaunchOutcome {
	Child(Child),
	SteamRequested,
}

/// Vrai si le fichier est un exécutable Windows PE (TheLongDrive.exe).
#[cfg(not(windows))]
fn is_windows_pe(path: &Path) -> bool {
	if path
		.extension()
		.map(|e| e.eq_ignore_ascii_case("exe"))
		.unwrap_or(false)
	{
		return true;
	}
	use std::io::Read;
	let Ok(mut f) = fs::File::open(path) else {
		return false;
	};
	let mut magic = [0u8; 2];
	f.read_exact(&mut magic).is_ok() && &magic == b"MZ"
}

/// Lance The Long Drive détaché, avec pour dossier courant celui de l'exécutable.
/// Sous Linux, un build Windows (TheLongDrive.exe) est lancé via Steam (Proton gère le préfixe) ;
/// un binaire natif Linux est lancé directement.
#[cfg(windows)]
pub fn launch_game(exe: &Path) -> Result<LaunchOutcome, String> {
	if !exe.is_file() {
		return Err(format!("Exécutable introuvable : {}", exe.display()));
	}
	let dir = exe
		.parent()
		.ok_or_else(|| format!("Dossier parent introuvable pour {}", exe.display()))?;
	Command::new(exe)
		.current_dir(dir)
		.stdin(Stdio::null())
		.stdout(Stdio::null())
		.stderr(Stdio::null())
		.spawn()
		.map(LaunchOutcome::Child)
		.map_err(|e| format!("Impossible de lancer {} : {}", exe.display(), e))
}

#[cfg(not(windows))]
pub fn launch_game(exe: &Path) -> Result<LaunchOutcome, String> {
	if !exe.is_file() {
		return Err(format!("Exécutable introuvable : {}", exe.display()));
	}
	if is_windows_pe(exe) {
		launch_via_steam()?;
		return Ok(LaunchOutcome::SteamRequested);
	}
	let dir = exe
		.parent()
		.ok_or_else(|| format!("Dossier parent introuvable pour {}", exe.display()))?;
	Command::new(exe)
		.current_dir(dir)
		.stdin(Stdio::null())
		.stdout(Stdio::null())
		.stderr(Stdio::null())
		.spawn()
		.map(LaunchOutcome::Child)
		.map_err(|e| format!("Impossible de lancer {} : {}", exe.display(), e))
}

/// Lance le jeu via Steam (steam://rungameid/1017180).
#[cfg(windows)]
pub fn launch_via_steam() -> Result<(), String> {
	let mut cmd = Command::new("cmd");
	cmd.args(["/C", "start", "", &format!("steam://rungameid/{}", STEAM_APP_ID)]);
	hide_console(&mut cmd);
	cmd.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null());
	let status = cmd.status().map_err(|e| format!("Impossible de lancer Steam : {}", e))?;
	if status.success() {
		Ok(())
	} else {
		Err(format!("La commande Steam a échoué (code {:?})", status.code()))
	}
}

/// Lance le jeu via Steam sur Linux (xdg-open steam://rungameid/1017180, sinon commande steam).
#[cfg(not(windows))]
pub fn launch_via_steam() -> Result<(), String> {
	let url = format!("steam://rungameid/{}", STEAM_APP_ID);
	match Command::new("xdg-open")
		.arg(&url)
		.stdin(Stdio::null())
		.stdout(Stdio::null())
		.stderr(Stdio::null())
		.spawn()
	{
		Ok(_) => Ok(()),
		Err(_) => Command::new("steam")
			.arg(&url)
			.stdin(Stdio::null())
			.stdout(Stdio::null())
			.stderr(Stdio::null())
			.spawn()
			.map(|_| ())
			.map_err(|e| format!("Impossible de lancer Steam : {}", e)),
	}
}

// ---------------------------------------------------------------------------
// Statut du loader
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LoaderStatus {
	pub active: bool,
	pub override_exists: bool,
	pub override_has_line: bool,
	pub script_exists: bool,
	pub version: Option<String>,
	/// Explication courte quand le loader est inactif.
	pub detail: String,
}

/// Vrai si override.cfg contient une ligne ModLoader="...user://mod_loader/mod_loader.gd..."
/// (tolérant aux espaces, guillemets, commentaires et sections supplémentaires).
pub fn override_has_modloader(text: &str) -> bool {
	for raw in text.lines() {
		let line = raw.trim();
		if line.is_empty() || line.starts_with(';') || line.starts_with('#') || line.starts_with('[') {
			continue;
		}
		let Some(eq) = line.find('=') else {
			continue;
		};
		if line[..eq].trim() != "ModLoader" {
			continue;
		}
		let value = line[eq + 1..].trim();
		// retire un commentaire inline (; ou #) hors guillemets
		let mut in_quote = false;
		let mut end = value.len();
		for (i, ch) in value.char_indices() {
			match ch {
				'"' => in_quote = !in_quote,
				';' | '#' if !in_quote => {
					end = i;
					break;
				}
				_ => {}
			}
		}
		let value = value[..end].trim().trim_matches('"').trim();
		if value.contains("user://mod_loader/mod_loader.gd") {
			return true;
		}
	}
	false
}

/// Extrait la version de "const LOADER_VERSION := "0.2.1"" dans mod_loader.gd.
pub fn parse_loader_version(text: &str) -> Option<String> {
	for line in text.lines() {
		let t = line.trim();
		if !t.starts_with("const LOADER_VERSION") {
			continue;
		}
		let start = t.find('"')?;
		let rest = &t[start + 1..];
		let end = rest.find('"')?;
		let v = rest[..end].trim();
		if !v.is_empty() {
			return Some(v.to_string());
		}
	}
	None
}

/// Statut du loader dans <root> : actif si override.cfg référence le loader ET que
/// <root>\mod_loader\mod_loader.gd existe.
pub fn loader_status(root: &Path) -> LoaderStatus {
	let override_path = root.join("override.cfg");
	let script_path = root.join("mod_loader").join("mod_loader.gd");
	let override_exists = override_path.is_file();
	let script_exists = script_path.is_file();
	let override_has_line = if override_exists {
		match fs::read(&override_path) {
			Ok(bytes) => override_has_modloader(&String::from_utf8_lossy(&bytes)),
			Err(_) => false,
		}
	} else {
		false
	};
	let version = if script_exists {
		fs::read(&script_path)
			.ok()
			.and_then(|b| parse_loader_version(&String::from_utf8_lossy(&b)))
	} else {
		None
	};
	let mut missing: Vec<&str> = Vec::new();
	if !override_exists {
		missing.push("override.cfg absent");
	} else if !override_has_line {
		missing.push("ligne ModLoader absente de override.cfg");
	}
	if !script_exists {
		missing.push(if cfg!(windows) {
			"mod_loader\\mod_loader.gd absent"
		} else {
			"mod_loader/mod_loader.gd absent"
		});
	}
	LoaderStatus {
		active: override_exists && override_has_line && script_exists,
		override_exists,
		override_has_line,
		script_exists,
		version,
		detail: missing.join(" ; "),
	}
}

// ---------------------------------------------------------------------------
// Données embarquées (loader + mods d'exemple)
// ---------------------------------------------------------------------------

/// Script du loader (loader\mod_loader.gd) embarqué dans l'exécutable.
pub const EMBEDDED_LOADER_GD: &[u8] = include_bytes!("../../loader/mod_loader.gd");

/// Version du loader embarqué (constante LOADER_VERSION de mod_loader.gd).
pub fn embedded_loader_version() -> Option<String> {
	parse_loader_version(&String::from_utf8_lossy(EMBEDDED_LOADER_GD))
}

/// Fichier embarqué d'un mod d'exemple : chemin relatif au dossier du mod (séparateur '/').
pub struct EmbeddedFile {
	pub rel: &'static str,
	pub bytes: &'static [u8],
}

/// Mod d'exemple embarqué dans le gestionnaire.
pub struct EmbeddedMod {
	pub id: &'static str,
	pub files: &'static [EmbeddedFile],
}

/// Mods d'exemple embarqués (ordre : hello_world, hello_menu, demo_override).
pub const EMBEDDED_EXAMPLE_MODS: &[EmbeddedMod] = &[
	EmbeddedMod {
		id: "hello_world",
		files: &[
			EmbeddedFile {
				rel: "mod.json",
				bytes: include_bytes!("../../mods/hello_world/mod.json"),
			},
			EmbeddedFile {
				rel: "main.gd",
				bytes: include_bytes!("../../mods/hello_world/main.gd"),
			},
		],
	},
	EmbeddedMod {
		id: "hello_menu",
		files: &[
			EmbeddedFile {
				rel: "mod.json",
				bytes: include_bytes!("../../mods/hello_menu/mod.json"),
			},
			EmbeddedFile {
				rel: "main.gd",
				bytes: include_bytes!("../../mods/hello_menu/main.gd"),
			},
			EmbeddedFile {
				rel: "README.md",
				bytes: include_bytes!("../../mods/hello_menu/README.md"),
			},
		],
	},
	EmbeddedMod {
		id: "demo_override",
		files: &[
			EmbeddedFile {
				rel: "mod.json",
				bytes: include_bytes!("../../examples/demo_override/mod.json"),
			},
			EmbeddedFile {
				rel: "mod.pck",
				bytes: include_bytes!("../../examples/demo_override/mod.pck"),
			},
			EmbeddedFile {
				rel: "src/addons/alapok_human/humans.gd",
				bytes: include_bytes!("../../examples/demo_override/src/addons/alapok_human/humans.gd"),
			},
		],
	},
];

// ---------------------------------------------------------------------------
// override.cfg : ajout / retrait de la ligne ModLoader (port de installer\install.ps1)
// ---------------------------------------------------------------------------

pub const MODLOADER_LINE: &str = "ModLoader=\"*user://mod_loader/mod_loader.gd\"";
const SECTION_NAME: &str = "autoload_prepend";

/// Style de fin de ligne du texte : "\r\n" par défaut (texte vide ou sans \n),
/// "\n" si le texte contient des fins de ligne LF seules, "\r\n" s'il contient au moins un CRLF.
pub fn newline_style(text: &str) -> &'static str {
	if text.is_empty() {
		return "\r\n";
	}
	if text.contains('\n') {
		if text.contains("\r\n") {
			return "\r\n";
		}
		return "\n";
	}
	"\r\n"
}

/// Découpe le texte en lignes sans fins de ligne (équivalent de Get-LineList).
fn split_lines(text: &str) -> Vec<String> {
	if text.is_empty() {
		return Vec::new();
	}
	let norm = text.replace("\r\n", "\n").replace('\r', "\n");
	let norm = norm.strip_suffix('\n').unwrap_or(&norm);
	norm.split('\n').map(|s| s.to_string()).collect()
}

/// Reconstruit le texte : lignes jointes par eol + eol final (équivalent de Join-RawLines).
fn join_lines(lines: &[String], eol: &str) -> String {
	if lines.is_empty() {
		return String::new();
	}
	let mut out = lines.join(eol);
	out.push_str(eol);
	out
}

/// Vrai si la chaîne est vide ou composée uniquement d'espaces ([string]::IsNullOrWhiteSpace).
fn is_blank(s: &str) -> bool {
	s.chars().all(char::is_whitespace)
}

/// En-tête de section quelconque : ^\s*\[[^\[\]]+\]\s*(?:;.*)?$
fn is_any_section_header(line: &str) -> bool {
	let after = line.trim_start();
	let Some(after) = after.strip_prefix('[') else {
		return false;
	};
	let mut close: Option<(usize, usize)> = None;
	let mut count = 0usize;
	for (i, ch) in after.char_indices() {
		if ch == ']' {
			close = Some((i, count));
			break;
		}
		if ch == '[' {
			return false;
		}
		count += 1;
	}
	let Some((i, count)) = close else {
		return false;
	};
	if count == 0 {
		return false;
	}
	let tail = after[i + 1..].trim_start();
	tail.is_empty() || tail.starts_with(';')
}

/// En-tête de section [name] : ^\s*\[name\]\s*(?:;.*)?$
fn is_section_header(line: &str, name: &str) -> bool {
	let after = line.trim_start();
	let Some(after) = after.strip_prefix('[') else {
		return false;
	};
	let Some(i) = after.find(']') else {
		return false;
	};
	if &after[..i] != name {
		return false;
	}
	let tail = after[i + 1..].trim_start();
	tail.is_empty() || tail.starts_with(';')
}

/// Ligne ModLoader exacte : ^\s*ModLoader\s*=\s*"\*user://mod_loader/mod_loader\.gd"\s*$
fn is_modloader_line(line: &str) -> bool {
	let rest = line.trim_start();
	let Some(after) = rest.strip_prefix("ModLoader") else {
		return false;
	};
	let Some(after) = after.trim_start().strip_prefix('=') else {
		return false;
	};
	let Some(after) = after.trim_start().strip_prefix("\"*user://mod_loader/mod_loader.gd\"") else {
		return false;
	};
	after.trim_end().is_empty()
}

/// Bornes (index d'en-tête inclus, index de fin exclu) de la première section [autoload_prepend].
fn section_range(lines: &[String]) -> Option<(usize, usize)> {
	let start = lines.iter().position(|l| is_section_header(l, SECTION_NAME))?;
	let mut end = lines.len();
	for (j, line) in lines.iter().enumerate().skip(start + 1) {
		if is_any_section_header(line) {
			end = j;
			break;
		}
	}
	Some((start, end))
}

/// Ajoute la ligne ModLoader dans [autoload_prepend] (crée la section au besoin).
/// Équivalent de Add-ModLoaderToOverrideText. Retourne (nouveau texte, modifié).
pub fn add_modloader_to_override_text(text: &str) -> (String, bool) {
	let eol = newline_style(text);
	let mut lines = split_lines(text);
	let mut changed = false;

	if let Some((start, end)) = section_range(&lines) {
		let hits: Vec<usize> = (start + 1..end).filter(|&i| is_modloader_line(&lines[i])).collect();
		if hits.is_empty() {
			// Insérer après la dernière ligne non vide de la section (ou juste après l'en-tête).
			let mut insert_after = start;
			for i in (start + 1..end).rev() {
				if !is_blank(&lines[i]) {
					insert_after = i;
					break;
				}
			}
			lines.insert(insert_after + 1, MODLOADER_LINE.to_string());
			changed = true;
		} else if hits.len() > 1 {
			// Nettoyer d'éventuels doublons de notre propre ligne (garder la première).
			for &k in hits.iter().skip(1).rev() {
				lines.remove(k);
			}
			changed = true;
		}
	} else {
		// Pas de section [autoload_prepend] : l'ajouter à la fin du fichier.
		if !lines.is_empty() && !is_blank(lines.last().unwrap()) {
			lines.push(String::new());
		}
		lines.push(format!("[{}]", SECTION_NAME));
		lines.push(MODLOADER_LINE.to_string());
		changed = true;
	}

	(join_lines(&lines, eol), changed)
}

/// Retire la ligne ModLoader de [autoload_prepend] ; si la section devient vide (lignes blanches
/// uniquement), retire aussi son en-tête ; si elle était en fin de fichier, retire les lignes
/// blanches finales orphelines. Équivalent de Remove-ModLoaderFromOverrideText.
/// Retourne (nouveau texte, modifié, section supprimée).
pub fn remove_modloader_from_override_text(text: &str) -> (String, bool, bool) {
	let eol = newline_style(text);
	let mut lines = split_lines(text);
	let original_count = lines.len();
	let mut changed = false;
	let mut section_removed = false;

	if let Some((start, end)) = section_range(&lines) {
		let mut removed = 0usize;
		for i in (start + 1..end).rev() {
			if is_modloader_line(&lines[i]) {
				lines.remove(i);
				removed += 1;
			}
		}
		if removed > 0 {
			changed = true;
			let end_after = end - removed;
			let has_content = (start + 1..end_after).any(|i| !is_blank(&lines[i]));
			if !has_content {
				lines.drain(start..end_after);
				section_removed = true;
				// Si la section était en fin de fichier, retirer les lignes blanches finales orphelines.
				if end == original_count {
					while lines.last().map(|l| is_blank(l)).unwrap_or(false) {
						lines.pop();
					}
				}
			}
		}
	}

	(join_lines(&lines, eol), changed, section_removed)
}

/// Décode des octets UTF-8 en retirant un éventuel BOM (EF BB BF) en tête.
fn decode_text_no_bom(bytes: &[u8]) -> String {
	let bytes = bytes.strip_prefix(&[0xEF, 0xBB, 0xBF]).unwrap_or(bytes);
	String::from_utf8_lossy(bytes).into_owned()
}

// ---------------------------------------------------------------------------
// Installation / désinstallation du loader et des mods d'exemple (sans PowerShell)
// ---------------------------------------------------------------------------

/// Résultat d'une opération d'installation / désinstallation (lignes de sortie en français).
#[derive(Debug, Clone)]
pub struct OpReport {
	pub ok: bool,
	pub lines: Vec<String>,
}

fn ok_line(out: &mut Vec<String>, msg: impl AsRef<str>) {
	out.push(format!("  [OK] {}", msg.as_ref()));
}

fn info_line(out: &mut Vec<String>, msg: impl AsRef<str>) {
	out.push(format!("  [i]  {}", msg.as_ref()));
}

fn warn_line(out: &mut Vec<String>, msg: impl AsRef<str>) {
	out.push(format!("  [!]  {}", msg.as_ref()));
}

fn finish_report(out: Vec<String>, res: Result<(), String>) -> OpReport {
	match res {
		Ok(()) => OpReport { ok: true, lines: out },
		Err(e) => {
			let mut lines = out;
			lines.push(format!("ERREUR : {}", e));
			OpReport { ok: false, lines }
		}
	}
}

/// Supprime un fichier ou un dossier (récursivement).
fn remove_path(path: &Path) -> std::io::Result<()> {
	if path.is_dir() {
		fs::remove_dir_all(path)
	} else {
		fs::remove_file(path)
	}
}

/// Identifiants des mods détectés : sous-dossiers de <mods> contenant mod.json, triés par nom.
fn detect_mod_ids(mods_dir: &Path) -> Vec<String> {
	let mut ids: Vec<String> = Vec::new();
	let Ok(entries) = fs::read_dir(mods_dir) else {
		return ids;
	};
	for entry in entries.flatten() {
		let path = entry.path();
		if path.is_dir() && path.join("mod.json").is_file() {
			ids.push(entry.file_name().to_string_lossy().into_owned());
		}
	}
	ids.sort();
	ids
}

/// Installe le loader embarqué dans <root> (équivalent de Invoke-Install) :
/// mod_loader\mod_loader.gd, dossier mods\, dossier logs\, ligne ModLoader dans override.cfg
/// (sauvegarde override.cfg.bak avant modification). Aucune dépendance à PowerShell.
pub fn install_loader(root: &Path) -> OpReport {
	let mut out: Vec<String> = Vec::new();
	let res = install_loader_inner(root, &mut out);
	finish_report(out, res)
}

fn install_loader_inner(root: &Path, out: &mut Vec<String>) -> Result<(), String> {
	if root.exists() && !root.is_dir() {
		return Err(format!("{} existe mais n'est pas un dossier.", root.display()));
	}
	if !root.is_dir() {
		fs::create_dir_all(root)
			.map_err(|e| format!("Impossible de créer le dossier utilisateur {} : {}", root.display(), e))?;
		ok_line(out, format!("Dossier utilisateur cree : {}", root.display()));
	}

	// 1. Loader embarqué
	let mod_loader_dir = root.join("mod_loader");
	if !mod_loader_dir.is_dir() {
		fs::create_dir_all(&mod_loader_dir)
			.map_err(|e| format!("Impossible de créer {} : {}", mod_loader_dir.display(), e))?;
	}
	let script_path = mod_loader_dir.join("mod_loader.gd");
	fs::write(&script_path, EMBEDDED_LOADER_GD)
		.map_err(|e| format!("Impossible d'écrire {} : {}", script_path.display(), e))?;
	ok_line(
		out,
		format!(
			"Loader copie (embarque) : {} ({} octets)",
			script_path.display(),
			EMBEDDED_LOADER_GD.len()
		),
	);

	// 2. Dossiers mods et logs
	let mods_dir = root.join("mods");
	let logs_dir = root.join("logs");
	for dir in [&mods_dir, &logs_dir] {
		if !dir.is_dir() {
			fs::create_dir_all(dir).map_err(|e| format!("Impossible de créer {} : {}", dir.display(), e))?;
			ok_line(out, format!("Dossier cree : {}", dir.display()));
		} else {
			info_line(out, format!("Dossier deja present : {}", dir.display()));
		}
	}

	// 3. override.cfg
	let override_path = root.join("override.cfg");
	let backup_path = root.join("override.cfg.bak");
	if override_path.is_file() {
		let old_bytes = fs::read(&override_path)
			.map_err(|e| format!("Impossible de lire {} : {}", override_path.display(), e))?;
		let text = decode_text_no_bom(&old_bytes);
		let (new_text, changed) = add_modloader_to_override_text(&text);
		if changed {
			fs::copy(&override_path, &backup_path).map_err(|e| {
				format!("Impossible de sauvegarder {} : {}", override_path.display(), e)
			})?;
			ok_line(out, format!("Sauvegarde de l'ancien override.cfg : {}", backup_path.display()));
			fs::write(&override_path, new_text.as_bytes())
				.map_err(|e| format!("Impossible d'écrire {} : {}", override_path.display(), e))?;
			ok_line(
				out,
				format!(
					"Ligne ModLoader ajoutee dans {} (section [autoload_prepend])",
					override_path.display()
				),
			);
		} else {
			info_line(
				out,
				format!(
					"override.cfg contient deja la ligne ModLoader : aucune modification ({})",
					override_path.display()
				),
			);
		}
	} else if override_path.exists() {
		return Err(format!(
			"Impossible de modifier {} : ce chemin existe mais n'est pas un fichier.",
			override_path.display()
		));
	} else {
		let (new_text, _) = add_modloader_to_override_text("");
		fs::write(&override_path, new_text.as_bytes())
			.map_err(|e| format!("Impossible d'écrire {} : {}", override_path.display(), e))?;
		ok_line(
			out,
			format!(
				"override.cfg cree : {} (section [autoload_prepend])",
				override_path.display()
			),
		);
	}

	// 4. Mods détectés et ligne finale
	let mod_ids = detect_mod_ids(&mods_dir);
	info_line(out, format!("Mods detectes : {}", mod_ids.len()));
	for id in &mod_ids {
		out.push(format!("    - {}", id));
	}
	let version = embedded_loader_version().unwrap_or_else(|| "?".to_string());
	ok_line(
		out,
		format!("Loader installe : {} (v{})", script_path.display(), version),
	);
	Ok(())
}

/// Désinstalle le loader de <root> (équivalent de Invoke-Uninstall) : retire la ligne ModLoader
/// de override.cfg et supprime mod_loader\. Avec purge : supprime aussi mods\ et
/// logs\mod_loader.log (les autres journaux sont conservés).
pub fn uninstall_loader(root: &Path, purge: bool) -> OpReport {
	let mut out: Vec<String> = Vec::new();
	let res = uninstall_loader_inner(root, purge, &mut out);
	finish_report(out, res)
}

fn uninstall_loader_inner(root: &Path, purge: bool, out: &mut Vec<String>) -> Result<(), String> {
	if !root.is_dir() {
		info_line(
			out,
			format!("Le dossier {} n'existe pas : rien a desinstaller.", root.display()),
		);
		return Ok(());
	}

	// 1. override.cfg : retirer la ligne ModLoader
	let override_path = root.join("override.cfg");
	let backup_path = root.join("override.cfg.bak");
	if override_path.is_file() {
		let bytes = fs::read(&override_path)
			.map_err(|e| format!("Impossible de lire {} : {}", override_path.display(), e))?;
		let text = decode_text_no_bom(&bytes);
		let (new_text, changed, section_removed) = remove_modloader_from_override_text(&text);
		if !changed {
			info_line(
				out,
				format!(
					"Aucune ligne ModLoader dans {} : rien a retirer.",
					override_path.display()
				),
			);
		} else if is_blank(&new_text) {
			fs::remove_file(&override_path)
				.map_err(|e| format!("Impossible de supprimer {} : {}", override_path.display(), e))?;
			ok_line(
				out,
				format!(
					"Ligne ModLoader retiree et override.cfg supprime (plus aucun contenu) : {}",
					override_path.display()
				),
			);
		} else {
			fs::write(&override_path, new_text.as_bytes())
				.map_err(|e| format!("Impossible d'écrire {} : {}", override_path.display(), e))?;
			if section_removed {
				ok_line(
					out,
					format!(
						"Ligne ModLoader retiree de {} (section [autoload_prepend] vide supprimee)",
						override_path.display()
					),
				);
			} else {
				ok_line(
					out,
					format!("Ligne ModLoader retiree de {}", override_path.display()),
				);
			}
		}
		if backup_path.is_file() {
			info_line(out, format!("Sauvegarde conservee : {}", backup_path.display()));
		}
	} else if override_path.exists() {
		warn_line(
			out,
			format!("{} existe mais n'est pas un fichier : ignore.", override_path.display()),
		);
	} else {
		info_line(
			out,
			format!("override.cfg absent : rien a retirer ({})", override_path.display()),
		);
	}

	// 2. Dossier mod_loader
	let mod_loader_dir = root.join("mod_loader");
	if mod_loader_dir.exists() {
		remove_path(&mod_loader_dir)
			.map_err(|e| format!("Impossible de supprimer {} : {}", mod_loader_dir.display(), e))?;
		ok_line(out, format!("Dossier du loader supprime : {}", mod_loader_dir.display()));
	} else {
		info_line(out, format!("Dossier du loader deja absent : {}", mod_loader_dir.display()));
	}

	// 3. Purge : mods et journal du loader
	let mods_dir = root.join("mods");
	let logs_dir = root.join("logs");
	let loader_log = logs_dir.join("mod_loader.log");
	if purge {
		if mods_dir.exists() {
			remove_path(&mods_dir)
				.map_err(|e| format!("Impossible de supprimer {} : {}", mods_dir.display(), e))?;
			ok_line(out, format!("Dossier des mods supprime (-Purge) : {}", mods_dir.display()));
		} else {
			info_line(out, format!("Dossier des mods deja absent : {}", mods_dir.display()));
		}
		if loader_log.is_file() {
			fs::remove_file(&loader_log)
				.map_err(|e| format!("Impossible de supprimer {} : {}", loader_log.display(), e))?;
			ok_line(out, format!("Journal du loader supprime (-Purge) : {}", loader_log.display()));
		} else {
			info_line(out, format!("Journal du loader deja absent : {}", loader_log.display()));
		}
		info_line(out, "Les autres journaux du jeu (logs\\godot.log, etc.) ne sont pas touches.");
	} else {
		info_line(out, format!("Conserves : {} et {}", mods_dir.display(), logs_dir.display()));
	}
	Ok(())
}

/// Installe les mods d'exemple embarqués (hello_world, hello_menu, demo_override) dans
/// <root>\mods\<id> (remplace un dossier existant du même nom).
pub fn install_example_mods(root: &Path) -> OpReport {
	let mut out: Vec<String> = Vec::new();
	let res = install_example_mods_inner(root, &mut out);
	finish_report(out, res)
}

fn install_example_mods_inner(root: &Path, out: &mut Vec<String>) -> Result<(), String> {
	if root.exists() && !root.is_dir() {
		return Err(format!("{} existe mais n'est pas un dossier.", root.display()));
	}
	if !root.is_dir() {
		fs::create_dir_all(root)
			.map_err(|e| format!("Impossible de créer le dossier utilisateur {} : {}", root.display(), e))?;
		ok_line(out, format!("Dossier utilisateur cree : {}", root.display()));
	}
	let mods_dir = root.join("mods");
	if !mods_dir.is_dir() {
		fs::create_dir_all(&mods_dir)
			.map_err(|e| format!("Impossible de créer {} : {}", mods_dir.display(), e))?;
		ok_line(out, format!("Dossier cree : {}", mods_dir.display()));
	}

	for m in EMBEDDED_EXAMPLE_MODS {
		let dest = mods_dir.join(m.id);
		if dest.exists() {
			remove_path(&dest)
				.map_err(|e| format!("Impossible de remplacer {} : {}", dest.display(), e))?;
		}
		for f in m.files {
			let mut path = dest.clone();
			for part in f.rel.split('/') {
				path.push(part);
			}
			if let Some(parent) = path.parent() {
				fs::create_dir_all(parent)
					.map_err(|e| format!("Impossible de créer {} : {}", parent.display(), e))?;
			}
			fs::write(&path, f.bytes)
				.map_err(|e| format!("Impossible d'écrire {} : {}", path.display(), e))?;
		}
		ok_line(
			out,
			format!(
				"Exemple installe : {} -> {} ({} fichier(s))",
				m.id,
				dest.display(),
				m.files.len()
			),
		);
	}

	ok_line(
		out,
		format!(
			"{} mod(s) d'exemple installe(s) dans {}",
			EMBEDDED_EXAMPLE_MODS.len(),
			mods_dir.display()
		),
	);
	Ok(())
}
// ---------------------------------------------------------------------------
// Journal, explorateur
// ---------------------------------------------------------------------------

/// Lit les max_lines dernières lignes de <root>\logs\mod_loader.log.
pub fn read_log_tail(root: &Path, max_lines: usize) -> Result<Vec<String>, String> {
	let path = root.join("logs").join("mod_loader.log");
	let bytes = fs::read(&path).map_err(|e| format!("{} : {}", path.display(), e))?;
	let text = String::from_utf8_lossy(&bytes);
	let mut lines: Vec<String> = text.lines().map(|l| l.trim_end_matches('\r').to_string()).collect();
	while lines.last().map(|l| l.trim().is_empty()).unwrap_or(false) {
		lines.pop();
	}
	if lines.len() > max_lines {
		lines = lines.split_off(lines.len() - max_lines);
	}
	Ok(lines)
}

/// Ouvre un dossier dans l'Explorateur Windows.
#[cfg(windows)]
pub fn open_in_explorer(path: &Path) -> Result<(), String> {
	if !path.exists() {
		return Err(format!("Dossier introuvable : {}", path.display()));
	}
	Command::new("explorer.exe")
		.arg(path)
		.stdin(Stdio::null())
		.stdout(Stdio::null())
		.stderr(Stdio::null())
		.spawn()
		.map(|_| ())
		.map_err(|e| format!("Impossible d'ouvrir l'explorateur : {}", e))
}

/// Ouvre un dossier dans le gestionnaire de fichiers (xdg-open) sous Linux.
#[cfg(not(windows))]
pub fn open_in_explorer(path: &Path) -> Result<(), String> {
	if !path.exists() {
		return Err(format!("Dossier introuvable : {}", path.display()));
	}
	Command::new("xdg-open")
		.arg(path)
		.stdin(Stdio::null())
		.stdout(Stdio::null())
		.stderr(Stdio::null())
		.spawn()
		.map(|_| ())
		.map_err(|e| format!("Impossible d'ouvrir le gestionnaire de fichiers : {}", e))
}

#[cfg(test)]
mod tests {
	use super::*;
	use std::sync::atomic::{AtomicUsize, Ordering};

	fn temp_root(tag: &str) -> PathBuf {
		static COUNTER: AtomicUsize = AtomicUsize::new(0);
		let n = COUNTER.fetch_add(1, Ordering::SeqCst);
		let p = std::env::temp_dir().join(format!("tld_mgr_game_{}_{}_{}", std::process::id(), tag, n));
		let _ = fs::remove_dir_all(&p);
		fs::create_dir_all(&p).unwrap();
		p
	}

	#[test]
	fn override_line_detection_is_tolerant() {
		assert!(override_has_modloader("[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n"));
		assert!(override_has_modloader("[other]\nkey=1\n[autoload_prepend]\n  ModLoader = \"*user://mod_loader/mod_loader.gd\"  ; commentaire\n"));
		assert!(override_has_modloader("ModLoader='*user://mod_loader/mod_loader.gd'"));
		assert!(!override_has_modloader("[autoload_prepend]\nOther=\"*user://mod_loader/mod_loader.gd\"\n"));
		assert!(!override_has_modloader("; ModLoader=\"*user://mod_loader/mod_loader.gd\"\n"));
		assert!(!override_has_modloader("ModLoader=\"*res://autre.gd\"\n"));
		assert!(!override_has_modloader(""));
	}

	#[test]
	fn loader_version_parsing() {
		let src = "extends Node\nconst LOADER_VERSION := \"0.1.0\"\nconst AUTRE := \"x\"\n";
		assert_eq!(parse_loader_version(src).as_deref(), Some("0.1.0"));
		assert_eq!(parse_loader_version("const LOADER_VERSION := \"2.3.4-rc1\"").as_deref(), Some("2.3.4-rc1"));
		assert_eq!(parse_loader_version("extends Node"), None);
	}

	#[test]
	fn reg_query_and_libraryfolders_parsing() {
		#[cfg(windows)]
		{
			let reg = "\r\nHKEY_CURRENT_USER\\Software\\Valve\\Steam\r\n    SteamPath    REG_SZ    c:/program files (x86)/steam\r\n\r\n";
			assert_eq!(parse_steam_path_from_reg_query(reg), Some(PathBuf::from(r"c:\program files (x86)\steam")));
			assert_eq!(parse_steam_path_from_reg_query("rien"), None);

			let vdf = "\"libraryfolders\"\n{\n\t\"0\"\n\t{\n\t\t\"path\"\t\t\"C:\\\\Program Files (x86)\\\\Steam\"\n\t\t\"label\"\t\t\"\"\n\t\t\"apps\"\n\t\t{\n\t\t\t\"1017180\"\t\t\"1501410648\"\n\t\t}\n\t}\n\t\"1\"\n\t{\n\t\t\"path\"\t\t\"D:\\\\SteamLibrary\"\n\t}\n}\n";
			assert_eq!(
				parse_library_folders(vdf),
				vec![PathBuf::from(r"C:\Program Files (x86)\Steam"), PathBuf::from(r"D:\SteamLibrary")]
			);
		}
		#[cfg(not(windows))]
		{
			let vdf = "\"libraryfolders\"\n{\n\t\"0\"\n\t{\n\t\t\"path\"\t\t\"/home/chris/.local/share/Steam\"\n\t\t\"label\"\t\t\"\"\n\t\t\"apps\"\n\t\t{\n\t\t\t\"1017180\"\t\t\"1501410648\"\n\t\t}\n\t}\n\t\"1\"\n\t{\n\t\t\"path\"\t\t\"/mnt/games/SteamLibrary/\"\n\t}\n}\n";
			assert_eq!(
				parse_library_folders(vdf),
				vec![
					PathBuf::from("/home/chris/.local/share/Steam"),
					PathBuf::from("/mnt/games/SteamLibrary")
				]
			);
		}
	}

	#[cfg(not(windows))]
	#[test]
	fn linux_proton_root_and_game_binary_detection() {
		let base = temp_root("linux_proton");
		let steamapps = base.join("steamapps");
		let pfx_users = steamapps
			.join("compatdata")
			.join(STEAM_APP_ID)
			.join("pfx/drive_c/users/steamuser/AppData/Roaming");
		fs::create_dir_all(&pfx_users).unwrap();
		assert_eq!(proton_tld_dir(&steamapps), Some(pfx_users.join("TLD")));

		let game_dir = steamapps.join("common").join(GAME_DIR_NAME);
		fs::create_dir_all(&game_dir).unwrap();
		assert_eq!(find_game_binary_in_dir(&game_dir), None);
		fs::write(game_dir.join("TheLongDrive.exe"), b"MZ").unwrap();
		assert_eq!(find_game_binary_in_dir(&game_dir), Some(game_dir.join("TheLongDrive.exe")));
		// Un binaire natif Linux est prioritaire sur TheLongDrive.exe.
		fs::write(game_dir.join("TheLongDrive.x86_64"), b"ELF").unwrap();
		assert_eq!(
			find_game_binary_in_dir(&game_dir),
			Some(game_dir.join("TheLongDrive.x86_64"))
		);

		// Bibliothèques Steam : racine + libraryfolders.vdf.
		let home = base.join("home");
		let xdg = home.join(".local/share");
		let steam = xdg.join("Steam");
		fs::create_dir_all(steam.join("steamapps")).unwrap();
		let lib2 = base.join("lib2");
		fs::create_dir_all(&lib2).unwrap();
		fs::write(
			steam.join("steamapps/libraryfolders.vdf"),
			format!("\"libraryfolders\"\n{{\n\t\"0\"\n\t{{\n\t\t\"path\"\t\t\"{}\"\n\t}}\n\t\"1\"\n\t{{\n\t\t\"path\"\t\t\"{}\"\n\t}}\n}}\n", steam.display(), lib2.display()),
		)
		.unwrap();
		let libs = linux_steam_libraries(&home, &xdg);
		assert!(libs.contains(&steam), "{:?}", libs);
		assert!(libs.contains(&lib2), "{:?}", libs);
		let _ = fs::remove_dir_all(&base);
	}

	#[test]
	fn config_roundtrip_and_tolerance() {
		let root = temp_root("config");
		assert_eq!(load_config(&root), ManagerConfig::default());
		let cfg = ManagerConfig {
			game_exe: Some(r"D:\Jeux\The Long Drive\TheLongDrive.exe".to_string()),
		};
		save_config(&root, &cfg).unwrap();
		let text = fs::read_to_string(root.join("vibe_manager.json")).unwrap();
		assert!(text.contains("\"game_exe\"") && text.ends_with('\n'));
		assert_eq!(load_config(&root), cfg);
		fs::write(root.join("vibe_manager.json"), "{ cassé").unwrap();
		assert_eq!(load_config(&root), ManagerConfig::default());
		save_config(&root, &ManagerConfig::default()).unwrap();
		assert_eq!(load_config(&root), ManagerConfig::default());
		let _ = fs::remove_dir_all(&root);
	}

	#[test]
	fn loader_status_detects_active_and_inactive() {
		let root = temp_root("loader");
		let st = loader_status(&root);
		assert!(!st.active);
		assert!(st.detail.contains("override.cfg"));
		fs::create_dir_all(root.join("mod_loader")).unwrap();
		fs::write(root.join("mod_loader").join("mod_loader.gd"), "const LOADER_VERSION := \"0.1.0\"\n").unwrap();
		let st = loader_status(&root);
		assert!(!st.active, "override.cfg manquant");
		assert_eq!(st.version.as_deref(), Some("0.1.0"));
		fs::write(root.join("override.cfg"), "[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n").unwrap();
		let st = loader_status(&root);
		assert!(st.active);
		assert_eq!(st.version.as_deref(), Some("0.1.0"));
		let _ = fs::remove_dir_all(&root);
	}

	#[test]
	fn embedded_loader_and_examples_are_present() {
		assert_eq!(embedded_loader_version(), Some(APP_VERSION.to_string()));
		let ids: Vec<&str> = EMBEDDED_EXAMPLE_MODS.iter().map(|m| m.id).collect();
		assert_eq!(ids, vec!["hello_world", "hello_menu", "demo_override"]);
		let rels = |id: &str| -> Vec<&'static str> {
			EMBEDDED_EXAMPLE_MODS
				.iter()
				.find(|m| m.id == id)
				.unwrap()
				.files
				.iter()
				.map(|f| f.rel)
				.collect()
		};
		assert_eq!(rels("hello_world"), vec!["mod.json", "main.gd"]);
		assert_eq!(rels("hello_menu"), vec!["mod.json", "main.gd", "README.md"]);
		assert_eq!(
			rels("demo_override"),
			vec!["mod.json", "mod.pck", "src/addons/alapok_human/humans.gd"]
		);
		assert!(!EMBEDDED_LOADER_GD.is_empty());
	}

	#[test]
	fn override_text_add_and_remove_basics() {
		// Texte vide -> section créée avec CRLF.
		let (text, changed) = add_modloader_to_override_text("");
		assert!(changed);
		assert_eq!(
			text,
			"[autoload_prepend]\r\nModLoader=\"*user://mod_loader/mod_loader.gd\"\r\n"
		);
		// Ligne déjà présente -> aucune modification, texte identique.
		let (again, changed) = add_modloader_to_override_text(&text);
		assert!(!changed);
		assert_eq!(again, text);
		// Suppression -> plus rien.
		let (removed, changed, section_removed) = remove_modloader_from_override_text(&text);
		assert!(changed && section_removed);
		assert_eq!(removed, "");
		// Suppression sans ligne ModLoader -> inchangé.
		let (same, changed, section_removed) =
			remove_modloader_from_override_text("[autoload_prepend]\nOther=\"x\"\n");
		assert!(!changed && !section_removed);
		assert_eq!(same, "[autoload_prepend]\nOther=\"x\"\n");

		// LF sans section, dernière ligne non vide -> ligne vide de séparation + section, EOL LF préservé.
		let src = "[application]\nconfig/name=\"The Long Drive\"\n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[application]\nconfig/name=\"The Long Drive\"\n\n[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n"
		);
		// LF sans section, dernière ligne déjà vide -> pas de ligne vide supplémentaire.
		let src = "[application]\nconfig/name=\"The Long Drive\"\n\n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[application]\nconfig/name=\"The Long Drive\"\n\n[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n"
		);
		// En-tête avec commentaire et fins de ligne CRLF.
		let src = "[autoload_prepend] ; commentaire\r\nOther=\"*res://a.gd\"\r\n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[autoload_prepend] ; commentaire\r\nOther=\"*res://a.gd\"\r\nModLoader=\"*user://mod_loader/mod_loader.gd\"\r\n"
		);
		let (removed, changed, section_removed) = remove_modloader_from_override_text(&text);
		assert!(changed && !section_removed);
		assert_eq!(removed, "[autoload_prepend] ; commentaire\r\nOther=\"*res://a.gd\"\r\n");

		// newline_style
		assert_eq!(newline_style(""), "\r\n");
		assert_eq!(newline_style("a\nb\n"), "\n");
		assert_eq!(newline_style("a\r\nb\r\n"), "\r\n");
		assert_eq!(newline_style("a\r\nb\n"), "\r\n");
		assert_eq!(newline_style("a"), "\r\n");
	}

	#[test]
	fn override_text_handles_existing_section_and_duplicates() {
		// Section existante avec autres clés, commentaires et lignes vides : insertion après la dernière ligne non vide.
		let src = "[application]\r\nconfig/x=1\r\n\r\n[autoload_prepend]\r\n; commentaire\r\nOther=\"*res://a.gd\"\r\n\r\n\r\n[other]\r\nkey=1\r\n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[application]\r\nconfig/x=1\r\n\r\n[autoload_prepend]\r\n; commentaire\r\nOther=\"*res://a.gd\"\r\nModLoader=\"*user://mod_loader/mod_loader.gd\"\r\n\r\n\r\n[other]\r\nkey=1\r\n"
		);
		let (text2, changed) = add_modloader_to_override_text(&text);
		assert!(!changed);
		assert_eq!(text2, text);

		// Section existante vide (en-tête seulement) -> insérée juste après l'en-tête.
		let src = "[autoload_prepend]\n\n\n[other]\nx=1\n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n\n\n[other]\nx=1\n"
		);

		// Doublons de notre ligne -> seule la première est conservée.
		let src = "[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\nOther=\"x\"\n  ModLoader = \"*user://mod_loader/mod_loader.gd\"  \n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\nOther=\"x\"\n"
		);

		// Lignes proches mais non conformes : pas considérées comme la ligne ModLoader.
		let src = "[autoload_prepend]\n; ModLoader=\"*user://mod_loader/mod_loader.gd\"\nModLoader=\"*user://mod_loader/autre.gd\"\n";
		let (text, changed) = add_modloader_to_override_text(src);
		assert!(changed);
		assert_eq!(
			text,
			"[autoload_prepend]\n; ModLoader=\"*user://mod_loader/mod_loader.gd\"\nModLoader=\"*user://mod_loader/autre.gd\"\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n"
		);
	}

	#[test]
	fn override_text_remove_cleans_section_and_keeps_others() {
		// Section devenue vide en fin de fichier : en-tête et lignes blanches orphelines retirés.
		let src = "[other]\nkey=1\n\n[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n\n";
		let (text, changed, section_removed) = remove_modloader_from_override_text(src);
		assert!(changed && section_removed);
		assert_eq!(text, "[other]\nkey=1\n");

		// Autres sections conservées, LF préservé.
		let src = "[application]\nconfig/name=\"X\"\n\n[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n\n[other]\nkey=1\n";
		let (text, changed, section_removed) = remove_modloader_from_override_text(src);
		assert!(changed && section_removed);
		assert_eq!(text, "[application]\nconfig/name=\"X\"\n\n[other]\nkey=1\n");

		// Section conservée si elle contient d'autres clés ; doublons retirés.
		let src = "[autoload_prepend]\nOther=\"x\"\nModLoader=\"*user://mod_loader/mod_loader.gd\"\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n";
		let (text, changed, section_removed) = remove_modloader_from_override_text(src);
		assert!(changed && !section_removed);
		assert_eq!(text, "[autoload_prepend]\nOther=\"x\"\n");

		// En-tête avec commentaire.
		let src = "[autoload_prepend] ; commentaire\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n";
		let (text, changed, section_removed) = remove_modloader_from_override_text(src);
		assert!(changed && section_removed);
		assert_eq!(text, "");
	}

	#[test]
	fn install_loader_creates_loader_and_override() {
		let root = temp_root("install_new");
		let rep = install_loader(&root);
		assert!(rep.ok, "{:?}", rep.lines);
		assert_eq!(
			fs::read(root.join("mod_loader").join("mod_loader.gd")).unwrap(),
			EMBEDDED_LOADER_GD
		);
		assert!(root.join("mods").is_dir());
		assert!(root.join("logs").is_dir());
		let override_path = root.join("override.cfg");
		assert_eq!(
			fs::read(&override_path).unwrap(),
			b"[autoload_prepend]\r\nModLoader=\"*user://mod_loader/mod_loader.gd\"\r\n"
		);
		let st = loader_status(&root);
		assert!(st.active);
		assert_eq!(st.version.as_deref(), Some(APP_VERSION));
		assert!(!root.join("override.cfg.bak").exists());
		assert!(rep.lines.iter().any(|l| l.contains("override.cfg cree")));
		assert!(rep
			.lines
			.iter()
			.any(|l| l.contains(&format!("v{}", APP_VERSION))));

		// 2e appel idempotent : fichier inchangé, pas de .bak.
		let rep2 = install_loader(&root);
		assert!(rep2.ok, "{:?}", rep2.lines);
		assert_eq!(
			fs::read(&override_path).unwrap(),
			b"[autoload_prepend]\r\nModLoader=\"*user://mod_loader/mod_loader.gd\"\r\n"
		);
		assert_eq!(
			fs::read(root.join("mod_loader").join("mod_loader.gd")).unwrap(),
			EMBEDDED_LOADER_GD
		);
		assert!(!root.join("override.cfg.bak").exists());
		assert!(rep2
			.lines
			.iter()
			.any(|l| l.contains("contient deja la ligne ModLoader")));
		let _ = fs::remove_dir_all(&root);
	}

	#[test]
	fn install_loader_preserves_existing_override_and_backs_up() {
		let root = temp_root("install_existing");
		let original = "[application]\nconfig/name=\"The Long Drive\"\n\n[autoload_prepend]\nOther=\"*res://autre.gd\"\n\n[other]\nkey=1\n";
		let override_path = root.join("override.cfg");
		fs::write(&override_path, original).unwrap();
		let rep = install_loader(&root);
		assert!(rep.ok, "{:?}", rep.lines);
		let expected = "[application]\nconfig/name=\"The Long Drive\"\n\n[autoload_prepend]\nOther=\"*res://autre.gd\"\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n\n[other]\nkey=1\n";
		assert_eq!(fs::read_to_string(&override_path).unwrap(), expected);
		assert_eq!(
			fs::read(root.join("override.cfg.bak")).unwrap(),
			original.as_bytes()
		);
		assert!(loader_status(&root).active);

		// 2e appel : plus aucune modification ni nouvelle sauvegarde.
		let bak_before = fs::read(root.join("override.cfg.bak")).unwrap();
		let rep2 = install_loader(&root);
		assert!(rep2.ok, "{:?}", rep2.lines);
		assert_eq!(fs::read_to_string(&override_path).unwrap(), expected);
		assert_eq!(fs::read(root.join("override.cfg.bak")).unwrap(), bak_before);
		let _ = fs::remove_dir_all(&root);

		// BOM UTF-8 retiré à la lecture/écriture ; sauvegarde = octets d'origine.
		let root_bom = temp_root("install_bom");
		let mut bytes = vec![0xEF, 0xBB, 0xBF];
		bytes.extend_from_slice(b"[autoload_prepend] ; commentaire\nOther=\"x\"\n");
		fs::write(root_bom.join("override.cfg"), &bytes).unwrap();
		let rep_bom = install_loader(&root_bom);
		assert!(rep_bom.ok, "{:?}", rep_bom.lines);
		let text = fs::read_to_string(root_bom.join("override.cfg")).unwrap();
		assert!(!text.starts_with('\u{feff}'));
		assert_eq!(
			text,
			"[autoload_prepend] ; commentaire\nOther=\"x\"\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n"
		);
		assert_eq!(fs::read(root_bom.join("override.cfg.bak")).unwrap(), bytes);
		let _ = fs::remove_dir_all(&root_bom);

		// override.cfg est un dossier -> échec propre (ok=false, ligne ERREUR).
		let root_dir = temp_root("install_dir_override");
		fs::create_dir_all(root_dir.join("override.cfg")).unwrap();
		let rep_dir = install_loader(&root_dir);
		assert!(!rep_dir.ok);
		assert!(rep_dir.lines.iter().any(|l| l.starts_with("ERREUR :")));
		let _ = fs::remove_dir_all(&root_dir);

		// racine existante mais pas un dossier -> échec propre.
		let base = temp_root("install_root_file");
		let file_root = base.join("pas_un_dossier");
		fs::write(&file_root, "x").unwrap();
		let rep_file = install_loader(&file_root);
		assert!(!rep_file.ok);
		assert!(rep_file.lines.iter().any(|l| l.starts_with("ERREUR :")));
		let _ = fs::remove_dir_all(&base);
	}

	#[test]
	fn uninstall_loader_removes_loader_and_purge_removes_mods_and_log() {
		let root = temp_root("uninstall");

		// Racine absente : rien à désinstaller, ok=true.
		let missing = root.join("absent");
		let rep_missing = uninstall_loader(&missing, false);
		assert!(rep_missing.ok);
		assert!(rep_missing.lines.iter().any(|l| l.contains("rien a desinstaller")));

		assert!(install_loader(&root).ok);
		fs::create_dir_all(root.join("mods").join("m")).unwrap();
		fs::write(root.join("logs").join("mod_loader.log"), "log").unwrap();
		fs::write(root.join("logs").join("godot.log"), "godot").unwrap();
		fs::write(root.join("override.cfg.bak"), b"ancien").unwrap();

		// Sans purge : ligne retirée, override.cfg supprimé, mod_loader supprimé, mods et logs conservés.
		let rep = uninstall_loader(&root, false);
		assert!(rep.ok, "{:?}", rep.lines);
		assert!(!root.join("override.cfg").exists());
		assert!(!root.join("mod_loader").exists());
		assert!(root.join("mods").is_dir());
		assert!(root.join("logs").is_dir());
		assert!(root.join("logs").join("mod_loader.log").is_file());
		assert!(root.join("override.cfg.bak").is_file());
		assert!(!loader_status(&root).active);
		assert!(rep.lines.iter().any(|l| l.contains("override.cfg supprime")));
		assert!(rep.lines.iter().any(|l| l.contains("Sauvegarde conservee")));
		assert!(rep.lines.iter().any(|l| l.contains("Conserves")));

		// Avec purge : mods et logs\mod_loader.log supprimés, logs\godot.log conservé.
		let rep2 = uninstall_loader(&root, true);
		assert!(rep2.ok, "{:?}", rep2.lines);
		assert!(!root.join("mods").exists());
		assert!(!root.join("logs").join("mod_loader.log").exists());
		assert!(root.join("logs").join("godot.log").is_file());
		let _ = fs::remove_dir_all(&root);

		// Autres sections de override.cfg conservées ; section vide supprimée.
		let root2 = temp_root("uninstall_other");
		let override_path = root2.join("override.cfg");
		fs::write(
			&override_path,
			"[other]\nkey=1\n\n[autoload_prepend]\nModLoader=\"*user://mod_loader/mod_loader.gd\"\n",
		)
		.unwrap();
		let rep3 = uninstall_loader(&root2, false);
		assert!(rep3.ok, "{:?}", rep3.lines);
		assert_eq!(fs::read_to_string(&override_path).unwrap(), "[other]\nkey=1\n");
		assert!(rep3
			.lines
			.iter()
			.any(|l| l.contains("section [autoload_prepend] vide supprimee")));
		let _ = fs::remove_dir_all(&root2);
	}

	#[test]
	fn install_example_mods_writes_embedded_files() {
		// Sans dossier mods (ni racine) existant.
		let base = temp_root("examples");
		let root = base.join("racine_absente");
		let rep = install_example_mods(&root);
		assert!(rep.ok, "{:?}", rep.lines);
		assert!(root.join("mods").is_dir());
		for m in EMBEDDED_EXAMPLE_MODS {
			let dest = root.join("mods").join(m.id);
			for f in m.files {
				let mut p = dest.clone();
				for part in f.rel.split('/') {
					p.push(part);
				}
				assert_eq!(fs::read(&p).unwrap(), f.bytes, "{}/{}", m.id, f.rel);
			}
		}
		// mod.pck binaire non vide.
		let pck = fs::read(root.join("mods").join("demo_override").join("mod.pck")).unwrap();
		assert!(!pck.is_empty());
		assert!(rep.lines.last().unwrap().contains("3 mod(s) d'exemple installe(s)"));

		// mods::scan_mods voit les 3 mods valides.
		let scanned = crate::mods::scan_mods(&root);
		assert_eq!(scanned.len(), 3, "{:?}", scanned.iter().map(|m| m.id.clone()).collect::<Vec<_>>());
		for id in ["hello_world", "hello_menu", "demo_override"] {
			assert!(scanned.iter().any(|m| m.id == id), "mod {} manquant", id);
		}
		assert!(
			scanned.iter().all(|m| m.valid),
			"{:?}",
			scanned
				.iter()
				.map(|m| (m.id.clone(), m.valid, m.error.clone()))
				.collect::<Vec<_>>()
		);

		// Remplace un dossier existant (fichiers obsolètes supprimés, fichiers embarqués réécrits).
		let dest = root.join("mods").join("hello_world");
		fs::write(dest.join("obsolete.txt"), "x").unwrap();
		fs::write(dest.join("main.gd"), "modifie").unwrap();
		let rep2 = install_example_mods(&root);
		assert!(rep2.ok, "{:?}", rep2.lines);
		assert!(!dest.join("obsolete.txt").exists());
		assert_eq!(
			fs::read(dest.join("main.gd")).unwrap(),
			EMBEDDED_EXAMPLE_MODS[0].files[1].bytes
		);
		assert_eq!(crate::mods::scan_mods(&root).len(), 3);
		let _ = fs::remove_dir_all(&base);
	}
}
