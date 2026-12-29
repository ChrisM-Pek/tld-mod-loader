#![cfg_attr(all(windows, not(debug_assertions)), windows_subsystem = "windows")]

//! TLD Vibe-Loader Manager — compagnon graphique (Windows et Linux) pour TLD Vibe-Loader (The Long Drive).

mod game;
mod mods;
mod ui;

use serde_json::{Map, Value};
use std::collections::HashMap;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::exit;

const APP_NAME: &str = "TLD Vibe-Loader Manager";

#[cfg(windows)]
fn attach_parent_console() {
	extern "system" {
		fn AttachConsole(dw_process_id: u32) -> i32;
		fn SetConsoleOutputCP(code_page: u32) -> i32;
	}
	unsafe {
		// ATTACH_PARENT_PROCESS = -1 : permet aux modes CLI d'écrire dans la console parente
		// même si l'exécutable est compilé en sous-système GUI (sans console propre).
		let _ = AttachConsole(u32::MAX);
		let _ = SetConsoleOutputCP(65001); // UTF-8 pour les accents dans la console
	}
}

#[cfg(not(windows))]
fn attach_parent_console() {}

#[cfg(windows)]
fn local_timestamp() -> String {
	#[repr(C)]
	struct WinSystemTime {
		year: u16,
		month: u16,
		day_of_week: u16,
		day: u16,
		hour: u16,
		minute: u16,
		second: u16,
		milliseconds: u16,
	}
	extern "system" {
		fn GetLocalTime(lp_system_time: *mut WinSystemTime);
	}
	let mut st = WinSystemTime {
		year: 0,
		month: 0,
		day_of_week: 0,
		day: 0,
		hour: 0,
		minute: 0,
		second: 0,
		milliseconds: 0,
	};
	unsafe { GetLocalTime(&mut st) };
	format!(
		"{:04}-{:02}-{:02} {:02}:{:02}:{:02}",
		st.year, st.month, st.day, st.hour, st.minute, st.second
	)
}

#[cfg(not(windows))]
fn local_timestamp() -> String {
	if let Ok(out) = std::process::Command::new("date").arg("+%Y-%m-%d %H:%M:%S").output() {
		if out.status.success() {
			let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
			if !s.is_empty() {
				return s;
			}
		}
	}
	let secs = std::time::SystemTime::now()
		.duration_since(std::time::UNIX_EPOCH)
		.map(|d| d.as_secs())
		.unwrap_or(0);
	format!("epoch+{}s", secs)
}

fn version_line() -> String {
	format!("tld-vibe-loader-manager {}", game::APP_VERSION)
}

