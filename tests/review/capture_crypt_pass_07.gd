extends SceneTree
## Records a full encounter with the same ordinary movement and attacks as the scenario test.

const Main := preload("res://game/Main.tscn")
const Driver := preload("res://tests/verify_watch_crypt.gd")
const STEP := 1.0 / 60.0

var _folder := ""
var _index := 0
var _scored: Array[StringName] = []


func _initialize() -> void:
	_record.call_deferred()


func _record() -> void:
	if OS.get_cmdline_user_args().is_empty():
		push_error("Provide a directory for the recorded Crypt frames.")
		quit(1)
		return
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	root.size = Vector2i(1280, 720)
	var yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.strike_contact.connect(func(side: StringName, _serial: int, _point: Vector2) -> void:
		_scored.append(side))
	yard.guard.position = Vector2(510, 523)
	yard.tick(STEP, Vector2.ZERO, false)
	var workshop = yard.equipment_stand
	var fitted: bool = workshop.try_open() and workshop.select_item(&"armor", &"chainmail") \
		and workshop.select_item(&"helmet", &"open_iron") and workshop.select_item(&"far", &"dagger")
	if not fitted:
		push_error("The review outfit could not be fitted at the Workshop.")
		quit(1)
		return
	for frame in 6:
		await process_frame
	await _still("workshop.png", 1280)
	workshop.close()

	yard.guard.position = Vector2(1109, 548)
	yard.guard.reset_physics_interpolation()
	yard.tick(STEP, Vector2.ZERO, false)
	for frame in 30:
		await _video_frame()
	if not yard.request_passage():
		push_error("The Crypt door did not activate.")
		quit(1)
		return
	await _still("watch-crypt.png", 1280)
	for frame in 40:
		yard.tick(STEP, Vector2.ZERO, false)
		if frame % 2 == 0:
			await _video_frame()

	for frame in 2000:
		var view: Dictionary = yard.snapshot()
		if view.cleared or view.player_health <= 0:
			break
		var axis := Driver.pursuit(yard, _scored)
		yard.tick(STEP, axis, absf(axis.x) > 0.8)
		if frame % 2 == 0:
			await _video_frame()
	if not yard.snapshot().cleared:
		push_error("The recorded fight did not reach the clear state.")
		quit(1)
		return

	for frame in 42:
		yard.tick(STEP, Vector2.ZERO, false)
		if frame % 2 == 0:
			await _video_frame()
	await _still("watch-crypt-cleared.png", 1280)
	print("Recorded %d frames through all three skeleton deaths." % _index)
	quit()


func _video_frame() -> void:
	await _still("fight-%04d.png" % _index, 960)
	_index += 1


func _still(filename: String, width: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_width() != width:
		image.resize(width, roundi(float(width) * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
	image.save_png(_folder.path_join(filename))
