extends SceneTree

# The game reads PNG, audio and JSON files directly via FileAccess/Image.
# Keep the originals in the web pack instead of importing them as textures.
const OUTPUT = "res://dist/web/"
const DATA = ["abilities", "move-flags", "roster", "trainers", "adventure-learnsets", "battle-learnsets", "daily-movesets"]
var pack := PCKPacker.new()
var failed := false

func check(code: Error, path: String):
	if code != OK:
		push_error("%s: %s" % [path, error_string(code)])
		failed = true

func add(path: String):
	check(pack.add_file(path, path), path)

func assets(folder: String):
	var dir := DirAccess.open(folder)
	if dir == null:
		check(DirAccess.get_open_error(), folder)
		return
	for file in dir.get_files():
		if file.get_extension().to_lower() in ["png", "json", "ogg", "mp3"]:
			add(folder.path_join(file))
	for child in dir.get_directories():
		if not dir.is_link(child):
			assets(folder.path_join(child))

func _initialize():
	check(DirAccess.make_dir_recursive_absolute(OUTPUT), OUTPUT)
	check(pack.pck_start(OUTPUT + "arena.pck"), "arena.pck")
	var config := "res://dist/project.binary"
	ProjectSettings.set_setting("audio/general/default_playback_type.web", 1)
	check(ProjectSettings.save_custom(config), config)
	check(pack.add_file("res://project.binary", config), config)
	# All scripts use explicit preloads. Supply the empty registry normally
	# generated during editor import so the release player can load it.
	var classes := ConfigFile.new()
	var registry: Array[Dictionary] = []
	classes.set_value("", "list", registry)
	check(classes.save("res://dist/classes.cfg"), "script registry")
	check(pack.add_file("res://.godot/global_script_class_cache.cfg", "res://dist/classes.cfg"), "script registry")
	add("res://arena.tscn")
	for file in DirAccess.get_files_at("res://"):
		if file.ends_with(".gd"):
			add("res://" + file)
	for file in DATA:
		add("res://data/" + file + ".json")
	assets("res://assets")
	if not failed:
		check(pack.flush(), "arena.pck")
	if not failed:
		print("Web pack complete")
	quit(1 if failed else 0)
