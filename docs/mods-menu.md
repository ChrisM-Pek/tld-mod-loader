# Menu Mods natif et pages de réglages des mods — documentation technique

> Fonctionnalité de **TLD Vibe-Loader 0.2.0** (`loader/mod_loader.gd`, 1 002 lignes) pour *The Long
> Drive* (Godot 4.8, PCK de jeu `2026/12/25`). Le loader ajoute lui-même au menu du jeu un bouton
> **« Mods »** (menu principal et menu pause) qui ouvre une page native listant les mods ayant
> enregistré une page de réglages via `ModLoader.register_mod_page(...)`. Ce document décrit la page
> native, l'API de registre, la page `ModsPage`, l'intégration de Grip Menu 1.1.0, le cycle de vie et
> les limites. Rédigé et vérifié le 28/12/2026 d'après les fichiers réels (`loader/mod_loader.gd`
> 0.2.0, `mods/grip_menu/main.gd` 1.1.0, `mods/grip_menu/mod.json`) et le script du menu du jeu
> (`E:\godot\work\game-src\addons\alapok_menu\menu.gd`, renvois `addons/alapok_menu/menu.gd:ligne`
> relatifs à `res://`). Le rapport de test en jeu est `docs/mods-menu-test.md` (28/12/2026 : 4 runs, 173/173 vérifications PASS, 0 FAIL, plus la sanity finale).

---

## 1. Vue d'ensemble

Le loader 0.2.0 installe, dans le menu du jeu (autoload `Menu`, `/root/Menu`), une **page native
« Mods »** (id `"mods"`, titre `"Mods"`, ordre `20`) présente dans le **menu principal** et dans le
**menu pause**. Cette page liste les mods chargés qui ont enregistré une page de réglages et ouvre la
page du mod choisi.

### 1.1 Pourquoi une page native

- **Toujours présente** dès que le jeu est lancé via TLD Vibe-Loader : aucun mod n'est nécessaire pour
  que le bouton « Mods » existe.
- **Aucune dépendance à un mod** : le loader construit la page avec des `Control` standard et les
  variations de thème du jeu (`MenuHeading`, `MenuHint`), sans référencer de script du jeu.
- **Point d'entrée unique** pour les réglages des mods : un mod n'ajoute pas son propre bouton au menu
  pause, il enregistre une page auprès du loader (API `register_mod_page`).

### 1.2 Ce que la page native n'est pas

La page « Mods » **n'est pas un mod** :

