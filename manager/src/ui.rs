//! Interface graphique (egui 0.38 / eframe) du gestionnaire TLD Vibe-Loader.

use crate::game::{self, GameDetection, LoaderStatus};
use crate::mods::{self, IfEnabled, ModEntry, Status};
use eframe::egui::{
	self, Align, Color32, FontFamily, FontId, Layout, RichText, Stroke, TextStyle,
};
use std::path::{Path, PathBuf};
use std::process::Child;
use std::sync::Arc;
use std::time::Duration;

const WINDOW_TITLE: &str = "TLD Vibe-Loader Manager";

const COL_OK: Color32 = Color32::from_rgb(112, 216, 134);
const COL_WARN: Color32 = Color32::from_rgb(246, 172, 82);
const COL_ERR: Color32 = Color32::from_rgb(246, 108, 108);
const COL_MUTED: Color32 = Color32::from_rgb(152, 158, 172);
const COL_TEXT: Color32 = Color32::from_rgb(226, 230, 238);

const BG_PANEL: Color32 = Color32::from_rgb(26, 28, 33);
const BG_CENTRAL: Color32 = Color32::from_rgb(19, 20, 24);
const BG_LOG: Color32 = Color32::from_rgb(13, 14, 17);

const CARD_CHARGE_FILL: Color32 = Color32::from_rgb(33, 37, 44);
const CARD_CHARGE_STROKE: Color32 = Color32::from_rgb(66, 75, 89);
const CARD_OFF_FILL: Color32 = Color32::from_rgb(29, 30, 34);
const CARD_OFF_STROKE: Color32 = Color32::from_rgb(52, 55, 62);
const CARD_IGNORE_FILL: Color32 = Color32::from_rgb(47, 39, 28);
const CARD_IGNORE_STROKE: Color32 = Color32::from_rgb(156, 108, 54);
const CARD_INVALID_FILL: Color32 = Color32::from_rgb(52, 30, 32);
const CARD_INVALID_STROKE: Color32 = Color32::from_rgb(176, 72, 72);

/// Lance la boucle eframe avec la fenêtre du gestionnaire.
pub fn run(root: PathBuf) -> eframe::Result {
	let options = eframe::NativeOptions {
		viewport: egui::ViewportBuilder::default()
			.with_title(WINDOW_TITLE)
			.with_inner_size([1040.0, 740.0])
			.with_min_inner_size([780.0, 560.0]),
		..Default::default()
	};
	eframe::run_native(
		WINDOW_TITLE,
		options,
		Box::new(move |cc| {
			configure(&cc.egui_ctx);
			Ok(Box::new(ManagerApp::new(root)))
		}),
	)
}

