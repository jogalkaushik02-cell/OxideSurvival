extends Node3D
## Build mode: ghost preview, grid snapping, material costs and persistence.

signal state_changed(active: bool, piece: String)
signal message(text: String)

const BUILD_PIECE_SCENE := preload("res://scenes/BuildPiece.tscn")
const CAMPFIRE_SCENE := preload("res://scenes/Campfire.tscn")

const PIECE_RECIPE: Dictionary = {
	"campfire": "build_campfire",
	"wall": "build_wall",
	"door": "build_door",
	"floor": "build_floor",
}

var active: bool = false
var piece_type: String = ""
var yaw: float = 0.0

var pieces_root: Node3D
var _ghost: Node3D
var _ghost_mat: StandardMaterial3D
var _ghost_valid: bool = false
var _placement_point := Vector3.ZERO
var _player: Node3D
var _world: Node

func _ready() -> void:
	add_to_group("build_system")
	pieces_root = Node3D.new()
	pieces_root.name = "Pieces"
	add_child(pieces_root)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(0.35, 1.0, 0.45, 0.42)
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

func begin(piece: String) -> void:
	if not PIECE_RECIPE.has(piece):
		return
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_world = get_tree().get_first_node_in_group("world")
	if _player == null or _world == null:
		message.emit("The island is not ready yet.")
		return
	_clear_ghost()
	active = true
	piece_type = piece
	yaw = 0.0
	_build_ghost()
	state_changed.emit(true, piece_type)

func cancel() -> void:
	_clear_ghost()
	active = false
	piece_type = ""
	_ghost_valid = false
	state_changed.emit(false, "")

func rotate_piece() -> void:
	if not active:
		return
	yaw = wrapf(yaw + PI * 0.5, 0.0, TAU)
	if _ghost != null:
		_ghost.rotation.y = yaw

func place() -> bool:
	if not active or _ghost == null:
		return false
	if not _ghost_valid:
		message.emit("Cannot place here.")
		return false
	var costs := _costs()
	if not Inventory.pay(costs):
		message.emit("Not enough materials.")
		return false
	if piece_type == "campfire":
		spawn_campfire(_placement_point, yaw)
	else:
		spawn_piece(piece_type, _placement_point, yaw, 1, false)
	AudioManager.play("place", -2.0, 1.0)
	message.emit("Placed %s." % _piece_name(piece_type))
	_ghost_valid = false
	return true

func is_valid_placement() -> bool:
	return _ghost_valid

func get_active_piece() -> String:
	return piece_type

func _process(_delta: float) -> void:
	if active:
		_update_ghost()

func _update_ghost() -> void:
	if _ghost == null:
		return
	if not is_instance_valid(_player) or not is_instance_valid(_world):
		cancel()
		return
	var camera: Camera3D = null
	if _player.has_method("get_camera"):
		var value: Variant = _player.call("get_camera")
		if value is Camera3D:
			camera = value as Camera3D
	if camera == null:
		_ghost.visible = false
		_ghost_valid = false
		return
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * 14.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var exclude: Array[RID] = []
	if _player is CollisionObject3D:
		exclude.append((_player as CollisionObject3D).get_rid())
	query.exclude = exclude
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		_ghost.visible = false
		_ghost_valid = false
		return
	var point: Vector3 = hit.get("position", Vector3.ZERO)
	var flat := Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z)
	if flat.length() > 7.0:
		_ghost.visible = false
		_ghost_valid = false
		return
	var grid_x := snappedf(point.x, 2.0)
	var grid_z := snappedf(point.z, 2.0)
	var grid_y := _height_at(grid_x, grid_z)
	_placement_point = Vector3(grid_x, grid_y, grid_z)
	_ghost.visible = true
	_ghost.global_position = _placement_point + Vector3.UP * 0.03
	_ghost.rotation.y = yaw
	_ghost_valid = _check_valid(_placement_point)
	var color := Color(0.35, 1.0, 0.45, 0.42) if _ghost_valid else Color(1.0, 0.28, 0.22, 0.42)
	_ghost_mat.albedo_color = color

