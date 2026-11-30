extends Control
## Touch-first HUD, menus, crafting, building palette and title/death screens.

signal new_game_requested
signal continue_requested
signal save_requested
signal reset_requested
signal respawn_requested
signal title_requested
signal quit_requested
signal pause_changed(paused: bool)

const JOYSTICK_SCRIPT := preload("res://scripts/touch_joystick.gd")
const PIECE_RECIPE: Dictionary = {
	"campfire": "build_campfire",
	"wall": "build_wall",
	"door": "build_door",
	"floor": "build_floor",
}

const COL_BG := Color(0.045, 0.075, 0.080, 0.90)
const COL_PANEL := Color(0.065, 0.105, 0.110, 0.96)
const COL_ROW := Color(0.085, 0.125, 0.130, 0.95)
const COL_BORDER := Color(0.24, 0.34, 0.34, 0.75)
const COL_TEXT := Color(0.92, 0.95, 0.91)
const COL_MUTED := Color(0.62, 0.70, 0.67)
const COL_ACCENT := Color(0.96, 0.64, 0.27)
const COL_GREEN := Color(0.24, 0.48, 0.29)
const COL_RED := Color(0.58, 0.22, 0.19)
const COL_BLUE := Color(0.20, 0.35, 0.44)
const COL_NIGHT := Color(0.62, 0.75, 0.95)

var _player: Node
var _world: Node
var _build_system: Node
var _game_started: bool = false
var _paused: bool = false
var _death_visible: bool = false
var _craft_tab: String = "Tools"
var _toast_time: float = 0.0
var _look_touch: int = -1
var _mouse_look: bool = false
var _inventory_connected: bool = false

var _bars: Dictionary = {}
var _bar_values: Dictionary = {}
var _hotbar_buttons: Array[Button] = []
var _tab_buttons: Dictionary = {}
var _recipe_list: VBoxContainer
var _craft_overlay: Control
var _pause_overlay: Control
var _title_overlay: Control
var _death_overlay: Control
var _build_palette: PanelContainer
var _build_bar: PanelContainer
var _build_label: Label
var _resource_label: Label
var _build_place_btn: Button
var _day_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _interact_hint_label: Label
var _pause_btn: Button
var _continue_btn: Button
var _joystick: Control
var _new_confirm: ConfirmationDialog
var _reset_confirm: ConfirmationDialog
var _volume_slider: HSlider
var _death_day_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	AudioManager.set_master_volume(0.8)
	_update_continue_button()
	_update_hotbar()
	_update_resources()

func setup(player_node: Node, world_node: Node, build_node: Node) -> void:
	_player = player_node
	_world = world_node
	_build_system = build_node
	if is_instance_valid(_player):
		_player.connect("stats_changed", Callable(self, "_update_stats"))
		_player.connect("notified", Callable(self, "toast"))
		_player.connect("died", Callable(self, "_on_player_died"))
		_player.connect("interact_hint_changed", Callable(self, "_on_interact_hint"))
		_update_stats()
	if is_instance_valid(_build_system):
		_build_system.connect("state_changed", Callable(self, "_on_build_state"))
		_build_system.connect("message", Callable(self, "toast"))
	if not _inventory_connected:
		Inventory.changed.connect(_on_inventory_changed)
		Inventory.selection_changed.connect(_on_selection_changed)
		_inventory_connected = true
	_update_hotbar()
	_update_continue_button()

func _process(delta: float) -> void:
	if _world != null and is_instance_valid(_world):
		var time_value: float = float(_world.get("time_of_day"))
		var day_value: int = int(_world.get("day"))
		var total_minutes := int(time_value * 1440.0)
		var hours := int(total_minutes / 60.0)
		var minutes := total_minutes % 60
		_day_label.text = "DAY %d   %02d:%02d" % [day_value, hours, minutes]
		var night := false
		if _world.has_method("is_night"):
			night = bool(_world.call("is_night"))
		_day_label.add_theme_color_override("font_color", COL_NIGHT if night else COL_ACCENT)

	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast_panel.visible = false
		elif _toast_time < 0.45:
			_toast_panel.modulate.a = _toast_time / 0.45

	if _build_bar.visible and _build_system != null and is_instance_valid(_build_system):
		_build_place_btn.disabled = not bool(_build_system.call("is_valid_placement"))

	if _game_started and not _paused and not _death_visible and not _title_overlay.visible and not _craft_overlay.visible:
		if Input.is_action_just_pressed("craft_menu"):
			_toggle_craft()
		if Input.is_action_just_pressed("build_mode"):
			_toggle_build_palette()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		if _title_overlay.visible or _death_visible:
			return
		if _paused:
			_close_pause()
		elif _craft_overlay.visible:
			_close_craft()
		elif _build_palette.visible:
			_hide_build_palette()
		elif _build_system != null and bool(_build_system.get("active")):
			_build_system.call("cancel")
		else:
			_open_pause()
		get_viewport().set_input_as_handled()
	elif key.keycode >= KEY_1 and key.keycode <= KEY_6:
		if _game_started and not _paused and not _death_visible:
			Inventory.select(key.keycode - KEY_1)
			get_viewport().set_input_as_handled()

