extends Node3D
## Rocket Uzi (mod) - roquette explosive.
## Projectile rapide (55 m/s, 4 s de vie) lance par tld_firearm.gd (_fire_rocket).
## Avance par pas de physique avec un rayon balaye (teste aussi le trajet entre
## la camera et le point de depart au premier tick), explose au premier impact
## utile ou en fin de vie. L'explosion (degats, propulsion, vitres, cassables)
## est appliquee ici de maniere synchrone, puis un noeud d'effets jetable
## (rocket_uzi_blast.gd) est ajoute a la scene. Aucun degat ni poussee sur le
## joueur local ni sur l'arme tenue. Aucun RPC ici : la synchro passe par
## tld_firearm.gd (l'arme de l'hote applique l'explosion ; les autres pairs
## affichent une roquette fantome et le FX diffuse).

const Data = preload("res://addons/rocket_uzi/rocket_uzi_data.gd")
const BlastScript: GDScript = preload("res://addons/rocket_uzi/rocket_uzi_blast.gd")

const MAX_STEPS := 8

# --- Rocket Uzi multiplayer (mod) ---
# ghost = true : copie purement visuelle (aucun rayon, collision, explosion).
var ghost := false
var rocket_id := ""
var firearm_node: Node = null
# --- Rocket Uzi multiplayer (mod) fin ---

# Renseignes par l'arme AVANT add_child().
var start_pos := Vector3.ZERO
var direction := Vector3.FORWARD
var camera_from := Vector3.ZERO
var shooter_node: Node = null
var excluded_rids: Array[RID] = []

var _age := 0.0
var _dead := false
var _initial := true
var _flicker := 0.0

var _flames: Array[MeshInstance3D] = []
var _light: OmniLight3D = null
var _trail: CPUParticles3D = null


func _ready() -> void :
	global_transform = Transform3D(_orient(), start_pos)
	set_meta(&"rocket_id", rocket_id)  # --- Rocket Uzi multiplayer (mod) ---
	set_meta(&"rocket_ghost", ghost)
	_age = 0.0
	_dead = false
	_initial = true
	_build_visuals()


func _orient() -> Basis:
	if direction.length_squared() < 0.000001:
		direction = Vector3.FORWARD
	direction = direction.normalized()
	var up := Vector3.UP if absf(direction.y) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(direction, up)


func _physics_process(delta: float) -> void :
	if _dead:
		return
	_age += delta
	_flicker_visuals(delta)
	if ghost:  # --- Rocket Uzi multiplayer (mod) ---
		global_position += direction * Data.ROCKET_SPEED * delta
		if _age >= Data.ROCKET_LIFETIME:
			queue_free()
		return
	if _age >= Data.ROCKET_LIFETIME:
		_explode(global_position, Vector3.UP, null)
		return
	var prev := global_position
	var next := prev + direction * Data.ROCKET_SPEED * delta
	var start := camera_from if _initial else prev
	_initial = false
	var world := get_world_3d()
	if world == null:
		global_position = next
		return
	var space := world.direct_space_state
	var mask := Layers.WORLD | Layers.PROPS | Layers.VEHICLES | Layers.CHARACTERS | Layers.TRIGGERS
	var ex: Array[RID] = []
	ex.assign(excluded_rids)
	for i in MAX_STEPS:
		var q := PhysicsRayQueryParameters3D.create(start, next, mask)
		q.collide_with_areas = true
		q.collide_with_bodies = true
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var at: Vector3 = hit.position
		var o := hit.collider as Node
		if o == null:
			start = at
			continue
		if _ray_skip(o, ex):
			start = at
			continue
		var nrm: Vector3 = hit.get("normal", Vector3.UP)
		_explode(at, nrm, o)
		return
	if not _dead:
		global_position = next


## Vrai si le collider touche par le rayon doit etre ignore (joueur, arme
## tenue, zone/declencheur sans degats).
func _ray_skip(o: Node, ex: Array[RID]) -> bool:
	if o is CollisionObject3D:
		var rid := (o as CollisionObject3D).get_rid()
		if excluded_rids.has(rid):
			_add_rid(o, ex)
			return true
	if _is_shooter(o) or o.is_in_group(&"player"):
		_add_rid(o, ex)
		return true
	if o is Area3D and _damage_owner(o) == null:
		_add_rid(o, ex)
		return true
	return false