func _check_valid(pos: Vector3) -> bool:
	if not Inventory.has_items(_costs()):
		return false
	if _height_at(pos.x, pos.z) < 0.35:
		return false
	var player_flat := Vector2(_player.global_position.x - pos.x, _player.global_position.z - pos.z)
	if player_flat.length() < 1.15:
		return false
	for child in pieces_root.get_children():
		if child is Node3D:
			var other := child as Node3D
			var d := Vector2(other.global_position.x - pos.x, other.global_position.z - pos.z).length()
			if d < 1.2:
				return false
	if piece_type == "wall" or piece_type == "door":
		var h1 := _height_at(pos.x - 1.0, pos.z - 1.0)
		var h2 := _height_at(pos.x + 1.0, pos.z - 1.0)
		var h3 := _height_at(pos.x - 1.0, pos.z + 1.0)
		var h4 := _height_at(pos.x + 1.0, pos.z + 1.0)
		var lowest: float = minf(minf(h1, h2), minf(h3, h4))
		var highest: float = maxf(maxf(h1, h2), maxf(h3, h4))
		if highest - lowest > 1.25:
			return false
	return true

func _height_at(x: float, z: float) -> float:
	if _world != null and _world.has_method("sample_height"):
		return float(_world.call("sample_height", x, z))
	return 0.0

func _costs() -> Dictionary:
	var recipe_id: String = str(PIECE_RECIPE.get(piece_type, ""))
	var recipe: Dictionary = Crafting.get_recipe(recipe_id)
	var value: Variant = recipe.get("costs", {})
	if value is Dictionary:
		return value
	return {}

func _build_ghost() -> void:
	_ghost = Node3D.new()
	_ghost.name = "BuildGhost"
	add_child(_ghost)
	match piece_type:
		"wall":
			_ghost_box(Vector3(2.0, 2.4, 0.22), Vector3(0, 1.2, 0))
		"door":
			_ghost_box(Vector3(0.18, 2.4, 0.22), Vector3(-0.91, 1.2, 0))
			_ghost_box(Vector3(0.18, 2.4, 0.22), Vector3(0.91, 1.2, 0))
			_ghost_box(Vector3(2.02, 0.24, 0.24), Vector3(0, 2.28, 0))
			_ghost_box(Vector3(1.62, 2.02, 0.12), Vector3(0, 1.09, 0))
		"floor":
			_ghost_box(Vector3(2.0, 0.2, 2.0), Vector3(0, 0.1, 0))
		"campfire":
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.6
			mesh.bottom_radius = 0.7
			mesh.height = 0.6
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.position = Vector3(0, 0.3, 0)
			mi.material_override = _ghost_mat
			_ghost.add_child(mi)
	_ghost.visible = false

func _ghost_box(size: Vector3, pos: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _ghost_mat
	_ghost.add_child(mi)

func _clear_ghost() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null

func spawn_piece(kind: String, pos: Vector3, rot_y: float, level: int = 1, open: bool = false) -> Node3D:
	var node: Node = BUILD_PIECE_SCENE.instantiate()
	if not (node is Node3D):
		node.queue_free()
		return null
	var piece := node as Node3D
	if piece.has_method("configure"):
		piece.call("configure", kind, level)
	piece.position = pos
	piece.rotation.y = rot_y
	pieces_root.add_child(piece)
	if open and piece.has_method("set_door_open"):
		piece.call("set_door_open", true, true)
	return piece

func spawn_campfire(pos: Vector3, rot_y: float) -> Node3D:
	var node: Node = CAMPFIRE_SCENE.instantiate()
	if not (node is Node3D):
		node.queue_free()
		return null
	var fire := node as Node3D
	fire.position = pos
	fire.rotation.y = rot_y
	pieces_root.add_child(fire)
	return fire

func load_structures(entries: Array) -> void:
	clear_all()
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var data: Dictionary = entry
		var kind := str(data.get("type", ""))
		var pos := _array_to_vector3(data.get("pos", []))
		var rot_y := float(data.get("yaw", 0.0))
		if kind == "campfire":
			spawn_campfire(pos, rot_y)
		elif kind == "wall" or kind == "door" or kind == "floor":
			var level := int(data.get("level", 1))
			var open := bool(data.get("open", false))
			spawn_piece(kind, pos, rot_y, level, open)

func get_save_data() -> Array:
	var entries: Array = []
	for child in pieces_root.get_children():
		if child.has_method("get_save_data"):
			var value: Variant = child.call("get_save_data")
			if value is Dictionary:
				entries.append(value)
	return entries

func clear_all() -> void:
	if active:
		cancel()
	for child in pieces_root.get_children():
		pieces_root.remove_child(child)
		child.queue_free()

func _array_to_vector3(value: Variant) -> Vector3:
	if value is Array:
		var arr: Array = value
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO

func _piece_name(piece: String) -> String:
	match piece:
		"campfire":
			return "Campfire"
		"wall":
			return "Wall"
		"door":
			return "Door"
		"floor":
			return "Floor"
	return piece.capitalize()
