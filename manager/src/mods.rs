//! Modèle et logique de gestion des mods de TLD Vibe-Loader.
//!
//! Ce module reproduit fidèlement (et de façon tolérante) ce que fait le loader Godot
//! (loader/mod_loader.gd) : lecture des manifestes mod.json, valeurs par défaut,
//! résolution de l'ordre de chargement (load_order, id, dépendances) et statut effectif
//! de chaque mod. Il fournit aussi l'édition sûre de mod.json (enabled / load_order)
//! sans jamais perdre les autres clés ni leur ordre.

use serde_json::{Map, Number, Value};
use std::cmp::Ordering as CmpOrdering;
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::{Path, PathBuf};

/// Statut effectif d'un mod, tel que le loader le traiterait au prochain démarrage.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Status {
	/// Mod chargé ; l'indice (1-based) est sa position effective dans l'ordre de chargement.
	Charge(usize),
	/// Mod valide mais désactivé (enabled=false).
	Desactive,
	/// Mod ignoré, avec la raison (manifeste invalide, dépendance manquante/désactivée/en échec, cycle…).
	Ignore(String),
}

impl Status {
	/// Libellé français court pour l'affichage.
	pub fn label(&self) -> String {
		match self {
			Status::Charge(n) => format!("Chargé (#{})", n),
			Status::Desactive => "Désactivé".to_string(),
			Status::Ignore(reason) => format!("Ignoré : {}", reason),
		}
	}
}

/// Note facultative pour un mod désactivé : ce qui se passerait s'il était activé.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum IfEnabled {
	Loaded,
	Ignored(String),
}

/// Un dossier de mod analysé.
#[derive(Debug, Clone)]
pub struct ModEntry {
	/// Nom du dossier = identifiant du mod.
	pub id: String,
	/// Chemin absolu du dossier du mod.
	pub dir: PathBuf,
	/// Vrai si un fichier mod.json existe dans le dossier.
	#[allow(dead_code)]
	pub manifest_present: bool,
	/// Vrai si mod.json a pu être lu et analysé (objet JSON).
	pub valid: bool,
	/// Détail de l'erreur de manifeste (mod.json manquant / illisible / invalide / non-objet).
	pub error: Option<String>,
	pub name: String,
	pub version: String,
	pub author: String,
	pub description: String,
	pub enabled: bool,
	pub load_order: f64,
	pub dependencies: Vec<String>,
	/// Liste PCK résolue (explicite, ou *.pck découverts à la racine du mod, triés).
	pub pck: Vec<String>,
	/// Vrai si la liste PCK vient de la découverte automatique.
	pub pck_auto: bool,
	/// Liste PCK explicite du manifeste (vide si découverte automatique).
	#[allow(dead_code)]
	pub pck_explicit: Vec<String>,
	/// Script d'entrée résolu ("" si aucun).
	pub entry: String,
	/// Avertissements de lecture tolérante du manifeste (types inattendus, PCK introuvable…).
	pub warnings: Vec<String>,
	pub status: Status,
	/// Pour un mod désactivé : résultat s'il était activé (calculé avec enabled considéré vrai).
	pub if_enabled: Option<IfEnabled>,
}

/// Candidat interne à la résolution de l'ordre.
#[derive(Debug, Clone)]
struct Cand {
	id: String,
	load_order: f64,
	deps: Vec<String>,
}

/// Manifeste analysé (mod valide).
struct ParsedManifest {
	name: String,
	version: String,
	author: String,
	description: String,
	enabled: bool,
	load_order: f64,
	dependencies: Vec<String>,
	pck_explicit: Option<Vec<String>>,
	/// Liste PCK résolue (explicite ou découverte automatique).
	pck: Vec<String>,
	entry: String,
	warnings: Vec<String>,
}

/// Formate un load_order pour l'affichage : « 10 », « -2 », « 2.5 ».
pub fn format_order(v: f64) -> String {
	if v.is_finite() && v.fract() == 0.0 && v.abs() < 1e15 {
		format!("{}", v as i64)
	} else {
		format!("{}", v)
	}
}

fn json_type_name(v: &Value) -> &'static str {
	match v {
		Value::Null => "null",
		Value::Bool(_) => "booléen",
		Value::Number(_) => "nombre",
		Value::String(_) => "chaîne",
		Value::Array(_) => "tableau",
		Value::Object(_) => "objet",
	}
}

/// Équivalent pratique de String.is_valid_float() + to_float() côté Godot.
fn parse_godot_float(s: &str) -> Option<f64> {
	if s.is_empty() {
		return None;
	}
	let mut has_digit = false;
	for c in s.chars() {
		if c.is_ascii_digit() {
			has_digit = true;
		} else if !matches!(c, '+' | '-' | '.' | 'e' | 'E') {
			return None;
		}
	}
	if !has_digit {
		return None;
	}
	match s.parse::<f64>() {
		Ok(v) if v.is_finite() => Some(v),
		_ => None,
	}
}

// ---------------------------------------------------------------------------
// Lecture tolérante du manifeste (miroir de _manifest_* du loader)
// ---------------------------------------------------------------------------

fn manifest_string(data: &Map<String, Value>, key: &str, default_value: &str, warnings: &mut Vec<String>) -> String {
	match data.get(key) {
		None | Some(Value::Null) => default_value.to_string(),
		Some(Value::String(s)) => s.clone(),
		Some(other) => {
			warnings.push(format!("le champ '{}' doit être une chaîne (reçu {}) — valeur par défaut utilisée", key, json_type_name(other)));
			default_value.to_string()
		}
	}
}

fn manifest_bool(data: &Map<String, Value>, key: &str, default_value: bool, warnings: &mut Vec<String>) -> bool {
	match data.get(key) {
		None | Some(Value::Null) => default_value,
		Some(Value::Bool(b)) => *b,
		Some(other) => {
			warnings.push(format!("le champ '{}' doit être un booléen (reçu {}) — valeur par défaut utilisée", key, json_type_name(other)));
			default_value
		}
	}
}

