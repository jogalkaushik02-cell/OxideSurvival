extends Node
## Central model registry. Every model is optional: callers always provide a
## procedural fallback, so a missing or unimported .glb can never crash the game.

const PATHS: Dictionary = {
	"tree_oak": "res://assets/models/tree_oak.glb",
	"tree_pine": "res://assets/models/tree_pine.glb",
	"tree_palm": "res://assets/models/tree_palm.glb",
	"tree_stump": "res://assets/models/tree_stump.glb",
	"rock_stone": "res://assets/models/rock_stone.glb",
	"rock_moss": "res://assets/models/rock_moss.glb",
	"rock_dark": "res://assets/models/rock_dark.glb",
	"ore_crystal": "res://assets/models/ore_crystal.glb",
	"ore_crystal_b": "res://assets/models/ore_crystal_b.glb",
	"barrel": "res://assets/models/barrel.glb",
	"crate": "res://assets/models/crate.glb",
	"campfire": "res://assets/models/campfire.glb",
	"tool_hatchet": "res://assets/models/tool_hatchet.glb",
	"tool_spear": "res://assets/models/tool_spear.glb",
	"tool_hammer": "res://assets/models/tool_hammer.glb",
	"tool_pickaxe": "res://assets/models/tool_pickaxe.glb",
	"torch": "res://assets/models/torch.glb",
	"bandage": "res://assets/models/bandage.glb",
	"wolf": "res://assets/models/wolf.glb",
	"wood_log": "res://assets/models/wood_log.glb",
	"held_rock": "res://assets/models/held_rock.glb",
}

var _cache: Dictionary = {}

func get_packed(id: String) -> PackedScene:
	if _cache.has(id):
		var cached: Variant = _cache[id]
		if cached is PackedScene:
			return cached
		return null
	var path: String = str(PATHS.get(id, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		_cache[id] = null
		return null
	var res: Resource = load(path)
	if res is PackedScene:
		_cache[id] = res
		return res
	push_warning("Model is not a PackedScene: " + path)
	_cache[id] = null
	return null

func instance_model(id: String) -> Node3D:
	var packed := get_packed(id)
	if packed == null:
		return null
	var node: Node = packed.instantiate()
	if node is Node3D:
		return node as Node3D
	node.queue_free()
	return null

## Scale uniformly so the largest axis equals target_size (metres).
func fit(node: Node3D, target_size: float) -> float:
	var box := node_aabb(node)
	if box.size == Vector3.ZERO:
		return 1.0
	var largest: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	if largest <= 0.0001:
		return 1.0
	var factor: float = target_size / largest
	node.scale *= factor
	return factor

## AABB of every MeshInstance3D below node, expressed in node's parent space.
func node_aabb(node: Node3D) -> AABB:
	var boxes: Array[AABB] = []
	_collect_boxes(node, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var merged: AABB = boxes[0]
	for i in range(1, boxes.size()):
		merged = merged.merge(boxes[i])
	return merged

func _collect_boxes(node: Node, xform: Transform3D, boxes: Array[AABB]) -> void:
	var local := xform
	if node is Node3D:
		local = xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			boxes.append(local * mi.mesh.get_aabb())
	for child in node.get_children():
		_collect_boxes(child, local, boxes)

## Move a fitted model so its lowest point sits at the parent's origin.
func drop_to_ground(node: Node3D) -> void:
	var box := node_aabb(node)
	node.position.y -= box.position.y

## Centre a fitted model on its parent (used for held tools).
func center_on_parent(node: Node3D) -> void:
	var box := node_aabb(node)
	node.position -= box.get_center()

func make_material(color: Color, metallic: float = 0.0, roughness: float = 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat

func add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = make_material(color)
	parent.add_child(mi)
	return mi

func add_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = make_material(color)
	parent.add_child(mi)
	return mi

func add_cylinder(parent: Node3D, top_radius: float, bottom_radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = make_material(color)
	parent.add_child(mi)
	return mi
