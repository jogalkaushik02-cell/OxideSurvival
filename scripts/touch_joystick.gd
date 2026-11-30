extends Control
## Virtual analog stick drawn with _draw(). Feeds the TouchInput autoload.
## Works with touch and (for desktop testing) left-mouse drag.

const MAX_RADIUS := 84.0
const KNOB_RADIUS := 34.0
const DEADZONE := 0.12

var _enabled: bool = false
var _touch_index: int = -1
var _center := Vector2.ZERO
var _offset := Vector2.ZERO
var _dragging: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_center = size * 0.5
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_center = size * 0.5
		queue_redraw()

func set_enabled(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	if not _enabled:
		_release()
	queue_redraw()

func is_enabled() -> bool:
	return _enabled

func _release() -> void:
	_touch_index = -1
	_dragging = false
	_offset = Vector2.ZERO
	TouchInput.move = Vector2.ZERO
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index == -1:
				_touch_index = touch.index
				_dragging = true
				_update_from_local(touch.position)
				accept_event()
		elif touch.index == _touch_index:
			_release()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_from_local(drag.position)
			accept_event()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_touch_index = 0
				_dragging = true
				_update_from_local(button.position)
			elif _dragging:
				_release()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		_update_from_local(motion.position)
		accept_event()

func _update_from_local(local: Vector2) -> void:
	var delta := local - _center
	if delta.length() > MAX_RADIUS:
		delta = delta.normalized() * MAX_RADIUS
	_offset = delta
	var value := delta / MAX_RADIUS
	var length := value.length()
	if length < DEADZONE:
		value = Vector2.ZERO
	else:
		var scaled := clampf((length - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)
		value = value.normalized() * scaled
	TouchInput.move = Vector2(value.x, -value.y)
	queue_redraw()

func _draw() -> void:
	var alpha := 0.18 if _enabled else 0.07
	draw_circle(_center, MAX_RADIUS + 12.0, Color(0.02, 0.05, 0.05, 0.30))
	draw_circle(_center, MAX_RADIUS, Color(0.86, 0.95, 0.90, alpha))
	draw_arc(_center, MAX_RADIUS, 0.0, TAU, 48, Color(0.92, 1.0, 0.95, (0.38 if _enabled else 0.12)), 2.0)
	draw_circle(_center + _offset, KNOB_RADIUS, Color(0.95, 0.72, 0.35, (0.55 if _enabled else 0.20)))
	draw_arc(_center + _offset, KNOB_RADIUS, 0.0, TAU, 32, Color(1.0, 0.87, 0.58, (0.72 if _enabled else 0.20)), 2.0)