fn usage() -> String {
	let root_default = if cfg!(windows) {
		"%APPDATA%\\TLD"
	} else {
		"detecte : prefixe Proton compatdata/1017180 ou ~/.local/share/TLD"
	};
	let paths_desc = if cfg!(windows) {
		"mods = <dossier>\\mods, loader = <dossier>\\mod_loader\\mod_loader.gd,\n                     override = <dossier>\\override.cfg, journal = <dossier>\\logs\\mod_loader.log,\n                     config = <dossier>\\vibe_manager.json."
	} else {
		"mods = <dossier>/mods, loader = <dossier>/mod_loader/mod_loader.gd,\n                     override = <dossier>/override.cfg, journal = <dossier>/logs/mod_loader.log,\n                     config = <dossier>/vibe_manager.json."
	};
	let sep = std::path::MAIN_SEPARATOR;
	let launch_desc = if cfg!(windows) {
		"Lance The Long Drive comme le bouton du gestionnaire (detection de\n                     l'exe, lancement detache) sans attendre le jeu. Code 0/1."
	} else {
		"Lance The Long Drive comme le bouton du gestionnaire (detection du\n                     jeu, lancement direct du binaire natif ou via Steam/Proton pour le build\n                     Windows) sans attendre le jeu. Code 0/1."
	};
	format!(
		r#"{name} {version} - compagnon graphique de TLD Vibe-Loader (The Long Drive)

UTILISATION :
  tld-vibe-loader-manager [--root <dossier>]
  tld-vibe-loader-manager --root <dossier> --selftest [--out <fichier>]
  tld-vibe-loader-manager --root <dossier> --launch-game [--out <fichier>]
  tld-vibe-loader-manager --root <dossier> --install-loader [--with-examples] [--out <fichier>]
  tld-vibe-loader-manager --root <dossier> --uninstall-loader [--purge] [--out <fichier>]
  tld-vibe-loader-manager --version [--out <fichier>]

OPTIONS :
  --root <dossier>   Dossier utilisateur du jeu (defaut : {root_default}).
                     {paths_desc}
  --selftest         Autotest sans fenetre sur la racine indiquee : analyse les mods, puis
                     bascule enabled et load_order du premier mod valide (et restaurer).
                     A utiliser sur une COPIE (brouillon) : le mod.json de ce mod est reecrit.
                     Code de sortie 0 si tous les controles passent, 1 sinon.
  --launch-game      {launch_desc}
  --install-loader   Installe le loader embarqué (mod_loader{sep}mod_loader.gd), crée mods{sep} et logs{sep},
                     met à jour override.cfg ; aucune dépendance à install.ps1 ou PowerShell.
                     Code de sortie 0/1.
  --with-examples    Avec --install-loader : installe aussi les mods d'exemple hello_world,
                     hello_menu et demo_override.
  --uninstall-loader Désinstalle le loader (retire la ligne ModLoader de override.cfg, supprime
                     mod_loader{sep}). Code de sortie 0/1.
  --purge            Avec --uninstall-loader : supprime aussi mods{sep} et logs{sep}mod_loader.log.
  --out <fichier>    Ecrit la sortie de --selftest / --launch-game / --install-loader /
                     --uninstall-loader / --version dans un fichier.
  --version          Affiche la version et quitte.
  --help             Affiche cette aide.

Sans option CLI, la fenetre du gestionnaire s'ouvre."#,
		name = APP_NAME,
		version = game::APP_VERSION,
		root_default = root_default,
		paths_desc = paths_desc,
		launch_desc = launch_desc,
		sep = sep,
	)
}

struct Cli {
	root: Option<PathBuf>,
	out: Option<PathBuf>,
	selftest: bool,
	launch_game: bool,
	install_loader: bool,
	uninstall_loader: bool,
	with_examples: bool,
	purge: bool,
	version: bool,
	help: bool,
}

fn parse_args(args: &[String]) -> Result<Cli, String> {
	let mut cli = Cli {
		root: None,
		out: None,
		selftest: false,
		launch_game: false,
		install_loader: false,
		uninstall_loader: false,
		with_examples: false,
		purge: false,
		version: false,
		help: false,
	};
	let mut i = 0;
	while i < args.len() {
		let a = args[i].as_str();
		let mut take_value = |flag: &str, inline: Option<&str>| -> Result<String, String> {
			if let Some(v) = inline {
				if v.is_empty() {
					return Err(format!("valeur vide pour {}", flag));
				}
				return Ok(v.to_string());
			}
			i += 1;
			match args.get(i) {
				Some(v) if !v.is_empty() => Ok(v.clone()),
				_ => Err(format!("valeur manquante pour {}", flag)),
			}
		};
		if a == "--root" || a.starts_with("--root=") {
			let inline = a.strip_prefix("--root=");
			cli.root = Some(PathBuf::from(take_value("--root", inline)?));
		} else if a == "--out" || a.starts_with("--out=") {
			let inline = a.strip_prefix("--out=");
			cli.out = Some(PathBuf::from(take_value("--out", inline)?));
		} else if a == "--selftest" {
			cli.selftest = true;
		} else if a == "--launch-game" {
			cli.launch_game = true;
		} else if a == "--install-loader" {
			cli.install_loader = true;
		} else if a == "--uninstall-loader" {
			cli.uninstall_loader = true;
		} else if a == "--with-examples" {
			cli.with_examples = true;
		} else if a == "--purge" {
			cli.purge = true;
		} else if a == "--version" {
			cli.version = true;
		} else if a == "--help" || a == "-h" {
			cli.help = true;
		} else {
			return Err(format!("argument inconnu : '{}'", a));
		}
		i += 1;
	}
	Ok(cli)
}