func _add_rid(o: Node, ex: Array[RID]) -> void :
	if o is CollisionObject3D:
		var rid := (o as CollisionObject3D).get_rid()
		if not ex.has(rid):
			ex.append(rid)


func _is_shooter(o: Node) -> bool:
	return is_instance_valid(shooter_node) and (o == shooter_node or shooter_node.is_ancestor_of(o))


## Remonte la hierarchie pour trouver le noeud "vivant" (hurt, sinon shot) :
## creature, essaim, nid, oiseau... Ignore le joueur (groupe player) et les
## noeuds qui exposent hit_player (blessure du joueur). Renvoie null pour un
## declencheur, un decor ou un objet sans sante.
func _damage_owner(o: Node) -> Node:
	if o == null or not is_inside_tree():
		return null
	var tree := get_tree()
	var scene := tree.current_scene
	var n := o
	var shot_owner: Node = null
	for i in 8:
		if n == null or n == scene or n == tree.root:
			break
		if not n.is_in_group(&"player") and not n.has_method("hit_player"):
			if n.has_method("hurt"):
				return n
			if shot_owner == null and n.has_method("shot"):
				shot_owner = n
		n = n.get_parent()
	return shot_owner


func _explode(at: Vector3, normal: Vector3, direct: Node) -> void :
	if _dead:
		return
	_dead = true
	var tree := get_tree()
	if tree == null:
		queue_free()
		return
	var scene := tree.current_scene
	if is_instance_valid(firearm_node) and firearm_node.has_method("_rocket_exploded"):  # --- Rocket Uzi multiplayer (mod) ---
		firearm_node.call("_rocket_exploded", rocket_id, at, normal, direction)
	else:
		# Repli sans arme : effets au sol + FX locaux.
		if scene != null and is_instance_valid(scene):
			var world := get_world_3d()
			if world != null and world.direct_space_state != null:
				BlastScript.apply_effects(scene, world.direct_space_state, at, direction, excluded_rids)
			var blast: Node3D = BlastScript.new() as Node3D
			if blast != null:
				blast.set("normal", normal)
				blast.set("blast_dir", direction)
				blast.set("radius", Data.BLAST_RADIUS)
				blast.set("blast_id", rocket_id)
				blast.name = "RocketBlast"
				scene.add_child(blast)
				blast.global_position = at
	visible = false
	if _light != null and is_instance_valid(_light):
		_light.visible = false
	if _trail != null and is_instance_valid(_trail):
		_trail.emitting = false
	queue_free()


# --- Visuels (primitives uniquement, orientes -Z vers l'avant) ---------------

