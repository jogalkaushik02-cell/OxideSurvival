extends CharacterBody3D
## Third-person survivor: movement, camera, combat, needs, touch + keyboard.

signal stats_changed
signal died
signal notified(text: String)
signal interact_hint_changed(text: String)

const WALK_SPEED := 4.2
const RUN_SPEED := 6.4
const JUMP_VELOCITY := 5.2
const GRAVITY := 9.8
const TOUCH_SENS := 0.0042
const ATTACK_RANGE := 4.3

var health: float = 100.0
var hunger: float = 100.0
var thirst: float = 100.0
var warmth: float = 100.0
var controls_enabled: bool = false

var _stat_timer: float = 0.0
var _scan_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _last_hint: String = ""
var _held_id: String = ""
var _held_node: Node3D
var _hand_base_rot := Vector3.ZERO
var _swing_tween: Tween
var _walk_phase: float = 0.0
var _warned_hunger: bool = false
var _warned_thirst: bool = false
var _warned_warmth: bool = false

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D

@onready var head: Node3D = $Head
@onready var spring: SpringArm3D = $Head/SpringArm3D
@onready var camera: Camera3D = $Head/SpringArm3D/Camera3D
@onready var hand: Node3D = $Head/SpringArm3D/Camera3D/Hand
@onready var visual: Node3D = $Visual

func _ready() -> void:
	add_to_group("player")
	_build_body()
	_hand_base_rot = hand.rotation
	spring.rotation.x = -0.24
	Inventory.selection_changed.connect(_on_selection_changed)
	Inventory.changed.connect(_on_inventory_changed)
	_refresh_held()
	stats_changed.emit()

func get_camera() -> Camera3D:
	return camera

func _on_selection_changed(_index: int) -> void:
	_refresh_held()

func _on_inventory_changed() -> void:
	_refresh_held()

func _build_body() -> void:
	var shirt := Color(0.18, 0.38, 0.40)
	var pants := Color(0.22, 0.20, 0.18)
	var skin := Color(0.76, 0.56, 0.40)
	var dark := Color(0.12, 0.09, 0.07)

	Models.add_box(visual, Vector3(0.48, 0.64, 0.28), Vector3(0, 1.12, 0), shirt)
	Models.add_box(visual, Vector3(0.44, 0.18, 0.26), Vector3(0, 0.79, 0), pants)
	Models.add_sphere(visual, 0.225, Vector3(0, 1.63, 0), skin)
	Models.add_box(visual, Vector3(0.34, 0.10, 0.32), Vector3(0, 1.80, 0.01), dark)
	Models.add_box(visual, Vector3(0.07, 0.07, 0.09), Vector3(0, 1.62, -0.21), skin.darkened(0.08))
	Models.add_box(visual, Vector3(0.055, 0.045, 0.03), Vector3(-0.075, 1.67, -0.205), dark)
	Models.add_box(visual, Vector3(0.055, 0.045, 0.03), Vector3(0.075, 1.67, -0.205), dark)
	Models.add_box(visual, Vector3(0.10, 0.16, 0.20), Vector3(0, 1.52, 0.0), skin.darkened(0.06))

	_left_arm = Node3D.new()
	_left_arm.position = Vector3(-0.33, 1.35, 0)
	visual.add_child(_left_arm)
	Models.add_box(_left_arm, Vector3(0.13, 0.58, 0.15), Vector3(0, -0.29, 0), skin)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.33, 1.35, 0)
	visual.add_child(_right_arm)
	Models.add_box(_right_arm, Vector3(0.13, 0.58, 0.15), Vector3(0, -0.29, 0), skin)

	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-0.13, 0.80, 0)
	visual.add_child(_left_leg)
	Models.add_box(_left_leg, Vector3(0.17, 0.72, 0.19), Vector3(0, -0.36, 0), pants)

	_right_leg = Node3D.new()
	_right_leg.position = Vector3(0.13, 0.80, 0)
	visual.add_child(_right_leg)
	Models.add_box(_right_leg, Vector3(0.17, 0.72, 0.19), Vector3(0, -0.36, 0), pants)

