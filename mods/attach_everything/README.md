# Attach Everything

Portage Godot pour **TLD Vibe-Loader** du mod Unity *Mount Anything Everywhere* de Kuri (v2.11).
Le mod permet d'attacher **n'importe quel objet** du jeu à peu près n'importe où : véhicules, murs, sol, plafond, autres objets.
Version actuelle : **1.4.0** (l'objet attaché garde par défaut l'orientation dans laquelle on le tient ; un objet attaché à une voiture n'entre plus en collision avec elle et n'est plus vu par les rayons des roues ; un objet attaché à un ouvrant — porte, coffre, capot, hayon, toit ouvrant, trappe — suit l'ouvrant quand il s'ouvre ou se ferme ; le point d'accroche choisi avec RShift+R ne vaut que pour l'attache en cours ; un objet attaché à un ouvrant suit la voiture de façon fluide à l'écran quand elle roule ; tant qu'un objet est attaché à un véhicule, la collision avec le véhicule, l'exclusion des rayons des roues et le gel sont réaffirmés à chaque tick et l'objet est protégé du système cargo ; depuis la v1.3.4, mains vides, **G** détache l'objet attaché le plus proche du centre de l'écran).

## Ce que fait le mod

Dans le jeu d'origine, seuls quelques objets sont « attachables » : le raklap (palette), le szelveny, les ornements `attachable0x`, le tournevis (`Stuck`) et les objets listés dans `ATTACH_AT_START`.
Attach Everything donne à **chaque autre objet** le composant d'attache du jeu (`Attachable`), réglé comme celui du raklap, avec en plus `flat = false` :

- `rigid = true` : l'objet reste solidaire de la cible, avec sa propre orientation ;
- `sits = true` : l'objet se pose sur la surface visée (et peut basculer en mode « suspendu » selon le point d'accroche) ;
- `flat = false` : le mode de snap par défaut devient **Closest point** (`SNAP_CLOSEST`) : l'objet **garde l'orientation dans laquelle vous le tenez**, et c'est son point le plus proche du rayon de visée qui vient se poser sur la surface visée (le jeu ne réaligne plus l'objet sur la normale de la surface).

Le composant est ajouté dans `make_prop` (script `addons/tld_items/tld_start_items.gd`), le constructeur commun à tous les corps d'objets du monde (chargement de la carte, sauvegardes, butin, objets du menu). Il existe donc dès la création de l'objet, ce qui permet aux sauvegardes de retrouver et restaurer l'attache.
Un second script, `addons/tld_items/tld_attach.gd`, est surchargé uniquement pour que **RShift+R** propose toujours **Flat** en plus de Closest point et Origin, même avec `flat = false`.
Un troisième script, `addons/tld_items/tld_attachable.gd`, est surchargé pour corriger la collision d'un objet attaché avec le véhicule porteur (voir « Correctif v1.2.0 » ci-dessous).

### Correctif v1.2.0 — objet attaché à une voiture (roues)

Depuis la v1.2.0, un objet attaché à une voiture **n'entre plus en collision avec le véhicule** et **n'est plus vu par les rayons des roues** (les raycasts de suspension et de pose du véhicule), même s'il est attaché près d'une roue ou sur une pièce de la voiture (portière, capot, roue…). Avant, la roue prenait l'objet attaché pour le sol : la suspension calculait une compression et un grip aberrants à chaque image, et la voiture s'envolait. L'objet conserve en revanche ses collisions avec **tous les autres objets et le monde** (couche `PROPS` inchangée, masque de collision `0` comme avant) : seul le véhicule porteur l'ignore. Le correctif est dans `tld_attachable.gd` (`_keep_off` / `_touch_again` + helper `_carrier_vehicle`) et s'applique à tous les `Attachable` `sits` (palettes, étagères, objets génériques du mod). Détails : `docs/attach-everything.md`.

### Nouveauté v1.3.0 — attache aux ouvrants (porte, coffre, capot…)

Depuis la v1.3.0, si vous visez une **porte**, un **coffre**, un **capot**, un **hayon**, un **toit ouvrant**, une **trappe à carburant**, un **pare-soleil**… d'un véhicule et appuyez sur **G**, l'objet n'est plus attaché à la caisse du véhicule mais à **l'ouvrant lui-même** (`VehicleOpening`). L'objet **suit alors l'ouvrant quand il s'ouvre et se referme** (il pivote avec la porte, se lève avec le capot, etc.). Le véhicule porteur continue d'ignorer l'objet comme en v1.2.0 (collision et rayons des roues/pose), et l'attache reste sauvegardée : au rechargement, l'objet est rattaché à l'ouvrant par son chemin dans la scène. Détails : `docs/attach-everything.md`.

### Correctif v1.3.2 — suivi fluide des objets attachés aux ouvrants

