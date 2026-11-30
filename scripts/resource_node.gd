extends StaticBody3D
## A harvestable tree, rock, bush or crystal. Visuals use a verified CC0 model
## when available and a procedural fallback otherwise.

const RESPAWN_SECONDS := 150.0

var node_type: String = "tree"
var variant: String = "oak"
var world_ref: Node = null
var variation_seed: int = 1

var max_health: float = 60.0
var health: float = 60.0
var harvested: bool = false

var _visual: Node3D
var _collision: CollisionShape3D
var _rng := RandomNumberGenerator.new()
var _base_scale := Vector3.ONE
var _respawn_left: float = 0.0
var _punch_tween: Tween
var _last_hint_ms: int = 0

func configure(kind: String, variant_name: String, world_node: Node, seed_value: int) -> void:
	node_type = kind
	variant = variant_name
	world_ref = world_node
	variation_seed = seed_value

func _ready() -> void:
	add_to_group("resource_nodes")
	collision_layer = 8
	collision_mask = 0
	_rng.seed = variation_seed
	rotation.y = _rng.randf_range(0.0, TAU)
	max_health = _health_for_type()
	health = max_health
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_visual.scale = Vector3.ONE * _rng.randf_range(0.9, 1.1)
	_base_scale = _visual.scale
	_build_visual()
	_build_collision()

func _health_for_type() -> float:
	match node_type:
		"tree":
			return 65.0
		"rock":
			return 60.0
		"bush":
			return 24.0
		"crystal":
			return 65.0
	return 50.0

func _required_tool() -> String:
	match node_type:
		"tree":
			return "hatchet"
		"rock", "crystal":
			return "pickaxe"
	return ""

func _build_collision() -> void:
	_collision = CollisionShape3D.new()
	match node_type:
		"tree":
			var tree_shape := CylinderShape3D.new()
			tree_shape.radius = 0.38
			tree_shape.height = 2.6
			_collision.shape = tree_shape
			_collision.position.y = 1.3
		"rock":
			var rock_shape := BoxShape3D.new()
			rock_shape.size = Vector3(1.15, 0.9, 1.15)
			_collision.shape = rock_shape
			_collision.position.y = 0.42
		"bush":
			var bush_shape := SphereShape3D.new()
			bush_shape.radius = 0.62
			_collision.shape = bush_shape
			_collision.position.y = 0.55
		"crystal":
			var crystal_shape := CylinderShape3D.new()
			crystal_shape.radius = 0.42
			crystal_shape.height = 1.3
			_collision.shape = crystal_shape
			_collision.position.y = 0.65
	add_child(_collision)

func _build_visual() -> void:
	match node_type:
		"tree":
			_build_tree()
		"rock":
			_build_rock()
		"bush":
			_build_bush()
		"crystal":
			_build_crystal()

func _build_tree() -> void:
	var model_id := "tree_" + variant
	var target := 4.4
	if variant == "pine":
		target = 5.6
	elif variant == "palm":
		target = 5.2
	var model: Node3D = Models.instance_model(model_id)
	if model != null:
		_visual.add_child(model)
		Models.fit(model, target)
		Models.drop_to_ground(model)
		return
	if variant == "palm":
		Models.add_cylinder(_visual, 0.13, 0.20, 4.4, Vector3(0, 2.2, 0), Color(0.42, 0.30, 0.18))
		for i in range(6):
			var angle := TAU * float(i) / 6.0
			var leaf: MeshInstance3D = Models.add_box(
				_visual, Vector3(2.2, 0.06, 0.34),
				Vector3(cos(angle) * 0.75, 4.45, sin(angle) * 0.75),
				Color(0.18, 0.48, 0.20), Vector3(0.0, angle, 0.18)
			)
			leaf.rotation = Vector3(0.0, angle, 0.18)
		Models.add_sphere(_visual, 0.22, Vector3(0.0, 4.35, 0.0), Color(0.55, 0.38, 0.18))
		return
	var trunk_color := Color(0.36, 0.24, 0.14)
	Models.add_cylinder(_visual, 0.18, 0.28, 2.8, Vector3(0, 1.4, 0), trunk_color)
	var leaf_color := Color(0.20, 0.44, 0.20) if variant == "oak" else Color(0.13, 0.32, 0.20)
	Models.add_sphere(_visual, 1.10, Vector3(0.0, 2.8, 0.0), leaf_color)
	Models.add_sphere(_visual, 0.82, Vector3(0.55, 3.35, 0.15), leaf_color.lightened(0.08))
	Models.add_sphere(_visual, 0.70, Vector3(-0.50, 3.25, -0.20), leaf_color.darkened(0.06))
	if variant == "pine":
		for i in range(3):
			var cone := CylinderMesh.new()
			cone.top_radius = 0.05
			cone.bottom_radius = 1.2 - float(i) * 0.28
			cone.height = 1.5
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.position.y = 2.4 + float(i) * 0.95
			mi.material_override = Models.make_material(leaf_color)
			_visual.add_child(mi)

func _build_rock() -> void:
	var model_id := "rock_stone"
	if variant == "moss":
		model_id = "rock_moss"
	elif variant == "dark":
		model_id = "rock_dark"
	var model: Node3D = Models.instance_model(model_id)
	if model != null:
		_visual.add_child(model)
		Models.fit(model, 1.25)
		Models.drop_to_ground(model)
		return
	var color := Color(0.48, 0.50, 0.47)
	if variant == "moss":
		color = Color(0.36, 0.45, 0.32)
	elif variant == "dark":
		color = Color(0.32, 0.34, 0.36)
	var mi: MeshInstance3D = Models.add_sphere(_visual, 0.72, Vector3(0, 0.42, 0), color)
	mi.scale = Vector3(1.2, 0.72, 1.0)
	var second: MeshInstance3D = Models.add_sphere(_visual, 0.42, Vector3(0.45, 0.28, 0.2), color.darkened(0.08))
	second.scale = Vector3(1.0, 0.7, 1.1)