fn manifest_load_order(data: &Map<String, Value>, warnings: &mut Vec<String>) -> f64 {
	match data.get("load_order") {
		None | Some(Value::Null) => 0.0,
		Some(Value::Number(n)) => n.as_f64().filter(|v| v.is_finite()).unwrap_or(0.0),
		Some(Value::String(s)) => {
			let t = s.trim();
			if let Some(v) = parse_godot_float(t) {
				warnings.push(format!("'load_order' fourni en chaîne ('{}') converti en nombre", t));
				v
			} else {
				warnings.push(format!("'load_order' doit être un nombre (reçu chaîne '{}') — 0 utilisé", t));
				0.0
			}
		}
		Some(other) => {
			warnings.push(format!("'load_order' doit être un nombre (reçu {}) — 0 utilisé", json_type_name(other)));
			0.0
		}
	}
}

fn manifest_dependencies(data: &Map<String, Value>, warnings: &mut Vec<String>) -> Vec<String> {
	let Some(v) = data.get("dependencies") else {
		return Vec::new();
	};
	if v.is_null() {
		return Vec::new();
	}
	let Value::Array(items) = v else {
		warnings.push(format!("'dependencies' doit être un tableau (reçu {}) — ignoré", json_type_name(v)));
		return Vec::new();
	};
	let mut deps: Vec<String> = Vec::new();
	let mut seen: HashSet<String> = HashSet::new();
	for item in items {
		match item {
			Value::String(s) => {
				let dep = s.trim();
				if dep.is_empty() {
					warnings.push("dépendance vide ignorée".to_string());
					continue;
				}
				if seen.insert(dep.to_string()) {
					deps.push(dep.to_string());
				}
			}
			other => warnings.push(format!("dépendance non-chaîne ignorée ({})", json_type_name(other))),
		}
	}
	deps
}

/// Retourne la liste PCK explicite, ou None si la découverte automatique s'applique.
fn manifest_pck(data: &Map<String, Value>, warnings: &mut Vec<String>) -> Option<Vec<String>> {
	let Some(v) = data.get("pck") else {
		return None;
	};
	match v {
		Value::Null => None,
		Value::String(s) => {
			let t = s.trim();
			if t.is_empty() {
				None
			} else {
				Some(vec![t.to_string()])
			}
		}
		Value::Array(items) => {
			let mut list: Vec<String> = Vec::new();
			for item in items {
				match item {
					Value::String(s) => {
						let t = s.trim();
						if t.is_empty() {
							warnings.push("entrée 'pck' invalide ignorée (chaîne vide)".to_string());
						} else {
							list.push(t.to_string());
						}
					}
					other => warnings.push(format!("entrée 'pck' invalide ignorée ({})", json_type_name(other))),
				}
			}
			if list.is_empty() {
				None
			} else {
				Some(list)
			}
		}
		other => {
			warnings.push(format!("'pck' doit être une chaîne ou un tableau (reçu {}) — découverte automatique utilisée", json_type_name(other)));
			None
		}
	}
}

fn manifest_entry(data: &Map<String, Value>, mod_dir: &Path, warnings: &mut Vec<String>) -> String {
	if let Some(v) = data.get("entry") {
		if !v.is_null() {
			match v {
				Value::String(s) => return s.trim().to_string(),
				other => warnings.push(format!(
					"'entry' doit être une chaîne (reçu {}) — comportement par défaut (main.gd) appliqué",
					json_type_name(other)
				)),
			}
		}
	}
	if mod_dir.join("main.gd").is_file() {
		"main.gd".to_string()
	} else {
		String::new()
	}
}

/// Découverte automatique : fichiers *.pck à la racine du mod (hors cachés), triés.
fn discover_pcks(mod_dir: &Path) -> Vec<String> {
	let mut found: Vec<String> = Vec::new();
	let Ok(rd) = fs::read_dir(mod_dir) else {
		return found;
	};
	for e in rd.flatten() {
		let name = e.file_name().to_string_lossy().into_owned();
		if name.starts_with('.') {
			continue;
		}
		let is_dir = e.file_type().map(|t| t.is_dir()).unwrap_or(false);
		if is_dir {
			continue;
		}
		if name.to_lowercase().ends_with(".pck") {
			found.push(name);
		}
	}
	found.sort();
	found
}

/// Résout un chemin relatif à l'intérieur du dossier du mod (comme _resolve_mod_relative).
/// Retourne None si le chemin est vide, absolu, sort du dossier ou utilise res:// / user://.
fn resolve_rel(mod_dir: &Path, rel: &str) -> Option<PathBuf> {
	let r = rel.replace('\\', "/");
	let r = r.trim();
	if r.is_empty() || r.starts_with('/') || r.starts_with("res://") || r.starts_with("user://") {
		return None;
	}
	let bytes = r.as_bytes();
	if bytes.len() >= 2 && bytes[0].is_ascii_alphabetic() && bytes[1] == b':' {
		return None;
	}
	let mut out = mod_dir.to_path_buf();
	let mut any = false;
	for part in r.split('/') {
		if part == ".." {
			return None;
		}
		if part.is_empty() || part == "." {
			continue;
		}
		out.push(part);
		any = true;
	}
	if !any {
		return None;
	}
	Some(out)
}

