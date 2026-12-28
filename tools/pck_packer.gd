extends SceneTree
# PCK packer helper for TLD Vibe-Loader (The Long Drive boot-time mod loader).
# Run with:  godot --headless --script pck_packer.gd -- --src <dir> --out <file.pck>
# Packs every file under <dir> into <file.pck> as res://<relative/path>.

func _initialize() -> void:
	var src := ""
	var out_path := ""
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "--src" and i + 1 < args.size():
			i += 1
			src = args[i]
		elif a == "--out" and i + 1 < args.size():
			i += 1
			out_path = args[i]
		i += 1
	if src == "" or out_path == "":
		printerr("pck_packer: usage: --src <dir> --out <file.pck>")
		quit(2)
		return
	src = _abs(src)
	out_path = _abs(out_path)
	if not DirAccess.dir_exists_absolute(src):
		printerr("pck_packer: source directory not found: %s" % src)
		quit(3)
		return
	var files: Array[String] = []
	_collect(src, "", files)
	files.sort()
	if files.is_empty():
		printerr("pck_packer: source directory is empty: %s" % src)
		quit(4)
		return
	var packer := PCKPacker.new()
	var err := packer.pck_start(out_path, 32)
	if err != OK:
		printerr("pck_packer: pck_start failed (%s): %s" % [error_string(err), out_path])
		quit(5)
		return
	for rel in files:
		var abs_file := src.path_join(rel)
		var aerr := packer.add_file("res://" + rel, abs_file)
		if aerr != OK:
			printerr("pck_packer: add_file failed (%s): res://%s" % [error_string(aerr), rel])
			quit(6)
			return
	var ferr := packer.flush(false)
	if ferr != OK:
		printerr("pck_packer: flush failed (%s)" % error_string(ferr))
		quit(7)
		return
	if not FileAccess.file_exists(out_path):
		printerr("pck_packer: output file was not written: %s" % out_path)
		quit(8)
		return
	var size := FileAccess.get_file_as_bytes(out_path).size()
	print("PACK_OK files=%d size=%d out=%s" % [files.size(), size, out_path])
	quit(0)

func _abs(p: String) -> String:
	var s := p.replace("\\", "/")
	if s.begins_with("res://") or s.begins_with("user://"):
		s = ProjectSettings.globalize_path(s)
	return s.simplify_path()

func _collect(abs_dir: String, rel_dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(abs_dir)
	if d == null:
		return
	d.include_hidden = true
	d.include_navigational = false
	var dirs: Array[String] = []
	for f in d.get_files():
		out.append(rel_dir + f)
	for sub in d.get_directories():
		dirs.append(sub)
	dirs.sort()
	for sub in dirs:
		_collect(abs_dir.path_join(sub), rel_dir + sub + "/", out)
