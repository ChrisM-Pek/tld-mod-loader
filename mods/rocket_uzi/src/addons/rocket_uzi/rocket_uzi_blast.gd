extends Node3D
## Rocket Uzi (mod) - effets d'explosion (jetable).
## Cree par tld_firearm.gd (ou en repli par rocket_uzi_rocket.gd) : boule de
## feu (2 spheres emissives qui grossissent puis s'effacent), lumiere orange,
## particules de feu et de fumee, son d'explosion. Se libere apres ~1,9 s.
## Les degats, propulsions et vitres sont dans apply_effects() (statique,
## appelee par l'arme de l'hote ou hors-ligne).
## Proprietes renseignees avant add_child() : normal, blast_dir, radius, blast_id.

const Data = preload("res://addons/rocket_uzi/rocket_uzi_data.gd")

const DURATION := 1.9
const FIRE_LIFE := 0.5
const LIGHT_LIFE := 0.32
const LIGHT_ENERGY := 5.0
const OUTER_SCALE := 0.26
const INNER_SCALE := 0.14

var normal := Vector3.UP
var blast_dir := Vector3.FORWARD
var radius := 5.0
var blast_id := ""

var _t := 0.0
var _done := false
var _outer: MeshInstance3D
var _inner: MeshInstance3D
var _outer_mat: StandardMaterial3D
var _inner_mat: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void :
	set_meta(&"rocket_blast_id", blast_id)
	_t = 0.0
	_done = false
	_build_fireball()
	_build_light()
	_build_particles()
	_build_sound()


func _process(delta: float) -> void :
	if _done:
		return
	_t += delta
	var k := clampf(_t / FIRE_LIFE, 0.0, 1.0)
	var grow := 1.0 - pow(1.0 - k, 3.0)
	if is_instance_valid(_outer):
		var s := lerpf(0.2, radius * OUTER_SCALE, grow)
		_outer.scale = Vector3(s, s, s)
		_outer.visible = k < 1.0
	if _outer_mat != null:
		_outer_mat.albedo_color = Color(1.0, 0.32, 0.04, 0.75 * (1.0 - k * k))
	if is_instance_valid(_inner):
		var s2 := lerpf(0.15, radius * INNER_SCALE, grow)
		_inner.scale = Vector3(s2, s2, s2)
		_inner.visible = k < 0.95
	if _inner_mat != null:
		_inner_mat.albedo_color = Color(1.0, 0.78, 0.32, 0.85 * (1.0 - k) * (1.0 - k))
	if is_instance_valid(_light):
		var lk := clampf(_t / LIGHT_LIFE, 0.0, 1.0)
		_light.light_energy = LIGHT_ENERGY * (1.0 - lk) * (1.0 - lk)
		_light.visible = lk < 1.0
	if _t >= DURATION:
		_done = true
		queue_free()


func _build_fireball() -> void :
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	_outer_mat = _ball_material(Color(1.0, 0.32, 0.04, 0.75), Color(1.0, 0.4, 0.08), 1.5, false)
	_outer = MeshInstance3D.new()
	_outer.name = "FireballOuter"
	_outer.mesh = sphere
	_outer.material_override = _outer_mat
	_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outer.scale = Vector3.ONE * 0.2
	add_child(_outer)
	_inner_mat = _ball_material(Color(1.0, 0.78, 0.32, 0.85), Color(1.0, 0.9, 0.55), 2.5)
	_inner = MeshInstance3D.new()
	_inner.name = "FireballInner"
	_inner.mesh = sphere
	_inner.material_override = _inner_mat
	_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inner.scale = Vector3.ONE * 0.15
	add_child(_inner)


func _ball_material(col: Color, glow: Color, energy: float, additive: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = energy
	mat.disable_receive_shadows = true
	return mat


func _build_light() -> void :
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = Color(1.0, 0.62, 0.28)
	_light.omni_range = radius * 1.5
	_light.omni_attenuation = 1.2
	_light.light_energy = LIGHT_ENERGY
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.5, 0.0)
	add_child(_light)


