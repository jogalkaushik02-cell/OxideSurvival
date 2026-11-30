extends StaticBody3D
## A placed wall, door or floor. Interact with a hammer to reinforce it.

const UPGRADE_STONE := 4

var piece_type: String = "wall"
var level: int = 1
var _open: bool = false

var _wood_mat: StandardMaterial3D
var _wood_trim_mat: StandardMaterial3D
var _stone_mat: StandardMaterial3D
var _stone_trim_mat: StandardMaterial3D
var _main_boxes: Array[MeshInstance3D] = []
var _trim_boxes: Array[MeshInstance3D] = []
var _door_pivot: Node3D
var _panel_collision: CollisionShape3D
var _door_tween: Tween

func configure(kind: String, start_level: int = 1) -> void:
	piece_type = kind
	level = clampi(start_level, 1, 2)

func _ready() -> void:
	add_to_group("build_pieces")
	collision_layer = 32
	collision_mask = 0
	_wood_mat = Models.make_material(Color(0.55, 0.36, 0.20))
	_wood_trim_mat = Models.make_material(Color(0.35, 0.21, 0.11))
	_stone_mat = Models.make_material(Color(0.52, 0.54, 0.52), 0.0, 0.95)
	_stone_trim_mat = Models.make_material(Color(0.35, 0.37, 0.36), 0.0, 0.95)
	match piece_type:
		"wall":
			_build_wall()
		"door":
			_build_door()
		"floor":
			_build_floor()
	_apply_level()

func _add_box(size: Vector3, pos: Vector3, mat: Material, trim: bool = false, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	var host: Node3D = parent if parent != null else self
	host.add_child(mi)
	if trim:
		_trim_boxes.append(mi)
	else:
		_main_boxes.append(mi)
	return mi

func _add_collision(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = pos
	add_child(collision)
	return collision

func _build_wall() -> void:
	for i in range(5):
		_add_box(Vector3(0.37, 2.28, 0.15), Vector3(-0.8 + 0.4 * float(i), 1.15, 0.0), _wood_mat)
	_add_box(Vector3(2.02, 0.16, 0.24), Vector3(0.0, 0.12, 0.0), _wood_trim_mat, true)
	_add_box(Vector3(2.02, 0.16, 0.24), Vector3(0.0, 2.30, 0.0), _wood_trim_mat, true)
	_add_collision(Vector3(2.0, 2.4, 0.22), Vector3(0.0, 1.2, 0.0))

func _build_floor() -> void:
	for i in range(5):
		_add_box(Vector3(0.38, 0.16, 2.0), Vector3(-0.8 + 0.4 * float(i), 0.08, 0.0), _wood_mat)
	_add_box(Vector3(2.02, 0.12, 0.20), Vector3(0.0, 0.06, 0.95), _wood_trim_mat, true)
	_add_box(Vector3(2.02, 0.12, 0.20), Vector3(0.0, 0.06, -0.95), _wood_trim_mat, true)
	_add_collision(Vector3(2.0, 0.20, 2.0), Vector3(0.0, 0.10, 0.0))

func _build_door() -> void:
	_add_box(Vector3(0.18, 2.40, 0.22), Vector3(-0.91, 1.20, 0.0), _wood_mat)
	_add_box(Vector3(0.18, 2.40, 0.22), Vector3(0.91, 1.20, 0.0), _wood_mat)
	_add_box(Vector3(2.02, 0.24, 0.24), Vector3(0.0, 2.28, 0.0), _wood_mat)
	_add_box(Vector3(2.02, 0.14, 0.26), Vector3(0.0, 2.42, 0.0), _wood_trim_mat, true)
	_add_collision(Vector3(0.18, 2.40, 0.22), Vector3(-0.91, 1.20, 0.0))
	_add_collision(Vector3(0.18, 2.40, 0.22), Vector3(0.91, 1.20, 0.0))
	_add_collision(Vector3(2.02, 0.24, 0.24), Vector3(0.0, 2.28, 0.0))

	_door_pivot = Node3D.new()
	_door_pivot.name = "DoorPivot"
	_door_pivot.position = Vector3(-0.82, 0.0, 0.0)
	add_child(_door_pivot)
	_add_box(Vector3(1.62, 2.02, 0.10), Vector3(0.81, 1.09, 0.0), _wood_mat, false, _door_pivot)
	_add_box(Vector3(1.52, 0.12, 0.12), Vector3(0.81, 1.75, 0.06), _wood_trim_mat, true, _door_pivot)
	_add_box(Vector3(1.52, 0.12, 0.12), Vector3(0.81, 0.45, 0.06), _wood_trim_mat, true, _door_pivot)
	_panel_collision = _add_collision(Vector3(1.62, 2.02, 0.16), Vector3(0.0, 1.09, 0.0))

func _apply_level() -> void:
	var main_mat: StandardMaterial3D = _stone_mat if level >= 2 else _wood_mat
	var trim_mat: StandardMaterial3D = _stone_trim_mat if level >= 2 else _wood_trim_mat
	for mi in _main_boxes:
		mi.material_override = main_mat
	for mi in _trim_boxes:
		mi.material_override = trim_mat

func interact(player: Node) -> void:
	if piece_type == "door":
		set_door_open(not _open)
		AudioManager.play("place", -3.0, 1.25)
		_notify(player, "Door opened." if _open else "Door closed.")
		return
	if _tool_kind() != "hammer":
		_notify(player, "Equip the Builder's Hammer to reinforce this.")
		return
	if level >= 2:
		_notify(player, "This structure is already reinforced with stone.")
		return
	if not Inventory.has_item("stone", UPGRADE_STONE):
		_notify(player, "Need %d stone to reinforce this." % UPGRADE_STONE)
		return
	Inventory.remove_item("stone", UPGRADE_STONE)
	level = 2
	_apply_level()
	AudioManager.play("craft", -2.0, 0.8)
	_notify(player, "Structure reinforced with stone.")

func get_interact_hint(_player: Node) -> String:
	if piece_type == "door":
		return "Close door" if _open else "Open door"
	if level >= 2:
		return "Stone structure"
	if _tool_kind() == "hammer":
		return "Upgrade to stone (%d stone)" % UPGRADE_STONE
	return "Equip hammer to upgrade"

func _tool_kind() -> String:
	var def: Dictionary = Inventory.selected_def()
	return str(def.get("tool_kind", ""))

func set_door_open(value: bool, instant: bool = false) -> void:
	_open = value
	if _panel_collision != null:
		_panel_collision.set_deferred("disabled", _open)
	if _door_pivot == null:
		return
	var target := -1.55 if _open else 0.0
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	if instant:
		_door_pivot.rotation.y = target
		return
	_door_tween = create_tween()
	_door_tween.tween_property(_door_pivot, "rotation:y", target, 0.22).set_trans(Tween.TRANS_SINE)

func is_door_open() -> bool:
	return _open

func get_save_data() -> Dictionary:
	return {
		"type": piece_type,
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"level": level,
		"open": _open,
	}

func _notify(player: Node, text: String) -> void:
	if is_instance_valid(player) and player.has_method("notify"):
		player.call("notify", text)