| Où | Ce que l'on voit |
|---|---|
| `ModLoader.get_mods()` / `ModLoader.get_mod_count()` | Inchangés : seuls les mods chargés depuis `user://mods` y figurent (`_mods`, `_mods_by_id`). Le registre des pages est un état distinct (`_mod_pages`). |
| `mod_loader.log` | Le résumé final `%d mod(s) chargé(s) sur %d dossier(s)` compte toujours les seuls mods chargés ; l'installation de la page native et les enregistrements de pages ont leurs propres lignes (voir § 2.2 et § 3.3). |
| `%APPDATA%\TLD\mods\` | Aucun dossier créé. |
| Manager (TLD Vibe-Loader Manager) | La liste des mods est celle de `<racine>\mods` : la page native n'y apparaît pas. |

### 1.3 Ce que voit le joueur

- Un bouton **« Mods »** dans le menu principal et dans le menu pause (et en jeu via **Échap**). Les
  entrées du jeu sont `Start` / `Resume` (ordre `-100`), `Maps` (`-90`), `Settings` (`10`),
  `Mods` (`20`), `Credits` (`70`, menu principal seulement), `Developer tools` (`80`) : **Mods**
  se place juste après **Settings**, avant **Credits** et **Developer tools**
  (`addons/alapok_menu/menu.gd:201-213,543`).
- La page liste les mods avec réglages : un bouton par page (`Entry_<safe>`, texte = titre, infobulle =
  description) suivi d'une ligne d'information « <nom du mod> v<version> — <description> », et un
  compteur « X mod(s) avec réglages sur Y chargé(s) ».
- Sans aucun mod avec page : le message « Aucun mod avec des réglages pour le moment. » et une phrase
  indiquant comment en ajouter.
- Un clic sur une entrée ouvre la page du mod **dans la page Mods** (titre + bouton **« ← Retour »**).
  `Menu.current_page()` reste `"mods"` : c'est un changement de vue interne à `ModsPage`.

---

## 2. Implémentation côté loader

### 2.1 Constantes, signal et état (`loader/mod_loader.gd:27-47`)

| Élément | Ligne | Valeur / rôle |
|---|---|---|
| `signal mod_pages_changed()` | 28 | Émis quand une page est enregistrée, remplacée ou retirée. |
| `const LOADER_VERSION` | 30 | `"0.2.0"`. |
| `const MODS_MENU_ID` | 34 | `"mods"` : id de la page dans le menu du jeu. |
| `const MODS_MENU_TITLE` | 35 | `"Mods"` : texte du bouton. |
| `const MODS_MENU_ORDER` | 36 | `20` : ordre d'affichage dans le menu. |
| `var _mod_pages: Dictionary` | 45 | Registre interne `mod_id → {mod_id, title, description, order, builder}`. |

### 2.2 Installation de la page native : `_ready()` et `_install_mods_menu()` (`mod_loader.gd:61-72,237-254`)

`ModLoader._ready()` s'exécute après le `_ready()` des scripts d'entrée des mods (enfants du nœud
`ModLoader`) mais **avant** le `_ready()` des autoloads du jeu : `/root/Menu` est déjà dans l'arbre
(`_enter_tree` fait) mais n'a pas encore exécuté son `_ready()`. `ModLoader._ready()` :

1. appelle `_install_mods_menu()` ;
2. journalise le résumé `%d mod(s) chargé(s) sur %d dossier(s)` ;
3. ferme le journal (`flush` puis `close`) ;
4. émet `mods_loaded.emit(get_mods())`.

`_install_mods_menu()` :

1. `get_node_or_null("/root/Menu")` — s'il est `null`, journalise en INFO
   `Autoload Menu introuvable : bouton Mods natif non installé` et s'arrête ;
2. si le nœud n'a pas de méthode `add_page`, journalise en WARN `Menu du jeu : méthode add_page()
   introuvable — page native « Mods » non installée` et s'arrête ;
3. calcule le masque de menus `both` : `3` par défaut ; si le script du menu est un `Script`, lit
   `get_script_constant_map()` et, si les constantes `IN_GAME` et `IN_MAIN` existent,
   `both = int(IN_GAME) | int(IN_MAIN)`. Dans le jeu : `IN_GAME = 1`, `IN_MAIN = 2`
   (`menu.gd:45-46`), `BOTH = 3` (`menu.gd:51`), donc `both = 3` = menu principal **et** menu pause ;
4. appelle `menu.call("add_page", "mods", "Mods", Callable(self, "_build_mods_page"), 20, both)`
   (`menu.gd:499-500` : `add_page(id, text, builder, order, menus)` ajoute l'entrée `{id, text,
   order, page = builder, menus}`) ;
5. journalise en INFO `Menu du jeu : page native « Mods » ajoutée (id 'mods', ordre 20, menu
   principal + pause)`.

Le loader ne référence **aucun script du jeu** : il interroge `/root/Menu` par nom, vérifie
`has_method("add_page")`, lit les constantes par leur nom sous forme de chaînes et appelle
`add_page` via `call`. `_build_mods_page()` (`mod_loader.gd:257-258`) retourne
`ModsPage.new(self)` : une instance de la classe interne `ModsPage` (§ 4), qui n'utilise que des
`Control` standard et les variations de thème `MenuHeading` / `MenuHint` du thème du menu.

**Sans `/root/Menu`** (projets Godot de test, mock du loader) : rien n'est ajouté, une seule ligne
INFO est écrite dans le journal ; l'API de registre (`register_mod_page`, etc.) reste pleinement
fonctionnelle — c'est elle que les tests unitaires exercent.

---

## 3. API de registre des pages

### 3.1 Signatures publiques

```gdscript
func register_mod_page(mod_id: String, title: String, builder: Callable, options: Dictionary = {}) -> bool
func unregister_mod_page(mod_id: String) -> bool
func has_mod_page(mod_id: String) -> bool
func get_mod_pages() -> Array
signal mod_pages_changed()
```

Exemple d'utilisation par un mod :

```gdscript
ModLoader.register_mod_page("mon_mod", "Mon mod", Callable(self, "_build_page"), {
	"order": 50,
	"description": "Réglages de mon mod.",
})