/// Thème sombre, polices et tailles.
fn configure(ctx: &egui::Context) {
	ctx.set_theme(egui::ThemePreference::Dark);

	// Police système chargée à l'exécution : Segoe UI sur Windows, Noto/DejaVu/Liberation sur Linux
	// (accents é è à ç et ligature œ garantis). Si aucune n'est trouvée, les polices par défaut
	// d'egui (Ubuntu-Light / Hack) sont utilisées.
	let mut fonts = egui::FontDefinitions::default();
	for path in [
		r"C:\Windows\Fonts\segoeui.ttf",
		r"C:\Windows\Fonts\arial.ttf",
		"/usr/share/fonts/noto/NotoSans-Regular.ttf",
		"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
		"/usr/share/fonts/TTF/DejaVuSans.ttf",
		"/usr/share/fonts/dejavu/DejaVuSans.ttf",
		"/usr/share/fonts/liberation/LiberationSans-Regular.ttf",
		"/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
	] {
		if let Ok(bytes) = std::fs::read(path) {
			fonts
				.font_data
				.insert("win_ui".to_owned(), Arc::new(egui::FontData::from_owned(bytes)));
			fonts
				.families
				.entry(egui::FontFamily::Proportional)
				.or_default()
				.insert(0, "win_ui".to_owned());
			fonts
				.families
				.entry(egui::FontFamily::Monospace)
				.or_default()
				.push("win_ui".to_owned());
			break;
		}
	}
	ctx.set_fonts(fonts);

	ctx.all_styles_mut(|style| {
		style.text_styles.insert(
			TextStyle::Heading,
			FontId::new(21.0, FontFamily::Proportional),
		);
		style
			.text_styles
			.insert(TextStyle::Body, FontId::new(14.5, FontFamily::Proportional));
		style
			.text_styles
			.insert(TextStyle::Button, FontId::new(14.5, FontFamily::Proportional));
		style
			.text_styles
			.insert(TextStyle::Small, FontId::new(12.0, FontFamily::Proportional));
		style
			.text_styles
			.insert(TextStyle::Monospace, FontId::new(12.5, FontFamily::Monospace));
		style.spacing.item_spacing = egui::vec2(8.0, 6.0);
		style.spacing.button_padding = egui::vec2(10.0, 5.0);
	});

	let mut visuals = egui::Visuals::dark();
	visuals.panel_fill = BG_PANEL;
	visuals.extreme_bg_color = Color32::from_rgb(15, 16, 19);
	visuals.widgets.noninteractive.bg_stroke = Stroke::new(1.0, Color32::from_rgb(48, 51, 60));
	ctx.set_visuals_of(egui::Theme::Dark, visuals);
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum MsgKind {
	Info,
	Ok,
	Warn,
	Error,
}

enum Action {
	Toggle { id: String, enabled: bool },
	ChangeOrder { id: String, delta: f64 },
	InstallExamples,
}

pub struct ManagerApp {
	root: PathBuf,
	mods: Vec<ModEntry>,
	mods_dir_exists: bool,
	loader: LoaderStatus,
	game: GameDetection,
	steam_exe: Option<PathBuf>,
	game_path_edit: String,
	child: Option<Child>,
	running_pid: Option<u32>,
	install_output: Option<String>,
	log_lines: Vec<String>,
	log_error: Option<String>,
	log_dirty: bool,
	status: String,
	status_kind: MsgKind,
}

impl ManagerApp {
	fn new(root: PathBuf) -> Self {
		let loader = game::loader_status(&root);
		let mut app = Self {
			root,
			mods: Vec::new(),
			mods_dir_exists: false,
			loader,
			game: GameDetection {
				exe: None,
				method: String::new(),
				tried: Vec::new(),
			},
			steam_exe: None,
			game_path_edit: String::new(),
			child: None,
			running_pid: None,
			install_output: None,
			log_lines: Vec::new(),
			log_error: None,
			log_dirty: true,
			status: String::new(),
			status_kind: MsgKind::Info,
		};
		app.rescan();
		let cfg = game::load_config(&app.root);
		app.game_path_edit = cfg
			.game_exe
			.or_else(|| app.game.exe.as_ref().map(|p| p.display().to_string()))
			.unwrap_or_default();
		let charged = app
			.mods
			.iter()
			.filter(|m| matches!(m.status, Status::Charge(_)))
			.count();
		app.set_status(
			format!(
				"Prêt — {} mod(s) analysé(s), {} chargé(s). Dossier : {}",
				app.mods.len(),
				charged,
				app.root.display()
			),
			MsgKind::Info,
		);
		app
	}

	fn set_status(&mut self, msg: impl Into<String>, kind: MsgKind) {
		self.status = msg.into();
		self.status_kind = kind;
	}

	fn rescan(&mut self) {
		self.mods = mods::scan_mods(&self.root);
		self.mods_dir_exists = self.root.join("mods").is_dir();
		self.loader = game::loader_status(&self.root);
		self.game = game::detect_game_exe(&self.root);
		self.steam_exe = game::detect_steam_exe();
		self.log_dirty = true;
	}

	fn reload_log(&mut self) {
		self.log_dirty = false;
		match game::read_log_tail(&self.root, 15) {
			Ok(lines) => {
				self.log_lines = lines;
				self.log_error = None;
			}
			Err(e) => {
				self.log_lines.clear();
				self.log_error = Some(e);
			}
		}
	}

	fn poll_game(&mut self, ctx: &egui::Context) {
		let mut finished: Option<Result<Option<i32>, String>> = None;
		if let Some(child) = self.child.as_mut() {
			match child.try_wait() {
				Ok(Some(status)) => finished = Some(Ok(status.code())),
				Ok(None) => ctx.request_repaint_after(Duration::from_millis(400)),
				Err(e) => finished = Some(Err(e.to_string())),
			}
		}
		if let Some(res) = finished {
			self.child = None;
			self.running_pid = None;
			self.log_dirty = true;
			match res {
				Ok(Some(code)) => {
					self.set_status(format!("Le jeu s'est terminé (code {}).", code), MsgKind::Info)
				}
				Ok(None) => self.set_status("Le jeu s'est terminé.".to_string(), MsgKind::Info),
				Err(e) => self.set_status(
					format!("Surveillance du jeu impossible : {}", e),
					MsgKind::Warn,
				),
			}
		}
	}

	fn apply_action(&mut self, action: Action) {
		match action {
			Action::Toggle { id, enabled } => match mods::set_enabled(&self.root, &id, enabled) {
				Ok(()) => {
					self.rescan();
					let label = self
						.mods
						.iter()
						.find(|m| m.id == id)
						.map(|m| m.status.label())
						.unwrap_or_default();
					self.set_status(
						format!(
							"Mod « {} » {} — mod.json mis à jour, statut : {}.",
							id,
							if enabled { "activé" } else { "désactivé" },
							label
						),
						MsgKind::Ok,
					);
				}
				Err(e) => self.set_status(format!("Échec pour « {} » : {}", id, e), MsgKind::Error),
			},
			Action::ChangeOrder { id, delta } => {
				let Some(cur) = self.mods.iter().find(|m| m.id == id).map(|m| m.load_order) else {
					return;
				};
				let new_value = cur + delta;
				match mods::set_load_order(&self.root, &id, new_value) {
					Ok(()) => {
						self.rescan();
						let label = self
							.mods
							.iter()
							.find(|m| m.id == id)
							.map(|m| m.status.label())
							.unwrap_or_default();
						self.set_status(
							format!(
								"Mod « {} » : ordre de chargement {} → {} — statut : {}.",
								id,
								mods::format_order(cur),
								mods::format_order(new_value),
								label
							),
							MsgKind::Ok,
						);
					}
					Err(e) => {
						self.set_status(format!("Échec pour « {} » : {}", id, e), MsgKind::Error)
					}
				}
			}
			Action::InstallExamples => self.install_examples(),
		}
	}

	fn launch_game(&mut self) {
		let Some(exe) = self.game.exe.clone() else {
			self.set_status(
				if cfg!(windows) {
					"The Long Drive est introuvable : indiquez le chemin de TheLongDrive.exe puis réessayez."
				} else {
					"The Long Drive est introuvable : indiquez le chemin de TheLongDrive.exe (ou du binaire du jeu) puis réessayez."
				},
				MsgKind::Error,
			);
			return;
		};
		if self.child.is_some() {
			return;
		}
		match game::launch_game(&exe) {
			Ok(game::LaunchOutcome::Child(child)) => {
				let pid = child.id();
				self.child = Some(child);
				self.running_pid = Some(pid);
				self.set_status(
					format!("Jeu lancé (PID {}) : {}", pid, exe.display()),
					MsgKind::Ok,
				);
			}
			Ok(game::LaunchOutcome::SteamRequested) => {
				self.set_status(
					format!(
						"Lancement demandé à Steam (steam://rungameid/{}) : le build Windows tourne via Proton.",
						game::STEAM_APP_ID
					),
					MsgKind::Ok,
				);
			}
			Err(e) => self.set_status(e, MsgKind::Error),
		}
	}

	fn launch_steam(&mut self) {
		match game::launch_via_steam() {
			Ok(()) => self.set_status(
				"Lancement demandé à Steam (steam://rungameid/1017180).",
				MsgKind::Ok,
			),
			Err(e) => self.set_status(e, MsgKind::Error),
		}
	}

	fn save_game_path(&mut self) {
		let raw = self.game_path_edit.trim().to_string();
		let cfg = if raw.is_empty() {
			game::ManagerConfig::default()
		} else {
			game::ManagerConfig {
				game_exe: Some(raw.clone()),
			}
		};
		match game::save_config(&self.root, &cfg) {
			Ok(()) => {
				self.rescan();
				if raw.is_empty() {
					self.set_status(
						"Chemin effacé : détection automatique du jeu.".to_string(),
						MsgKind::Info,
					);
				} else if self.game.method.starts_with("chemin configuré") {
					self.set_status(format!("Chemin enregistré et détecté : {}.", raw), MsgKind::Ok);
				} else {
					match &self.game.exe {
						Some(exe) => self.set_status(
							format!(
								"Fichier introuvable : {}. Jeu détecté autrement : {} ({}).",
								raw,
								exe.display(),
								self.game.method
							),
							MsgKind::Warn,
						),
						None => self.set_status(
							format!("Fichier introuvable : {}. Jeu toujours introuvable.", raw),
							MsgKind::Error,
						),
					}
				}
			}
			Err(e) => self.set_status(format!("Échec de l'enregistrement : {}", e), MsgKind::Error),
		}
	}

	fn install_loader(&mut self) {
		self.set_status("Installation du loader en cours…", MsgKind::Info);
		let rep = game::install_loader(&self.root);
		self.install_output = Some(rep.lines.join("\n"));
		self.rescan();
		if rep.ok && self.loader.active {
			let v = self
				.loader
				.version
				.clone()
				.unwrap_or_else(|| "?".to_string());
			self.set_status(format!("Loader installé : actif v{}.", v), MsgKind::Ok);
		} else if rep.ok {
			self.set_status(
				format!(
					"Installation terminée mais le loader reste inactif : {}",
					self.loader.detail
				),
				MsgKind::Warn,
			);
		} else {
			self.set_status(
				"Échec de l'installation du loader (voir la sortie).".to_string(),
				MsgKind::Error,
			);
		}
	}

	fn uninstall_loader(&mut self) {
		let rep = game::uninstall_loader(&self.root, false);
		self.install_output = Some(rep.lines.join("\n"));
		self.rescan();
		if rep.ok {
			self.set_status(
				"Loader désinstallé (mods et logs conservés).".to_string(),
				MsgKind::Ok,
			);
		} else {
			self.set_status(
				"Échec de la désinstallation du loader (voir la sortie).".to_string(),
				MsgKind::Error,
			);
		}
	}

	fn install_examples(&mut self) {
		let rep = game::install_example_mods(&self.root);
		self.install_output = Some(rep.lines.join("\n"));
		self.rescan();
		if rep.ok {
			self.set_status(
				"Mods d'exemple installés : hello_world, hello_menu, demo_override.".to_string(),
				MsgKind::Ok,
			);
		} else {
			self.set_status(
				"Échec de l'installation des mods d'exemple (voir la sortie).".to_string(),
				MsgKind::Error,
			);
		}
	}

	// -----------------------------------------------------------------------
	// Bandeau supérieur
	// -----------------------------------------------------------------------

	fn top_panel(&mut self, ui: &mut egui::Ui) {
		ui.horizontal(|ui| {
			ui.label(
				RichText::new(WINDOW_TITLE)
					.strong()
					.size(21.0)
					.color(Color32::from_rgb(242, 244, 249)),
			);
			ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
				if ui
					.button("Rafraîchir")
					.on_hover_text("Relire les mods, le loader et le jeu depuis le disque")
					.clicked()
				{
					self.rescan();
					let charged = self
						.mods
						.iter()
						.filter(|m| matches!(m.status, Status::Charge(_)))
						.count();
					self.set_status(
						format!(
							"Analyse terminée : {} mod(s), {} chargé(s).",
							self.mods.len(),
							charged
						),
						MsgKind::Info,
					);
				}
				if ui.button("Ouvrir les logs").clicked() {
					let dir = self.root.join("logs");
					match game::open_in_explorer(&dir) {
						Ok(()) => self.set_status(
							format!("Dossier des logs ouvert : {}", dir.display()),
							MsgKind::Info,
						),
						Err(e) => self.set_status(e, MsgKind::Error),
					}
				}
				if ui.button("Ouvrir le dossier des mods").clicked() {
					let dir = self.root.join("mods");
					match game::open_in_explorer(&dir) {
						Ok(()) => self.set_status(
							format!("Dossier des mods ouvert : {}", dir.display()),
							MsgKind::Info,
						),
						Err(e) => self.set_status(e, MsgKind::Error),
					}
				}
			});
		});

		ui.add_space(2.0);
		ui.horizontal_wrapped(|ui| {
			if self.loader.active {
				let v = self
					.loader
					.version
					.clone()
					.unwrap_or_else(|| "?".to_string());
				badge(
					ui,
					&format!("Loader : actif v{}", v),
					COL_OK,
					Color32::from_rgb(23, 48, 32),
				);
			} else {
				badge(
					ui,
					"Loader : inactif",
					COL_WARN,
					Color32::from_rgb(66, 46, 20),
				);
			}
			match &self.game.exe {
				Some(exe) => {
					badge(
						ui,
						&format!("Jeu : {}", short_game_label(exe)),
						COL_OK,
						Color32::from_rgb(23, 48, 32),
					);
				}
				None => {
					badge(
						ui,
						"Jeu : introuvable",
						COL_ERR,
						Color32::from_rgb(66, 30, 32),
					);
				}
			}
			let valid_count = self.mods.iter().filter(|m| m.valid).count();
			let enabled_count = self
				.mods
				.iter()
				.filter(|m| m.valid && m.enabled)
				.count();
			let charged = self
				.mods
				.iter()
				.filter(|m| matches!(m.status, Status::Charge(_)))
				.count();
			let mut counts = format!("{} mods — {} activés", valid_count, enabled_count);
			if charged != enabled_count {
				counts.push_str(&format!(" · {} chargés", charged));
			}
			let invalid = self.mods.len().saturating_sub(valid_count);
			if invalid > 0 {
				counts.push_str(&format!(" · {} invalides", invalid));
			}
			badge(
				ui,
				&counts,
				Color32::from_rgb(214, 221, 234),
				Color32::from_rgb(38, 43, 54),
			);
		});

		ui.add_space(1.0);
		ui.horizontal_wrapped(|ui| {
			ui.label(RichText::new("Dossier :").size(12.0).color(COL_MUTED));
			ui.label(
				RichText::new(self.root.display().to_string())
					.size(12.0)
					.monospace()
					.color(Color32::from_rgb(168, 175, 190)),
			);
		});

		if self.loader.active {
			let embedded_version = game::embedded_loader_version().unwrap_or_else(|| "?".to_string());
			let mut reinstall = false;
			let mut uninstall = false;
			ui.horizontal_wrapped(|ui| {
				ui.label(
					RichText::new(format!("Loader actif (embarqué v{}).", embedded_version))
						.size(12.0)
						.color(COL_MUTED),
				);
				if ui
					.small_button("Réinstaller le loader")
					.on_hover_text(format!(
						"Réécrit mod_loader{sep}mod_loader.gd et vérifie override.cfg",
						sep = std::path::MAIN_SEPARATOR
					))
					.clicked()
				{
					reinstall = true;
				}
				if ui
					.small_button("Désinstaller le loader")
					.on_hover_text(format!(
						"Retire la ligne ModLoader de override.cfg et supprime mod_loader{sep} (conserve mods{sep} et logs{sep})",
						sep = std::path::MAIN_SEPARATOR
					))
					.clicked()
				{
					uninstall = true;
				}
			});
			if reinstall {
				self.install_loader();
			}
			if uninstall {
				self.uninstall_loader();
			}
		}

		// Bandeau d'avertissement si le loader n'est pas actif.
		if !self.loader.active {
			ui.add_space(4.0);
			let detail = self.loader.detail.clone();
			let embedded_version = game::embedded_loader_version().unwrap_or_else(|| "?".to_string());
			let mut run_install = false;
			egui::Frame::new()
				.fill(Color32::from_rgb(56, 41, 22))
				.stroke(Stroke::new(1.0, Color32::from_rgb(172, 116, 50)))
				.corner_radius(6)
				.inner_margin(egui::Margin::same(10))
				.show(ui, |ui| {
					ui.set_width(ui.available_width());
					ui.horizontal_wrapped(|ui| {
						ui.label(RichText::new("Loader inactif").strong().color(COL_WARN));
						ui.label(
							RichText::new(format!(
								"Le loader TLD Vibe-Loader n'est pas actif dans ce dossier ({}). Sans lui, le jeu ne chargera aucun mod.",
								detail
							))
							.color(Color32::from_rgb(246, 226, 196)),
						);
					});
					ui.horizontal_wrapped(|ui| {
						if ui
							.button(RichText::new("Installer le loader").strong())
							.clicked()
						{
							run_install = true;
						}
						ui.label(
							RichText::new(format!(
								"Loader embarqué v{} : écrit {}{sep}mod_loader{sep}mod_loader.gd, crée mods{sep} et logs{sep}, met à jour override.cfg (sauvegarde override.cfg.bak).",
								embedded_version,
								self.root.display(),
								sep = std::path::MAIN_SEPARATOR
							))
							.size(12.0)
							.color(COL_MUTED),
						);
					});
				});
			if run_install {
				self.install_loader();
			}
		}
		// Sortie de la dernière installation (loader ou mods d'exemple).
		if let Some(out) = self.install_output.clone() {
			ui.add_space(4.0);
			let mut hide = false;
			egui::Frame::new()
				.fill(BG_LOG)
				.stroke(Stroke::new(1.0, Color32::from_rgb(55, 60, 70)))
				.corner_radius(6)
				.inner_margin(egui::Margin::same(8))
				.show(ui, |ui| {
					ui.set_width(ui.available_width());
					ui.horizontal(|ui| {
						ui.label(
							RichText::new("Sortie de la dernière installation")
								.strong()
								.size(13.0),
						);
						ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
							if ui.small_button("Masquer").clicked() {
								hide = true;
							}
						});
					});
					egui::ScrollArea::vertical()
						.max_height(120.0)
						.auto_shrink([false, true])
						.show(ui, |ui| {
							for line in out.lines() {
								ui.add(
									egui::Label::new(
										RichText::new(line)
											.monospace()
											.size(12.0)
											.color(Color32::from_rgb(200, 205, 215)),
									)
									.wrap(),
								);
							}
						});
				});
			if hide {
				self.install_output = None;
			}
		}
	}

	// -----------------------------------------------------------------------
	// Liste centrale des mods
	// -----------------------------------------------------------------------

	fn mods_panel(&self, ui: &mut egui::Ui, actions: &mut Vec<Action>) {
		if !self.mods_dir_exists {
			ui.add_space(14.0);
			ui.add(
				egui::Label::new(
					RichText::new("Dossier des mods introuvable")
						.strong()
						.size(18.0)
						.color(COL_WARN),
				)
				.wrap(),
			);
			ui.add_space(4.0);
			ui.add(
				egui::Label::new(
					RichText::new(format!(
						"Le dossier {} n'existe pas encore. Installez le loader (il crée le dossier) ou créez-le, puis placez chaque mod dans son propre sous-dossier :\n    {}{sep}<id du mod>{sep}mod.json   (et éventuellement main.gd, *.pck)\nCliquez ensuite sur « Rafraîchir ».",
						self.root.join("mods").display(),
						self.root.join("mods").display(),
						sep = std::path::MAIN_SEPARATOR
					))
					.size(14.0)
					.color(Color32::from_rgb(202, 208, 220)),
				)
				.wrap(),
			);
			return;
		}
		if self.mods.is_empty() {
			ui.add_space(14.0);
			ui.add(
				egui::Label::new(
					RichText::new("Aucun mod installé")
						.strong()
						.size(18.0)
						.color(COL_TEXT),
				)
				.wrap(),
			);
			ui.add_space(4.0);
			ui.add(
				egui::Label::new(
					RichText::new(format!(
						"Pour ajouter un mod, copiez son dossier dans {} : chaque sous-dossier est un mod (le nom du dossier est son identifiant) et doit contenir un fichier mod.json (name, version, author, description, enabled, load_order, dependencies, pck, entry — toutes les clés sont optionnelles).\nExemple : {}",
						self.root.join("mods").display(),
						self.root.join("mods").join("<id>").join("mod.json").display()
					))
					.size(14.0)
					.color(Color32::from_rgb(202, 208, 220)),
				)
				.wrap(),
			);
			ui.add_space(6.0);
			ui.horizontal_wrapped(|ui| {
				ui.label(
					RichText::new("Les mods d'exemple hello_world, hello_menu et demo_override sont embarqués dans le gestionnaire.")
						.size(12.5)
						.color(COL_MUTED),
				);
				if ui
					.button(RichText::new("Installer les mods d'exemple").strong())
					.on_hover_text("Copie les mods d'exemple embarqués dans le dossier des mods (remplace ceux du même nom)")
					.clicked()
				{
					actions.push(Action::InstallExamples);
				}
			});			return;
		}
		egui::ScrollArea::vertical()
			.auto_shrink([false, false])
			.show(ui, |ui| {
				for m in &self.mods {
					draw_mod_card(ui, m, actions);
					ui.add_space(8.0);
				}
			});
	}

	// -----------------------------------------------------------------------
	// Panneau inférieur : lancement, journal, barre d'état
	// -----------------------------------------------------------------------

	fn bottom_panel(&mut self, ui: &mut egui::Ui) {
		let running = self.child.is_some();
		let exe = self.game.exe.clone();
		let steam = self.steam_exe.is_some();
		let method = self.game.method.clone();

		ui.horizontal_wrapped(|ui| {
			let can_launch = exe.is_some() && !running;
			let text_col = if can_launch {
				Color32::WHITE
			} else {
				Color32::from_rgb(142, 148, 158)
			};
			let launch_btn = egui::Button::new(
				RichText::new("Lancer The Long Drive")
					.strong()
					.size(16.0)
					.color(text_col),
			)
			.fill(if can_launch {
				Color32::from_rgb(38, 128, 70)
			} else {
				Color32::from_rgb(48, 52, 60)
			})
			.stroke(if can_launch {
				Stroke::new(1.0, Color32::from_rgb(74, 176, 110))
			} else {
				Stroke::new(1.0, Color32::from_rgb(70, 74, 84))
			})
			.corner_radius(8)
			.min_size(egui::vec2(270.0, 42.0));
			if ui
				.add_enabled(can_launch, launch_btn)
				.on_hover_text(if cfg!(windows) {
					"Lancer TheLongDrive.exe (dossier courant = dossier du jeu)"
				} else {
					"Lancer The Long Drive (binaire natif directement ; build Windows via Steam/Proton)"
				})
				.clicked()
			{
				self.launch_game();
			}
			if steam {
				if ui
					.add_enabled(
						!running,
						egui::Button::new("Via Steam").min_size(egui::vec2(108.0, 42.0)),
					)
					.on_hover_text("Lancer le jeu via Steam (steam://rungameid/1017180)")
					.clicked()
				{
					self.launch_steam();
				}
			}
			if running {
				ui.spinner();
				ui.label(
					RichText::new(format!(
						"Jeu en cours (PID {})",
						self.running_pid.unwrap_or(0)
					))
					.strong()
					.color(COL_OK),
				);
			}
		});

		match &exe {
			Some(exe_path) => {
				ui.horizontal_wrapped(|ui| {
					ui.label(RichText::new("Jeu détecté :").size(12.5).color(COL_MUTED));
					ui.label(
						RichText::new(exe_path.display().to_string())
							.size(12.5)
							.monospace()
							.color(Color32::from_rgb(184, 191, 205)),
					);
					if !method.is_empty() {
						ui.label(
							RichText::new(format!("(via {})", method))
								.size(12.5)
								.color(COL_MUTED),
						);
					}
				});
			}
			None => {
				ui.add_space(2.0);
				ui.add(
					egui::Label::new(
						RichText::new(if cfg!(windows) {
							"The Long Drive est introuvable. Indiquez le chemin de TheLongDrive.exe (ou enregistrez le dossier du jeu) :"
						} else {
							"The Long Drive est introuvable. Indiquez le chemin de TheLongDrive.exe, du binaire du jeu ou du dossier du jeu :"
						})
						.color(COL_WARN)
						.size(13.0),
					)
					.wrap(),
				);
				ui.horizontal_wrapped(|ui| {
					let edit = egui::TextEdit::singleline(&mut self.game_path_edit)
						.hint_text(if cfg!(windows) {
							r"C:\Program Files (x86)\Steam\steamapps\common\The Long Drive\TheLongDrive.exe"
						} else {
							"/chemin/vers/steamapps/common/The Long Drive/TheLongDrive.exe (ou dossier du jeu)"
						})
						.desired_width(520.0);
					let resp = ui.add(edit);
					let enter =
						resp.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter));
					if ui.button(RichText::new("Enregistrer").strong()).clicked() || enter {
						self.save_game_path();
					}
					if ui
						.button("Effacer")
						.on_hover_text("Effacer le chemin configuré et relancer la détection automatique")
						.clicked()
					{
						self.game_path_edit.clear();
						self.save_game_path();
					}
				});
				ui.label(
					RichText::new(if cfg!(windows) {
						"Config : vibe_manager.json (clé game_exe). Détection automatique : dossier Steam par défaut, registre Steam, bibliothèques Steam (libraryfolders.vdf)."
					} else {
						"Config : vibe_manager.json (clé game_exe). Détection automatique : bibliothèques Steam (libraryfolders.vdf), binaire natif Linux ou TheLongDrive.exe (Proton), préfixe compatdata/1017180, XDG_DATA_HOME/TLD."
					})
					.size(12.0)
					.color(COL_MUTED),
				);
			}
		}

		// Journal du loader (repliable).
		ui.add_space(4.0);
		let log_path = self.root.join("logs").join("mod_loader.log");
		egui::CollapsingHeader::new(
			RichText::new("Journal du loader (mod_loader.log)")
				.strong()
				.size(14.0),
		)
		.default_open(false)
		.show(ui, |ui| {
			let mut reload_now = false;
			ui.horizontal_wrapped(|ui| {
				if ui.small_button("Rafraîchir le journal").clicked() {
					reload_now = true;
				}
				ui.label(
					RichText::new(format!("15 dernières lignes — {}", log_path.display()))
						.size(12.0)
						.color(COL_MUTED),
				);
			});
			if reload_now || self.log_dirty {
				self.reload_log();
			}
			if let Some(err) = self.log_error.clone() {
				ui.add(
					egui::Label::new(
						RichText::new(format!(
							"Journal introuvable ou illisible ({}). Il sera créé au prochain lancement du jeu.",
							err
						))
						.size(12.5)
						.color(COL_MUTED),
					)
					.wrap(),
				);
			} else if self.log_lines.is_empty() {
				ui.label(
					RichText::new("(journal vide)")
						.size(12.0)
						.monospace()
						.color(COL_MUTED),
				);
			} else {
				egui::Frame::new()
					.fill(BG_LOG)
					.corner_radius(5)
					.inner_margin(egui::Margin::same(8))
					.show(ui, |ui| {
						ui.set_width(ui.available_width());
						egui::ScrollArea::vertical()
							.max_height(150.0)
							.auto_shrink([false, true])
							.show(ui, |ui| {
								for line in &self.log_lines {
									ui.add(
										egui::Label::new(
											RichText::new(line.as_str())
												.monospace()
												.size(12.0)
												.color(log_line_color(line)),
										)
										.wrap(),
									);
								}
							});
					});
			}
		});

		// Barre d'état : dernière action.
		ui.add_space(2.0);
		let status_color = match self.status_kind {
			MsgKind::Info => Color32::from_rgb(168, 175, 190),
			MsgKind::Ok => COL_OK,
			MsgKind::Warn => COL_WARN,
			MsgKind::Error => COL_ERR,
		};
		ui.add(
			egui::Label::new(
				RichText::new(self.status.as_str())
					.size(13.0)
					.color(status_color),
			)
			.wrap(),
		);
	}
}

