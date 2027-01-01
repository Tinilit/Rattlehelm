extends Control
## One contract for the whole party. Only the player at the notice board
## operates the map. The host owns the save, like the rest of the run.
signal selected(contract: int)
signal closed(accepted: bool)

const SERIF := preload("res://ui/fonts/DisplaySerif.ttf")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const SAVE := "user://contracts.cfg"
const BOARD := Vector2(1109, 548)
const POINTS := [Vector2(193, 398), Vector2(446, 229), Vector2(673, 436), Vector2(897, 223), Vector2(1084, 395)]
const TITLES := ["Demon village", "The restless dead", "Lost woods", "Frosthold", "Cinder keep"]
const DETAILS := ["Fight through the village and break the final demon gate.",
	"Hunt the risen through the tombs. Finish fallen zombies with a kick."]
const ACCEPT := Rect2(913, 577, 262, 71)
const CLOSE := Rect2(1133, 42, 72, 66)
const FRAME := Rect2(50, 32, 1180, 656)
const GOLD := Color("e4aa58")
const PAPER := Color("ffebbd")
const INK := Color("24161a")
const GREEN := Color("276141")
var _map: Texture2D
var operator_slot := 0
var completed := 0 # One independent bit per destination.
var save_progress := not OS.get_cmdline_args().has("--script")
var choice := 1
var _parked := 0


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var config := ConfigFile.new()
	if save_progress and config.load(SAVE) == OK:
		completed = _read_progress(config)


func _read_progress(config: ConfigFile) -> int:
	# Previous saves stored the highest sequentially cleared contract.
	var legacy := clampi(int(config.get_value("progress", "completed", 0)), 0, 2)
	return int(config.get_value("progress", "finished_mask", (1 << legacy) - 1)) & 3


func finished(id: int) -> bool:
	return available(id) and (completed & (1 << (id - 1))) != 0


func finish(contract: int) -> void:
	if not available(contract) or finished(contract):
		return
	completed |= 1 << (contract - 1)
	if not save_progress:
		return
	var config := ConfigFile.new()
	config.set_value("progress", "finished_mask", completed)
	if config.save(SAVE) != OK:
		push_warning("Guild progress could only be saved for this session.")


func open(slot: int, parked := 0) -> void:
	if visible:
		return
	operator_slot = slot
	_parked = parked
	choice = parked if parked else (2 if finished(1) and not finished(2) else 1)
	_map = load("res://content/contracts/map.png")
	show()
	queue_redraw()


func available(id: int) -> bool:
	return id in [1, 2]


func close(accepted := false) -> void:
	hide()
	operator_slot = 0
	_map = null
	closed.emit(accepted)


func _accept() -> void:
	if visible and available(choice):
		close(true)
		selected.emit(choice)


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("yard_passage"):
		_accept()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		choice = 3 - choice
		queue_redraw()
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var at: Vector2 = event.position
		accept_event()
		if CLOSE.has_point(at) or not FRAME.has_point(at):
			close()
		elif ACCEPT.has_point(at):
			_accept()
		else:
			for i in POINTS.size():
				if available(i + 1) and Rect2(POINTS[i] - Vector2(107, 96), Vector2(214, 176)).has_point(at):
					choice = i + 1
					queue_redraw()
					break


func _text(at: Vector2, label: String, font: Font, px: int, color: Color) -> void:
	draw_string(font, at - Vector2(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0),
		label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	if not _map:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("100b11db"))
	draw_rect(FRAME.grow(8), INK)
	draw_texture_rect(_map, FRAME, false)
	draw_rect(FRAME, GOLD, false, 3)
	draw_rect(FRAME.grow(-7), INK, false, 2)
	draw_rect(Rect2(442, 32, 396, 62), INK)
	_text(Vector2(640, 75), "Guild contracts", SERIF, 32, PAPER)
	draw_circle(CLOSE.get_center(), 24, INK)
	for flip in [-1, 1]:
		var v := Vector2(10, 10 * flip)
		draw_line(CLOSE.get_center() - v, CLOSE.get_center() + v, PAPER, 3.5, true)
	for i in POINTS.size():
		var point: Vector2 = POINTS[i]
		var locked := not available(i + 1)
		var border := Color("988575") if locked else GOLD
		if choice == i + 1:
			draw_circle(point, 40, Color("ffdf80"))
			draw_circle(point, 36, Color("9d3b1e"))
		draw_circle(point, 31, INK)
		draw_arc(point, 27, 0, TAU, 40, border, 2, true)
		_text(point + Vector2(0, 9), str(i + 1), SERIF, 26, border)
		if finished(i + 1):
			var tick := point + Vector2(24, -22)
			draw_circle(tick, 16, GREEN)
			draw_polyline(PackedVector2Array([tick + Vector2(-8, 0), tick + Vector2(-2, 6), tick + Vector2(9, -7)]), PAPER, 4, true)
		var nameplate := Rect2(point + Vector2(-99, 32), Vector2(198, 36))
		draw_rect(nameplate, INK)
		draw_rect(nameplate, border, false, 1.5)
		_text(point + Vector2(0, 57), TITLES[i], SANS, 19, border if locked else PAPER)
		if locked:
			var lock := point + Vector2(25, -20)
			draw_arc(lock, 7, PI, TAU, 14, INK, 4, true)
			draw_rect(Rect2(lock - Vector2(10, 1), Vector2(20, 16)), INK)
			draw_circle(lock + Vector2(0, 6), 2, GOLD)
	draw_rect(Rect2(58, 553, 1164, 126), Color("21151af7"))
	draw_line(Vector2(58, 553), Vector2(1222, 553), GOLD, 2)
	draw_string(SERIF, Vector2(96, 605), "%02d   %s" % [choice, TITLES[choice - 1]], HORIZONTAL_ALIGNMENT_LEFT, -1, 29, GOLD)
	draw_string(SANS, Vector2(96, 640), DETAILS[choice - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAPER)
	draw_rect(ACCEPT, Color("823c21"))
	draw_rect(ACCEPT, GOLD, false, 2)
	var action := "Replay" if finished(choice) else "Start quest"
	_text(ACCEPT.get_center() + Vector2(0, 9), "Resume" if choice == _parked else action, SERIF, 25, PAPER)
