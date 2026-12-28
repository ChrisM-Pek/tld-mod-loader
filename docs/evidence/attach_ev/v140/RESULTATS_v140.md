# Résultats — Attach Everything v1.4.0 : test runtime headless (attach_ev_test140)

Run n°1 unique — 2026-12-28 19:30:12 → 19:30:37 (PID 29400, sandbox `tld_sandbox\TheLongDrive.exe --headless`, lien dur).
`DONE` détecté à 19,3 s ; process arrêté par `Stop-Process` (seul PID 29400) après `DONE` + 3 s.
Aucun processus `TheLongDrive` étranger (avant, pendant, après). Aucun retry nécessaire.

## Verdict global

```text
RESULT: PASS (32/32 checks, 0 skipped)
DONE
```

32 PASS, 0 FAIL, 0 SKIP, 10 INFO, 0 TIMEOUT. Journal complet : `run1_attach_ev_test140.txt` (7 325 o, sha `44e64fe3…`).

## Résultats par test (PASS/FAIL/SKIP + valeurs brutes)

| ID | Verdict | Valeurs brutes |
|----|---------|----------------|
| T0.a | PASS | `tld_things=/root/TldWorld/Items` `bodies=136` `scene=TldWorld` stabilisation 5 s (t=12.5s) |
| T0.b | PASS | véhicule `Car01(RigidBody3D)` ouvrant `'DoorFl'` title `'Front left door'` `open_angle=-1.100` box=0 ax=0 sign=-1 normal=(0.0001,-0.0000,-1.0000) `face_pt=(-3.3128,11.6982,-3.2903)` rayon vérif → `Car01` `dist=1.300` (2 véhicules, 1 avec ouvrant monté ; 90 candidats A) |
| T0.c | PASS | `A=Kezdolevel` `mass=0.020` path `res://assets/items/buildings/kezdolevel/kezdolevel.tscn` pos=(-23.6651,12.1527,3.3178) `att={sits=true rigid=true flat=false attached=false}` |
| T1.a | PASS | attached=true in_group('ae_attached')=true target_path='Car01/DoorFl' A.pos=(-3.3717,11.5600,-3.2003) freeze=true |
| T1.b | PASS | AEDetach path='Items/Kezdolevel/AEDetach' usable=true mode=0 text='Detach' enabled=true pick_up_parent=true parent_est_A=true cooldown=0.25 enfants AEDetach*=1 |
| T1.c | PASS | ae_box(): true size=(0.2000,0.3200,0.0050) centre=(0.0000,0.0000,0.0000) |
| T1.d | PASS | angle(b_pre, A.global_basis)=0.0396 deg (<0.5) |
| T1.e | PASS | A.no_cargo=true never_parked=true |
| T2.a | PASS | joueur Player path='Player' Interactor path='Player/Interactor' script='res://addons/alapok_character/interactor.gd' |
| T2.b | PASS | expose _ae_attached et _ae_box_t (reach=2.5) |
| T2.c | PASS | mode=WALK (0), œil à 1.3000 m de face_pt, err=0.0000 m |
| T2.d | PASS | résidu 0.0198 deg |
| T3.a | PASS | target=AEDetach path='Items/Kezdolevel/AEDetach' text='Detach' résidu=0.0198 deg |
| T4.a | PASS | compteurs {points:735, empty:0, hit_A:206, hit_veh:529, hit_other:0, assist_u:529, assist_other:0} ; témoin pt=(-3.4361,11.3919,-3.2003), rayon vanilla → Car01 à 1.336 m, assisted=AEDetach ; visée réelle → target=AEDetach text='Detach' résidu=0.0000 |
| T5.a | PASS | 4/16 candidats ; essai 1 pt=(-4.3126,11.6744,-3.2904) rayon Car01 à 1.705 m (boîte A à 0.923 m) assisted=null target=Car01 text='Open the rear left door  (hold and move to pull)' résidu=0.000 |
| T6.a | PASS | held=Szelveny_2 (0.100 kg) ; en visant A : assisted=null ET target=Car01 text='Open the front left door  (hold and move to pull)' résidu=0.020 — les deux sous-conditions passent (pas de FAIL sur `target != u`) |
| T6.b | PASS | après drop + 0.4 s : held=null ; C replacé à (-4.2790,8.7593,-4.3514) |
| T7.a | PASS | target=AEDetach text='Detach' en 1 frame (≤20) résidu=0.0000 |
| T7.b | PASS | après `_use(u, true)` + 0.9 s : attached=false freeze=false target_path='' |
| T7.c | PASS | noeud AEDetach=<Object#null> enfants AEDetach*=0 in_group('ae_attached')=false |
| T7.d | PASS | no_cargo=false never_parked=false exceptions A contient veh=false (n=0) veh._ray_exclude is_Array=true contient A.rid=false |
| T7.e | PASS | pos avant=(-3.3695,11.5615,-3.1996) après=(-3.2516,10.9418,-3.3361) delta=0.6454 m vel_max=2.8987 m/s dist(A, face_pt)=0.7603 m |
| T7.f | PASS | target=Kezdolevel text='Pick up' dist=1.466 m résidu=0.000 |
| T8.a | PASS | attached=true in_group=true AEDetach usable=true enfants AEDetach*=1 A.pos=(-3.2516,11.6907,-3.3361) |
| T8.b | PASS | target=AEDetach text='Detach' en 1 frame résidu=0.0000 dist=1.256 m |
| T8.c | PASS | pick_up(A) attaché + 0.5 s : held=Kezdolevel attached=false AEDetach=<Object#null> enfants=0 in_group=false freeze=false |
| T8.d | PASS | après drop + 0.8 s : held=null attached=false freeze=false AEDetach=null enfants=0 |
| T9.a | PASS | `_ae_box_t` via inter.call : (10,0,-2)+Z → 1.8200 ; y=0.15 → 1.8200 ; y=0.2 → inf |
| T9.b | PASS | boîte (0.2,0.2,0.4) tournée 90° : (8,0,0)+X → 1.7200 ; x=10.25 +Z → 1.8200 ; x=10.35 +Z → inf |
| T9.c | PASS | origine dedans → 0.00000 ; marge seule (10,0.15,0) → 0.00000 |
| T9.d | PASS | (10,0,-2) dir -Z → inf |
| T10.a | PASS | pt=(-3.3128,11.6982,-3.2903) target=Car01 text='Open the front left door  (hold and move to pull)' assisted=null résidu=0.000 |