func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	var look: Vector2 = TouchInput.consume_look()
	if controls_enabled and look.length() > 0.001:
		head.rotation.y -= look.x * TOUCH_SENS
		spring.rotation.x = clampf(spring.rotation.x - look.y * TOUCH_SENS * 0.85, -1.05, 0.55)

	var jump_pressed := Input.is_action_just_pressed("jump") or TouchInput.take_jump()
	var attack_pressed := Input.is_action_just_pressed("attack") or TouchInput.take_attack()
	var interact_pressed := Input.is_action_just_pressed("interact") or TouchInput.take_interact()

	if not controls_enabled:
		velocity.x = move_toward(velocity.x, 0.0, 24.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 24.0 * delta)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	var keyboard := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var touch: Vector2 = TouchInput.move
	var input := keyboard if keyboard.length() > touch.length() else touch
	if input.length() > 1.0:
		input = input.normalized()
	var strength := clampf(input.length(), 0.0, 1.0)
	var forward: Vector3 = -camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var direction: Vector3 = right * input.x + forward * input.y
	if direction.length() > 0.001:
		direction = direction.normalized()

	var target_speed := 0.0
	if strength > 0.02:
		target_speed = RUN_SPEED if (strength > 0.92 or Input.is_action_pressed("sprint")) else WALK_SPEED * strength
	var target_velocity: Vector3 = direction * target_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, 26.0 * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, 26.0 * delta)

	if jump_pressed and is_on_floor():
		velocity.y = JUMP_VELOCITY
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta

	if direction.length() > 0.01:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-direction.x, -direction.z), 11.0 * delta)

	_animate_body(delta, Vector2(velocity.x, velocity.z).length())

	if attack_pressed:
		_try_attack()
	if interact_pressed:
		_try_interact()

	move_and_slide()

func _animate_body(delta: float, speed: float) -> void:
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0)
	if speed > 0.15:
		_walk_phase += delta * (6.0 + speed * 0.8)
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, minf(1.0, delta * 8.0))
	var swing := sin(_walk_phase) * 0.62 * amount
	if _left_leg != null:
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.75
		_right_arm.rotation.x = swing * 0.75
		visual.position.y = absf(sin(_walk_phase)) * 0.035 * amount

func _process(delta: float) -> void:
	if not controls_enabled:
		_stat_timer = 0.0
		if not _last_hint.is_empty():
			_last_hint = ""
			interact_hint_changed.emit("")
		return
	_stat_timer += delta
	if _stat_timer >= 0.5:
		var step := _stat_timer
		_stat_timer = 0.0
		_tick_stats(step)
	_scan_timer += delta
	if _scan_timer >= 0.25:
		_scan_timer = 0.0
		_scan_interactable()

func _tick_stats(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var night := false
	if world != null and world.has_method("is_night"):
		night = bool(world.call("is_night"))
	var near_fire := _near_campfire()
	var torch_out := Inventory.selected_id() == "torch"

	hunger = clampf(hunger - 0.10 * delta, 0.0, 100.0)
	thirst = clampf(thirst - 0.13 * delta, 0.0, 100.0)
	if near_fire:
		warmth = clampf(warmth + 4.0 * delta, 0.0, 100.0)
	elif night:
		warmth = clampf(warmth - (0.35 if torch_out else 0.90) * delta, 0.0, 100.0)
	else:
		warmth = clampf(warmth + 0.50 * delta, 0.0, 100.0)

	var starving := hunger <= 0.0
	var parched := thirst <= 0.0
	var freezing := warmth <= 0.0
	if starving:
		health -= 1.2 * delta
	if parched:
		health -= 1.5 * delta
	if freezing:
		health -= 2.0 * delta
	if not starving and not parched and not freezing and hunger > 30.0 and thirst > 30.0 and warmth > 25.0:
		health = minf(100.0, health + 0.20 * delta)
	health = clampf(health, 0.0, 100.0)

	if hunger < 20.0 and not _warned_hunger:
		_warned_hunger = true
		notify("You are starving. Eat something.")
	elif hunger > 30.0:
		_warned_hunger = false
	if thirst < 20.0 and not _warned_thirst:
		_warned_thirst = true
		notify("You are parched. Find a coconut.")
	elif thirst > 30.0:
		_warned_thirst = false
	if warmth < 20.0 and not _warned_warmth:
		_warned_warmth = true
		notify("You are freezing. Get to a fire.")
	elif warmth > 30.0:
		_warned_warmth = false

	stats_changed.emit()
	if health <= 0.0:
		die()

func _near_campfire() -> bool:
	for fire in get_tree().get_nodes_in_group("campfires"):
		if fire is Node3D:
			if global_position.distance_to((fire as Node3D).global_position) < 5.5:
				return true
	return false

func _try_attack() -> void:
	var build := get_tree().get_first_node_in_group("build_system")
	if build != null and bool(build.get("active")):
		build.call("place")
		return
	if _attack_cooldown > 0.0:
		return
	var tool := _tool_kind()
	_attack_cooldown = 0.7 if tool == "spear" else 0.5
	_swing()
	AudioManager.play("swing", -10.0, randf_range(0.9, 1.1))
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * 9.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Variant = hit.get("collider", null)
	if not (collider is Node):
		return
	var node := collider as Node
	var point: Vector3 = hit.get("position", Vector3.ZERO)
	if global_position.distance_to(point) > ATTACK_RANGE:
		return
	var damage := _tool_damage()
	if node.is_in_group("enemies") and node.has_method("take_hit"):
		node.call("take_hit", damage, self)
	elif node.is_in_group("resource_nodes") and node.has_method("take_hit"):
		node.call("take_hit", damage, tool, self)

func _try_interact() -> void:
	var target := _find_interactable()
	if target == null:
		notify("Nothing to use here.")
		return
	target.call("interact", self)

func _find_interactable() -> Node:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * 9.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 8 | 16 | 32)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider: Variant = hit.get("collider", null)
	if not (collider is Node):
		return null
	var point: Vector3 = hit.get("position", Vector3.ZERO)
	if global_position.distance_to(point) > 4.6:
		return null
	var node := collider as Node
	for i in range(4):
		if node == null:
			return null
		if node.has_method("interact"):
			return node
		node = node.get_parent()
	return null

