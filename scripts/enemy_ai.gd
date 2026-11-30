extends CharacterBody3D
## Night wolf. Simple steering AI with optional GLB animation clips.

const MAX_HEALTH := 55.0
const CHASE_SPEED := 4.7
const WANDER_SPEED := 1.35
const ATTACK_DISTANCE := 1.95

var health: float = MAX_HEALTH
var player: Node3D
var world: Node
var _dead: bool = false
var _life: float = 0.0
var _attack_cd: float = 0.0
var _wander_timer: float = 0.0
var _wander_dir := Vector3.ZERO
var _growl_timer: float = 4.0
var _visual: Node3D
var _anim: AnimationPlayer
var _anim_name: String = ""
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 3
	_rng.seed = int(Time.get_ticks_usec() + int(global_position.x * 97.0) + int(global_position.z * 31.0))
	player = get_tree().get_first_node_in_group("player") as Node3D
	world = get_tree().get_first_node_in_group("world")
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var model: Node3D = Models.instance_model("wolf")
	if model != null:
		_visual.add_child(model)
		Models.fit(model, 1.15)
		Models.drop_to_ground(model)
		_anim = _find_animation_player(model)
		_set_anim("idle")
	else:
		_build_fallback()
	_visual.scale = Vector3(0.75, 0.75, 0.75)
	var grow := create_tween()
	grow.tween_property(_visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	_wander_timer = _rng.randf_range(0.5, 2.0)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _build_fallback() -> void:
	var fur := Color(0.36, 0.37, 0.39)
	var dark := Color(0.22, 0.23, 0.25)
	Models.add_box(_visual, Vector3(0.42, 0.38, 0.92), Vector3(0, 0.62, 0), fur)
	Models.add_box(_visual, Vector3(0.34, 0.34, 0.32), Vector3(0, 0.79, -0.61), fur)
	Models.add_box(_visual, Vector3(0.17, 0.15, 0.24), Vector3(0, 0.71, -0.82), dark)
	Models.add_box(_visual, Vector3(0.09, 0.16, 0.09), Vector3(-0.11, 0.97, -0.58), dark)
	Models.add_box(_visual, Vector3(0.09, 0.16, 0.09), Vector3(0.11, 0.97, -0.58), dark)
	Models.add_box(_visual, Vector3(0.055, 0.05, 0.03), Vector3(-0.09, 0.83, -0.78), Color(0.95, 0.25, 0.12))
	Models.add_box(_visual, Vector3(0.055, 0.05, 0.03), Vector3(0.09, 0.83, -0.78), Color(0.95, 0.25, 0.12))
	for x in [-0.15, 0.15]:
		for z in [-0.31, 0.31]:
			Models.add_box(_visual, Vector3(0.11, 0.50, 0.13), Vector3(x, 0.25, z), dark)
	var tail := Models.add_box(_visual, Vector3(0.12, 0.12, 0.55), Vector3(0, 0.72, 0.62), fur)
	tail.rotation.x = -0.35

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_life += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_growl_timer -= delta
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	if global_position.distance_to(Vector3.ZERO) > 110.0:
		queue_free()
		return

	var hunting := false
	if is_instance_valid(player):
		var controls: Variant = player.get("controls_enabled")
		if controls == null or bool(controls):
			hunting = true
	var to_player := Vector3.ZERO
	var distance := 999.0
	if hunting:
		to_player = player.global_position - global_position
		to_player.y = 0.0
		distance = to_player.length()

	var desired := Vector3.ZERO
	if hunting and distance < 22.0:
		if distance > ATTACK_DISTANCE:
			desired = to_player.normalized() * CHASE_SPEED
			_set_anim("gallop")
		else:
			desired = Vector3.ZERO
			if _attack_cd <= 0.0:
				_bite()
		if _growl_timer <= 0.0 and distance < 14.0:
			_growl_timer = _rng.randf_range(5.0, 9.0)
			AudioManager.play_at("wolf", global_position + Vector3.UP, -3.0)
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = _rng.randf_range(2.0, 5.0)
			var angle := _rng.randf_range(0.0, TAU)
			_wander_dir = Vector3(cos(angle), 0.0, sin(angle))
		desired = _wander_dir * WANDER_SPEED
		_set_anim("walk")

	velocity.x = move_toward(velocity.x, desired.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, desired.z, 14.0 * delta)
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	move_and_slide()

	var flat_speed := Vector2(velocity.x, velocity.z).length()
	if flat_speed > 0.15:
		var face := Vector3(velocity.x, 0.0, velocity.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-face.x, -face.z), 9.0 * delta)
	if _anim == null and _visual != null:
		_visual.position.y = absf(sin(_life * 9.0)) * 0.025 * clampf(flat_speed / CHASE_SPEED, 0.0, 1.0)
	if flat_speed < 0.2 and hunting and distance < 4.0:
		_set_anim("idle")

func _bite() -> void:
	_attack_cd = 1.45
	_set_anim("attack")
	if is_instance_valid(player) and player.has_method("take_damage"):
		player.call("take_damage", 10.0, global_position)
	AudioManager.play_at("wolf", global_position + Vector3.UP, -2.0)
	var lunge := player.global_position - global_position
	lunge.y = 0.0
	if lunge.length() > 0.01:
		velocity += lunge.normalized() * 1.6

func take_hit(damage: float, from: Node) -> void:
	if _dead:
		return
	health -= damage
	AudioManager.play_at("hit", global_position + Vector3.UP, -1.0)
	if health <= 0.0:
		_die()
		return
	if from is Node3D:
		var push := global_position - (from as Node3D).global_position
		push.y = 0.0
		if push.length() > 0.01:
			velocity += push.normalized() * 3.2
	_set_anim("hit")

func _die() -> void:
	_dead = true
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	_set_anim("death")
	AudioManager.play_at("death", global_position + Vector3.UP, -2.0)
	var amount := _rng.randi_range(1, 2)
	Inventory.add_item("raw_meat", amount)
	var hunter := get_tree().get_first_node_in_group("player")
	if is_instance_valid(hunter) and hunter.has_method("notify"):
		hunter.call("notify", "Wolf down. Raw meat x%d collected." % amount)
	var tween := create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(_visual, "scale", Vector3(0.02, 0.02, 0.02), 0.7)
	tween.tween_callback(queue_free)

func _set_anim(needle: String) -> void:
	if _anim == null:
		return
	if _anim_name == needle:
		return
	for anim in _anim.get_animation_list():
		var anim_name := str(anim)
		if anim_name.to_lower().contains(needle):
			_anim_name = needle
			_anim.play(anim_name)
			return
	_anim_name = needle

func despawn() -> void:
	queue_free()