impl eframe::App for ManagerApp {
	fn ui(&mut self, ui: &mut egui::Ui, _frame: &mut eframe::Frame) {
		self.poll_game(ui.ctx());

		let panel_stroke = Stroke::new(1.0, Color32::from_rgb(45, 48, 57));
		let mut actions: Vec<Action> = Vec::new();

		egui::Panel::top("top_panel")
			.frame(
				egui::Frame::new()
					.fill(BG_PANEL)
					.inner_margin(egui::Margin::symmetric(14, 10))
					.stroke(panel_stroke),
			)
			.show(ui, |ui| self.top_panel(ui));

		egui::Panel::bottom("bottom_panel")
			.frame(
				egui::Frame::new()
					.fill(BG_PANEL)
					.inner_margin(egui::Margin::symmetric(14, 10))
					.stroke(panel_stroke),
			)
			.show(ui, |ui| self.bottom_panel(ui));

		egui::CentralPanel::default()
			.frame(
				egui::Frame::new()
					.fill(BG_CENTRAL)
					.inner_margin(egui::Margin::symmetric(14, 10)),
			)
			.show(ui, |ui| self.mods_panel(ui, &mut actions));

		for action in actions {
			self.apply_action(action);
		}
	}
}

// ---------------------------------------------------------------------------
// Éléments de rendu
// ---------------------------------------------------------------------------