fn load_manifest(id: &str, mod_dir: &Path) -> Result<ParsedManifest, String> {
	let manifest_path = mod_dir.join("mod.json");
	if !manifest_path.exists() {
		return Err("mod.json manquant".to_string());
	}
	if !manifest_path.is_file() {
		return Err("mod.json illisible (ce n'est pas un fichier)".to_string());
	}
	let bytes = fs::read(&manifest_path).map_err(|e| format!("mod.json illisible ({})", e))?;
	let text = String::from_utf8(bytes).map_err(|_| "mod.json illisible (UTF-8 invalide)".to_string())?;
	let value: Value = serde_json::from_str(&text).map_err(|e| format!("mod.json invalide : {}", e))?;
	let data = match value {
		Value::Object(map) => map,
		other => return Err(format!("mod.json doit contenir un objet JSON (reçu {})", json_type_name(&other))),
	};

	let mut warnings: Vec<String> = Vec::new();
	let mut name = manifest_string(&data, "name", id, &mut warnings);
	if name.trim().is_empty() {
		name = id.to_string();
	}
	let mut version = manifest_string(&data, "version", "0.0.0", &mut warnings);
	if version.trim().is_empty() {
		version = "0.0.0".to_string();
	}
	let author = manifest_string(&data, "author", "", &mut warnings);
	let description = manifest_string(&data, "description", "", &mut warnings);
	let enabled = manifest_bool(&data, "enabled", true, &mut warnings);
	let load_order = manifest_load_order(&data, &mut warnings);
	let dependencies = manifest_dependencies(&data, &mut warnings);
	let pck_explicit = manifest_pck(&data, &mut warnings);
	let entry = manifest_entry(&data, mod_dir, &mut warnings);

	// Résolution PCK : liste explicite ou découverte automatique.
	let pck = match &pck_explicit {
		Some(list) => list.clone(),
		None => discover_pcks(mod_dir),
	};
	// Avertissement non bloquant si un PCK déclaré/découvert est introuvable ou sort du dossier.
	for rel in &pck {
		let exists = resolve_rel(mod_dir, rel).map(|p| p.is_file()).unwrap_or(false);
		if !exists {
			warnings.push(format!("PCK introuvable : '{}' (le loader ignorera ce mod au chargement)", rel));
		}
	}

	Ok(ParsedManifest {
		name,
		version,
		author,
		description,
		enabled,
		load_order,
		dependencies,
		pck_explicit,
		pck,
		entry,
		warnings,
	})
}

// ---------------------------------------------------------------------------
// Résolution de l'ordre de chargement (miroir de _resolve_order du loader)
// ---------------------------------------------------------------------------

fn compare_candidates(a: &Cand, b: &Cand) -> CmpOrdering {
	let oa = a.load_order;
	let ob = b.load_order;
	if oa != ob {
		oa.partial_cmp(&ob).unwrap_or(CmpOrdering::Equal)
	} else {
		a.id.cmp(&b.id)
	}
}

fn dep_reaches(start_id: &str, target_id: &str, remaining: &HashMap<&str, &Cand>) -> bool {
	let mut stack: Vec<&str> = vec![start_id];
	let mut visited: HashSet<&str> = HashSet::new();
	while let Some(cur) = stack.pop() {
		if cur == target_id {
			return true;
		}
		if !visited.insert(cur) {
			continue;
		}
		if let Some(c) = remaining.get(cur) {
			for dep in &c.deps {
				if !visited.contains(dep.as_str()) {
					stack.push(dep.as_str());
				}
			}
		}
	}
	false
}

/// Résolution déterministe : on choisit répétitivement le premier candidat (ordre
/// (load_order, id)) dont toutes les dépendances sont déjà placées. Les candidats restants
/// échouent (cycle ou dépendance en échec) et reçoivent une raison.
fn resolve(
	candidates: &[Cand],
	disabled_ids: &HashSet<String>,
	failed_ids: &HashSet<String>,
) -> (Vec<String>, HashMap<String, String>) {
	let mut remaining: Vec<Cand> = candidates.to_vec();
	remaining.sort_by(compare_candidates);
	let mut placed: HashSet<String> = HashSet::new();
	let mut ordered: Vec<String> = Vec::new();
	loop {
		let mut picked: Option<usize> = None;
		for (i, cand) in remaining.iter().enumerate() {
			if cand.deps.iter().all(|d| placed.contains(d)) {
				picked = Some(i);
				break;
			}
		}
		let Some(i) = picked else {
			break;
		};
		let chosen = remaining.remove(i);
		placed.insert(chosen.id.clone());
		ordered.push(chosen.id);
	}

	let mut unresolved: HashMap<String, String> = HashMap::new();
	if !remaining.is_empty() {
		let remaining_by_id: HashMap<&str, &Cand> = remaining.iter().map(|c| (c.id.as_str(), c)).collect();
		for cand in &remaining {
			let id = cand.id.as_str();
			let mut reasons: Vec<String> = Vec::new();
			for dep in &cand.deps {
				if remaining_by_id.contains_key(dep.as_str()) {
					if dep == id {
						reasons.push("cycle de dépendances".to_string());
					} else if dep_reaches(dep.as_str(), id, &remaining_by_id) {
						reasons.push(format!("cycle de dépendances (impliquant '{}')", dep));
					} else {
						reasons.push(format!("dépendance en échec : {}", dep));
					}
				} else if disabled_ids.contains(dep) {
					reasons.push(format!("dépendance désactivée : {}", dep));
				} else if failed_ids.contains(dep) {
					reasons.push(format!("dépendance en échec : {}", dep));
				} else {
					reasons.push(format!("dépendance manquante : {}", dep));
				}
			}
			if reasons.is_empty() {
				reasons.push("dépendances non résolues".to_string());
			}
			unresolved.insert(cand.id.clone(), reasons.join(" ; "));
		}
	}
	(ordered, unresolved)
}

// ---------------------------------------------------------------------------
// Analyse d'un dossier racine
// ---------------------------------------------------------------------------