func _scan_interactable() -> void:
	var target := _find_interactable()
	var text := ""
	if target != null and target.has_method("get_interact_hint"):
		text = str(target.call("get_interact_hint", self))
	if text != _last_hint:
		_last_hint = text
		interact_hint_changed.emit(text)

func _tool_damage() -> float:
	var def: Dictionary = Inventory.selected_def()
	return float(def.get("damage", 8.0))

func _tool_kind() -> String:
	var def: Dictionary = Inventory.selected_def()
	return str(def.get("tool_kind", ""))

func _swing() -> void:
	if _held_node == null or not is_instance_valid(_held_node):
		return
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	hand.rotation = _hand_base_rot
	_swing_tween = create_tween()
	_swing_tween.tween_property(hand, "rotation", _hand_base_rot + Vector3(-0.95, 0.25, 0.30), 0.10)
	_swing_tween.tween_property(hand, "rotation", _hand_base_rot, 0.22)

func _refresh_held() -> void:
	var id: String = Inventory.selected_id()
	if id == _held_id and _held_node != null and is_instance_valid(_held_node):
		return
	_held_id = id
	if _held_node != null and is_instance_valid(_held_node):
		hand.remove_child(_held_node)
		_held_node.queue_free()
	_held_node = null
	for child in hand.get_children():
		hand.remove_child(child)
		child.queue_free()
	if id.is_empty():
		return
	var def: Dictionary = Inventory.get_def(id)
	var holder := Node3D.new()
	holder.name = "HeldTool"
	hand.add_child(holder)
	_held_node = holder
	var model_id := str(def.get("model", ""))
	var model: Node3D = null
	if not model_id.is_empty():
		model = Models.instance_model(model_id)
	if model != null:
		holder.add_child(model)
		var target := 1.15 if (id == "spear" or id == "crystal_spear") else 0.52
		Models.fit(model, target)
		Models.center_on_parent(model)
	else:
		var fallback := _fallback_tool(id)
		holder.add_child(fallback)
	holder.rotation_degrees = Vector3(-10.0, 0.0, -22.0)
	if id == "torch":
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.30)
		light.light_energy = 1.6
		light.omni_range = 6.0
		light.shadow_enabled = false
		light.position = Vector3(0, 0.28, 0)
		holder.add_child(light)

func _fallback_tool(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"hatchet":
			Models.add_cylinder(root, 0.028, 0.034, 0.52, Vector3(0, -0.06, 0), Color(0.40, 0.26, 0.14))
			Models.add_box(root, Vector3(0.23, 0.12, 0.055), Vector3(0, 0.20, 0), Color(0.55, 0.57, 0.55))
		"pickaxe":
			Models.add_cylinder(root, 0.030, 0.036, 0.60, Vector3(0, -0.02, 0), Color(0.40, 0.26, 0.14))
			Models.add_box(root, Vector3(0.52, 0.09, 0.07), Vector3(0, 0.29, 0), Color(0.55, 0.57, 0.55))
		"spear", "crystal_spear":
			Models.add_cylinder(root, 0.022, 0.028, 1.05, Vector3(0, 0, 0), Color(0.42, 0.29, 0.16))
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = 0.055
			tip.height = 0.20
			var mi := MeshInstance3D.new()
			mi.mesh = tip
			mi.position = Vector3(0, 0.62, 0)
			var tip_color := Color(0.40, 0.72, 1.0) if id == "crystal_spear" else Color(0.55, 0.57, 0.55)
			mi.material_override = Models.make_material(tip_color, 0.3, 0.5)
			root.add_child(mi)
		"hammer":
			Models.add_cylinder(root, 0.030, 0.036, 0.48, Vector3(0, -0.04, 0), Color(0.40, 0.26, 0.14))
			Models.add_box(root, Vector3(0.28, 0.16, 0.16), Vector3(0, 0.22, 0), Color(0.42, 0.44, 0.46))
		"torch":
			Models.add_cylinder(root, 0.026, 0.032, 0.50, Vector3(0, -0.04, 0), Color(0.36, 0.23, 0.12))
			var flame: MeshInstance3D = Models.add_sphere(root, 0.075, Vector3(0, 0.25, 0), Color(1.0, 0.55, 0.12))
			var mat: StandardMaterial3D = Models.make_material(Color(1.0, 0.55, 0.12))
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.45, 0.08)
			mat.emission_energy_multiplier = 2.0
			flame.material_override = mat
		_:
			Models.add_box(root, Vector3(0.10, 0.10, 0.10), Vector3.ZERO, Color(0.6, 0.6, 0.6))
	return root