fn badge(ui: &mut egui::Ui, text: &str, fg: Color32, bg: Color32) {
	egui::Frame::new()
		.fill(bg)
		.corner_radius(10)
		.inner_margin(egui::Margin::symmetric(9, 3))
		.show(ui, |ui| {
			ui.label(RichText::new(text).size(13.0).strong().color(fg));
		});
}

fn short_game_label(exe: &Path) -> String {
	let file = exe
		.file_name()
		.map(|s| s.to_string_lossy().into_owned())
		.unwrap_or_else(|| exe.display().to_string());
	match exe
		.parent()
		.and_then(|p| p.file_name())
		.map(|s| s.to_string_lossy().into_owned())
	{
		Some(dir) => format!("{}{}{}", dir, std::path::MAIN_SEPARATOR, file),
		None => file,
	}
}

fn log_line_color(line: &str) -> Color32 {
	if line.contains("[ERROR]") {
		COL_ERR
	} else if line.contains("[WARN]") {
		COL_WARN
	} else if line.contains("[INFO]") {
		Color32::from_rgb(150, 157, 170)
	} else {
		Color32::from_rgb(196, 202, 214)
	}
}

fn draw_mod_card(ui: &mut egui::Ui, m: &ModEntry, actions: &mut Vec<Action>) {
	// --- Manifeste absent ou invalide : carte rouge, sans case à cocher ---
	if !m.valid {
		egui::Frame::new()
			.fill(CARD_INVALID_FILL)
			.stroke(Stroke::new(1.2, CARD_INVALID_STROKE))
			.corner_radius(8)
			.inner_margin(egui::Margin::same(12))
			.show(ui, |ui| {
				ui.set_width(ui.available_width());
				ui.horizontal_wrapped(|ui| {
					ui.label(
						RichText::new(&m.id)
							.strong()
							.size(16.5)
							.color(Color32::from_rgb(255, 196, 196)),
					);
					ui.label(
						RichText::new("Manifeste invalide")
							.strong()
							.color(COL_ERR),
					);
				});
				let err = m
					.error
					.clone()
					.unwrap_or_else(|| "mod.json manquant".to_string());
				ui.add(
					egui::Label::new(
						RichText::new(format!("Ignoré : manifeste invalide — {}", err))
							.color(COL_ERR)
							.size(13.5),
					)
					.wrap(),
				);
				ui.add(
					egui::Label::new(
						RichText::new(format!("Dossier : {}", m.dir.display()))
							.size(12.0)
							.color(COL_MUTED),
					)
					.wrap(),
				);
			});
		return;
	}

	// --- Mod valide ---
	let (fill, stroke) = match &m.status {
		Status::Charge(_) => (CARD_CHARGE_FILL, Stroke::new(1.0, CARD_CHARGE_STROKE)),
		Status::Desactive => (CARD_OFF_FILL, Stroke::new(1.0, CARD_OFF_STROKE)),
		Status::Ignore(_) => (CARD_IGNORE_FILL, Stroke::new(1.2, CARD_IGNORE_STROKE)),
	};
	egui::Frame::new()
		.fill(fill)
		.stroke(stroke)
		.corner_radius(8)
		.inner_margin(egui::Margin::same(12))
		.show(ui, |ui| {
			ui.set_width(ui.available_width());

			// Ligne d'en-tête : case Activé, nom, id, version, auteur, contrôle d'ordre.
			ui.horizontal(|ui| {
				let mut checked = m.enabled;
				if ui.checkbox(&mut checked, "Activé").changed() {
					actions.push(Action::Toggle {
						id: m.id.clone(),
						enabled: checked,
					});
				}
				ui.add_space(4.0);
				let name_col = if m.enabled {
					Color32::from_rgb(240, 243, 248)
				} else {
					Color32::from_rgb(168, 173, 184)
				};
				ui.label(
					RichText::new(m.name.as_str())
						.strong()
						.size(16.5)
						.color(name_col),
				);
				ui.label(
					RichText::new(format!("({})", m.id))
						.size(13.0)
						.color(COL_MUTED),
				);
				ui.label(
					RichText::new(format!("v{}", m.version))
						.size(13.0)
						.color(COL_MUTED),
				);
				if !m.author.trim().is_empty() {
					ui.label(
						RichText::new(format!("par {}", m.author))
							.size(13.0)
							.color(COL_MUTED),
					);
				}
				ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
					if ui
						.add(egui::Button::new("+").min_size(egui::vec2(28.0, 22.0)))
						.on_hover_text("Augmenter load_order de 1 (chargé plus tard)")
						.clicked()
					{
						actions.push(Action::ChangeOrder {
							id: m.id.clone(),
							delta: 1.0,
						});
					}
					ui.label(
						RichText::new(mods::format_order(m.load_order))
							.monospace()
							.size(14.0)
							.strong()
							.color(COL_TEXT),
					);
					if ui
						.add(egui::Button::new("−").min_size(egui::vec2(28.0, 22.0)))
						.on_hover_text("Diminuer load_order de 1 (chargé plus tôt)")
						.clicked()
					{
						actions.push(Action::ChangeOrder {
							id: m.id.clone(),
							delta: -1.0,
						});
					}
					ui.label(RichText::new("Ordre :").size(13.0).color(COL_MUTED));
				});
			});

			// Description (retour à la ligne automatique).
			if !m.description.trim().is_empty() {
				ui.add(
					egui::Label::new(
						RichText::new(m.description.as_str())
							.size(13.5)
							.color(Color32::from_rgb(204, 209, 219)),
					)
					.wrap(),
				);
			}

			// Statut coloré + note « si activé ».
			ui.horizontal_wrapped(|ui| match &m.status {
				Status::Charge(n) => {
					ui.label(
						RichText::new(format!("Chargé (#{})", n))
							.strong()
							.size(14.0)
							.color(COL_OK),
					);
				}
				Status::Desactive => {
					ui.label(
						RichText::new("Désactivé")
							.strong()
							.size(14.0)
							.color(COL_MUTED),
					);
					if let Some(note) = &m.if_enabled {
						let (txt, col) = match note {
							IfEnabled::Loaded => (
								"Si activé : serait chargé.".to_string(),
								Color32::from_rgb(170, 178, 194),
							),
							IfEnabled::Ignored(r) => {
								(format!("Si activé : serait ignoré ({}).", r), COL_WARN)
							}
						};
						ui.label(RichText::new(txt).size(12.5).color(col));
					}
				}
				Status::Ignore(reason) => {
					ui.label(
						RichText::new(format!("Ignoré : {}", reason))
							.strong()
							.size(14.0)
							.color(COL_WARN),
					);
				}
			});

			// Détails : entrée, PCK, dépendances.
			let entry_txt = if m.entry.is_empty() {
				"aucune".to_string()
			} else {
				m.entry.clone()
			};
			let pck_txt = if m.pck.is_empty() {
				"aucun".to_string()
			} else if m.pck_auto {
				format!("{} (auto)", m.pck.join(", "))
			} else {
				m.pck.join(", ")
			};
			let mut parts: Vec<String> = vec![
				format!("entrée : {}", entry_txt),
				format!("PCK : {}", pck_txt),
			];
			if !m.dependencies.is_empty() {
				parts.push(format!("dépendances : {}", m.dependencies.join(", ")));
			}
			ui.add(
				egui::Label::new(
					RichText::new(parts.join("   ·   "))
						.size(12.5)
						.color(COL_MUTED),
				)
				.wrap(),
			);

			// Avertissements de lecture tolérante du manifeste.
			for w in &m.warnings {
				ui.add(
					egui::Label::new(
						RichText::new(format!("Avertissement : {}", w))
							.size(12.5)
							.color(COL_WARN),
					)
					.wrap(),
				);
			}
		});
}