/// Analyse <root>\mods (sous-dossiers triés alphabétiquement ; les fichiers isolés et les
/// entrées commençant par '.' sont ignorés, comme dans le loader). Un dossier mods absent
/// donne une liste vide, sans erreur. Les statuts et l'ordre effectif sont calculés.
pub fn scan_mods(root: &Path) -> Vec<ModEntry> {
	let mods_dir = root.join("mods");
	let mut dirs: Vec<(String, PathBuf)> = Vec::new();
	if let Ok(rd) = fs::read_dir(&mods_dir) {
		for e in rd.flatten() {
			let name = e.file_name().to_string_lossy().into_owned();
			if name.starts_with('.') {
				continue;
			}
			let path = e.path();
			if path.is_dir() {
				dirs.push((name, path));
			}
		}
	}
	dirs.sort_by(|a, b| a.0.cmp(&b.0));

	let mut entries: Vec<ModEntry> = Vec::new();
	let mut candidates: Vec<Cand> = Vec::new();
	let mut disabled_ids: HashSet<String> = HashSet::new();
	let mut failed_ids: HashSet<String> = HashSet::new();

	for (id, dir) in &dirs {
		let manifest_is_file = dir.join("mod.json").is_file();
		match load_manifest(id, dir) {
			Ok(p) => {
				let cand = Cand {
					id: id.clone(),
					load_order: p.load_order,
					deps: p.dependencies.clone(),
				};
				if p.enabled {
					candidates.push(cand);
				} else {
					disabled_ids.insert(id.clone());
				}
				entries.push(ModEntry {
					id: id.clone(),
					dir: dir.clone(),
					manifest_present: manifest_is_file,
					valid: true,
					error: None,
					name: p.name,
					version: p.version,
					author: p.author,
					description: p.description,
					enabled: p.enabled,
					load_order: p.load_order,
					dependencies: p.dependencies,
					pck_auto: p.pck_explicit.is_none(),
					pck_explicit: p.pck_explicit.clone().unwrap_or_default(),
					pck: p.pck,
					entry: p.entry,
					warnings: p.warnings,
					status: Status::Ignore(String::new()),
					if_enabled: None,
				});
			}
			Err(err) => {
				failed_ids.insert(id.clone());
				entries.push(ModEntry {
					id: id.clone(),
					dir: dir.clone(),
					manifest_present: manifest_is_file,
					valid: false,
					error: Some(err),
					name: id.clone(),
					version: "0.0.0".to_string(),
					author: String::new(),
					description: String::new(),
					enabled: false,
					load_order: 0.0,
					dependencies: Vec::new(),
					pck: Vec::new(),
					pck_auto: true,
					pck_explicit: Vec::new(),
					entry: String::new(),
					warnings: Vec::new(),
					status: Status::Ignore("manifeste invalide".to_string()),
					if_enabled: None,
				});
			}
		}
	}

	let (ordered, unresolved) = resolve(&candidates, &disabled_ids, &failed_ids);
	let mut index_by_id: HashMap<&str, usize> = HashMap::new();
	for (i, id) in ordered.iter().enumerate() {
		index_by_id.insert(id.as_str(), i + 1);
	}

	for m in entries.iter_mut() {
		if !m.valid {
			continue;
		}
		if !m.enabled {
			m.status = Status::Desactive;
			// Que se passerait-il si ce mod était activé (les autres mods inchangés) ?
			let mut cands2 = candidates.clone();
			cands2.push(Cand {
				id: m.id.clone(),
				load_order: m.load_order,
				deps: m.dependencies.clone(),
			});
			let mut disabled2 = disabled_ids.clone();
			disabled2.remove(&m.id);
			let (ordered2, unresolved2) = resolve(&cands2, &disabled2, &failed_ids);
			if ordered2.iter().any(|x| x == &m.id) {
				m.if_enabled = Some(IfEnabled::Loaded);
			} else {
				let reason = unresolved2
					.get(&m.id)
					.cloned()
					.unwrap_or_else(|| "dépendances non résolues".to_string());
				m.if_enabled = Some(IfEnabled::Ignored(reason));
			}
		} else if let Some(&idx) = index_by_id.get(m.id.as_str()) {
			m.status = Status::Charge(idx);
		} else {
			let reason = unresolved
				.get(&m.id)
				.cloned()
				.unwrap_or_else(|| "dépendances non résolues".to_string());
			m.status = Status::Ignore(reason);
		}
	}

	entries
}

// ---------------------------------------------------------------------------
// Édition de mod.json (enabled / load_order) — clés et ordre préservés
// ---------------------------------------------------------------------------

fn manifest_path(root: &Path, id: &str) -> Result<PathBuf, String> {
	if id.is_empty() || id == "." || id == ".." || id.contains('/') || id.contains('\\') || id.contains(':') {
		return Err(format!("identifiant de mod invalide : '{}'", id));
	}
	Ok(root.join("mods").join(id).join("mod.json"))
}

fn read_manifest_map(path: &Path) -> Result<Map<String, Value>, String> {
	let bytes = fs::read(path).map_err(|e| format!("lecture impossible de {} : {}", path.display(), e))?;
	let text = String::from_utf8(bytes).map_err(|_| format!("{} : UTF-8 invalide", path.display()))?;
	let value: Value = serde_json::from_str(&text).map_err(|e| format!("{} : JSON invalide ({})", path.display(), e))?;
	match value {
		Value::Object(map) => Ok(map),
		other => Err(format!("{} : objet JSON attendu (reçu {})", path.display(), json_type_name(&other))),
	}
}

/// Écriture atomique : fichier temporaire dans le même dossier puis renommage.
pub fn write_atomic(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
	let dir = path
		.parent()
		.ok_or_else(|| std::io::Error::new(std::io::ErrorKind::InvalidInput, "chemin sans dossier parent"))?;
	let file_name = path.file_name().and_then(|s| s.to_str()).unwrap_or("fichier");
	let tmp = dir.join(format!(".{}.tmp-{}", file_name, std::process::id()));
	fs::write(&tmp, bytes)?;
	if let Err(e) = fs::rename(&tmp, path) {
		let _ = fs::remove_file(&tmp);
		return Err(e);
	}
	Ok(())
}

fn write_map_atomic(path: &Path, map: &Map<String, Value>) -> Result<(), String> {
	let mut text = serde_json::to_string_pretty(map).map_err(|e| format!("sérialisation impossible : {}", e))?;
	text.push('\n');
	write_atomic(path, text.as_bytes()).map_err(|e| format!("écriture impossible de {} : {}", path.display(), e))
}

fn number_from_f64(value: f64) -> Option<Number> {
	if value.fract() == 0.0 && (-9_007_199_254_740_992.0..=9_007_199_254_740_992.0).contains(&value) {
		Some(Number::from(value as i64))
	} else {
		Number::from_f64(value)
	}
}

/// Met à jour "enabled" dans <root>\mods\<id>\mod.json. Toutes les autres clés (y compris
/// inconnues) et leur ordre sont préservés ; le fichier est réécrit en JSON indenté de
/// 2 espaces, UTF-8 sans BOM, avec saut de ligne final, via fichier temporaire + renommage.
pub fn set_enabled(root: &Path, id: &str, enabled: bool) -> Result<(), String> {
	let path = manifest_path(root, id)?;
	let mut map = read_manifest_map(&path)?;
	map.insert("enabled".to_string(), Value::Bool(enabled));
	write_map_atomic(&path, &map)
}