func _build_particles() -> void :
	# Particules de feu (additives, une salve).
	var fire_mat := StandardMaterial3D.new()
	fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fire_mat.billboard_keep_scale = true
	fire_mat.vertex_color_use_as_albedo = true
	fire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fire_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	fire_mat.emission_enabled = true
	fire_mat.emission = Color(1.0, 0.55, 0.2)
	fire_mat.emission_energy_multiplier = 1.5
	var fire_quad := QuadMesh.new()
	fire_quad.size = Vector2(0.45, 0.45)
	fire_quad.material = fire_mat
	var fire := CPUParticles3D.new()
	fire.name = "Fire"
	fire.local_coords = false
	fire.one_shot = true
	fire.amount = 18
	fire.lifetime = 0.5
	fire.explosiveness = 0.95
	fire.randomness = 0.5
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.35
	fire.direction = Vector3.UP
	fire.spread = 180.0
	fire.initial_velocity_min = 2.0
	fire.initial_velocity_max = 7.0
	fire.gravity = Vector3(0.0, 1.5, 0.0)
	fire.damping_min = 1.5
	fire.damping_max = 3.0
	fire.angle_min = 0.0
	fire.angle_max = 360.0
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.3
	fire.mesh = fire_quad
	fire.color_ramp = _grad([
		[0.0, Color(1.0, 0.85, 0.35, 0.85)],
		[0.45, Color(1.0, 0.35, 0.08, 0.8)],
		[1.0, Color(0.35, 0.05, 0.02, 0.0)],
	])
	fire.emitting = true
	add_child(fire)
	fire.position = Vector3(0.0, 0.2, 0.0)

	# Fumee (alpha, monte lentement, grossit).
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.billboard_keep_scale = true
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smoke_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(0.8, 0.8)
	smoke_quad.material = smoke_mat
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(0.5, 0.8))
	grow.add_point(Vector2(1.0, 1.0))
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.local_coords = false
	smoke.one_shot = true
	smoke.amount = 20
	smoke.lifetime = 1.5
	smoke.explosiveness = 0.85
	smoke.randomness = 0.6
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.5
	smoke.direction = Vector3.UP
	smoke.spread = 180.0
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 2.5
	smoke.gravity = Vector3(0.0, 0.9, 0.0)
	smoke.damping_min = 1.0
	smoke.damping_max = 1.2
	smoke.angle_min = 0.0
	smoke.angle_max = 360.0
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.6
	smoke.scale_amount_curve = grow
	smoke.mesh = smoke_quad
	smoke.color_ramp = _grad([
		[0.0, Color(0.35, 0.34, 0.33, 0.55)],
		[0.4, Color(0.3, 0.3, 0.3, 0.42)],
		[1.0, Color(0.2, 0.2, 0.2, 0.0)],
	])
	smoke.emitting = true
	add_child(smoke)
	smoke.position = Vector3(0.0, 0.35, 0.0)


func _build_sound() -> void :
	if not ResourceLoader.exists(Data.BLAST_SOUND):
		return
	var stream := load(Data.BLAST_SOUND)
	if stream == null:
		return
	var snd := AudioStreamPlayer3D.new()
	snd.name = "Boom"
	snd.stream = stream
	snd.unit_size = 16.0
	snd.max_db = 10.0
	snd.volume_db = 5.0
	snd.pitch_scale = 0.82
	snd.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	add_child(snd)
	snd.play()