fn default_root() -> Result<PathBuf, String> {
	game::default_root()
}

fn absolute(p: PathBuf) -> PathBuf {
	if p.is_absolute() {
		p
	} else {
		std::path::absolute(&p).unwrap_or(p)
	}
}

/// Écrit le texte dans --out (si fourni) puis sur la sortie standard.
fn emit(text: &str, out: Option<&Path>) -> Result<(), String> {
	let mut text = text.to_string();
	if !text.ends_with('\n') {
		text.push('\n');
	}
	if let Some(p) = out {
		if let Some(parent) = p.parent() {
			if !parent.as_os_str().is_empty() {
				let _ = fs::create_dir_all(parent);
			}
		}
		fs::write(p, text.as_bytes()).map_err(|e| format!("écriture impossible de {} : {}", p.display(), e))?;
	}
	let stdout = std::io::stdout();
	let mut lock = stdout.lock();
	let _ = lock.write_all(text.as_bytes());
	let _ = lock.flush();
	Ok(())
}

fn emit_and_exit(text: &str, out: Option<&Path>, ok: bool) -> ! {
	if let Err(e) = emit(text, out) {
		eprintln!("Erreur : {}", e);
		exit(1);
	}
	exit(if ok { 0 } else { 1 });
}

fn main() {
	let raw_args: Vec<String> = std::env::args().skip(1).collect();
	if !raw_args.is_empty() {
		attach_parent_console();
	}

	let cli = match parse_args(&raw_args) {
		Ok(c) => c,
		Err(e) => {
			eprintln!("Erreur : {}", e);
			eprintln!();
			eprintln!("{}", usage());
			exit(2);
		}
	};

	if cli.help {
		emit_and_exit(&usage(), cli.out.as_deref(), true);
	}

	let root = match cli.root.clone() {
		Some(r) => absolute(r),
		None => match default_root() {
			Ok(r) => r,
			Err(e) => {
				eprintln!("Erreur : dossier utilisateur du jeu introuvable ({}). Utilisez --root <dossier>.", e);
				exit(2);
			}
		},
	};

	if cli.version {
		emit_and_exit(&version_line(), cli.out.as_deref(), true);
	}

	if cli.with_examples && !cli.install_loader {
		eprintln!("Erreur : --with-examples s'utilise uniquement avec --install-loader.");
		exit(2);
	}
	if cli.purge && !cli.uninstall_loader {
		eprintln!("Erreur : --purge s'utilise uniquement avec --uninstall-loader.");
		exit(2);
	}

	let mut modes: Vec<&str> = Vec::new();
	if cli.selftest {
		modes.push("--selftest");
	}
	if cli.launch_game {
		modes.push("--launch-game");
	}
	if cli.install_loader {
		modes.push("--install-loader");
	}
	if cli.uninstall_loader {
		modes.push("--uninstall-loader");
	}
	if modes.len() > 1 {
		eprintln!(
			"Erreur : les modes {} ne peuvent pas être combinés.",
			modes.join(" et ")
		);
		exit(2);
	}

	if cli.selftest {
		let (report, ok) = run_selftest(&root);
		emit_and_exit(&report, cli.out.as_deref(), ok);
	}

	if cli.launch_game {
		let (report, ok) = run_launch(&root);
		emit_and_exit(&report, cli.out.as_deref(), ok);
	}

	if cli.install_loader {
		let (report, ok) = run_install(&root, cli.with_examples);
		emit_and_exit(&report, cli.out.as_deref(), ok);
	}

	if cli.uninstall_loader {
		let (report, ok) = run_uninstall(&root, cli.purge);
		emit_and_exit(&report, cli.out.as_deref(), ok);
	}

	// Mode fenêtre.
	if let Err(e) = ui::run(root) {
		let msg = format!("{} : erreur d'interface : {}", APP_NAME, e);
		eprintln!("{}", msg);
		let _ = fs::write(std::env::temp_dir().join("tld-vibe-loader-manager-error.log"), &msg);
		exit(1);
	}
}