func _update_stats() -> void:
	if not is_instance_valid(_player):
		return
	var health := float(_player.get("health"))
	var hunger := float(_player.get("hunger"))
	var thirst := float(_player.get("thirst"))
	var warmth := float(_player.get("warmth"))
	_set_bar("health", health)
	_set_bar("hunger", hunger)
	_set_bar("thirst", thirst)
	_set_bar("warmth", warmth)

func _set_bar(key: String, value: float) -> void:
	if not _bars.has(key):
		return
	var bar: ProgressBar = _bars[key]
	var label: Label = _bar_values[key]
	bar.value = clampf(value, 0.0, 100.0)
	label.text = str(int(round(value)))

func _update_hotbar() -> void:
	var bar: Array = Inventory.hotbar
	var selected: int = Inventory.selected
	for i in range(_hotbar_buttons.size()):
		var button: Button = _hotbar_buttons[i]
		var id: String = str(bar[i]) if i < bar.size() else ""
		if id.is_empty():
			button.text = "%d\n-" % (i + 1)
			button.disabled = true
			button.add_theme_stylebox_override("normal", _hotbar_style(false, true))
			button.add_theme_stylebox_override("hover", _hotbar_style(false, true))
		else:
			var def: Dictionary = Inventory.get_def(id)
			button.text = "%d\n%s" % [i + 1, str(def.get("short", id))]
			button.disabled = false
			var is_selected := i == selected
			button.add_theme_stylebox_override("normal", _hotbar_style(is_selected, false))
			button.add_theme_stylebox_override("hover", _hotbar_style(true, false))
			button.add_theme_color_override("font_color", COL_ACCENT if is_selected else COL_TEXT)

func _update_resources() -> void:
	if _resource_label == null:
		return
	_resource_label.text = "WOOD %d   STONE %d   FIBER %d\nFLINT %d   CRYSTAL %d" % [
		Inventory.count("wood"),
		Inventory.count("stone"),
		Inventory.count("fiber"),
		Inventory.count("flint"),
		Inventory.count("crystal"),
	]

func _on_inventory_changed() -> void:
	_update_hotbar()
	_update_resources()
	if _craft_overlay != null and _craft_overlay.visible:
		call_deferred("_refresh_craft")

func _on_selection_changed(_index: int) -> void:
	_update_hotbar()

func _on_hotbar_pressed(index: int) -> void:
	var bar: Array = Inventory.hotbar
	if index < 0 or index >= bar.size():
		return
	if str(bar[index]).is_empty():
		return
	Inventory.select(index)

func _on_eat_pressed() -> void:
	if is_instance_valid(_player) and _player.has_method("eat_best"):
		_player.call("eat_best")
	else:
		toast("No survivor to feed.")

func _on_heal_pressed() -> void:
	if is_instance_valid(_player) and _player.has_method("heal"):
		_player.call("heal")
	else:
		toast("No survivor to heal.")

func _on_interact_hint(text: String) -> void:
	_interact_hint_label.text = text
	_interact_hint_label.visible = not text.is_empty()

func _on_player_died() -> void:
	show_death()

func show_death() -> void:
	if _death_visible:
		return
	if _paused:
		_close_pause()
	_close_craft()
	_hide_build_palette()
	if _build_system != null and bool(_build_system.get("active")):
		_build_system.call("cancel")
	_death_visible = true
	var days := 1
	if _world != null and is_instance_valid(_world):
		days = int(_world.get("day"))
	_death_day_label.text = "You survived %d day%s on the island." % [days, "" if days == 1 else "s"]
	_death_overlay.visible = true
	get_tree().paused = true
	_reset_look()
	_update_input_enabled()