func _build_page() -> Control:
	var box := VBoxContainer.new()
	# ... contrôles du jeu (SettingRow, etc.) ou contrôles Godot standard ...
	return box
```

### 3.2 `register_mod_page()` — validation et règles (`mod_loader.gd:113-164`)

L'identifiant est d'abord normalisé par `strip_edges()` (espaces de début et de fin retirés).

| Vérification / étape | Comportement |
|---|---|
| `mod_id` vide après `strip_edges()` | `false` ; WARN `Menu Mods : register_mod_page() refusé — identifiant de mod vide`. |
| `mod_id` inconnu ou non chargé (`not _mods_by_id.has(id)`) | `false` ; WARN `Mod '<id>' : register_mod_page() refusé — mod inconnu ou non chargé`. Seuls les mods chargés depuis `user://mods` peuvent enregistrer une page (id = nom du dossier du mod = id de `get_mods()`). |
| `builder` invalide (`not builder.is_valid()`, ex. `Callable()` vide ou objet libéré) | `false` ; WARN `Mod '<id>' : register_mod_page() refusé — builder invalide`. |
| `title` | `strip_edges()` ; s'il est vide → `name` du manifeste (nettoyé), et s'il est encore vide → `mod_id`. |
| `options` | Doit être un `Dictionary` (paramètre typé ; `{}` par défaut). Clés lues : `description`, `order`. Les autres clés sont ignorées. |
| `options["description"]` | Absent ou `null` → `description` du manifeste (`""` si absente). Chaîne → utilisée telle quelle (même vide). Autre type → WARN `Mod '<id>' : page de réglages, 'description' doit être une chaîne (reçue <type>) — description du manifeste utilisée` et `description` du manifeste retenue. |
| `options["order"]` | Défaut `50.0`. `int` ou `float` → `float(v)`. Chaîne numérique (`is_valid_float()` après `strip_edges()`) → convertie en nombre avec un WARN `Mod '<id>' : page de réglages, 'order' fourni en chaîne ('<s>') converti en nombre`. Chaîne non numérique ou tout autre type → WARN `... 'order' doit être un nombre (reçu <type>) — 50 utilisé` et `50` retenu. |
| Enregistrement | `_mod_pages[id] = {mod_id, title, description, order (float), builder}`. **Une seule page par mod** : un nouvel enregistrement du même id remplace entièrement l'ancien (titre, description, ordre, builder). |
| Succès | INFO `Mod '<id>' : page de réglages '<titre>' enregistrée pour le menu Mods` ; émet `mod_pages_changed` ; retourne `true`. |

`register_mod_page()` peut être appelé dès le `_ready()` du script d'entrée du mod (les mods sont
déjà tous enregistrés dans `_mods_by_id` par `_load_all()` pendant `ModLoader._init()`), ou plus tard
(après quelques frames, sur action du joueur…). Il fonctionne aussi sans `/root/Menu` : le registre
est indépendant du menu.

### 3.3 `unregister_mod_page()`, `has_mod_page()` et signal (`mod_loader.gd:167-178`)

- `unregister_mod_page(mod_id)` : normalise l'id par `strip_edges()` ; si aucune page n'est
  enregistrée pour cet id → `false` (silencieux, pas de journal ni de signal) ; sinon retire l'entrée,
  journalise en INFO `Mod '<id>' : page de réglages retirée du menu Mods`, émet
  `mod_pages_changed` et retourne `true`.
- `has_mod_page(mod_id)` : `_mod_pages.has(mod_id.strip_edges())`.
- `mod_pages_changed` est émis après chaque enregistrement (y compris remplacement) et chaque retrait
  réussi. La page `ModsPage` s'y abonne pour rafraîchir la liste ou le titre (§ 4.2).

### 3.4 `get_mod_pages()` — contenu et tri (`mod_loader.gd:181-202,224-234`)