// ---------------------------------------------------------------------------
// --install-loader / --uninstall-loader : installation sans PowerShell
// ---------------------------------------------------------------------------

fn run_install(root: &Path, with_examples: bool) -> (String, bool) {
	let mut lines: Vec<String> = Vec::new();
	lines.push(format!("=== {} - installation (--install-loader) ===", APP_NAME));
	lines.push(format!("Version : {}", game::APP_VERSION));
	lines.push(format!("Racine  : {}", root.display()));
	lines.push(format!("Date    : {}", local_timestamp()));
	lines.push(String::new());

	let rep = game::install_loader(root);
	lines.extend(rep.lines.iter().cloned());
	let mut ok = rep.ok;
	if ok && with_examples {
		let rep_ex = game::install_example_mods(root);
		lines.extend(rep_ex.lines.iter().cloned());
		ok = rep_ex.ok;
	}
	(lines.join("\n"), ok)
}

fn run_uninstall(root: &Path, purge: bool) -> (String, bool) {
	let mut lines: Vec<String> = Vec::new();
	lines.push(format!("=== {} - desinstallation (--uninstall-loader) ===", APP_NAME));
	lines.push(format!("Version : {}", game::APP_VERSION));
	lines.push(format!("Racine  : {}", root.display()));
	lines.push(format!("Date    : {}", local_timestamp()));
	lines.push(String::new());

	let rep = game::uninstall_loader(root, purge);
	lines.extend(rep.lines.iter().cloned());
	(lines.join("\n"), rep.ok)
}
// ---------------------------------------------------------------------------
// --launch-game : même routine que le bouton « Lancer The Long Drive »
// ---------------------------------------------------------------------------

fn run_launch(root: &Path) -> (String, bool) {
	let mut lines: Vec<String> = Vec::new();
	lines.push(format!("=== {} - lancement du jeu (--launch-game) ===", APP_NAME));
	lines.push(format!("Version : {}", game::APP_VERSION));
	lines.push(format!("Racine  : {}", root.display()));
	lines.push(format!("Date    : {}", local_timestamp()));

	let det = game::detect_game_exe(root);
	match det.exe {
		None => {
			lines.push(format!("Détection : introuvable (chemins essayés : {})", det.tried.join(" | ")));
			lines.push("ERREUR : The Long Drive est introuvable.".to_string());
			(lines.join("\n"), false)
		}
		Some(exe) => {
			lines.push(format!("Détection : {} (via {})", exe.display(), det.method));
			match game::launch_game(&exe) {
				Ok(game::LaunchOutcome::Child(child)) => {
					let pid = child.id();
					// Le jeu n'est pas attendu : le handle est simplement relâché (processus détaché).
					lines.push(format!("LAUNCHED pid={} exe={}", pid, exe.display()));
					(lines.join("\n"), true)
				}
				Ok(game::LaunchOutcome::SteamRequested) => {
					lines.push(format!(
						"LAUNCHED via Steam (steam://rungameid/{}) exe={}",
						game::STEAM_APP_ID,
						exe.display()
					));
					(lines.join("\n"), true)
				}
				Err(e) => {
					lines.push(format!("ERREUR : {}", e));
					(lines.join("\n"), false)
				}
			}
		}
	}
}

// ---------------------------------------------------------------------------
// --selftest : autotest sans fenêtre sur une racine (brouillon)
// ---------------------------------------------------------------------------

struct CheckLog {
	lines: Vec<String>,
	pass: usize,
	fail: usize,
}