# --- Rocket Uzi multiplayer (mod) ---
# Effets au sol de l'explosion (degats, propulsion, vitres, cassables).
# Implementation unique : appelee par tld_firearm.gd (hote / hors-ligne) et en
# repli par rocket_uzi_rocket.gd quand aucun noeud d'arme n'est reference.
# Le joueur (local ou distant) est ignore via le groupe "player" (ancetres
# inclus jusqu'a scene) et les RID exclus (arme tenue...).
static func apply_effects(scene: Node, space: PhysicsDirectSpaceState3D, at: Vector3, direction: Vector3, excluded: Array[RID] = []) -> void :
	if scene == null or not is_instance_valid(scene):
		return
	if space == null:
		return
	var sphere := SphereShape3D.new()
	sphere.radius = Data.BLAST_RADIUS
	var ex: Array[RID] = []
	ex.assign(excluded)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.collision_mask = Layers.WORLD | Layers.PROPS | Layers.VEHICLES | Layers.CHARACTERS | Layers.TRIGGERS
	q.collide_with_bodies = true
	q.collide_with_areas = true
	q.exclude = ex
	var hits := space.intersect_shape(q, 256)
	var seen := {}
	var damaged := {}
	var pushed := {}
	var smashed := {}
	for h in hits:
		var o := (h as Dictionary).get("collider") as Node
		if o == null or not is_instance_valid(o):
			continue
		var cid := o.get_instance_id()
		if seen.has(cid):
			continue
		seen[cid] = true
		if _blast_under_player(scene, o):
			continue
		if o is CollisionObject3D and excluded.has((o as CollisionObject3D).get_rid()):
			continue
		var op := at
		if o is Node3D:
			op = (o as Node3D).global_position
		var dist := at.distance_to(op)
		var fall := clampf(1.0 - dist / (Data.BLAST_RADIUS + 0.75), 0.2, 1.0)
		var away := op - at
		if away.length() < 0.05:
			away = - direction
		away = away.normalized()
		var dirp := (away + Vector3.UP * Data.BLAST_UP).normalized()
		# Creatures : hurt (300 x attenuation, cut = 1.0 -> mise a mort) puis,
		# si encore vivante et dotee de shot (Wheelborg, essaims), shot.
		var who := _blast_damage_owner(scene, o)
		if who != null:
			var wid := who.get_instance_id()
			if not damaged.has(wid):
				damaged[wid] = true
				if who.has_method("hurt"):
					who.call("hurt", Data.BLAST_DAMAGE * fall, dirp * Data.BLAST_SHOT_KNOCK * 2.0 * fall, 1.0, op)
				if who.has_method("shot"):
					var alive := true
					var hp: Variant = who.get("health")
					if (hp is float or hp is int) and float(hp) <= 0.0:
						alive = false
					if alive:
						_blast_shot(who, away, op, Data.BLAST_SHOT_DAMAGE * fall, Data.BLAST_SHOT_KNOCK * fall)
		# Objets cassables (caisses...).
		if o.is_in_group(&"tld_breakable") and o is RigidBody3D:
			if not smashed.has(cid):
				smashed[cid] = true
				var br := scene.get_node_or_null(^"Breakables")
				if br != null and br.has_method("smash"):
					br.call("smash", o as RigidBody3D, (away + Vector3.UP * 0.5) * 4.0 * fall)
		# Propulsion des corps rigides (objets, vehicules, carcasses).
		if o is RigidBody3D and is_instance_valid(o) and not o.is_queued_for_deletion():
			var rb := o as RigidBody3D
			if not pushed.has(cid) and not rb.freeze:
				if not excluded.has(rb.get_rid()):
					pushed[cid] = true
					var grab := scene.get_node_or_null(^"Grab")
					if grab != null and grab.has_method("_force"):
						var imp := dirp * minf(Data.BLAST_FORCE * fall, rb.mass * Data.BLAST_MAX_SPEED)
						grab.call("_force", rb, imp, at - rb.global_position)
	var glass := scene.get_node_or_null(^"Glass")
	if glass != null and glass.has_method("blow"):
		glass.call("blow", scene, at, direction, Data.BLAST_GLASS_RADIUS)


## Vrai si le noeud (ou un de ses ancetres jusqu'a scene) est un joueur.
static func _blast_under_player(scene: Node, o: Node) -> bool:
	var n := o
	for i in 12:
		if n == null:
			return false
		if n.is_in_group(&"player"):
			return true
		if n == scene:
			return false
		n = n.get_parent()
	return false


## Remonte la hierarchie pour trouver le noeud "vivant" (hurt, sinon shot) :
## creature, essaim, nid, oiseau... Ignore le joueur (groupe player) et les
## noeuds qui exposent hit_player (blessure du joueur). Renvoie null pour un
## declencheur, un decor ou un objet sans sante.
static func _blast_damage_owner(scene: Node, o: Node) -> Node:
	if o == null or scene == null or not is_instance_valid(scene) or not scene.is_inside_tree():
		return null
	var tree := scene.get_tree()
	var root: Node = tree.root if tree != null else null
	var n := o
	var shot_owner: Node = null
	for i in 8:
		if n == null or n == scene or (root != null and n == root):
			break
		if not n.is_in_group(&"player") and not n.has_method("hit_player"):
			if n.has_method("hurt"):
				return n
			if shot_owner == null and n.has_method("shot"):
				shot_owner = n
		n = n.get_parent()
	return shot_owner


## Appelle shot() avec le bon nombre d'arguments : hurt/shot du jeu varient
## (3 arguments pour wasp, nid, corbeau ; 4 pour Wheelborg avec knock).
static func _blast_shot(who: Node, away: Vector3, hit_at: Vector3, dmg: float, knock: float) -> void :
	var argc := 3
	for m in who.get_method_list():
		if str((m as Dictionary).get("name", "")) == "shot":
			var args: Variant = (m as Dictionary).get("args", [])
			if args is Array and (args as Array).size() > 0:
				argc = (args as Array).size()
			break
	match argc:
		0:
			who.call("shot")
		1:
			who.call("shot", away)
		2:
			who.call("shot", away, hit_at)
		3:
			who.call("shot", away, hit_at, dmg)
		_:
			who.call("shot", away, hit_at, dmg, knock)


# --- Rocket Uzi multiplayer (mod) fin ---
## Gradient a partir de [[offset, Color], ...] tries par offset croissant.
static func _grad(points: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([float(points[0][0]), float(points[points.size() - 1][0])])
	g.colors = PackedColorArray([points[0][1], points[points.size() - 1][1]])
	for i in range(1, points.size() - 1):
		g.add_point(float(points[i][0]), points[i][1])
	return g
