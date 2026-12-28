extends Node







func _ready() -> void :


	print("[demo_override] humans.gd surcharge par le mod via PCK")
	Settings.define("dev/human_body", true, {page = "Developer", dev = true, group = "Character", 
		persist = false, label = "Human body", tooltip = "Characters drawn as a human (alapok_human), or as "
		+ "the stand-in: a capsule with a box head and hands."})
	get_tree().node_added.connect(_on_node_added)
	Settings.bind("dev/human_body", _apply)


func enabled() -> bool:
	return bool(Settings.get_value("dev/human_body", true))


func _on_node_added(n: Node) -> void :
	if n is CharacterController and enabled():
		_give.call_deferred(n)


func _give(c: Node) -> void :
	if is_instance_valid(c) and c.is_inside_tree() and enabled()\
	and NodeUtil.find_child_of(c, HumanModel, false) == null:
		var h: = HumanModel.new()
		h.name = "HumanModel"
		c.add_child(h)


func _apply(on: Variant) -> void :
	for c in NodeUtil.find_all(get_tree().root, CharacterController):
		if bool(on):
			_give(c)
		else:
			for h in c.get_children():
				if h is HumanModel:
					h.queue_free()