Depuis la v1.3.2, les objets attachés à une porte, un coffre, un capot ou tout autre **ouvrant** d'un véhicule ne saccadent plus à l'écran quand la voiture roule. Les ouvrants (`VehicleOpening`) sont mis à jour une fois par tick physique (`PHYSICS_INTERPOLATION_MODE_OFF`), alors que la voiture est interpolée à chaque image : l'objet suivait donc l'ouvrant par paliers de 60 Hz. Le script `tld_attachable.gd` recompose désormais la transform d'affichage : transform interpolée du véhicule porteur × transform locale de l'ouvrant (interpolée entre les deux derniers ticks physiques). La physique est inchangée et les cibles `Vehicle` ou corps restent suivies comme avant. Détails : `docs/attach-everything.md`.

### Correctif v1.3.3 — ceinture et bretelles : collisions véhicule / objet attaché

Retour utilisateur : en jeu réel, la voiture pouvait encore « s'envoler » quand un objet était attaché, alors que les tests headless ne reproduisaient pas le problème. Depuis la v1.3.3, **tant qu'un objet est attaché à un véhicule** (directement ou via un ouvrant), le script `tld_attachable.gd` **réaffirme à chaque tick physique** ce qui protège la voiture :

- l'**exception de collision** entre l'objet attaché et le véhicule porteur (et avec le corps du bas `_far` s'il y en a un) ;
- l'**exclusion de l'objet des raycasts de roues/pose** du véhicule (`_ray_exclude`) ;
- le **gel** de l'objet (`freeze = true`, mode cinématique, vitesses nulles).

Si un autre système du jeu (système cargo, parking, sauvegarde de transform…) retire l'exception, enlève le RID de `_ray_exclude` ou dégèle le corps pendant l'attache, l'état correct est rétabli au tick physique suivant au lieu de laisser la roue prendre l'objet pour le sol. En complément, l'attache pose les métas `no_cargo` et `never_parked` sur l'objet (il est ignoré par la détection cargo et par le parking tant qu'il est attaché) ; elles sont retirées au détachement si l'objet ne les avait pas déjà. Détails : `docs/attach-everything.md`.

### Nouveauté v1.3.4 — mains vides, G détache l'objet visé

Depuis la v1.3.4, **les mains vides**, appuyer sur **G** (*Grab / Attach*) **détache l'objet attaché dont la boîte englobante est la plus proche du centre de l'écran** (rayon de visée), dans une portée de 2,8 m et un cône d'environ 15° (0,26 rad) autour du réticule. En cas d'angle équivalent (à 0,01 rad près), l'objet le plus proche le long du rayon l'emporte.

- Ça vaut pour **n'importe quel objet attaché** (voiture, mur, sol, autre objet), même s'il n'est pas exactement sous le réticule ou s'il est masqué par la carrosserie : c'est la boîte de l'objet (maillages visibles + colliders) qui est comparée au rayon, pas un raycast physique.
- **Aucun texte HUD n'est ajouté** et rien ne change pour les interactions : pas d'aim assist, pas d'action `Usable`.
- **G avec un objet en main** attache comme avant (rien ne change pour l'attache).
- **Rien ne se passe** s'il n'y a aucun objet attaché dans la portée et le cône.
- Seul `tld_attach.gd` change par rapport à la v1.3.3 (`DETACH_REACH`, `DETACH_ANGLE`, `_detach_nearest`, `_detach_from_ray`, `_attached_box`, `_box_closest` et la branche « mains vides » de `_unhandled_input`) ; `tld_attachable.gd` et `tld_start_items.gd` sont inchangés.

### Compatibilité v1.4.0 — mise à jour du jeu du 31/12/2026

Le 31/12/2026, le jeu a reçu une mise à jour majeure (plus de 340 scripts modifiés). Les trois scripts
surchargés ont été refusionnés à 3 voies sur les nouvelles sources du jeu : les nouveautés du jeu
sont conservées (`tld_chair.dress`, `hit.part` / `part_seen`, `_in_frame(…, drawn)`,
`PhysicsUtil.let_past`, cibles `VehicleMount` / `VehicleOpening`) en plus des correctifs du mod
(v1.2.0 à v1.3.4). PCK recompilé, validé en test isolé (0 erreur, chargement terminé).

## Utilisation

1. Ramassez un objet (n'importe lequel).
2. Visez la surface ou l'objet cible, puis appuyez sur **G** (*Grab / Attach*) : l'objet est lâché et s'attache à l'endroit visé.
   Par défaut (**Closest point**), l'objet **garde l'orientation dans laquelle vous le tenez** : son point le plus proche du rayon vient se poser sur la surface visée.
3. **RShift+R** (*Snap point*) fait défiler le point d'accroche : **Closest point** → **Origin** → **Flat** (puis retour à Closest point).
   - *Closest point* (défaut) : l'objet garde l'orientation tenue ; son point le plus proche du rayon de visée est posé sur la surface visée ;
   - *Origin* : l'objet garde aussi l'orientation tenue ; c'est l'origine de l'objet qui est posée sur la surface ;
   - *Flat* : l'objet est **réaligné sur la surface** (son axe « haut » suit la normale de la surface) et posé à plat contre elle.
   - **v1.3.1** : pour les objets génériques (`flat = false`), ce choix ne vaut **que pour l'attache en cours** ; après l'appui sur **G**, le mode revient automatiquement à **Closest point** (l'attache suivante garde de nouveau la pose tenue). Les palettes `flat = true` (raklap) gardent leur comportement d'origine : le mode choisi reste actif jusqu'au prochain RShift+R.
4. **R** (*Reload*) pendant que vous tenez un objet attachable : active/coupe sa collision. Pratique pour viser à travers l'objet ou le traverser.
5. Pour détacher, reprenez l'objet ou utilisez le comportement habituel du jeu (comme pour le raklap). **v1.3.4** : mains vides, **G** détache aussi l'objet attaché le plus proche du centre de l'écran (voir « Nouveauté v1.3.4 »). Les commandes affichées à l'écran pendant que vous tenez l'objet rappellent G, RShift+R et R.

L'attache est **sauvegardée et restaurée** automatiquement avec la partie, comme pour le raklap : au rechargement, l'objet réapparaît attaché à la même cible, au même endroit et avec la même orientation.

## Ce qui est modifié

- Le PCK `mod.pck` surcharge trois scripts du jeu (versions compilées `.gdc` + `.gd.remap`) :
  - `res://addons/tld_items/tld_start_items.gd` : dans `make_prop`, juste avant `return body`, un bloc ajoute un nœud `Attachable` (`rigid = true`, `sits = true`, `flat = false`) à tout corps d'objet qui n'en a pas déjà un ;
  - `res://addons/tld_items/tld_attach.gd` : une seule ligne change dans `_switch` : le cycle du point d'accroche passe désormais toujours par **Flat** (`s = ATTACHABLE.SNAP_FLAT` au lieu de `SNAP_FLAT if f else SNAP_CLOSEST`). Avec `flat = false`, les modes défilent **Closest point → Origin → Flat → Closest point** ; sans ce correctif, Flat aurait été inatteignable pour les objets du mod. Les objets d'origine avec `flat = true` (raklap, szelveny) défilent Flat → Closest point → Origin comme avant. Depuis la v1.3.0, `_unhandled_input` (touche **G**) détermine l'ancre avec le nouveau helper `_opening_of` : si le rayon touche un `VehicleOpening` monté du véhicule (au même point d'impact, à 0,5 m près le long du rayon), l'objet est attaché à l'ouvrant au lieu du véhicule. Depuis la v1.3.1, `_unhandled_input` appelle `_reset_snap(att)` après chaque attache : pour un `Attachable` `flat = false`, `_snap[false]` revient à `SNAP_CLOSEST` (le mode RShift+R ne vaut que pour l'attache en cours) ; les objets `flat = true` gardent leur `_snap[true]`. Depuis la v1.3.4, `_unhandled_input` (touche **G**, mains vides) appelle `_detach_nearest()` → `_detach_from_ray()` : parcourt le groupe `tld_attachable`, prend la boîte englobante monde de chaque objet attaché (`_attached_box` : maillages visibles + `CollisionShape3D`), calcule le point de la boîte le plus proche du rayon de visée (`_box_closest`, projections alternées) et détache (`detach()`) l'objet d'angle minimal dans la portée `DETACH_REACH = 2.8` et le cône `DETACH_ANGLE = 0.26` rad.
  - `res://addons/tld_items/tld_attachable.gd` : copie du script vanilla avec les correctifs v1.2.0 et v1.3.0 — le helper `_carrier_vehicle` remonte la cible jusqu'au `Vehicle` ancêtre ; `_keep_off` ajoute alors le RID du corps attaché au tableau `_ray_exclude` du véhicule (rayons des roues et de pose) et ajoute une exception de collision avec le véhicule lui-même si la cible est l'une de ses pièces ; `_touch_again` retire les deux (détachement, changement de lien). Depuis la v1.3.0, `attach_to` accepte aussi un `VehicleOpening` comme cible (non physique) : `_keep_off_anchor` (appelé dans `_attach` et `_physics_process`) applique le même traitement au véhicule porteur, et `_detach` / `_touch_again` / `_touch_again_later` acceptent une cible `Node` quelconque. Depuis la v1.3.2, `_process` passe par `_render_target_xf()` : pour une cible non interpolée par le moteur (ouvrant), la transform d'affichage est recomposée à partir de la transform interpolée du véhicule porteur et de la transform locale de l'ouvrant (interpolée entre les deux derniers ticks physiques par `_anchor_track()`, appelé dans `_physics_process` pour les corps `rigid`). Depuis la v1.3.3, `_keep_off_tick()` (appelé en tête de la branche `rigid` de `_physics_process`) réaffirme à chaque tick l'exception de collision avec le véhicule porteur, le RID dans `_ray_exclude` et le gel de l'objet (helper `_ignore_vehicle`) ; `_attach` pose `no_cargo` et `never_parked` (état mémorisé dans `_had_no_cargo` / `_had_never_parked`) et `_detach` les retire si elles n'existaient pas avant. Le reste du script est identique à l'original.
- Rien d'autre n'est changé dans ces scripts ni dans le jeu.

## Ce qui est exclu / laissé tel quel

- **Objets ayant déjà leur propre Attachable** : raklap, szelveny (en plus : `flat = false`), ornements `attachable0x`, tournevis (nœud `Stuck`), objets de `ATTACH_AT_START` (Doggyandi, Kolbasz_1, wunderturd2, Wunderbaum, wunderLongikorn, wundergk). Le portage vérifie l'absence d'un nœud `Attachable`, l'absence de tout enfant dans le groupe `tld_attachable` ou portant le script `tld_attachable.gd`, et n'agit pas sur les noms de `ATTACH_AT_START`. Leurs réglages natifs ne changent pas (les ornements `attachable0x` et les objets `ATTACH_AT_START` gardent `flat = true`, et `sits = false` pour les ornements).
- **Véhicules et remorques** : ce ne sont pas des objets et ils ne passent pas par `make_prop` ; ils ne reçoivent donc pas d'Attachable. C'est l'équivalent des objets dont le nom contient « utanfuto » (remorques), explicitement ignorés par le mod Unity.

## Sauvegarde

Le nœud `Attachable` s'enregistre dans le groupe `saveable` (voir `tld_attachable.gd`, `save_data`/`load_data`). Comme il est créé dans `make_prop`, il existe déjà quand le jeu applique les données sauvegardées des enfants du corps : l'attache survit donc à la sauvegarde/au chargement. Les sauvegardes créées sans le mod restent valides ; retirer le mod laisse simplement les objets non attachés redevenir normaux (les données d'attache orphelines sont ignorées).

## Compatibilité

- **Version de jeu** : surcharge calée sur la mise à jour du jeu du **31/12/2026** (branche beta
  `new-test`) ; une mise à jour ultérieure peut la rendre obsolète.
- **Load order 20** : le mod surcharge `tld_start_items.gd`, `tld_attach.gd` et `tld_attachable.gd` via un PCK. Tout autre mod qui surcharge l'un de ces scripts entre en conflit : selon l'ordre de chargement, c'est l'une ou l'autre version qui s'applique. Évitez de cumuler deux mods qui patchent ces fichiers.
- Le mod ne touche ni aux réglages, ni aux autres mods, ni aux sauvegardes.
- Comportement physique (objets très lourds, gros objets, collisions) à valider en jeu : le mod réutilise le système d'attache natif, sans code de physique propre.

## Origine

Idée et réalisation d'origine : **Kuri**, mod Unity *Mount Anything Everywhere* (ID `MountAnythingEverywhere`, v2.11, assembly `Kuri_AttachEverything.dll`), qui ajoutait un composant `mountEverythere` à chaque objet et copiait l'`attachablescript` du `graklap` (la palette).
Ce dépôt en est le portage Godot pour The Long Drive 4.8 et TLD Vibe-Loader. Détails techniques : `tld-mod-loader/docs/attach-everything.md`.

## Reconstruire le PCK

Depuis la racine de `tld-mod-loader` (PowerShell 5.1) :

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\pack_mod.ps1 -Src mods\attach_everything\src -Out mods\attach_everything\mod.pck
```

Le script compile chaque script `src\addons\tld_items\*.gd` (`tld_start_items.gd`, `tld_attach.gd` et `tld_attachable.gd`) en `.gdc` (bytecode 4.8.0), écrit les `.gd.remap` et empaquette le tout dans `mod.pck`.

## Historique

- **1.4.0 (01/01/2027)** — compatible avec la mise à jour du jeu du 31/12/2026 : `tld_start_items.gd`,
  `tld_attach.gd` et `tld_attachable.gd` refusionnés sur les nouvelles sources du jeu, PCK
  recompilé, validé en test isolé (0 erreur, chargement terminé).
- **1.3.4 (28/12/2026)** — mains vides, G détache l'objet attaché le plus proche du centre de l'écran.
- **1.3.3, 1.3.2, 1.3.1, 1.3.0, 1.2.0** — correctifs et nouveautés décrits ci-dessus.