func eat_best() -> bool:
	var order := ["cooked_meat", "coconut", "berries", "raw_meat"]
	for id in order:
		if Inventory.count(id) > 0:
			var def: Dictionary = Inventory.get_def(id)
			if Inventory.remove_item(id, 1):
				hunger = clampf(hunger + float(def.get("hunger", 0.0)), 0.0, 100.0)
				thirst = clampf(thirst + float(def.get("thirst", 0.0)), 0.0, 100.0)
				health = clampf(health + float(def.get("health", 0.0)), 0.0, 100.0)
				AudioManager.play("eat", -3.0, 1.0)
				notify("Ate %s." % Inventory.get_display_name(id))
				stats_changed.emit()
				return true
	notify("No food in your pack.")
	return false

func heal() -> bool:
	if health >= 99.5:
		notify("You are already at full health.")
		return false
	if Inventory.count("bandage") <= 0:
		notify("No bandages. Craft one from fibre.")
		return false
	if Inventory.remove_item("bandage", 1):
		health = clampf(health + 30.0, 0.0, 100.0)
		AudioManager.play("craft", -5.0, 1.4)
		notify("Bandaged. Health restored.")
		stats_changed.emit()
		return true
	return false

func take_damage(amount: float, from_position: Vector3) -> void:
	if not controls_enabled or health <= 0.0:
		return
	health = clampf(health - amount, 0.0, 100.0)
	var push := global_position - from_position
	push.y = 0.0
	if push.length() > 0.01:
		velocity += push.normalized() * 3.4
	AudioManager.play("hit", -2.0, 0.8)
	stats_changed.emit()
	if health <= 0.0:
		die()

func die() -> void:
	if not controls_enabled:
		return
	controls_enabled = false
	velocity = Vector3.ZERO
	TouchInput.reset_state()
	AudioManager.play("death", -3.0, 0.8)
	died.emit()

func respawn(spawn_point: Vector3) -> void:
	global_position = spawn_point + Vector3.UP * 0.25
	velocity = Vector3.ZERO
	health = 65.0
	hunger = maxf(hunger, 45.0)
	thirst = maxf(thirst, 45.0)
	warmth = maxf(warmth, 65.0)
	_warned_hunger = false
	_warned_thirst = false
	_warned_warmth = false
	controls_enabled = true
	stats_changed.emit()

func reset_player(spawn_point: Vector3) -> void:
	global_position = spawn_point + Vector3.UP * 0.25
	velocity = Vector3.ZERO
	health = 100.0
	hunger = 100.0
	thirst = 100.0
	warmth = 100.0
	_warned_hunger = false
	_warned_thirst = false
	_warned_warmth = false
	head.rotation.y = 0.0
	spring.rotation.x = -0.24
	visual.rotation.y = 0.0
	stats_changed.emit()

func notify(text: String) -> void:
	notified.emit(text)

func get_save_data() -> Dictionary:
	return {
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": head.rotation.y,
		"pitch": spring.rotation.x,
		"health": health,
		"hunger": hunger,
		"thirst": thirst,
		"warmth": warmth,
	}

func apply_save_data(data: Dictionary) -> void:
	var pos_value: Variant = data.get("pos", [])
	if pos_value is Array:
		var arr: Array = pos_value
		if arr.size() >= 3:
			global_position = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	health = clampf(float(data.get("health", 100.0)), 1.0, 100.0)
	hunger = clampf(float(data.get("hunger", 100.0)), 0.0, 100.0)
	thirst = clampf(float(data.get("thirst", 100.0)), 0.0, 100.0)
	warmth = clampf(float(data.get("warmth", 100.0)), 0.0, 100.0)
	head.rotation.y = float(data.get("yaw", 0.0))
	spring.rotation.x = clampf(float(data.get("pitch", -0.24)), -1.05, 0.55)
	stats_changed.emit()