/// Met à jour "load_order" dans <root>\mods\<id>\mod.json. La valeur est écrite comme
/// entier JSON si elle est entière (ex. 10), sinon comme nombre décimal (ex. 2.5).
pub fn set_load_order(root: &Path, id: &str, value: f64) -> Result<(), String> {
	if !value.is_finite() {
		return Err("valeur de load_order invalide (non finie)".to_string());
	}
	let number = number_from_f64(value).ok_or_else(|| "valeur de load_order invalide".to_string())?;
	let path = manifest_path(root, id)?;
	let mut map = read_manifest_map(&path)?;
	map.insert("load_order".to_string(), Value::Number(number));
	write_map_atomic(&path, &map)
}

// ---------------------------------------------------------------------------
// Tests unitaires
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
	use super::*;
	use std::sync::atomic::{AtomicUsize, Ordering};

	struct Scratch {
		root: PathBuf,
	}

	impl Scratch {
		fn new(tag: &str) -> Self {
			static COUNTER: AtomicUsize = AtomicUsize::new(0);
			let n = COUNTER.fetch_add(1, Ordering::SeqCst);
			let root = std::env::temp_dir().join(format!("tld_mgr_unit_{}_{}_{}", std::process::id(), tag, n));
			let _ = fs::remove_dir_all(&root);
			fs::create_dir_all(&root).unwrap();
			Self { root }
		}
		fn write(&self, rel: &str, content: &str) {
			let p = self.root.join(rel);
			fs::create_dir_all(p.parent().unwrap()).unwrap();
			fs::write(p, content).unwrap();
		}
		fn moddir(&self, id: &str, json: &str) -> PathBuf {
			let dir = self.root.join("mods").join(id);
			fs::create_dir_all(&dir).unwrap();
			fs::write(dir.join("mod.json"), json).unwrap();
			dir
		}
		fn scan(&self) -> Vec<ModEntry> {
			scan_mods(&self.root)
		}
	}

	impl Drop for Scratch {
		fn drop(&mut self) {
			let _ = fs::remove_dir_all(&self.root);
		}
	}

	fn get<'a>(mods: &'a [ModEntry], id: &str) -> &'a ModEntry {
		mods.iter().find(|m| m.id == id).unwrap_or_else(|| panic!("mod {} absent", id))
	}

	#[test]
	fn missing_mods_dir_is_empty_without_error() {
		let s = Scratch::new("nomods");
		assert!(s.scan().is_empty());
	}

	#[test]
	fn defaults_for_empty_manifest() {
		let s = Scratch::new("defaults");
		s.moddir("minimal", "{}");
		let mods = s.scan();
		assert_eq!(mods.len(), 1);
		let m = &mods[0];
		assert!(m.valid);
		assert_eq!(m.name, "minimal");
		assert_eq!(m.version, "0.0.0");
		assert_eq!(m.author, "");
		assert_eq!(m.description, "");
		assert!(m.enabled);
		assert_eq!(m.load_order, 0.0);
		assert!(m.dependencies.is_empty());
		assert!(m.pck.is_empty());
		assert!(m.pck_auto);
		assert_eq!(m.entry, "");
		assert!(m.warnings.is_empty());
		assert_eq!(m.status, Status::Charge(1));
	}

	#[test]
	fn wrong_types_fall_back_to_defaults_with_warnings() {
		let s = Scratch::new("types");
		let dir = s.moddir(
			"mistyped",
			r#"{
  "name": 123,
  "version": false,
  "author": ["x"],
  "description": {"a": 1},
  "enabled": "no",
  "load_order": " 12.5 ",
  "dependencies": "hello",
  "pck": 42,
  "entry": 99
}"#,
		);
		fs::write(dir.join("main.gd"), "extends Node\n").unwrap();
		let mods = s.scan();
		let m = get(&mods, "mistyped");
		assert!(m.valid);
		assert_eq!(m.name, "mistyped"); // défaut = id
		assert_eq!(m.version, "0.0.0");
		assert_eq!(m.author, "");
		assert_eq!(m.description, "");
		assert!(m.enabled); // non-booléen -> true
		assert_eq!(m.load_order, 12.5); // chaîne numérique convertie
		assert!(m.dependencies.is_empty()); // non-tableau -> []
		assert!(m.pck_auto);
		assert!(m.pck.is_empty());
		assert_eq!(m.entry, "main.gd"); // entry non-chaîne -> main.gd si présent
		assert_eq!(m.status, Status::Charge(1));
		for needle in ["name", "version", "author", "description", "enabled", "load_order", "dependencies", "pck", "entry"] {
			assert!(m.warnings.iter().any(|w| w.contains(needle)), "avertissement manquant pour {} : {:?}", needle, m.warnings);
		}
	}

	#[test]
	fn empty_strings_and_null_values_use_defaults() {
		let s = Scratch::new("empty");
		s.moddir(
			"empties",
			r#"{"name": "   ", "version": "", "author": null, "description": null, "enabled": null,
			    "load_order": null, "dependencies": null, "pck": null, "entry": null}"#,
		);
		let mods = s.scan();
		let m = get(&mods, "empties");
		assert_eq!(m.name, "empties");
		assert_eq!(m.version, "0.0.0");
		assert_eq!(m.author, "");
		assert_eq!(m.description, "");
		assert!(m.enabled);
		assert_eq!(m.load_order, 0.0);
		assert!(m.dependencies.is_empty());
		assert!(m.pck_auto && m.pck.is_empty());
		assert_eq!(m.entry, "");
		assert!(m.warnings.is_empty(), "avertissements inattendus : {:?}", m.warnings);

		s.moddir("badorder", r#"{"load_order": "abc", "entry": ""}"#);
		let mods = s.scan();
		let m = get(&mods, "badorder");
		assert_eq!(m.load_order, 0.0);
		assert!(m.warnings.iter().any(|w| w.contains("load_order")));
		assert_eq!(m.entry, "");
	}

	#[test]
	fn dependencies_are_trimmed_deduplicated_and_validated() {
		let s = Scratch::new("deps");
		s.moddir(
			"deps",
			r#"{"dependencies": [" b ", "", 5, "b", " c ", null]}"#,
		);
		let mods = s.scan();
		let m = get(&mods, "deps");
		assert_eq!(m.dependencies, vec!["b".to_string(), "c".to_string()]);
		assert!(m.warnings.iter().any(|w| w.contains("vide")));
		assert!(m.warnings.iter().any(|w| w.contains("non-chaîne")));
	}

	#[test]
	fn invalid_manifests_are_reported_and_loose_files_ignored() {
		let s = Scratch::new("invalid");
		s.moddir("ok", r#"{"name": "OK"}"#);
		s.write("mods/loose.txt", "x");
		s.write("mods/.hidden/mod.json", "{}");
		// mod.json manquant
		fs::create_dir_all(s.root.join("mods").join("missing")).unwrap();
		// JSON invalide
		s.moddir("broken", "{ not json");
		// pas un objet
		s.moddir("array", "[1, 2, 3]");
		let mods = s.scan();
		assert_eq!(mods.iter().map(|m| m.id.as_str()).collect::<Vec<_>>(), vec!["array", "broken", "missing", "ok"]);
		let missing = get(&mods, "missing");
		assert!(!missing.valid);
		assert!(missing.error.as_deref().unwrap().contains("mod.json manquant"));
		assert_eq!(missing.status, Status::Ignore("manifeste invalide".to_string()));
		let broken = get(&mods, "broken");
		assert!(!broken.valid);
		assert!(broken.error.as_deref().unwrap().contains("mod.json invalide"));
		let array = get(&mods, "array");
		assert!(!array.valid);
		assert!(array.error.as_deref().unwrap().contains("objet JSON"));
		let ok = get(&mods, "ok");
		assert_eq!(ok.status, Status::Charge(1));
	}

	#[test]
	fn dependency_loaded_before_dependent_regardless_of_load_order() {
		let s = Scratch::new("deporder");
		s.moddir("app", r#"{"load_order": -5, "dependencies": ["lib"]}"#);
		s.moddir("lib", r#"{"load_order": 10}"#);
		let mods = s.scan();
		assert_eq!(get(&mods, "lib").status, Status::Charge(1));
		assert_eq!(get(&mods, "app").status, Status::Charge(2));
	}

	#[test]
	fn ties_break_alphabetically_and_numbers_may_be_fractional() {
		let s = Scratch::new("ties");
		s.moddir("zeta", r#"{"load_order": 1}"#);
		s.moddir("alpha", r#"{"load_order": 1}"#);
		s.moddir("beta", r#"{"load_order": 0}"#);
		s.moddir("half", r#"{"load_order": 0.5}"#);
		s.moddir("neg", r#"{"load_order": -1.25}"#);
		let mods = s.scan();
		assert_eq!(get(&mods, "neg").status, Status::Charge(1));
		assert_eq!(get(&mods, "beta").status, Status::Charge(2));
		assert_eq!(get(&mods, "half").status, Status::Charge(3));
		assert_eq!(get(&mods, "alpha").status, Status::Charge(4));
		assert_eq!(get(&mods, "zeta").status, Status::Charge(5));
	}

	#[test]
	fn missing_disabled_and_failed_dependencies_are_ignored_with_reasons() {
		let s = Scratch::new("bad_deps");
		s.moddir("needs_missing", r#"{"load_order": 0, "dependencies": ["nope"]}"#);
		s.moddir("needs_disabled", r#"{"load_order": 1, "dependencies": ["off"]}"#);
		s.moddir("off", r#"{"enabled": false}"#);
		s.moddir("needs_broken", r#"{"load_order": 2, "dependencies": ["bad"]}"#);
		s.moddir("bad", r#"{ broken"#);
		s.moddir("needs_indirect", r#"{"load_order": 3, "dependencies": ["needs_missing"]}"#);
		s.moddir("fine", r#"{"load_order": 4}"#);
		let mods = s.scan();
		assert_eq!(get(&mods, "fine").status, Status::Charge(1));
		assert_eq!(get(&mods, "off").status, Status::Desactive);
		assert_eq!(
			get(&mods, "needs_missing").status,
			Status::Ignore("dépendance manquante : nope".to_string())
		);
		assert_eq!(
			get(&mods, "needs_disabled").status,
			Status::Ignore("dépendance désactivée : off".to_string())
		);
		assert_eq!(
			get(&mods, "needs_broken").status,
			Status::Ignore("dépendance en échec : bad".to_string())
		);
		assert_eq!(
			get(&mods, "needs_indirect").status,
			Status::Ignore("dépendance en échec : needs_missing".to_string())
		);
		// Note « si activé » pour le mod désactivé.
		assert_eq!(get(&mods, "off").if_enabled, Some(IfEnabled::Loaded));
	}

	#[test]
	fn cycles_are_ignored_and_do_not_block_independent_mods() {
		let s = Scratch::new("cycle");
		s.moddir("w", r#"{"load_order": 0}"#);
		s.moddir("x", r#"{"load_order": 1, "dependencies": ["y"]}"#);
		s.moddir("y", r#"{"load_order": 2, "dependencies": ["x"]}"#);
		s.moddir("z", r#"{"load_order": 3, "dependencies": ["z"]}"#);
		s.moddir("q", r#"{"load_order": 4, "dependencies": ["x"]}"#);
		let mods = s.scan();
		assert_eq!(get(&mods, "w").status, Status::Charge(1));
		match &get(&mods, "x").status {
			Status::Ignore(r) => assert!(r.starts_with("cycle de dépendances"), "raison x : {}", r),
			other => panic!("x devrait être ignoré : {:?}", other),
		}
		match &get(&mods, "y").status {
			Status::Ignore(r) => assert!(r.starts_with("cycle de dépendances"), "raison y : {}", r),
			other => panic!("y devrait être ignoré : {:?}", other),
		}
		assert_eq!(get(&mods, "z").status, Status::Ignore("cycle de dépendances".to_string()));
		assert_eq!(
			get(&mods, "q").status,
			Status::Ignore("dépendance en échec : x".to_string())
		);
	}

	#[test]
	fn disabled_mod_if_enabled_note_reports_skip_reason() {
		let s = Scratch::new("if_enabled");
		s.moddir("off_ok", r#"{"enabled": false}"#);
		s.moddir("off_bad", r#"{"enabled": false, "dependencies": ["ghost"]}"#);
		s.moddir("off_dep", r#"{"enabled": false, "dependencies": ["off_ok"]}"#);
		let mods = s.scan();
		assert_eq!(get(&mods, "off_ok").if_enabled, Some(IfEnabled::Loaded));
		assert_eq!(get(&mods, "off_bad").if_enabled, Some(IfEnabled::Ignored("dépendance manquante : ghost".to_string())));
		// off_ok reste désactivé dans le scénario « off_dep activé ».
		assert_eq!(get(&mods, "off_dep").if_enabled, Some(IfEnabled::Ignored("dépendance désactivée : off_ok".to_string())));
	}

	#[test]
	fn pck_auto_discovery_and_explicit_lists() {
		let s = Scratch::new("pck");
		let dir = s.moddir("auto", r#"{"pck": []}"#);
		fs::write(dir.join("b.pck"), b"x").unwrap();
		fs::write(dir.join("A.pck"), b"x").unwrap();
		fs::write(dir.join("Z.PCK"), b"x").unwrap();
		fs::write(dir.join("mod.pck"), b"x").unwrap();
		fs::write(dir.join(".hidden.pck"), b"x").unwrap();
		fs::write(dir.join("note.txt"), b"x").unwrap();
		fs::create_dir_all(dir.join("dir.pck")).unwrap();
		let mods = s.scan();
		let auto = get(&mods, "auto");
		assert!(auto.pck_auto);
		assert_eq!(auto.pck, vec!["A.pck", "Z.PCK", "b.pck", "mod.pck"]);
		assert!(auto.warnings.is_empty(), "{:?}", auto.warnings);

		// pck absent -> découverte auto
		let dir2 = s.moddir("absent", r#"{}"#);
		fs::write(dir2.join("data.pck"), b"x").unwrap();
		// pck explicite (chaîne)
		s.moddir("explicit_str", r#"{"pck": " packs/a.pck "}"#);
		// pck explicite (tableau, entrées invalides ignorées)
		let dir4 = s.moddir("explicit_list", r#"{"pck": ["x.pck", " y.pck ", "", 7]}"#);
		fs::create_dir_all(&dir4).unwrap();
		fs::write(dir4.join("x.pck"), b"x").unwrap();
		fs::write(dir4.join("y.pck"), b"x").unwrap();
		// pck de mauvais type -> auto
		let dir5 = s.moddir("wrong_type", r#"{"pck": 42}"#);
		fs::write(dir5.join("z.pck"), b"x").unwrap();

		let mods = s.scan();
		let absent = get(&mods, "absent");
		assert!(absent.pck_auto);
		assert_eq!(absent.pck, vec!["data.pck"]);

		let es = get(&mods, "explicit_str");
		assert!(!es.pck_auto);
		assert_eq!(es.pck, vec!["packs/a.pck"]);
		// le fichier n'existe pas -> avertissement non bloquant, statut inchangé
		assert!(es.warnings.iter().any(|w| w.contains("PCK introuvable")));
		assert!(matches!(es.status, Status::Charge(_)));

		let el = get(&mods, "explicit_list");
		assert!(!el.pck_auto);
		assert_eq!(el.pck, vec!["x.pck", "y.pck"]);
		assert!(el.pck_explicit == vec!["x.pck".to_string(), "y.pck".to_string()]);
		assert!(el.warnings.iter().any(|w| w.contains("pck")));
		assert!(!el.warnings.iter().any(|w| w.contains("introuvable")), "{:?}", el.warnings);

		let wt = get(&mods, "wrong_type");
		assert!(wt.pck_auto);
		assert_eq!(wt.pck, vec!["z.pck"]);
		assert!(wt.warnings.iter().any(|w| w.contains("'pck'")));
	}

	#[test]
	fn entry_resolution_matches_loader() {
		let s = Scratch::new("entry");
		// pas de clé entry + main.gd présent -> main.gd
		let a = s.moddir("with_main", r#"{}"#);
		fs::write(a.join("main.gd"), "extends Node").unwrap();
		// pas de clé entry + pas de main.gd -> ""
		s.moddir("without_main", r#"{}"#);
		// entry "" désactive même si main.gd existe
		let c = s.moddir("disabled_entry", r#"{"entry": ""}"#);
		fs::write(c.join("main.gd"), "extends Node").unwrap();
		// entry personnalisée, trimée, même si le fichier est absent
		s.moddir("custom", r#"{"entry": " scripts/init.gd "}"#);
		// entry mauvais type + main.gd présent -> main.gd + avertissement
		let e = s.moddir("bad_entry_with_main", r#"{"entry": 12}"#);
		fs::write(e.join("main.gd"), "extends Node").unwrap();
		// entry mauvais type sans main.gd -> ""
		s.moddir("bad_entry_no_main", r#"{"entry": 12}"#);
		// entry null -> comportement par défaut
		let g = s.moddir("null_entry", r#"{"entry": null}"#);
		fs::write(g.join("scripts.gd"), "extends Node").unwrap();

		let mods = s.scan();
		assert_eq!(get(&mods, "with_main").entry, "main.gd");
		assert_eq!(get(&mods, "without_main").entry, "");
		assert_eq!(get(&mods, "disabled_entry").entry, "");
		assert_eq!(get(&mods, "custom").entry, "scripts/init.gd");
		assert_eq!(get(&mods, "bad_entry_with_main").entry, "main.gd");
		assert!(get(&mods, "bad_entry_with_main").warnings.iter().any(|w| w.contains("entry")));
		assert_eq!(get(&mods, "bad_entry_no_main").entry, "");
		assert_eq!(get(&mods, "null_entry").entry, "");
	}

	#[test]
	fn set_enabled_preserves_other_keys_order_and_format() {
		let s = Scratch::new("set_enabled");
		let original = "{\n  \"zeta\": 1,\n  \"name\": \"Café — cœur\",\n  \"enabled\": false,\n  \"nested\": {\"b\": [1, 2, 3], \"a\": null},\n  \"load_order\": 7,\n  \"alpha\": true,\n  \"unknown_key\": \"gardé\"\n}\n";
		let dir = s.moddir("m", original);
		let path = dir.join("mod.json");

		set_enabled(&s.root, "m", true).unwrap();
		let text = fs::read_to_string(&path).unwrap();
		assert!(!text.starts_with('\u{feff}'), "BOM interdit");
		assert!(!text.contains('\r'), "fins de ligne LF attendues");
		assert!(text.ends_with("}\n"));
		assert!(text.contains("\n  \"zeta\": 1,"), "indentation 2 espaces : {}", text);
		let after: Value = serde_json::from_str(&text).unwrap();
		let before: Value = serde_json::from_str(original).unwrap();
		let keys = |v: &Value| v.as_object().unwrap().keys().cloned().collect::<Vec<_>>();
		assert_eq!(keys(&after), keys(&before), "ordre des clés modifié");
		assert_eq!(after["enabled"], Value::Bool(true));
		for k in ["zeta", "name", "nested", "load_order", "alpha", "unknown_key"] {
			assert_eq!(after[k], before[k], "clé {} modifiée", k);
		}
		assert!(text.contains("Café — cœur"), "UTF-8 non échappé attendu : {}", text);

		// Le mod est maintenant vu désactivé/activé correctement après relecture.
		let mods = s.scan();
		assert_eq!(get(&mods, "m").status, Status::Charge(1));

		set_enabled(&s.root, "m", false).unwrap();
		let mods = s.scan();
		assert_eq!(get(&mods, "m").status, Status::Desactive);
		assert!(!get(&mods, "m").enabled);

		// Clé "enabled" absente : ajoutée à la fin, autres clés et ordre préservés.
		let dir2 = s.moddir("nouveau", "{\"name\": \"X\", \"load_order\": 3}");
		set_enabled(&s.root, "nouveau", false).unwrap();
		let text2 = fs::read_to_string(dir2.join("mod.json")).unwrap();
		assert_eq!(text2, "{\n  \"name\": \"X\",\n  \"load_order\": 3,\n  \"enabled\": false\n}\n");
		// Aucun fichier temporaire résiduel.
		let leftovers: Vec<_> = fs::read_dir(&dir2).unwrap().flatten().filter(|e| e.file_name().to_string_lossy().contains(".tmp-")).collect();
		assert!(leftovers.is_empty());
	}

	#[test]
	fn set_enabled_rejects_invalid_manifest_and_keeps_file_bytes() {
		let s = Scratch::new("set_enabled_bad");
		let dir = s.moddir("broken", "{ not json");
		let before = fs::read(dir.join("mod.json")).unwrap();
		assert!(set_enabled(&s.root, "broken", true).is_err());
		assert!(set_enabled(&s.root, "inexistant", true).is_err());
		assert!(set_enabled(&s.root, "../evasion", true).is_err());
		assert_eq!(fs::read(dir.join("mod.json")).unwrap(), before);
		assert_eq!(fs::read_dir(&dir).unwrap().count(), 1);
	}

	#[test]
	fn set_load_order_writes_integer_or_float_and_preserves_keys() {
		let s = Scratch::new("set_load_order");
		let original = "{\n  \"name\": \"M\",\n  \"load_order\": 5,\n  \"enabled\": true,\n  \"custom\": {\"k\": \"v\"}\n}\n";
		let dir = s.moddir("m", original);
		let path = dir.join("mod.json");

		set_load_order(&s.root, "m", 10.0).unwrap();
		let text = fs::read_to_string(&path).unwrap();
		assert!(text.contains("\"load_order\": 10,"), "entier attendu : {}", text);
		assert!(!text.contains("10.0"));
		let v: Value = serde_json::from_str(&text).unwrap();
		assert!(v["load_order"].is_i64() || v["load_order"].is_u64());
		assert_eq!(v.as_object().unwrap().keys().cloned().collect::<Vec<_>>(), vec!["name", "load_order", "enabled", "custom"]);
		assert_eq!(v["custom"], serde_json::json!({"k": "v"}));

		set_load_order(&s.root, "m", 2.5).unwrap();
		let text = fs::read_to_string(&path).unwrap();
		assert!(text.contains("\"load_order\": 2.5,"), "décimal attendu : {}", text);
		let mods = s.scan();
		assert_eq!(get(&mods, "m").load_order, 2.5);

		set_load_order(&s.root, "m", -3.0).unwrap();
		let text = fs::read_to_string(&path).unwrap();
		assert!(text.contains("\"load_order\": -3,"), "entier négatif attendu : {}", text);
		assert!(text.ends_with("}\n"));

		// Clé load_order absente : ajoutée à la fin.
		let dir2 = s.moddir("sans_ordre", "{\"name\": \"S\"}");
		set_load_order(&s.root, "sans_ordre", 4.0).unwrap();
		assert_eq!(
			fs::read_to_string(dir2.join("mod.json")).unwrap(),
			"{\n  \"name\": \"S\",\n  \"load_order\": 4\n}\n"
		);

		// Valeurs invalides refusées.
		assert!(set_load_order(&s.root, "m", f64::NAN).is_err());
		assert!(set_load_order(&s.root, "absent", 1.0).is_err());
	}

	#[test]
	fn set_enabled_handles_crlf_and_bom_manifest_is_invalid() {
		// Un mod.json avec CRLF reste lisible ; la réécriture normalise en LF, sans BOM.
		// Un mod.json commençant par un BOM n'est pas un JSON valide (comme côté Godot).
		let s = Scratch::new("crlf");
		let dir = s.moddir("crlf", "{\r\n  \"name\": \"CRLF\",\r\n  \"enabled\": true\r\n}");
		set_enabled(&s.root, "crlf", false).unwrap();
		let text = fs::read_to_string(dir.join("mod.json")).unwrap();
		assert!(!text.contains('\r'));
		assert_eq!(text, "{\n  \"name\": \"CRLF\",\n  \"enabled\": false\n}\n");

		let dir2 = s.root.join("mods").join("bom");
		fs::create_dir_all(&dir2).unwrap();
		let mut bytes = vec![0xEF, 0xBB, 0xBF];
		bytes.extend_from_slice(b"{\"name\": \"BOM\", \"enabled\": true}");
		fs::write(dir2.join("mod.json"), &bytes).unwrap();
		let mods = s.scan();
		assert!(!get(&mods, "bom").valid, "BOM non géré par le loader : manifeste invalide");
	}
}