func hide_death() -> void:
	_death_visible = false
	_death_overlay.visible = false
	get_tree().paused = false
	_reset_look()
	_update_input_enabled()

func show_title() -> void:
	if _build_system != null and is_instance_valid(_build_system) and bool(_build_system.get("active")):
		_build_system.call("cancel")
	_game_started = false
	_paused = false
	_death_visible = false
	_craft_overlay.visible = false
	_pause_overlay.visible = false
	_death_overlay.visible = false
	_build_palette.visible = false
	_build_bar.visible = false
	_title_overlay.visible = true
	get_tree().paused = true
	_update_continue_button()
	_reset_look()
	_update_input_enabled()

func hide_title() -> void:
	begin_session()

func toast(text: String) -> void:
	if text.is_empty():
		return
	_toast_label.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_time = 3.4

func _update_input_enabled() -> void:
	if _joystick == null:
		return
	var enabled := _game_started and not _paused and not _death_visible and not _title_overlay.visible and not _craft_overlay.visible
	_joystick.call("set_enabled", enabled)

func _reset_look() -> void:
	_look_touch = -1
	_mouse_look = false
	TouchInput.look_delta = Vector2.ZERO

func _overlay_blocks_look() -> bool:
	if not _game_started or _paused or _death_visible:
		return true
	if _title_overlay.visible or _craft_overlay.visible or _pause_overlay.visible:
		return true
	return false

func _on_look_gui_input(event: InputEvent) -> void:
	if _overlay_blocks_look():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var joystick_rect := Rect2(Vector2(14.0, size.y - 254.0), Vector2(240.0, 240.0))
			if joystick_rect.has_point(touch.position):
				return
			if _look_touch == -1:
				_look_touch = touch.index
			accept_event()
		elif touch.index == _look_touch:
			_look_touch = -1
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _look_touch:
			TouchInput.add_look(drag.relative)
			accept_event()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_look = button.pressed
			accept_event()
		elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			TouchInput.queue_attack()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_look:
		var motion := event as InputEventMouseMotion
		TouchInput.add_look(motion.relative)
		accept_event()

func _update_continue_button() -> void:
	_continue_btn.disabled = not SaveManager.has_save()

func _play_click() -> void:
	AudioManager.play("click", -14.0, 1.0)

# --- UI construction -------------------------------------------------------

func _style_box(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 10, border_width: int = 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	return box

func _panel(bg: Color, border: Color, radius: int = 12) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style_box(bg, border, radius))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel

func _label(text: String, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(text: String, min_size: Vector2 = Vector2(150, 52), accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	var normal_bg := COL_ACCENT.darkened(0.10) if accent else COL_ROW
	var normal_fg := Color(0.08, 0.06, 0.04) if accent else COL_TEXT
	button.add_theme_color_override("font_color", normal_fg)
	button.add_theme_color_override("font_hover_color", normal_fg)
	button.add_theme_color_override("font_pressed_color", normal_fg)
	button.add_theme_color_override("font_disabled_color", COL_MUTED)
	button.add_theme_stylebox_override("normal", _style_box(normal_bg, COL_BORDER, 9))
	button.add_theme_stylebox_override("hover", _style_box(normal_bg.lightened(0.10), COL_ACCENT, 9))
	button.add_theme_stylebox_override("pressed", _style_box(normal_bg.darkened(0.14), COL_ACCENT, 9))
	button.add_theme_stylebox_override("disabled", _style_box(Color(0.10, 0.12, 0.12, 0.80), Color(0.20, 0.24, 0.24, 0.50), 9))
	button.pressed.connect(_play_click)
	return button

func _place(control: Control, anchor: Vector2, offsets: Rect2) -> void:
	control.anchor_left = anchor.x
	control.anchor_top = anchor.y
	control.anchor_right = anchor.x
	control.anchor_bottom = anchor.y
	control.offset_left = offsets.position.x
	control.offset_top = offsets.position.y
	control.offset_right = offsets.position.x + offsets.size.x
	control.offset_bottom = offsets.position.y + offsets.size.y

func _make_modal(dim_color: Color) -> Array:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	var background := ColorRect.new()
	background.color = dim_color
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	return [overlay, center]

func _build_ui() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var look_catcher := Control.new()
	look_catcher.name = "LookCatcher"
	look_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	look_catcher.gui_input.connect(_on_look_gui_input)
	add_child(look_catcher)

	_build_stats_panel()
	_build_day_label()
	_build_utility_bar()
	_build_joystick()
	_build_hotbar()
	_build_action_buttons()
	_build_hint_and_toast()
	_build_build_ui()
	_build_craft_overlay()
	_build_pause_overlay()
	_build_death_overlay()
	_build_title_overlay()
	_build_confirmations()

	_title_overlay.visible = true
	_craft_overlay.visible = false
	_pause_overlay.visible = false
	_death_overlay.visible = false
	_build_palette.visible = false
	_build_bar.visible = false
	_toast_panel.visible = false
	_interact_hint_label.visible = false

func _build_stats_panel() -> void:
	var stats_panel := _panel(COL_BG, COL_BORDER)
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_panel.custom_minimum_size = Vector2(286, 0)
	_place(stats_panel, Vector2.ZERO, Rect2(14, 12, 286, 0))
	add_child(stats_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	stats_panel.add_child(box)
	var title := _label("SURVIVOR", 12, COL_MUTED)
	box.add_child(title)
	_add_stat_bar(box, "health", "HP", Color(0.80, 0.27, 0.22))
	_add_stat_bar(box, "hunger", "FOOD", Color(0.86, 0.58, 0.20))
	_add_stat_bar(box, "thirst", "WATER", Color(0.28, 0.60, 0.86))
	_add_stat_bar(box, "warmth", "WARM", Color(0.92, 0.78, 0.32))
	_resource_label = _label("", 11, COL_MUTED)
	box.add_child(_resource_label)

func _add_stat_bar(parent: VBoxContainer, key: String, caption: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var name_label := _label(caption, 12, COL_MUTED)
	name_label.custom_minimum_size = Vector2(52, 0)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(168, 17)
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.02, 0.04, 0.04, 0.85)
	background.set_corner_radius_all(5)
	background.border_color = Color(0.20, 0.26, 0.26, 0.7)
	background.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	var value_label := _label("100", 12, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.custom_minimum_size = Vector2(30, 0)
	row.add_child(value_label)
	_bars[key] = bar
	_bar_values[key] = value_label

func _build_day_label() -> void:
	_day_label = _label("DAY 1   08:00", 16, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_day_label.add_theme_constant_override("outline_size", 5)
	_day_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_place(_day_label, Vector2(0.5, 0.0), Rect2(-150, 14, 300, 34))
	add_child(_day_label)

func _build_utility_bar() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_place(bar, Vector2(1, 0), Rect2(-448, 12, 432, 50))
	add_child(bar)
	var craft_button := _button("CRAFT", Vector2(88, 48))
	craft_button.pressed.connect(_open_craft)
	bar.add_child(craft_button)
	var build_button := _button("BUILD", Vector2(88, 48))
	build_button.pressed.connect(_toggle_build_palette)
	bar.add_child(build_button)
	var eat_button := _button("EAT", Vector2(72, 48))
	eat_button.pressed.connect(_on_eat_pressed)
	bar.add_child(eat_button)
	var heal_button := _button("HEAL", Vector2(72, 48))
	heal_button.pressed.connect(_on_heal_pressed)
	bar.add_child(heal_button)
	_pause_btn = _button("MENU", Vector2(76, 48))
	_pause_btn.pressed.connect(_toggle_pause)
	bar.add_child(_pause_btn)

func _build_joystick() -> void:
	var script_resource: GDScript = JOYSTICK_SCRIPT
	var instance := script_resource.new() as Control
	if instance == null:
		return
	_joystick = instance
	_joystick.name = "Joystick"
	_joystick.custom_minimum_size = Vector2(240, 240)
	_place(_joystick, Vector2(0, 1), Rect2(14, -254, 240, 240))
	add_child(_joystick)
	_joystick.call("set_enabled", false)

func _build_hotbar() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_place(bar, Vector2(0.5, 1), Rect2(-240, -94, 480, 76))
	add_child(bar)
	_hotbar_buttons.clear()
	for i in range(6):
		var button := _button("%d\n-" % (i + 1), Vector2(75, 72))
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(_on_hotbar_pressed.bind(i))
		bar.add_child(button)
		_hotbar_buttons.append(button)

func _build_action_buttons() -> void:
	var attack_button := _button("ATTACK", Vector2(104, 104), true)
	attack_button.add_theme_font_size_override("font_size", 18)
	attack_button.pressed.connect(_on_attack_pressed)
	_place(attack_button, Vector2(1, 1), Rect2(-128, -128, 104, 104))
	add_child(attack_button)

	var interact_button := _button("USE", Vector2(92, 92))
	interact_button.add_theme_font_size_override("font_size", 18)
	interact_button.pressed.connect(_on_interact_pressed)
	_place(interact_button, Vector2(1, 1), Rect2(-232, -120, 92, 92))
	add_child(interact_button)

	var jump_button := _button("JUMP", Vector2(80, 80))
	jump_button.add_theme_font_size_override("font_size", 14)
	jump_button.pressed.connect(_on_jump_pressed)
	_place(jump_button, Vector2(1, 1), Rect2(-122, -228, 80, 80))
	add_child(jump_button)

func _build_hint_and_toast() -> void:
	_interact_hint_label = _label("", 16, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_interact_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_interact_hint_label.add_theme_constant_override("outline_size", 5)
	_interact_hint_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_place(_interact_hint_label, Vector2(0.5, 1), Rect2(-300, -142, 600, 38))
	add_child(_interact_hint_label)

	var crosshair := _label("+", 20, Color(1.0, 1.0, 1.0, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(crosshair, Vector2(0.5, 0.5), Rect2(-12, -12, 24, 24))
	add_child(crosshair)

	_toast_panel = _panel(Color(0.035, 0.065, 0.065, 0.94), COL_BORDER, 10)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.custom_minimum_size = Vector2(520, 48)
	_place(_toast_panel, Vector2(0.5, 0.0), Rect2(-260, 76, 520, 48))
	add_child(_toast_panel)
	_toast_label = _label("", 15, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)

func _build_build_ui() -> void:
	_build_bar = _panel(COL_PANEL, COL_ACCENT, 10)
	_build_bar.custom_minimum_size = Vector2(620, 60)
	_place(_build_bar, Vector2(0.5, 1), Rect2(-310, -210, 620, 60))
	add_child(_build_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_build_bar.add_child(row)
	_build_label = _label("PLACING", 15, COL_ACCENT)
	_build_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_build_label)
	var rotate_button := _button("ROTATE", Vector2(92, 40))
	rotate_button.pressed.connect(_rotate_build)
	row.add_child(rotate_button)
	_build_place_btn = _button("PLACE", Vector2(88, 40), true)
	_build_place_btn.pressed.connect(_place_build)
	row.add_child(_build_place_btn)
	var cancel_button := _button("CANCEL", Vector2(92, 40))
	cancel_button.pressed.connect(_cancel_build)
	row.add_child(cancel_button)

	_build_palette = _panel(COL_PANEL, COL_BORDER, 14)
	_build_palette.custom_minimum_size = Vector2(520, 392)
	_place(_build_palette, Vector2(0.5, 0.5), Rect2(-260, -196, 520, 392))
	add_child(_build_palette)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_build_palette.add_child(box)
	var title := _label("BUILD", 24, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title)
	var subtitle := _label("Choose a piece, aim at the ground, then place.", 13, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(subtitle)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(grid)
	_add_build_choice(grid, "CAMPFIRE", "campfire")
	_add_build_choice(grid, "WALL", "wall")
	_add_build_choice(grid, "DOOR", "door")
	_add_build_choice(grid, "FLOOR", "floor")
	var close_button := _button("CLOSE", Vector2(160, 44))
	close_button.pressed.connect(_hide_build_palette)
	box.add_child(close_button)

func _add_build_choice(parent: GridContainer, caption: String, piece: String) -> void:
	var button := _button(caption, Vector2(230, 74))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_start_build.bind(piece))
	parent.add_child(button)

func _build_craft_overlay() -> void:
	var modal := _make_modal(Color(0.015, 0.035, 0.035, 0.74))
	_craft_overlay = modal[0] as Control
	var center := modal[1] as CenterContainer
	add_child(_craft_overlay)
	var panel := _panel(COL_PANEL, COL_BORDER, 14)
	panel.custom_minimum_size = Vector2(800, 544)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)
	var title := _label("CRAFTING", 28, COL_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := _button("X", Vector2(52, 44))
	close_button.pressed.connect(_close_craft)
	header.add_child(close_button)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	_tab_buttons.clear()
	for category in Crafting.CATEGORIES:
		var tab := _button(str(category).to_upper(), Vector2(170, 44))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_set_craft_tab.bind(str(category)))
		tabs.add_child(tab)
		_tab_buttons[str(category)] = tab

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 348)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_recipe_list = VBoxContainer.new()
	_recipe_list.add_theme_constant_override("separation", 8)
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_recipe_list)

	var footer := _label("Gather wood, stone and fibre by hitting trees, rocks and bushes.", 12, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(footer)

func _build_pause_overlay() -> void:
	var modal := _make_modal(Color(0.010, 0.025, 0.025, 0.78))
	_pause_overlay = modal[0] as Control
	var center := modal[1] as CenterContainer
	add_child(_pause_overlay)
	var panel := _panel(COL_PANEL, COL_BORDER, 14)
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := _label("PAUSED", 30, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title)
	var subtitle := _label("The island waits.", 13, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(subtitle)

	var resume_button := _button("RESUME", Vector2(400, 52), true)
	resume_button.pressed.connect(_close_pause)
	box.add_child(resume_button)
	var save_button := _button("SAVE GAME", Vector2(400, 48))
	save_button.pressed.connect(_on_save_pressed)
	box.add_child(save_button)
	var new_button := _button("NEW GAME", Vector2(400, 48))
	new_button.pressed.connect(_request_new_game)
	box.add_child(new_button)
	var reset_button := _button("RESET ISLAND", Vector2(400, 48))
	reset_button.pressed.connect(_request_reset)
	box.add_child(reset_button)
	var title_button := _button("QUIT TO TITLE", Vector2(400, 48))
	title_button.pressed.connect(_on_title_pressed)
	box.add_child(title_button)

	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 10)
	box.add_child(volume_row)
	var volume_label := _label("VOLUME", 13, COL_MUTED)
	volume_label.custom_minimum_size = Vector2(80, 0)
	volume_row.add_child(volume_label)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.05
	_volume_slider.value = 0.8
	_volume_slider.custom_minimum_size = Vector2(280, 28)
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.value_changed.connect(_on_volume_changed)
	volume_row.add_child(_volume_slider)

	var quit_button := _button("QUIT GAME", Vector2(400, 44))
	quit_button.pressed.connect(_on_quit_pressed)
	box.add_child(quit_button)

func _build_death_overlay() -> void:
	var modal := _make_modal(Color(0.10, 0.015, 0.010, 0.80))
	_death_overlay = modal[0] as Control
	var center := modal[1] as CenterContainer
	add_child(_death_overlay)
	var panel := _panel(Color(0.12, 0.045, 0.040, 0.98), Color(0.50, 0.20, 0.16, 0.9), 14)
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := _label("YOU DIED", 40, Color(0.94, 0.42, 0.30), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title)
	_death_day_label = _label("", 16, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_death_day_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_death_day_label)
	var hint := _label("Your pack is kept. The island is not.", 13, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(hint)
	var respawn_button := _button("RESPAWN", Vector2(400, 54), true)
	respawn_button.pressed.connect(_on_respawn_pressed)
	box.add_child(respawn_button)
	var title_button := _button("QUIT TO TITLE", Vector2(400, 48))
	title_button.pressed.connect(_on_title_pressed)
	box.add_child(title_button)

func _build_title_overlay() -> void:
	var modal := _make_modal(Color(0.020, 0.045, 0.050, 0.92))
	_title_overlay = modal[0] as Control
	var center := modal[1] as CenterContainer
	add_child(_title_overlay)
	var panel := _panel(Color(0.045, 0.075, 0.075, 0.98), COL_BORDER, 16)
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := _label("EMBER ISLE", 58, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title)
	var subtitle := _label("SURVIVE THE ISLAND", 16, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(subtitle)
	var rule := ColorRect.new()
	rule.color = Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.35)
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	var blurb := _label("Gather. Craft. Build a shelter.\nKeep the fire alive when the wolves come.", 15, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(blurb)

	_continue_btn = _button("CONTINUE", Vector2(440, 56), true)
	_continue_btn.pressed.connect(_on_continue_pressed)
	box.add_child(_continue_btn)
	var new_button := _button("NEW GAME", Vector2(440, 54))
	new_button.pressed.connect(_request_new_game)
	box.add_child(new_button)
	var quit_button := _button("QUIT", Vector2(440, 48))
	quit_button.pressed.connect(_on_quit_pressed)
	box.add_child(quit_button)

	var controls := _label("Touch: left stick moves, drag the screen to look, buttons act.\nKeyboard: WASD, Space, F attack, E interact, C craft, B build.", 12, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(controls)
	var credit := _label("An original offline prototype. CC0 models, procedural sound.", 11, Color(0.45, 0.52, 0.50), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(credit)

func _build_confirmations() -> void:
	_new_confirm = ConfirmationDialog.new()
	_new_confirm.title = "Start a new game?"
	_new_confirm.dialog_text = "This replaces the current island and save. Your pack will be reset."
	_new_confirm.ok_button_text = "START NEW"
	_new_confirm.cancel_button_text = "CANCEL"
	_new_confirm.confirmed.connect(_emit_new_game)
	add_child(_new_confirm)

	_reset_confirm = ConfirmationDialog.new()
	_reset_confirm.title = "Reset the island?"
	_reset_confirm.dialog_text = "Everything you built and gathered will be lost. A fresh island will be generated."
	_reset_confirm.ok_button_text = "RESET"
	_reset_confirm.cancel_button_text = "CANCEL"
	_reset_confirm.confirmed.connect(_emit_reset)
	add_child(_reset_confirm)

# --- HUD actions -----------------------------------------------------------

func _on_attack_pressed() -> void:
	TouchInput.queue_attack()

func _on_interact_pressed() -> void:
	TouchInput.queue_interact()

func _on_jump_pressed() -> void:
	TouchInput.queue_jump()

func _on_save_pressed() -> void:
	save_requested.emit()

func _on_volume_changed(value: float) -> void:
	AudioManager.set_master_volume(value)

func _on_quit_pressed() -> void:
	quit_requested.emit()

func _on_title_pressed() -> void:
	title_requested.emit()

func _on_respawn_pressed() -> void:
	respawn_requested.emit()

func _on_continue_pressed() -> void:
	continue_requested.emit()

func _request_new_game() -> void:
	if _game_started or SaveManager.has_save():
		_new_confirm.popup_centered()
	else:
		new_game_requested.emit()

func _request_reset() -> void:
	_reset_confirm.popup_centered()

func _emit_new_game() -> void:
	new_game_requested.emit()

func _emit_reset() -> void:
	reset_requested.emit()

func _toggle_pause() -> void:
	if _paused:
		_close_pause()
	else:
		_open_pause()

func _open_pause() -> void:
	if not _game_started or _paused or _death_visible or _title_overlay.visible:
		return
	_paused = true
	_pause_overlay.visible = true
	get_tree().paused = true
	_reset_look()
	_update_input_enabled()
	pause_changed.emit(true)

func _close_pause() -> void:
	if not _paused:
		return
	_paused = false
	_pause_overlay.visible = false
	get_tree().paused = false
	_reset_look()
	_update_input_enabled()
	pause_changed.emit(false)

func _toggle_craft() -> void:
	if _craft_overlay.visible:
		_close_craft()
	else:
		_open_craft()

func _open_craft() -> void:
	if not _game_started or _paused or _death_visible or _title_overlay.visible:
		return
	_hide_build_palette()
	if _build_system != null and bool(_build_system.get("active")):
		_build_system.call("cancel")
	_craft_overlay.visible = true
	get_tree().paused = true
	_reset_look()
	_update_input_enabled()
	_set_craft_tab(_craft_tab)
	_refresh_craft()

func _close_craft() -> void:
	if not _craft_overlay.visible:
		return
	_craft_overlay.visible = false
	if not _paused and not _death_visible and not _title_overlay.visible:
		get_tree().paused = false
	_update_input_enabled()

func _set_craft_tab(category: String) -> void:
	_craft_tab = category
	for key in _tab_buttons.keys():
		var button: Button = _tab_buttons[key]
		_style_tab(button, str(key) == category)
	if _craft_overlay.visible:
		_refresh_craft()

func _style_tab(button: Button, active: bool) -> void:
	var bg := COL_ACCENT if active else COL_ROW
	var fg := Color(0.08, 0.06, 0.04) if active else COL_TEXT
	button.add_theme_color_override("font_color", fg)
	button.add_theme_color_override("font_hover_color", fg)
	button.add_theme_color_override("font_pressed_color", fg)
	button.add_theme_stylebox_override("normal", _style_box(bg, COL_BORDER, 8))
	button.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.08), COL_ACCENT, 8))
	button.add_theme_stylebox_override("pressed", _style_box(bg.darkened(0.10), COL_ACCENT, 8))

func _refresh_craft() -> void:
	if _recipe_list == null:
		return
	for child in _recipe_list.get_children():
		_recipe_list.remove_child(child)
		child.queue_free()
	var ids: Array = Crafting.recipes_in(_craft_tab)
	if ids.is_empty():
		_recipe_list.add_child(_label("Nothing here yet.", 14, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		return
	for recipe_id in ids:
		_recipe_list.add_child(_make_recipe_row(str(recipe_id)))

func _make_recipe_row(recipe_id: String) -> PanelContainer:
	var recipe: Dictionary = Crafting.get_recipe(recipe_id)
	var row := _panel(COL_ROW, COL_BORDER, 10)
	row.custom_minimum_size = Vector2(740, 92)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	row.add_child(outer)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(info)
	var name_label := _label(str(recipe.get("name", recipe_id)), 18, COL_TEXT)
	info.add_child(name_label)
	var desc := _label(str(recipe.get("desc", "")), 12, COL_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var costs := _label(Crafting.format_costs(recipe.get("costs", {})), 13, COL_ACCENT)
	info.add_child(costs)

	var is_build := str(recipe.get("action", "craft")) == "build"
	var action := _button("BUILD" if is_build else "CRAFT", Vector2(118, 48), true)
	action.disabled = not Crafting.can_craft(recipe_id)
	if is_build:
		var piece := Crafting.build_piece_for(recipe_id)
		action.pressed.connect(_start_build.bind(piece))
	else:
		action.pressed.connect(_craft_recipe.bind(recipe_id))
	outer.add_child(action)
	return row

func _craft_recipe(recipe_id: String) -> void:
	if Crafting.craft(recipe_id):
		var recipe: Dictionary = Crafting.get_recipe(recipe_id)
		toast("Crafted %s." % str(recipe.get("name", recipe_id)))
	else:
		toast("Not enough materials.")
	_refresh_craft()

func _start_build(piece: String) -> void:
	if _build_system == null or not is_instance_valid(_build_system):
		toast("Building is not available.")
		return
	if _craft_overlay.visible:
		_close_craft()
	_hide_build_palette()
	_build_system.call("begin", piece)

func _hide_build_palette() -> void:
	if _build_palette != null:
		_build_palette.visible = false

func _toggle_build_palette() -> void:
	if not _game_started or _paused or _death_visible or _title_overlay.visible:
		return
	if _build_palette.visible:
		_hide_build_palette()
		return
	_build_palette.visible = true

func _on_build_state(active: bool, piece: String) -> void:
	if _build_bar == null:
		return
	_build_bar.visible = active
	if active:
		_build_label.text = "PLACING %s" % piece.to_upper()
		_build_palette.visible = false

func _rotate_build() -> void:
	if _build_system != null and is_instance_valid(_build_system):
		_build_system.call("rotate_piece")

func _place_build() -> void:
	if _build_system != null and is_instance_valid(_build_system):
		_build_system.call("place")

func _cancel_build() -> void:
	if _build_system != null and is_instance_valid(_build_system):
		_build_system.call("cancel")
	_build_bar.visible = false

# --- Session transitions ---------------------------------------------------

func begin_session() -> void:
	_game_started = true
	_paused = false
	_death_visible = false
	_title_overlay.visible = false
	_pause_overlay.visible = false
	_death_overlay.visible = false
	_craft_overlay.visible = false
	_build_palette.visible = false
	_build_bar.visible = false
	get_tree().paused = false
	_reset_look()
	_update_continue_button()
	_update_input_enabled()

func _hotbar_style(selected: bool, empty: bool) -> StyleBoxFlat:
	var bg := COL_ROW
	var border := COL_BORDER
	if empty:
		bg = Color(0.070, 0.090, 0.090, 0.72)
		border = Color(0.16, 0.20, 0.20, 0.50)
	elif selected:
		bg = Color(0.20, 0.26, 0.18, 0.98)
		border = COL_ACCENT
	var box := _style_box(bg, border, 9)
	box.content_margin_left = 4.0
	box.content_margin_right = 4.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	return box

