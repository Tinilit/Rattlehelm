extends SceneTree
## WebRTC guests do not download the Godot pack. Ship small catalogue
## thumbnails with the page using the same textures as the inventory.
const HERO := preload("res://actors/ember_guard/EmberGuard.tscn")
const Pack := preload("res://game/guard_backpack.gd")


func _initialize() -> void:
	_export.call_deferred()


func _export() -> void:
	var output := OS.get_cmdline_user_args()[0].path_join("trade-icons")
	DirAccess.make_dir_recursive_absolute(output)
	var rig := HERO.instantiate()
	root.add_child(rig)
	var pack := Pack.new()
	pack.bind(rig, Pack.Ammo.new(rig))
	for item in pack.items:
		var icon: Texture2D = item.icon
		var image := icon.get_image()
		if image.is_compressed():
			image.decompress()
		var size := Vector2(image.get_size())
		size *= minf(1.0, 112.0 / maxf(size.x, size.y))
		image.resize(roundi(size.x), roundi(size.y), Image.INTERPOLATE_LANCZOS)
		if image.save_png(output.path_join("%s-%s.png" % [item.slot, item.id])) != OK:
			quit(1)
			return
	print("Staged ", pack.items.size(), " trade thumbnails")
	quit()