func _build_bush() -> void:
	var leaf := Color(0.18, 0.42, 0.19)
	Models.add_sphere(_visual, 0.58, Vector3(0, 0.52, 0), leaf)
	Models.add_sphere(_visual, 0.42, Vector3(0.38, 0.42, 0.12), leaf.lightened(0.06))
	Models.add_sphere(_visual, 0.38, Vector3(-0.34, 0.38, -0.16), leaf.darkened(0.05))
	for i in range(4):
		var angle := TAU * float(i) / 4.0 + 0.4
		Models.add_sphere(
			_visual, 0.075,
			Vector3(cos(angle) * 0.38, 0.68 + 0.08 * float(i % 2), sin(angle) * 0.38),
			Color(0.85, 0.18, 0.16)
		)

func _build_crystal() -> void:
	var model_id := "ore_crystal" if variant == "blue" else "ore_crystal_b"
	var model: Node3D = Models.instance_model(model_id)
	if model != null:
		_visual.add_child(model)
		Models.fit(model, 1.15)
		Models.drop_to_ground(model)
		return
	var mat: StandardMaterial3D = Models.make_material(Color(0.20, 0.55, 0.95), 0.2, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.10, 0.42, 0.95)
	mat.emission_energy_multiplier = 1.4
	var tilts := [Vector3(0.0, 0.0, 0.18), Vector3(0.15, 1.2, -0.22), Vector3(-0.12, 2.1, 0.12)]
	for i in range(3):
		var mi: MeshInstance3D = Models.add_cylinder(
			_visual, 0.02, 0.16, 0.9 + 0.18 * float(i),
			Vector3(-0.18 + 0.18 * float(i), 0.45, 0.10 * float(i - 1)),
			Color(0.25, 0.62, 1.0)
		)
		mi.rotation = tilts[i]
		mi.material_override = mat

func take_hit(damage: float, tool_kind: String, player: Node) -> void:
	if harvested:
		return
	var required := _required_tool()
	var multiplier := 1.0
	if not required.is_empty():
		if tool_kind == required:
			multiplier = 3.0
		else:
			multiplier = 0.60
			_notify(player, "A %s works best here." % Inventory.get_display_name(required))
	health -= damage * multiplier
	_punch()
	if node_type == "tree":
		AudioManager.play("chop", -3.0, _rng.randf_range(0.9, 1.1))
	else:
		AudioManager.play("hit", -3.0, _rng.randf_range(0.85, 1.15))
	if health <= 0.0:
		_harvest(player)

func _punch() -> void:
	if _punch_tween != null and _punch_tween.is_valid():
		_punch_tween.kill()
	_visual.scale = _base_scale
	_punch_tween = create_tween()
	_punch_tween.tween_property(_visual, "scale", _base_scale * 0.90, 0.06)
	_punch_tween.tween_property(_visual, "scale", _base_scale, 0.10)

func _harvest(player: Node) -> void:
	harvested = true
	_collision.set_deferred("disabled", true)
	_respawn_left = RESPAWN_SECONDS
	var parts: Array = []
	match node_type:
		"tree":
			_gain("wood", 5 + _rng.randi_range(0, 2), parts)
			_gain("fiber", 1 + _rng.randi_range(0, 2), parts)
			if variant == "palm":
				_gain("coconut", 1 + _rng.randi_range(0, 1), parts)
		"rock":
			_gain("stone", 4 + _rng.randi_range(0, 2), parts)
			if _rng.randf() < 0.6:
				_gain("flint", 1, parts)
		"bush":
			_gain("berries", 2 + _rng.randi_range(0, 2), parts)
			_gain("fiber", 1 + _rng.randi_range(0, 1), parts)
		"crystal":
			_gain("crystal", 2 + _rng.randi_range(0, 1), parts)
			_gain("stone", 1, parts)
	var summary := ""
	for part in parts:
		if not summary.is_empty():
			summary += ", "
		summary += str(part)
	if not summary.is_empty():
		_send(player, "Collected " + summary)
	AudioManager.play("pickup", -2.0, 1.0)
	_animate_harvest()

func _gain(id: String, amount: int, parts: Array) -> void:
	if Inventory.add_item(id, amount):
		parts.append("%s x%d" % [Inventory.get_display_name(id), amount])

func _animate_harvest() -> void:
	var tween := create_tween()
	if node_type == "tree":
		tween.tween_property(_visual, "rotation:z", 1.35, 0.65).set_ease(Tween.EASE_IN)
		tween.tween_callback(_hide_visual)
	else:
		tween.tween_property(_visual, "scale", _base_scale * 0.02, 0.30)
		tween.tween_callback(_hide_visual)

func _hide_visual() -> void:
	_visual.visible = false

func _process(delta: float) -> void:
	if not harvested:
		return
	_respawn_left -= delta
	if _respawn_left <= 0.0:
		_respawn()

func _respawn() -> void:
	harvested = false
	health = max_health
	_respawn_left = 0.0
	_visual.visible = true
	_visual.rotation = Vector3.ZERO
	_visual.scale = _base_scale
	_collision.set_deferred("disabled", false)

func _notify(player: Node, text: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hint_ms < 1400:
		return
	_last_hint_ms = now
	_send(player, text)

func _send(player: Node, text: String) -> void:
	if is_instance_valid(player) and player.has_method("notify"):
		player.call("notify", text)
