extends Node3D
## Placeable campfire: light, warmth, crackle and simple meat cooking.

const COOK_SECONDS := 3.0

var _light: OmniLight3D
var _cook_left: float = 0.0
var _time: float = 0.0
var _fire_audio: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("campfires")
	_build_visual()
	_build_collision()
	_build_audio()

func _build_visual() -> void:
	var model: Node3D = Models.instance_model("campfire")
	if model != null:
		add_child(model)
		Models.fit(model, 1.25)
		Models.drop_to_ground(model)
	else:
		_build_procedural_fire()

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.9, 0)
	_light.light_color = Color(1.0, 0.62, 0.28)
	_light.light_energy = 2.2
	_light.omni_range = 8.0
	_light.shadow_enabled = false
	add_child(_light)

	_add_flame_particles()

func _build_procedural_fire() -> void:
	for i in range(9):
		var angle := TAU * float(i) / 9.0
		Models.add_sphere(
			self, 0.18,
			Vector3(cos(angle) * 0.68, 0.12, sin(angle) * 0.68),
			Color(0.40, 0.40, 0.38)
		)
	for i in range(3):
		var angle := TAU * float(i) / 3.0
		var log_mesh: MeshInstance3D = Models.add_cylinder(
			self, 0.09, 0.11, 1.05,
			Vector3(cos(angle) * 0.12, 0.22, sin(angle) * 0.12),
			Color(0.30, 0.20, 0.11)
		)
		log_mesh.rotation = Vector3(deg_to_rad(78.0), angle, 0.0)
	var glow: MeshInstance3D = Models.add_sphere(self, 0.26, Vector3(0, 0.30, 0), Color(1.0, 0.55, 0.12))
	var glow_mat: StandardMaterial3D = Models.make_material(Color(1.0, 0.50, 0.10))
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.42, 0.08)
	glow_mat.emission_energy_multiplier = 2.4
	glow.material_override = glow_mat

func _add_flame_particles() -> void:
	var flame := CPUParticles3D.new()
	flame.amount = 22
	flame.lifetime = 0.75
	flame.preprocess = 0.5
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.22
	flame.direction = Vector3.UP
	flame.spread = 18.0
	flame.gravity = Vector3(0, 1.5, 0)
	flame.initial_velocity_min = 0.5
	flame.initial_velocity_max = 1.1
	flame.scale_amount_min = 0.35
	flame.scale_amount_max = 0.8
	flame.color = Color(1.0, 0.52, 0.12, 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.34)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 0.9)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	flame.mesh = quad
	flame.position.y = 0.25
	add_child(flame)

	var smoke := CPUParticles3D.new()
	smoke.amount = 9
	smoke.lifetime = 2.4
	smoke.preprocess = 1.0
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.18
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.15, 0.7, 0.0)
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.6
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.4
	smoke.color = Color(0.35, 0.34, 0.32, 0.22)
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(0.45, 0.45)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.albedo_color = Color(0.4, 0.4, 0.4, 0.25)
	smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smoke_quad.material = smoke_mat
	smoke.mesh = smoke_quad
	smoke.position.y = 0.55
	add_child(smoke)

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.55
	shape.height = 0.9
	collision.shape = shape
	collision.position.y = 0.45
	body.add_child(collision)

func _build_audio() -> void:
	var stream: AudioStream = AudioManager.stream_for("fire")
	if stream == null:
		return
	_fire_audio = AudioStreamPlayer3D.new()
	_fire_audio.stream = stream
	_fire_audio.bus = "SFX"
	_fire_audio.volume_db = -10.0
	_fire_audio.max_distance = 18.0
	_fire_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_fire_audio)
	_fire_audio.play()

func _process(delta: float) -> void:
	_time += delta
	if _light != null:
		_light.light_energy = 2.0 + sin(_time * 8.5) * 0.18 + sin(_time * 21.0) * 0.08
	if _cook_left > 0.0:
		_cook_left -= delta
		if _cook_left <= 0.0:
			_finish_cooking()

func interact(player: Node) -> void:
	if _cook_left > 0.0:
		_notify(player, "Something is already cooking.")
		return
	if Inventory.count("raw_meat") <= 0:
		_notify(player, "Bring raw meat here to cook it.")
		return
	if Inventory.remove_item("raw_meat", 1):
		_cook_left = COOK_SECONDS
		AudioManager.play("place", -5.0, 1.3)
		_notify(player, "Cooking raw meat...")

func _finish_cooking() -> void:
	if Inventory.add_item("cooked_meat", 1):
		AudioManager.play("pickup", -1.0, 1.1)
		var player := get_tree().get_first_node_in_group("player")
		if is_instance_valid(player):
			_notify(player, "Cooked meat is ready.")
		else:
			var hud := get_tree().get_first_node_in_group("hud")
			if is_instance_valid(hud) and hud.has_method("toast"):
				hud.call("toast", "Cooked meat is ready.")

func get_interact_hint(_player: Node) -> String:
	if _cook_left > 0.0:
		return "Cooking..."
	if Inventory.count("raw_meat") > 0:
		return "Cook raw meat"
	return "Campfire - needs raw meat"

func get_save_data() -> Dictionary:
	return {
		"type": "campfire",
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"level": 1,
		"open": false,
	}

func _notify(player: Node, text: String) -> void:
	if is_instance_valid(player) and player.has_method("notify"):
		player.call("notify", text)
