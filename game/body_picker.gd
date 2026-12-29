extends HBoxContainer
## Each menu binds its own live actor. Changing the build leaves the current
## attack, worn gear and backpack untouched, including in a guest's menu.

signal changed

const FONT := preload("res://ui/fonts/InterfaceSans.ttf")
const NAMES := {&"ember_guard": "Ember Guard", &"smith": "Smith"}
const HINT := "Switch bodies without changing your equipment. Mix helmets, armor and boots on either body."
const SMITH_CAPTION := "Smith  ·  Equipped gear"

var _actor: EmberGuard
var buttons: Dictionary[StringName, Button] = {}


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	var group := ButtonGroup.new()
	for id: StringName in NAMES:
		var button := Button.new()
		button.text = NAMES[id]
		button.accessibility_name = "%s body" % NAMES[id]
		button.tooltip_text = HINT
		button.toggle_mode = true
		button.button_group = group
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_stretch_ratio = 1.7 if id == &"ember_guard" else 1.0
		button.add_theme_font_override(&"font", FONT)
		button.add_theme_color_override(&"font_color", Color("dbc9b7"))
		button.add_theme_color_override(&"font_pressed_color", Color("ffedd3"))
		button.add_theme_stylebox_override(&"normal", _style("302522", "8b6845"))
		button.add_theme_stylebox_override(&"hover", _style("513429", "ecbc74"))
		var selected := _style("722d1f", "ecbc74")
		button.add_theme_stylebox_override(&"pressed", selected)
		button.add_theme_stylebox_override(&"hover_pressed", selected)
		button.pressed.connect(_select.bind(id))
		add_child(button)
		buttons[id] = button


func _style(fill: String, edge: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(edge)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	return style


func bind(actor: EmberGuard, touch := false) -> void:
	_actor = actor
	for button: Button in buttons.values():
		button.add_theme_font_size_override(&"font_size", 24 if touch else 14)
	buttons[actor.body_type()].button_pressed = true


func _select(id: StringName) -> void:
	if id != _actor.body_type() and _actor.set_body_type(id):
		changed.emit()
	buttons[_actor.body_type()].button_pressed = true
