//! Détection du jeu The Long Drive, lancement, statut du loader et configuration du gestionnaire.

use serde_json::{Map, Value};
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::process::{Child, Command, Stdio};

pub const APP_VERSION: &str = env!("CARGO_PKG_VERSION");
pub const STEAM_APP_ID: &str = "1017180";
pub const DEFAULT_STEAM_DIR: &str = r"C:\Program Files (x86)\Steam";
pub const DEFAULT_GAME_EXE: &str = r"C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe";
const GAME_REL: &str = r"steamapps\common\The Long Drive\TheLongDrive.exe";
const CONFIG_FILE: &str = "vibe_manager.json";

/// Masque la fenêtre de console des outils lancés en arrière-plan (reg, cmd, powershell).
fn hide_console(cmd: &mut Command) {
	#[cfg(windows)]
	{
		use std::os::windows::process::CommandExt;
		const CREATE_NO_WINDOW: u32 = 0x0800_0000;
		cmd.creation_flags(CREATE_NO_WINDOW);
	}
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

fn clean_path(p: &Path) -> PathBuf {
	let mut out = PathBuf::new();
	for comp in p.components() {
		match comp {
			Component::CurDir => {}
			Component::ParentDir => {
				out.pop();
			}
			other => out.push(other.as_os_str()),
		}
	}
	out
}

fn normalize_win_path(p: &str) -> PathBuf {
	let trimmed = p.trim().trim_matches('"');
	let mut s = trimmed.replace('/', "\\");
	while s.ends_with('\\') && s.len() > 3 {
		s.pop();
	}
	PathBuf::from(s)
}

/// Extrait SteamPath de la sortie de "reg query HKCU\Software\Valve\Steam /v SteamPath".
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

/// Détection de TheLongDrive.exe :
/// 1) game_exe de <root>\vibe_manager.json s'il existe ;
/// 2) C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe ;
/// 3) SteamPath du registre HKCU\Software\Valve\Steam ;
/// 4) chaque "path" de <steam>\steamapps\libraryfolders.vdf.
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

/// steam.exe : dossier Steam du registre, sinon dossier Steam par défaut.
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

// ---------------------------------------------------------------------------
// Lancement
// ---------------------------------------------------------------------------

/// Lance TheLongDrive.exe détaché, avec pour dossier courant celui de l'exécutable.
/// L'appelant garde le Child pour surveiller la fin du processus (try_wait).
pub fn launch_game(exe: &Path) -> Result<Child, String> {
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
		.map_err(|e| format!("Impossible de lancer {} : {}", exe.display(), e))
}

/// Lance le jeu via Steam (steam://rungameid/1017180).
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

/// Extrait la version de "const LOADER_VERSION := "0.1.0"" dans mod_loader.gd.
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
		missing.push(r"mod_loader\mod_loader.gd absent");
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

/// Cherche installer\install.ps1 à côté du gestionnaire :
/// <dossier exe>\..\installer\install.ps1 puis <dossier exe>\installer\install.ps1.
pub fn find_installer() -> Option<PathBuf> {
	let exe = std::env::current_exe().ok()?;
	let dir = exe.parent()?.to_path_buf();
	let candidates = [
		clean_path(&dir.join("..").join("installer").join("install.ps1")),
		clean_path(&dir.join("installer").join("install.ps1")),
	];
	candidates.into_iter().find(|p| p.is_file())
}

#[derive(Debug, Clone)]
pub struct InstallResult {
	pub exit_code: Option<i32>,
	pub output: String,
	pub error: Option<String>,
}

/// Exécute powershell -NoProfile -ExecutionPolicy Bypass -File <install.ps1> -Root <root>.
pub fn install_loader(installer: &Path, root: &Path) -> InstallResult {
	let mut cmd = Command::new("powershell.exe");
	cmd.arg("-NoProfile")
		.arg("-ExecutionPolicy")
		.arg("Bypass")
		.arg("-File")
		.arg(installer)
		.arg("-Root")
		.arg(root);
	hide_console(&mut cmd);
	cmd.stdin(Stdio::null());
	match cmd.output() {
		Ok(out) => {
			let mut text = String::from_utf8_lossy(&out.stdout).into_owned();
			let err = String::from_utf8_lossy(&out.stderr);
			if !err.trim().is_empty() {
				if !text.is_empty() && !text.ends_with('\n') {
					text.push('\n');
				}
				text.push_str(&err);
			}
			InstallResult {
				exit_code: out.status.code(),
				output: text,
				error: None,
			}
		}
		Err(e) => InstallResult {
			exit_code: None,
			output: String::new(),
			error: Some(format!("Impossible de lancer PowerShell : {}", e)),
		},
	}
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
		let reg = "\r\nHKEY_CURRENT_USER\\Software\\Valve\\Steam\r\n    SteamPath    REG_SZ    c:/program files (x86)/steam\r\n\r\n";
		assert_eq!(parse_steam_path_from_reg_query(reg), Some(PathBuf::from(r"c:\program files (x86)\steam")));
		assert_eq!(parse_steam_path_from_reg_query("rien"), None);

		let vdf = "\"libraryfolders\"\n{\n\t\"0\"\n\t{\n\t\t\"path\"\t\t\"C:\\\\Program Files (x86)\\\\Steam\"\n\t\t\"label\"\t\t\"\"\n\t\t\"apps\"\n\t\t{\n\t\t\t\"1017180\"\t\t\"1501410648\"\n\t\t}\n\t}\n\t\"1\"\n\t{\n\t\t\"path\"\t\t\"D:\\\\SteamLibrary\"\n\t}\n}\n";
		assert_eq!(
			parse_library_folders(vdf),
			vec![PathBuf::from(r"C:\Program Files (x86)\Steam"), PathBuf::from(r"D:\SteamLibrary")]
		);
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
}