impl CheckLog {
	fn new() -> Self {
		Self {
			lines: Vec::new(),
			pass: 0,
			fail: 0,
		}
	}
	fn line(&mut self, s: impl Into<String>) {
		self.lines.push(s.into());
	}
	fn check(&mut self, ok: bool, name: &str, detail: &str) {
		if ok {
			self.pass += 1;
		} else {
			self.fail += 1;
		}
		let tag = if ok { "PASS" } else { "FAIL" };
		if detail.is_empty() {
			self.lines.push(format!("{}  {}", tag, name));
		} else {
			self.lines.push(format!("{}  {} : {}", tag, name, detail));
		}
	}
}

fn read_manifest_map(path: &Path) -> Option<Map<String, Value>> {
	let bytes = fs::read(path).ok()?;
	match serde_json::from_slice::<Value>(&bytes).ok()? {
		Value::Object(m) => Some(m),
		_ => None,
	}
}

fn maps_equivalent_after_restore(before: &Map<String, Value>, after: &Map<String, Value>) -> bool {
	let tolerated = |k: &str| -> bool {
		(k == "enabled" && after.get(k) == Some(&Value::Bool(true)))
			|| (k == "load_order" && after.get(k).and_then(|v| v.as_f64()) == Some(0.0))
	};
	let before_keys: Vec<&String> = before.keys().collect();
	let after_keys: Vec<&String> = after.keys().collect();
	let mut ai = 0usize;
	for k in &before_keys {
		while ai < after_keys.len() && after_keys[ai] != *k {
			if !tolerated(after_keys[ai].as_str()) {
				return false;
			}
			ai += 1;
		}
		if ai >= after_keys.len() {
			return false;
		}
		if after.get(*k) != before.get(*k) {
			return false;
		}
		ai += 1;
	}
	while ai < after_keys.len() {
		if !tolerated(after_keys[ai].as_str()) {
			return false;
		}
		ai += 1;
	}
	true
}

fn describe_entry(m: &mods::ModEntry) -> String {
	let entry = if m.entry.is_empty() { "aucune" } else { m.entry.as_str() };
	let pck = if m.pck.is_empty() {
		"aucun".to_string()
	} else {
		format!("{} ({})", m.pck.join(", "), if m.pck_auto { "auto" } else { "explicite" })
	};
	let deps = if m.dependencies.is_empty() {
		"aucune".to_string()
	} else {
		m.dependencies.join(", ")
	};
	format!("entrée : {} | PCK : {} | dépendances : {}", entry, pck, deps)
}