## Logs

`mod_loader.log` : `attach_everything` v1.4.0 chargé [1/2], PCK `mod.pck` monté, `attach_ev_test140` (Attach Test 140 v1.4.0) chargé [2/2], `2 mod(s) chargé(s) sur 2 dossier(s)`.

`godot.log` (48 lignes, 6 737 o) : `SCRIPT ERROR`=0, `Parse Error`=0, `Failed to load`=0, `Lambda capture`=0, `ERROR`=1, `WARNING`=3.
- 1 ERROR (script de base du jeu `tld_fluids.gd`, non surchargé, déjà vu en Passe 5) :
  `ERROR: Error calling deferred method: 'Node(tld_fluids.gd)::_fill_random': Cannot convert argument 1 from Object to Object.`
- 3 WARNING UID car04 (`car04_bal`, `car04_jobb`, `car04_kmh`).
- Aucune erreur/avertissement mentionnant `interactor.gd`, `tld_attachable.gd`, `attach_ev_test140`, `AEDetach`, `_ae_attached`.

## Points d'attention / écarts

- **Aucun FAIL, aucun SKIP.** La réserve annoncée sur T6.a (sous-check `target != u` en visant droit sur A) ne s'est pas matérialisée : le test a validé les deux sous-conditions (`assisted=null` et `target=Car01`).
- **settings.cfg** : l'état initial sur disque était 555 o `b8c3fb2d…` (section `[input]` présente, aucune section `[game]`), différent de l'état « normal » annoncé (514 o `874fd330…`). Restauré à l'identique de l'état capturé (555 o `b8c3fb2d…`).
- `loading_log.txt` (173 937 → 181 137 o) et `shaders_baked.txt` (49 → 26 o) réécrits par le lancement headless, non restaurés (hors périmètre).
- Aucun événement externe (aucun processus `TheLongDrive` étranger).

## Fichiers

- `run1_attach_ev_test140.txt` — journal complet du test (sha `44e64fe307d37745e4f8d6ae2ae669412eab596c520c701411c1f3010951a6d8`)
- `run1_godot.log` — sha `40cd1329da368a1cc1967f2611409711c898d4d2861db003a2c19547a58b07c7`
- `run1_mod_loader.log` — sha `a43c9753589959242a33fc73247624de9524c5ec4fb3ce99d60de84ea7c124c5`
- `run1_stdout.txt` / `run1_stdout_final.txt` — sha `58b712b542679de1d596079026295e40ffd271536988ef27734ec953f5db1705`
- `run1_stderr.txt` / `run1_stderr_final.txt` — sha `9fe7e72f4267318cc8c4d39c9234533f787106887a094a9b1413a06df020b519`
- `run1_runner_out.txt` — sha `59ef0c78f84277411b04464c8552bea4556d09f753217d7b5d8679bdd35c05eb`