Retourne un **tableau de copies** (le `builder` n'y figure pas ; chaque appel reconstruit le
tableau). Chaque élément est un `Dictionary` à six clés :

| Clé | Contenu |
|---|---|
| `mod_id` | Id du mod (chaîne). |
| `title` | Titre de la page (chaîne, déjà nettoyé et jamais vide). |
| `description` | Description (chaîne, `""` possible). |
| `order` | Ordre numérique normalisé : `int` si la valeur est entière, `float` sinon (`_normalize_number`). |
| `mod_name` | `name` du manifeste du mod (`id` s'il est vide). |
| `mod_version` | `version` du manifeste du mod (`"0.0.0"` si vide ou absente). |

Tri (`_compare_mod_pages`) : `order` croissant, puis `title` insensible à la casse
(`to_lower()`), puis `mod_id`. C'est l'ordre d'affichage de la liste dans la page Mods.

### 3.5 `_get_mod_page()` — accès interne avec builder (`mod_loader.gd:209-221`)

Réservé à la page native `ModsPage` : retourne une copie de l'entrée interne **builder inclus**
(`{mod_id, title, description, order (float), builder}`), ou `{}` si l'id (normalisé) n'a pas de
page. C'est le seul chemin qui expose le `Callable` du builder.

### 3.6 Copies

`get_mod_pages()` et `_get_mod_page()` retournent des copies : modifier le dictionnaire reçu ne
change pas le registre. `register_mod_page` conserve le `Callable` tel quel (il référence l'objet du
mod : si ce dernier est libéré, l'appel au builder échoue et la page affiche l'erreur du § 4.3).

---

## 4. Page `ModsPage` (`loader/mod_loader.gd:775-1002`)

Classe interne `class ModsPage extends VBoxContainer`, instanciée par `_build_mods_page()` avec une
référence au loader (`ModsPage.new(self)`). `size_flags_horizontal` / `vertical` =
`SIZE_EXPAND_FILL`, `process_mode = PROCESS_MODE_ALWAYS` (reste active quand l'arbre est en pause,
menu ouvert). Le menu du jeu crée la page au premier `show_page("mods")`, la met en cache dans
`_pages["mods"]` et la réaffiche ensuite (`menu.gd:425-429`).

### 4.1 Arbre des contrôles et textes (`_init`, `mod_loader.gd:794-864`)

```
ModsPage (VBoxContainer)
├─ ModsListView (VBoxContainer)
│  ├─ ModsIntro (Label, variation MenuHint) — « Choisissez un mod pour ouvrir ses réglages. »
│  ├─ ModListScroll (ScrollContainer, défilement horizontal désactivé, follow_focus = true)
│  │  └─ ModList (VBoxContainer)
│  │     ├─ ModsEmpty (Label, MenuHint) — seulement si aucune page (voir texte ci-dessous)
│  │     ├─ Entry_<safe> (Button) — texte = title, tooltip_text = description, méta &"mod_id" = mod_id
│  │     └─ EntryInfo_<safe> (Label, MenuHint, mouse_filter = IGNORE) — « <mod_name> v<mod_version>[ — <description>] »
│  │     … (une paire Entry_/EntryInfo_ par page, dans l'ordre de get_mod_pages())
│  └─ ModsCount (Label, MenuHint) — « X mod(s) avec réglages sur Y chargé(s) »
└─ ModPageView (VBoxContainer, visible = false en vue liste)
   ├─ ModPageHeader (HBoxContainer)
   │  ├─ BackButton (Button) — « ← Retour »
   │  └─ ModPageTitle (Label, variation MenuHeading, aligné verticalement au centre)
   └─ ModPageHost (VBoxContainer) — Control retourné par le builder, ou ModPageError (Label, MenuHint)
```

| Texte | Valeur exacte |
|---|---|
| Intro (`ModsIntro`) | `Choisissez un mod pour ouvrir ses réglages.` (masqué quand il n'y a aucune page). |
| Message vide (`ModsEmpty`) | `Aucun mod avec des réglages pour le moment.\nLes mods qui ajoutent une page de réglages via ModLoader.register_mod_page() apparaissent ici automatiquement.` |
| Compteur (`ModsCount`) | `%d mod(s) avec réglages sur %d chargé(s)` — nombre de pages, `get_mod_count()`. |
| Bouton retour (`BackButton`) | `← Retour`. |
| Infobulle d'entrée | Description de la page (`tooltip_text` du bouton). |
| Ligne d'info (`EntryInfo_<safe>`) | `<mod_name> v<mod_version>`, suivi de ` — <description>` si la description n'est pas vide. |
| Erreur (`ModPageError`) | `Ce mod n'a pas pu ouvrir sa page de réglages.` |

`<safe>` est l'id du mod passé à `_safe_id()` (`mod_loader.gd:895-905`) : les caractères `.`, `:`,
`@`, `/`, `"`, `%` et les espaces sont remplacés par `_` (les autres, accents compris, sont
conservés). `ModsIntro`, `ModListScroll`, `ModList` et `ModsCount` sont créés une fois dans
`_init()` ; le contenu de `ModList` et de `ModPageHost` est recréé à la demande.

### 4.2 Comportement

- **`_ready()`** (`mod_loader.gd:866-872`) : si le loader a le signal `mod_pages_changed`, connecte
  `_on_pages_changed` (sans doublon), puis appelle `_rebuild_list()`.
- **`_rebuild_list()`** (`mod_loader.gd:916-959`) : vide `ModList` (`_clear_children`), lit
  `_loader.get_mod_pages()`, affiche `ModsIntro` seulement s'il y a des pages. Sans page : ajoute
  `ModsEmpty`. Sinon, pour chaque page dans l'ordre : bouton `Entry_<safe>` (pression →
  `_open_page(mod_id)` lié par `bind`) puis label `EntryInfo_<safe>`. Met à jour `ModsCount`.
- **`on_shown()`** (`mod_loader.gd:874-877`) : appelé par le menu du jeu à chaque affichage de la
  page (`menu.gd:440-441`) → `_show_list()` : la page revient toujours sur la **liste** (vue
  `ModsListView`, `_open_id = ""`).
- **`_open_page(mod_id)`** (`mod_loader.gd:961-991`) : relit l'entrée via `_loader._get_mod_page`
  (si elle a disparu entre-temps → `_rebuild_list()` et retour à la liste). Vide `ModPageHost`,
  appelle le builder **sans argument** (`builder.call()`) :
  - si le résultat est un `Control` : `size_flags` = `SIZE_EXPAND_FILL` sur les deux axes, ajout à
    `ModPageHost`, et si le contrôle définit `on_shown()`, appel de `on_shown()` ;
  - sinon : label `ModPageError` dans `ModPageHost` et WARN
    `Menu Mods : le builder de réglages de '<mod_id>' n'a pas retourné un Control`.

  Puis renseigne `ModPageTitle`, mémorise `_open_id`, masque `ModsListView`, affiche `ModPageView`
  et donne le focus au bouton « ← Retour » (`grab_focus.call_deferred()`). Le builder est donc
  rappelé à **chaque** ouverture : le contrôle du mod est recréé à neuf et libéré au retour à la liste.
- **`_on_back_pressed()`** (`mod_loader.gd:891-893`) : `_show_list(_open_id)` — retour à la liste et
  focus rendu (différé) au bouton `Entry_<safe>` du mod quitté.
- **`_show_list(return_focus_id := "")`** (`mod_loader.gd:993-1002`) : vide `ModPageHost` (donc
  libère le contrôle du mod), `_open_id = ""`, masque `ModPageView`, affiche `ModsListView`,
  reconstruit la liste, puis si `return_focus_id` n'est pas vide, cherche `Entry_<safe>` dans
  `ModList` et lui donne le focus (différé).
- **`_on_pages_changed()`** (`mod_loader.gd:879-889`) :
  - une page de mod est ouverte (`_open_id != ""`) : si l'entrée a été retirée du registre →
    `_show_list()` (retour à la liste) ; sinon seul le titre `ModPageTitle` est rafraîchi (le contenu
    affiché n'est pas reconstruit : un nouveau builder remplace l'ancien pour la prochaine ouverture) ;
  - vue liste (`_open_id == ""`) : `_rebuild_list()` (la liste est à jour même si la page Mods est
    masquée à cet instant, le menu ayant fermé ou changé de page).
- **`_clear_children(node)`** (`mod_loader.gd:907-914`) : `remove_child` puis `queue_free` pour
  chaque enfant — les noms `Entry_<safe>` / `ModsEmpty` sont immédiatement réutilisables après une
  reconstruction.

### 4.3 Erreurs du builder

Un builder qui retourne autre chose qu'un `Control` (y compris `null`, un `Node` non-`Control`, ou
une méthode inexistante : `builder.call()` renvoie alors `null`) n'interrompt pas le jeu : la page
affiche `ModPageError` (« Ce mod n'a pas pu ouvrir sa page de réglages. ») sous l'en-tête (titre +
« ← Retour » restent fonctionnels) et une ligne WARN est écrite dans `mod_loader.log`.

---

## 5. Intégration de Grip Menu 1.1.0

`mods\grip_menu\main.gd` (1.1.0, 973 lignes) enregistre sa page dans le menu Mods natif par
`_register_page()` (`main.gd:504-515`), appelée en fin de `_setup()` (`main.gd:499`) :

```gdscript
const MOD_ID := "grip_menu"
const PAGE_ID := "grip"  # id de repli pour un loader 0.1.0 (page directe du menu pause)
const PAGE_TITLE := "Grip & surfaces"
const PAGE_ORDER := 15
const PAGE_DESCRIPTION := "Grip des surfaces, fermeté du sable, dérive au gaz, véhicules et pneus."

func _register_page() -> void:
	var builder := Callable(self, "_build_page")
	if ModLoader.has_method("register_mod_page"):
		var ok: bool = ModLoader.register_mod_page(MOD_ID, PAGE_TITLE, builder, {
			"order": PAGE_ORDER,
			"description": PAGE_DESCRIPTION,
		})
		if ok:
			return
	Menu.add_page(PAGE_ID, PAGE_TITLE, builder, PAGE_ORDER, Menu.IN_GAME)
```

- **Loader 0.2.0+** : `ModLoader.register_mod_page("grip_menu", "Grip & surfaces", builder, {order =
  15, description = …})` réussit (`grip_menu` est un mod chargé, `load_order: 15`) et la fonction
  retourne aussitôt : aucune entrée directe n'est ajoutée au menu pause. La page est accessible par
  **Mods** → **« Grip & surfaces »** depuis le menu principal comme depuis le menu pause, à l'ordre
  `15` dans la liste (avant les pages d'ordre `50`).
- **Repli loader 0.1.0** (ou si `register_mod_page` est absent ou refuse l'enregistrement) :
  `Menu.add_page("grip", "Grip & surfaces", builder, 15, Menu.IN_GAME)` — page directe du menu pause
  seulement, comportement de la version 1.0.0.
- **Page inchangée** : le builder (`_build_page()`, `main.gd:774-775`) retourne toujours
  `GripPage.new()` (`main.gd:778-973`) : les trois onglets, les 79 réglages, le pied de page
  « Réinitialiser Grip » et la surcharge `mod.pck` sont ceux de la 1.0.0. `GripPage` est simplement
  hébergé dans `ModPageHost` (le hub fournit le titre `ModPageTitle` et le bouton « ← Retour »).
  `GripPage` définit `process_mode = PROCESS_MODE_ALWAYS` et des `size_flags` `EXPAND_FILL`
  (réappliqués par `_open_page`).
- **`mod.json`** : `name` `Grip Menu`, `version` `1.1.0`, `load_order` `15`, `entry` `main.gd`,
  pas de clé `pck` (le `mod.pck` à la racine est monté automatiquement) ; la description mentionne
  l'ouverture depuis le bouton « Mods ».

---

## 6. Cycle de vie et ordre des opérations

1. **`ModLoader._init()`** : journal, analyse de `user://mods`, résolution de l'ordre, montage des
   PCK, instanciation des scripts d'entrée comme enfants de `ModLoader` (pas encore dans l'arbre) et
   appel du crochet `mod_loaded(info)`. À ce stade `_mods` et `_mods_by_id` sont complets, mais le
   nom global `ModLoader` n'existe pas encore.
2. **Entrée dans l'arbre** : `_enter_tree` des autoloads, puis propagation des `_ready()` :
   1. `_ready()` des scripts d'entrée des mods (enfants de `ModLoader`) — le nom global `ModLoader`
      est disponible : un mod peut appeler `register_mod_page()` **dès son `_ready()`** (le registre
      fonctionne avant même l'installation de la page native) ;
   2. `ModLoader._ready()` : `_install_mods_menu()` (ajout de la page native `"mods"` à
      `/root/Menu`, ordre 20, masque `IN_GAME | IN_MAIN`), ligne de résumé, fermeture du journal,
      émission de `mods_loaded` ;
   3. `_ready()` des autoloads du jeu, dont `Menu` (`menu.gd:173`), puis scène principale.
3. **Premier affichage du menu** : le joueur ouvre le menu principal ou le menu pause ; le bouton
   **Mods** est déjà là (entrée ajoutée à `_entries` par `add_page`). Un clic déclenche
   `_on_nav_pressed("mods")` (`menu.gd:927-937`) → `show_page("mods")` (`menu.gd:414-442`) : au
   premier affichage, le menu appelle le builder `Callable(ModLoader, "_build_mods_page")`, met le
   nœud en cache dans `_pages["mods"]`, l'affiche, puis appelle `on_shown()` (`ModsPage` revient sur
   la liste). Recliquer sur **Mods** quand la page est ouverte la referme (`close_page()`) ; la
   rouvrir rappelle `show_page` sur le nœud en cache → `on_shown()` → liste.
4. **Grip Menu** : `_ready()` (`main.gd:415-423`) met `process_mode = ALWAYS`, diffère `_boot()`
   (`main.gd:425-436`) qui attend la présence de `/root/Settings` et `/root/Menu`, puis une frame
   supplémentaire (« laisse les autoloads finir leur `_ready()` »), avant `_setup()` → … →
   `_register_page()`. L'enregistrement a donc lieu environ **2 frames après** le `_ready()` des
   autoloads, bien après `ModLoader._ready()` : le bouton **Mods** existe déjà, la page apparaît
   dans la liste dès que `ModsPage` est construite ou, si elle l'est déjà, dès l'émission de
   `mod_pages_changed` (ou au prochain `on_shown()`).
5. **Lecture dynamique** : `ModsPage` relit toujours le registre à la demande
   (`get_mod_pages()` dans `_rebuild_list()`, `_get_mod_page()` dans `_open_page()`), se rafraîchit
   sur `mod_pages_changed` (liste si la vue liste est active, titre ou retour à la liste si une page
   est ouverte) et à chaque `on_shown()` (`_show_list()` → `_rebuild_list()`). Un mod peut donc
   enregistrer, remplacer ou retirer sa page à tout moment après son chargement.

---

## 7. Limites

- **Une seule page par mod** : réenregistrer le même `mod_id` remplace la page précédente ; le
  loader ne gère ni pages multiples par mod ni sous-pages (le mod gère ses propres onglets, comme
  `GripPage`).
- **Pas de génération automatique d'interface** depuis `Settings.define` : le mod fournit lui-même le
  `Control` de sa page (contrôles du jeu comme `SettingRow`, ou contrôles Godot standard) ; le loader
  ne fait que l'héberger sous un titre et un bouton « ← Retour ».
- **Dépend de l'autoload `Menu` du jeu** (`/root/Menu` avec `add_page`) : sans lui (projets de test),
  seule l'API de registre fonctionne ; aucune page n'est affichée et une ligne INFO le signale.
- **Mods sans page non listés** : un mod chargé qui n'appelle pas `register_mod_page` n'apparaît pas
  dans la page Mods (aucune fiche automatique) ; s'il n'y a aucune page, la liste affiche `ModsEmpty`.
- **Pas de synchronisation multijoueur** : le menu Mods et les réglages des mods sont locaux.
- **Pas de persistance entre deux lancements** : `_mod_pages` est un état mémoire reconstruit à
  chaque démarrage ; chaque mod doit réenregistrer sa page à chaque lancement (la persistance des
  valeurs, elle, incombe au mod — ex. `[grip]` de `settings.cfg` pour Grip Menu).
- **Noms de nœuds** : `Entry_<safe>` / `EntryInfo_<safe>` remplacent `. : @ / " %` et les espaces
  par `_` ; deux ids de mods ne différant que par ces caractères produiraient le même nom de nœud
  (le focus de retour pourrait alors viser la mauvaise entrée). Les identifiants usuels (minuscules,
  chiffres, `_`) ne sont pas concernés.
- **Page ouverte et registre modifié** : remplacer le builder pendant que la page du mod est affichée
  ne reconstruit pas le contenu affiché (seul le titre est rafraîchi) ; le nouveau contenu est pris en
  compte à la prochaine ouverture. Retirer la page ramène à la liste.
- **Focus clavier** : le loader ne gère que le focus du bouton « ← Retour » et, au retour, de l'entrée
  quittée ; la navigation interne de la page du mod est à la charge du mod.
- **Pas de page « gestion des mods »** : la page native ne liste que les pages de réglages ; elle
  n'active/désactive pas les mods et ne change pas leur `load_order` (gestionnaire, `mod.json`).

---

## 8. Références

| Sujet | Fichier | Lignes |
|---|---|---|
| Signaux, constantes, état du registre | `loader/mod_loader.gd` (dépôt) | 27-28, 30-36, 45 |
| `_init()`, `_ready()` (installation de la page native puis résumé et `mods_loaded`) | `loader/mod_loader.gd` | 54-72 |
| `log()`, `get_mods()`, `get_mod()`, `is_mod_loaded()`, `get_mod_count()` | `loader/mod_loader.gd` | 80-110 |
| `register_mod_page()` | `loader/mod_loader.gd` | 113-164 |
| `unregister_mod_page()`, `has_mod_page()` | `loader/mod_loader.gd` | 167-178 |
| `get_mod_pages()` | `loader/mod_loader.gd` | 181-202 |
| `_get_mod_page()`, `_compare_mod_pages()` | `loader/mod_loader.gd` | 209-221, 224-234 |
| `_install_mods_menu()`, `_build_mods_page()` | `loader/mod_loader.gd` | 237-258 |
| Classe `ModsPage` : `_init` (arbre des contrôles), `_ready`, `on_shown`, `_on_pages_changed`, `_on_back_pressed`, `_safe_id`, `_clear_children`, `_rebuild_list`, `_open_page`, `_show_list` | `loader/mod_loader.gd` | 775-1002 (794, 866, 874, 879, 891, 895, 907, 916, 961, 993) |
| Grip Menu : constantes de page, `_ready` / `_boot`, `_register_page()`, `_build_page()`, `GripPage` | `mods/grip_menu/main.gd` (dépôt) | 41-45, 415-436, 504-515, 774-775, 778-973 |
| Manifeste Grip Menu 1.1.0 | `mods/grip_menu/mod.json` | — |
| `IN_GAME`, `IN_MAIN`, `BOTH` | jeu : `addons/alapok_menu/menu.gd` | 45-46, 51 |
| Entrées intégrées du menu (`Settings` 10, `Credits` 70, `Developer tools` 80) | `addons/alapok_menu/menu.gd` | 201-213, 543 |
| `_ready()` de l'autoload `Menu` | `addons/alapok_menu/menu.gd` | 173 |
| `show_page()` : cache du builder (`_pages`), `node.show()`, `on_shown()`, `page_changed` | `addons/alapok_menu/menu.gd` | 414-442 (425-429, 440-441, 442) |
| `add_page()` | `addons/alapok_menu/menu.gd` | 499-500 |
| `_on_nav_pressed()` (ouvre ou referme la page) | `addons/alapok_menu/menu.gd` | 927-937 |
| Mod Grip Menu (analyse, page, réglages) | `docs/grip-menu.md` | — |
| Rapport de test en jeu du menu Mods | `docs/mods-menu-test.md`, `docs/evidence/mods_ev/` | 28/12/2026 : 4 runs, 173/173 checks PASS + sanity |
| Tests unitaires du loader | `docs/loader-tests.md` | — |
| Notes de release | `docs/releases/v0.2.0.md` | — |