fn run_selftest(root: &Path) -> (String, bool) {
	use mods::{IfEnabled, ModEntry, Status};
	let mut log = CheckLog::new();
	log.line(format!("=== {} - autotest (--selftest) ===", APP_NAME));
	log.line(format!("Version : {}", game::APP_VERSION));
	log.line(format!("Racine  : {}", root.display()));
	log.line(format!("Date    : {}", local_timestamp()));
	log.line("");
	log.line("--- Analyse ---");

	let mods_list: Vec<ModEntry> = mods::scan_mods(root);
	let loader = game::loader_status(root);
	let game_det = game::detect_game_exe(root);
	let mods_dir = root.join("mods");

	log.line(format!(
		"Dossier des mods : {} ({})",
		mods_dir.display(),
		if mods_dir.is_dir() { "présent" } else { "absent" }
	));
	log.line(format!(
		"Loader : {}",
		if loader.active {
			format!("Actif v{}", loader.version.clone().unwrap_or_else(|| "?".to_string()))
		} else {
			format!("inactif ({})", loader.detail)
		}
	));
	log.line(format!(
		"Jeu    : {}",
		match &game_det.exe {
			Some(p) => format!("{} (détecté via {})", p.display(), game_det.method),
			None => "introuvable".to_string(),
		}
	));
	log.line(format!("Mods analysés : {}", mods_list.len()));
	for m in &mods_list {
		if m.valid {
			log.line(format!(
				"  - {} : {} v{} [enabled={}, load_order={}] -> {}",
				m.id,
				m.name,
				m.version,
				m.enabled,
				mods::format_order(m.load_order),
				m.status.label()
			));
			log.line(format!("      {}", describe_entry(m)));
			if let Some(IfEnabled::Ignored(reason)) = &m.if_enabled {
				log.line(format!("      si activé : serait ignoré ({})", reason));
			}
			for w in &m.warnings {
				log.line(format!("      avertissement : {}", w));
			}
		} else {
			log.line(format!(
				"  - {} : {} ({})",
				m.id,
				m.status.label(),
				m.error.clone().unwrap_or_else(|| "erreur inconnue".to_string())
			));
		}
	}

	log.line("");
	log.line("--- Vérifications ---");

	// 1) Statuts cohérents avec la validité et enabled.
	let status_ok = mods_list.iter().all(|m| match (&m.status, m.valid, m.enabled) {
		(Status::Ignore(r), false, _) => r == "manifeste invalide" && m.error.is_some(),
		(Status::Desactive, true, false) => true,
		(Status::Charge(_), true, true) => true,
		(Status::Ignore(r), true, true) => !r.is_empty(),
		_ => false,
	});
	log.check(
		status_ok,
		"statuts : cohérents avec la validité et enabled",
		&format!("{} mod(s) analysé(s)", mods_list.len()),
	);

	// 2) Manifestes invalides signalés avec leur erreur.
	let invalid_count = mods_list.iter().filter(|m| !m.valid).count();
	let invalid_ok = mods_list
		.iter()
		.filter(|m| !m.valid)
		.all(|m| m.error.as_deref().map(|e| !e.is_empty()).unwrap_or(false) && m.status == Status::Ignore("manifeste invalide".to_string()));
	log.check(
		invalid_ok,
		"manifestes invalides : signalés avec erreur",
		&format!("{} mod(s) invalide(s)", invalid_count),
	);

	// 3) Indices de chargement 1..N contigus et uniques.
	let mut idxs: Vec<usize> = mods_list
		.iter()
		.filter_map(|m| match m.status {
			Status::Charge(n) => Some(n),
			_ => None,
		})
		.collect();
	let charged_count = idxs.len();
	idxs.sort_unstable();
	let contiguous = idxs == (1..=charged_count).collect::<Vec<_>>();
	log.check(
		contiguous,
		"statuts : indices 1..N contigus et uniques",
		&format!("{} mod(s) chargé(s)", charged_count),
	);

	// 4) Ordre effectif : chaque dépendance d'un mod chargé est chargée avant lui.
	let mut index_by_id: HashMap<&str, usize> = HashMap::new();
	for m in &mods_list {
		if let Status::Charge(n) = m.status {
			index_by_id.insert(m.id.as_str(), n);
		}
	}
	let mut order_problems: Vec<String> = Vec::new();
	for m in &mods_list {
		if let Status::Charge(n) = m.status {
			for dep in &m.dependencies {
				match index_by_id.get(dep.as_str()) {
					Some(&dn) if dn < n => {}
					Some(&dn) => order_problems.push(format!("{} (#{}) dépend de {} (#{})", m.id, n, dep, dn)),
					None => order_problems.push(format!("{} (#{}) dépend de {} non chargé", m.id, n, dep)),
				}
			}
		}
	}
	log.check(
		order_problems.is_empty(),
		"ordre effectif : dépendances chargées avant leurs dépendants",
		&if order_problems.is_empty() {
			"aucune anomalie".to_string()
		} else {
			order_problems.join(" ; ")
		},
	);

	// 5) Bascule enabled + load_order sur le premier mod valide.
	let target = mods_list.iter().find(|m| m.valid).cloned();
	let Some(target) = target else {
		log.check(false, "bascule enabled", "aucun mod valide dans cette racine : impossible de tester les modifications");
		log.line("");
		log.line(format!(
			"Résultat : FAIL ({}/{} contrôles)",
			log.pass,
			log.pass + log.fail
		));
		return (log.lines.join("\n"), false);
	};

	let id = target.id.clone();
	let manifest_path = root.join("mods").join(&id).join("mod.json");
	let before_map = read_manifest_map(&manifest_path);
	let Some(before_map) = before_map else {
		log.check(false, "lecture mod.json", "mod.json du mod valide illisible");
		log.line("");
		log.line(format!("Résultat : FAIL ({}/{} contrôles)", log.pass, log.pass + log.fail));
		return (log.lines.join("\n"), false);
	};
	let orig_enabled = target.enabled;
	let orig_order = target.load_order;
	let orig_status = target.status.clone();
	let key_enabled_present = before_map.contains_key("enabled");
	let orig_keys: Vec<String> = before_map.keys().cloned().collect();
	let new_enabled = !orig_enabled;

	log.line("");
	log.line(format!(
		"--- Bascule enabled du mod '{}' ({} -> {}) ---",
		id, orig_enabled, new_enabled
	));
	match mods::set_enabled(root, &id, new_enabled) {
		Ok(()) => {
			log.check(true, "bascule enabled : écriture de mod.json", &format!("enabled={}", new_enabled));
			let after_map = read_manifest_map(&manifest_path);
			let disk_ok = after_map
				.as_ref()
				.and_then(|m| m.get("enabled"))
				.and_then(|v| v.as_bool())
				== Some(new_enabled);
			log.check(
				disk_ok,
				"bascule enabled : valeur relue sur disque",
				&format!("enabled={}", new_enabled),
			);

			let mut keys_ok = false;
			let mut others_ok = false;
			if let Some(after) = &after_map {
				let after_keys: Vec<String> = after.keys().cloned().collect();
				keys_ok = if key_enabled_present {
					after_keys == orig_keys
				} else {
					after_keys.len() == orig_keys.len() + 1
						&& after_keys[..orig_keys.len()] == orig_keys[..]
						&& after_keys.last().map(|k| k == "enabled").unwrap_or(false)
				};
				others_ok = orig_keys
					.iter()
					.filter(|k| k.as_str() != "enabled")
					.all(|k| after.get(k) == before_map.get(k));
			}
			log.check(keys_ok, "bascule enabled : ordre des clés préservé", "mod.json réécrit (2 espaces, UTF-8 sans BOM)");
			log.check(others_ok, "bascule enabled : autres clés intactes", "toutes les clés hors enabled sont inchangées");

			let rescan = mods::scan_mods(root);
			let status_after = rescan.iter().find(|m| m.id == id).map(|m| m.status.clone());
			let expected: Option<Status> = if !new_enabled {
				Some(Status::Desactive)
			} else {
				match &target.if_enabled {
					Some(IfEnabled::Ignored(r)) => Some(Status::Ignore(r.clone())),
					_ => None, // chargé attendu
				}
			};
			let status_ok = match (&status_after, &expected) {
				(Some(Status::Charge(_)), None) => true,
				(s, Some(e)) => s.as_ref() == Some(e),
				_ => false,
			};
			log.check(
				status_ok,
				"bascule enabled : statut après réanalyse",
				&match &status_after {
					Some(s) => s.label(),
					None => "mod disparu de l'analyse".to_string(),
				},
			);

			// Restauration de la valeur d'origine.
			match mods::set_enabled(root, &id, orig_enabled) {
				Ok(()) => {
					let restored = read_manifest_map(&manifest_path);
					let disk_back = restored
						.as_ref()
						.and_then(|m| m.get("enabled"))
						.and_then(|v| v.as_bool())
						== Some(orig_enabled);
					log.check(
						disk_back,
						"restauration enabled : valeur d'origine sur disque",
						&format!("enabled={}", orig_enabled),
					);
					let restored_ok = restored
						.as_ref()
						.map(|r| maps_equivalent_after_restore(&before_map, r))
						.unwrap_or(false);
					log.check(
						restored_ok,
						"restauration enabled : mod.json identique à l'origine",
						"clés, ordre et valeurs",
					);
					let rescan2 = mods::scan_mods(root);
					let status_back = rescan2.iter().find(|m| m.id == id).map(|m| m.status.clone());
					log.check(
						status_back == Some(orig_status.clone()),
						"restauration enabled : statut d'origine rétabli",
						&orig_status.label(),
					);
				}
				Err(e) => log.check(false, "restauration enabled : écriture de mod.json", &e),
			}
		}
		Err(e) => log.check(false, "bascule enabled : écriture de mod.json", &e),
	}

	// 6) Modification de load_order (+10) puis restauration.
	let current = mods::scan_mods(root).into_iter().find(|m| m.id == id);
	let base_order = current.as_ref().map(|m| m.load_order).unwrap_or(orig_order);
	let new_order = base_order + 10.0;
	log.line("");
	log.line(format!(
		"--- Modification de load_order du mod '{}' ({} -> {}) ---",
		id,
		mods::format_order(base_order),
		mods::format_order(new_order)
	));
	match mods::set_load_order(root, &id, new_order) {
		Ok(()) => {
			log.check(
				true,
				"load_order : écriture de mod.json",
				&format!("load_order={}", mods::format_order(new_order)),
			);
			let after_map = read_manifest_map(&manifest_path);
			let raw_val = after_map.as_ref().and_then(|m| m.get("load_order")).cloned();
			let num_ok = raw_val.as_ref().and_then(|v| v.as_f64()) == Some(new_order);
			let type_ok = match &raw_val {
				Some(v) if new_order.fract() == 0.0 => v.is_i64() || v.is_u64(),
				Some(v) => v.is_f64(),
				None => false,
			};
			log.check(
				num_ok,
				"load_order : valeur relue sur disque",
				&format!("load_order={}", mods::format_order(new_order)),
			);
			log.check(
				type_ok,
				"load_order : type JSON",
				if new_order.fract() == 0.0 { "entier" } else { "décimal" },
			);
			let mut others_ok = false;
			if let Some(after) = &after_map {
				others_ok = before_map
					.keys()
					.filter(|k| k.as_str() != "enabled" && k.as_str() != "load_order")
					.all(|k| after.get(k) == before_map.get(k));
			}
			log.check(others_ok, "load_order : autres clés intactes", "aucune autre clé modifiée");
			let rescan = mods::scan_mods(root);
			let scanned = rescan.iter().find(|m| m.id == id).map(|m| m.load_order);
			log.check(
				scanned == Some(new_order),
				"load_order : valeur relue par l'analyse",
				&format!("load_order={}", mods::format_order(new_order)),
			);

			match mods::set_load_order(root, &id, base_order) {
				Ok(()) => {
					let restored = read_manifest_map(&manifest_path);
					let back = restored.as_ref().and_then(|m| m.get("load_order")).and_then(|v| v.as_f64()) == Some(base_order);
					log.check(
						back,
						"restauration load_order : valeur d'origine sur disque",
						&format!("load_order={}", mods::format_order(base_order)),
					);
					let restored_ok = restored
						.as_ref()
						.map(|r| maps_equivalent_after_restore(&before_map, r))
						.unwrap_or(false);
					log.check(
						restored_ok,
						"restauration load_order : mod.json identique à l'origine",
						"clés, ordre et valeurs",
					);
					let rescan2 = mods::scan_mods(root);
					let status_back = rescan2.iter().find(|m| m.id == id).map(|m| m.status.clone());
					log.check(
						status_back == Some(orig_status.clone()),
						"restauration load_order : statut d'origine rétabli",
						&orig_status.label(),
					);
				}
				Err(e) => log.check(false, "restauration load_order : écriture de mod.json", &e),
			}
		}
		Err(e) => log.check(false, "load_order : écriture de mod.json", &e),
	}

	let total = log.pass + log.fail;
	let ok = log.fail == 0 && log.pass > 0;
	log.line("");
	log.line(format!(
		"Résultat : {} ({}/{} contrôles réussis)",
		if ok { "PASS" } else { "FAIL" },
		log.pass,
		total
	));
	(log.lines.join("\n"), ok)
}