func _build_visuals() -> void :
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)

	# Corps (ogive)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.32, 0.36, 0.24)
	body_mat.metallic = 0.45
	body_mat.roughness = 0.55
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.045
	body_mesh.bottom_radius = 0.045
	body_mesh.height = 0.34
	body_mesh.radial_segments = 14
	body_mesh.rings = 1
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = body_mesh
	body.material_override = body_mat
	body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	body.position = Vector3(0.0, 0.0, 0.03)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(body)

	# Coiffe (cone rouge clair, pointe vers -Z)
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = Color(0.86, 0.2, 0.12)
	nose_mat.roughness = 0.4
	nose_mat.emission_enabled = true
	nose_mat.emission = Color(0.5, 0.08, 0.04)
	nose_mat.emission_energy_multiplier = 0.6
	var nose_mesh := CylinderMesh.new()
	nose_mesh.top_radius = 0.0
	nose_mesh.bottom_radius = 0.05
	nose_mesh.height = 0.20
	nose_mesh.radial_segments = 14
	nose_mesh.rings = 1
	var nose := MeshInstance3D.new()
	nose.name = "Nose"
	nose.mesh = nose_mesh
	nose.material_override = nose_mat
	nose.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	nose.position = Vector3(0.0, 0.0, -0.24)
	nose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(nose)

	# Tuyere arriere
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.1, 0.1, 0.11)
	dark_mat.metallic = 0.6
	dark_mat.roughness = 0.5
	var nozzle_mesh := CylinderMesh.new()
	nozzle_mesh.top_radius = 0.04
	nozzle_mesh.bottom_radius = 0.032
	nozzle_mesh.height = 0.10
	nozzle_mesh.radial_segments = 12
	nozzle_mesh.rings = 1
	var nozzle := MeshInstance3D.new()
	nozzle.name = "Nozzle"
	nozzle.mesh = nozzle_mesh
	nozzle.material_override = dark_mat
	nozzle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	nozzle.position = Vector3(0.0, 0.0, 0.24)
	nozzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(nozzle)

	# Ailerons (4, a 90 degres autour de l'axe Z)
	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = Color(0.2, 0.22, 0.2)
	fin_mat.metallic = 0.5
	fin_mat.roughness = 0.6
	var fin_mesh := BoxMesh.new()
	fin_mesh.size = Vector3(0.012, 0.09, 0.10)
	for i in 4:
		var fin := MeshInstance3D.new()
		fin.name = "Fin%d" % i
		fin.mesh = fin_mesh
		fin.material_override = fin_mat
		var a := deg_to_rad(45.0 + 90.0 * float(i))
		fin.position = Vector3(cos(a), sin(a), 0.0) * 0.075 + Vector3(0.0, 0.0, 0.14)
		fin.rotation = Vector3(0.0, 0.0, a - PI * 0.5)
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(fin)

	# Flamme (cone emissif non ombre, pointe vers +Z)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_mat.albedo_color = Color(1.0, 0.55, 0.16, 0.9)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.5, 0.12)
	flame_mat.emission_energy_multiplier = 3.0
	_flames.append(_flame_mesh("FlameOuter", 0.055, 0.24, 0.38, flame_mat, model))

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	core_mat.albedo_color = Color(1.0, 0.92, 0.65, 0.95)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.85, 0.45)
	core_mat.emission_energy_multiplier = 4.0
	_flames.append(_flame_mesh("FlameCore", 0.03, 0.16, 0.34, core_mat, model))

	# Lumiere orange
	_light = OmniLight3D.new()
	_light.name = "FlameLight"
	_light.light_color = Color(1.0, 0.6, 0.25)
	_light.omni_range = 4.5
	_light.light_energy = 2.5
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.0, 0.18)
	add_child(_light)

	# Trainee de fumee (espace monde)
	var puff := QuadMesh.new()
	puff.size = Vector2(0.32, 0.32)
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	trail_mat.billboard_keep_scale = true
	trail_mat.vertex_color_use_as_albedo = true
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	puff.material = trail_mat
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.72, 0.72, 0.72, 0.55))
	ramp.set_color(1, Color(0.55, 0.55, 0.55, 0.0))
	_trail = CPUParticles3D.new()
	_trail.name = "SmokeTrail"
	_trail.local_coords = false
	_trail.amount = 28
	_trail.lifetime = 0.55
	_trail.one_shot = false
	_trail.explosiveness = 0.0
	_trail.randomness = 0.5
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 0.04
	_trail.direction = Vector3(0.0, 0.0, 1.0)
	_trail.spread = 35.0
	_trail.initial_velocity_min = 0.2
	_trail.initial_velocity_max = 1.2
	_trail.gravity = Vector3(0.0, 0.5, 0.0)
	_trail.damping_min = 0.4
	_trail.damping_max = 1.0
	_trail.scale_amount_min = 0.5
	_trail.scale_amount_max = 1.2
	_trail.angle_min = 0.0
	_trail.angle_max = 360.0
	_trail.mesh = puff
	_trail.color_ramp = ramp
	_trail.position = Vector3(0.0, 0.0, 0.42)
	_trail.emitting = true
	add_child(_trail)


func _flame_mesh(node_name: String, radius: float, height: float, z: float, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.0, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _flicker_visuals(delta: float) -> void :
	_flicker += delta
	var k := 0.85 + 0.15 * sin(_flicker * 47.0) * sin(_flicker * 31.0 + 1.3)
	for f in _flames:
		if is_instance_valid(f):
			f.scale = Vector3(k, k, 0.85 + 0.3 * k)
	if _light != null and is_instance_valid(_light):
		_light.light_energy = 2.5 * k
