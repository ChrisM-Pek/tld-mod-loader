# Attach Everything

Portage Godot pour **TLD Vibe-Loader** du mod Unity *Mount Anything Everywhere* de Kuri (v2.11).
Le mod permet d'attacher **n'importe quel objet** du jeu à peu près n'importe où : véhicules, murs, sol, plafond, autres objets.
Version actuelle : **1.2.0** (l'objet attaché garde par défaut l'orientation dans laquelle on le tient ; un objet attaché à une voiture n'entre plus en collision avec elle et n'est plus vu par les rayons des roues).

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

## Utilisation

1. Ramassez un objet (n'importe lequel).
2. Visez la surface ou l'objet cible, puis appuyez sur **G** (*Grab / Attach*) : l'objet est lâché et s'attache à l'endroit visé.
   Par défaut (**Closest point**), l'objet **garde l'orientation dans laquelle vous le tenez** : son point le plus proche du rayon vient se poser sur la surface visée.
3. **RShift+R** (*Snap point*) fait défiler le point d'accroche : **Closest point** → **Origin** → **Flat** (puis retour à Closest point).
   - *Closest point* (défaut) : l'objet garde l'orientation tenue ; son point le plus proche du rayon de visée est posé sur la surface visée ;
   - *Origin* : l'objet garde aussi l'orientation tenue ; c'est l'origine de l'objet qui est posée sur la surface ;
   - *Flat* : l'objet est **réaligné sur la surface** (son axe « haut » suit la normale de la surface) et posé à plat contre elle.
4. **R** (*Reload*) pendant que vous tenez un objet attachable : active/coupe sa collision. Pratique pour viser à travers l'objet ou le traverser.
5. Pour détacher, reprenez l'objet ou utilisez le comportement habituel du jeu (comme pour le raklap). Les commandes affichées à l'écran pendant que vous tenez l'objet rappellent G, RShift+R et R.

L'attache est **sauvegardée et restaurée** automatiquement avec la partie, comme pour le raklap : au rechargement, l'objet réapparaît attaché à la même cible, au même endroit et avec la même orientation.

## Ce qui est modifié

- Le PCK `mod.pck` surcharge trois scripts du jeu (versions compilées `.gdc` + `.gd.remap`) :
  - `res://addons/tld_items/tld_start_items.gd` : dans `make_prop`, juste avant `return body`, un bloc ajoute un nœud `Attachable` (`rigid = true`, `sits = true`, `flat = false`) à tout corps d'objet qui n'en a pas déjà un ;
  - `res://addons/tld_items/tld_attach.gd` : une seule ligne change dans `_switch` : le cycle du point d'accroche passe désormais toujours par **Flat** (`s = ATTACHABLE.SNAP_FLAT` au lieu de `SNAP_FLAT if f else SNAP_CLOSEST`). Avec `flat = false`, les modes défilent **Closest point → Origin → Flat → Closest point** ; sans ce correctif, Flat aurait été inatteignable pour les objets du mod. Les objets d'origine avec `flat = true` (raklap, szelveny) défilent Flat → Closest point → Origin comme avant.
  - `res://addons/tld_items/tld_attachable.gd` : copie du script vanilla avec un seul correctif (v1.2.0) — le helper `_carrier_vehicle` remonte la cible jusqu'au `Vehicle` ancêtre ; `_keep_off` ajoute alors le RID du corps attaché au tableau `_ray_exclude` du véhicule (rayons des roues et de pose) et ajoute une exception de collision avec le véhicule lui-même si la cible est l'une de ses pièces ; `_touch_again` retire les deux (détachement, changement de lien). Le reste du script est identique à l'original.
- Rien d'autre n'est changé dans ces scripts ni dans le jeu.

## Ce qui est exclu / laissé tel quel

- **Objets ayant déjà leur propre Attachable** : raklap, szelveny (en plus : `flat = false`), ornements `attachable0x`, tournevis (nœud `Stuck`), objets de `ATTACH_AT_START` (Doggyandi, Kolbasz_1, wunderturd2, Wunderbaum, wunderLongikorn, wundergk). Le portage vérifie l'absence d'un nœud `Attachable`, l'absence de tout enfant dans le groupe `tld_attachable` ou portant le script `tld_attachable.gd`, et n'agit pas sur les noms de `ATTACH_AT_START`. Leurs réglages natifs ne changent pas (les ornements `attachable0x` et les objets `ATTACH_AT_START` gardent `flat = true`, et `sits = false` pour les ornements).
- **Véhicules et remorques** : ce ne sont pas des objets et ils ne passent pas par `make_prop` ; ils ne reçoivent donc pas d'Attachable. C'est l'équivalent des objets dont le nom contient « utanfuto » (remorques), explicitement ignorés par le mod Unity.

## Sauvegarde

Le nœud `Attachable` s'enregistre dans le groupe `saveable` (voir `tld_attachable.gd`, `save_data`/`load_data`). Comme il est créé dans `make_prop`, il existe déjà quand le jeu applique les données sauvegardées des enfants du corps : l'attache survit donc à la sauvegarde/au chargement. Les sauvegardes créées sans le mod restent valides ; retirer le mod laisse simplement les objets non attachés redevenir normaux (les données d'attache orphelines sont ignorées).

## Compatibilité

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
