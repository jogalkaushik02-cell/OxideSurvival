extends Node3D
## Procedural island, ocean, day/night cycle, resource scatter and night wolves.

const TERRAIN_SIZE := 160.0
const TERRAIN_RES := 96
const DAY_LENGTH := 480.0
const MAX_WOLVES := 4
const RESOURCE_SCENE := preload("res://scenes/ResourceNode.tscn")
const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")

var seed_value: int = 424242
var time_of_day: float = 0.32
var day: int = 1
var game_active: bool = false
var spawn_point := Vector3.ZERO

var height_noise: FastNoiseLite
var detail_noise: FastNoiseLite

var _terrain_root: Node3D
var _resource_root: Node3D
var _enemy_root: Node3D
var _barrier_root: Node3D
var _environment: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _rng := RandomNumberGenerator.new()
var _placed_points: Array[Vector2] = []
var _wolf_timer: float = 6.0
var _was_night: bool = false

func _ready() -> void:
	add_to_group("world")
	_terrain_root = Node3D.new()
	_terrain_root.name = "Terrain"
	add_child(_terrain_root)
	_resource_root = Node3D.new()
	_resource_root.name = "Resources"
	add_child(_resource_root)
	_enemy_root = Node3D.new()
	_enemy_root.name = "Enemies"
	add_child(_enemy_root)
	_barrier_root = Node3D.new()
	_barrier_root.name = "Barrier"
	add_child(_barrier_root)
	_setup_noise(seed_value)
	_build_environment()
	_build_water()
	_build_barrier()
	_update_sun()
	_was_night = is_night()

func generate(new_seed: int) -> void:
	seed_value = new_seed
	_rng.seed = new_seed
	_setup_noise(new_seed)
	_clear_generated()
	_build_terrain()
	spawn_point = _find_spawn()
	_placed_points.clear()
	_scatter_resources()
	_wolf_timer = 5.0
	_was_night = is_night()
	_update_sun()

func _setup_noise(seed_number: int) -> void:
	height_noise = FastNoiseLite.new()
	height_noise.seed = seed_number
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	height_noise.frequency = 0.017
	height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	height_noise.fractal_octaves = 4
	height_noise.fractal_gain = 0.52
	height_noise.fractal_lacunarity = 2.0

	detail_noise = FastNoiseLite.new()
	detail_noise.seed = seed_number + 991
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 0.11
	detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	detail_noise.fractal_octaves = 2

func sample_height(x: float, z: float) -> float:
	var distance := Vector2(x, z).length()
	var edge := clampf(1.0 - distance / 72.0, 0.0, 1.0)
	var island := smoothstep(0.0, 0.28, edge)
	var base := height_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var hills := (base - 0.42) * 13.0 + 2.2
	var height := hills * island + 2.0 * island * island - 4.0 * (1.0 - island)
	height += detail_noise.get_noise_2d(x, z) * 0.60 * island
	return height

func _normal_at(x: float, z: float) -> Vector3:
	var e := 0.75
	var hl := sample_height(x - e, z)
	var hr := sample_height(x + e, z)
	var hd := sample_height(x, z - e)
	var hu := sample_height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()

func _clear_generated() -> void:
	for child in _terrain_root.get_children():
		_terrain_root.remove_child(child)
		child.queue_free()
	for child in _resource_root.get_children():
		_resource_root.remove_child(child)
		child.queue_free()
	_clear_wolves()

func _build_terrain() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var step := TERRAIN_SIZE / float(TERRAIN_RES)
	var half := TERRAIN_SIZE * 0.5
	var row := TERRAIN_RES + 1

	for j in range(row):
		for i in range(row):
			var x := -half + step * float(i)
			var z := -half + step * float(j)
			var y := sample_height(x, z)
			var normal := _normal_at(x, z)
			vertices.append(Vector3(x, y, z))
			normals.append(normal)
			colors.append(_terrain_color(x, z, y, normal))

	for j in range(TERRAIN_RES):
		for i in range(TERRAIN_RES):
			var i0: int = j * row + i
			var i1: int = i0 + 1
			var i2: int = i0 + row
			var i3: int = i2 + 1
			indices.append(i0)
			indices.append(i1)
			indices.append(i2)
			indices.append(i1)
			indices.append(i3)
			indices.append(i2)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)

	var mesh_node := MeshInstance3D.new()
	mesh_node.name = "TerrainMesh"
	mesh_node.mesh = mesh
	_terrain_root.add_child(mesh_node)

	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	body.add_child(collision)
	_terrain_root.add_child(body)

func _terrain_color(x: float, z: float, height: float, normal: Vector3) -> Color:
	var tint := detail_noise.get_noise_2d(x * 1.7, z * 1.7) * 0.035
	var sand := Color(0.78, 0.69, 0.47)
	var grass := Color(0.20 + tint, 0.42 + tint, 0.18 + tint)
	var rock := Color(0.44, 0.46, 0.45)
	var color := grass
	if height < 1.5:
		var blend := clampf((height - 0.1) / 1.4, 0.0, 1.0)
		color = sand.lerp(grass, blend)
	if normal.y < 0.72 or height > 8.2:
		color = rock
	if height < 0.0:
		color = color.darkened(0.30)
	return color

func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(420.0, 420.0)
	plane.subdivide_width = 36
	plane.subdivide_depth = 36
	var material: Material = null
	if ResourceLoader.exists("res://shaders/water.gdshader"):
		var shader_res: Resource = load("res://shaders/water.gdshader")
		if shader_res is Shader:
			var shader_mat := ShaderMaterial.new()
			shader_mat.shader = shader_res as Shader
			material = shader_mat
	if material == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.06, 0.28, 0.38, 0.88)
		fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback.roughness = 0.25
		fallback.metallic = 0.1
		material = fallback
	var water := MeshInstance3D.new()
	water.name = "Ocean"
	water.mesh = plane
	water.material_override = material
	water.position.y = -0.02
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

func _build_barrier() -> void:
	for i in range(18):
		var angle := TAU * float(i) / 18.0
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(cos(angle) * 81.0, 1.0, sin(angle) * 81.0)
		body.rotation.y = -angle
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.0, 4.0, 30.0)
		collision.shape = shape
		body.add_child(collision)
		_barrier_root.add_child(body)

func _build_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.24, 0.50, 0.86)
	_sky_mat.sky_horizon_color = Color(0.72, 0.83, 0.92)
	_sky_mat.ground_horizon_color = Color(0.55, 0.62, 0.58)
	_sky_mat.ground_bottom_color = Color(0.18, 0.26, 0.23)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME

	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.ambient_light_sky_contribution = 0.9
	_environment.ambient_light_energy = 0.7
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.tonemap_exposure = 1.05
	_environment.glow_enabled = false
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = _environment
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.light_color = Color(1.0, 0.95, 0.86)
	_sun.light_energy = 1.2
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	_sun.shadow_bias = 0.04
	add_child(_sun)

	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.light_color = Color(0.55, 0.68, 1.0)
	_moon.light_energy = 0.0
	_moon.shadow_enabled = false
	add_child(_moon)

func _update_sun() -> void:
	if _sun == null or _environment == null or _sky_mat == null:
		return
	var angle := (time_of_day - 0.25) * TAU
	var sun_dir := Vector3(cos(angle), sin(angle), 0.32).normalized()
	_sun.global_position = sun_dir * 60.0
	_sun.look_at(Vector3.ZERO, Vector3.UP)
	var elevation := sin(angle)
	var daylight := clampf(elevation * 1.6 + 0.18, 0.0, 1.0)
	_sun.light_energy = 0.05 + maxf(0.0, elevation) * 1.25
	_sun.light_color = Color(1.0, 0.70, 0.46).lerp(Color(1.0, 0.96, 0.88), daylight)

	_moon.global_position = -sun_dir * 60.0
	_moon.look_at(Vector3.ZERO, Vector3.UP)
	_moon.light_energy = maxf(0.0, -elevation) * 0.22

	_environment.ambient_light_energy = 0.16 + daylight * 0.55
	var night_top := Color(0.012, 0.022, 0.065)
	var day_top := Color(0.24, 0.50, 0.86)
	var night_horizon := Color(0.06, 0.08, 0.15)
	var day_horizon := Color(0.72, 0.83, 0.92)
	var night_ground := Color(0.02, 0.03, 0.05)
	var day_ground := Color(0.55, 0.62, 0.58)
	_sky_mat.sky_top_color = night_top.lerp(day_top, daylight)
	_sky_mat.sky_horizon_color = night_horizon.lerp(day_horizon, daylight)
	_sky_mat.ground_horizon_color = night_horizon.lerp(day_ground, daylight)
	_sky_mat.ground_bottom_color = night_ground.lerp(day_ground.darkened(0.55), daylight)

func _find_spawn() -> Vector3:
	var radii := [30.0, 36.0, 42.0, 48.0, 52.0, 26.0, 56.0]
	for radius in radii:
		for i in range(36):
			var angle := TAU * float(i) / 36.0 + 0.35
			var x := cos(angle) * float(radius)
			var z := sin(angle) * float(radius)
			var h := sample_height(x, z)
			if h < 1.2 or h > 6.0:
				continue
			if _normal_at(x, z).y < 0.82:
				continue
			return Vector3(x, h + 0.05, z)
	var center := sample_height(0.0, 0.0)
	return Vector3(0.0, maxf(center, 0.8) + 0.05, 0.0)

func _scatter_resources() -> void:
	_scatter_group("tree", ["oak", "oak", "pine", "pine"], 46, 2.0, 9.5, 58.0, 0.0, 3.0, 0.72)
	_scatter_group("tree", ["palm"], 16, 0.4, 2.6, 62.0, 40.0, 3.5, 0.62)
	_scatter_group("rock", ["stone", "stone", "moss", "dark"], 32, 0.4, 9.5, 58.0, 0.0, 2.0, 0.65)
	_scatter_group("bush", ["bush"], 28, 1.0, 7.0, 56.0, 0.0, 1.8, 0.72)
	_scatter_group("crystal", ["blue", "violet"], 8, 2.5, 9.0, 50.0, 0.0, 3.0, 0.72)

func _scatter_group(kind: String, variants: Array, count: int, min_h: float, max_h: float, max_radius: float, min_radius: float, spacing: float, min_normal: float) -> void:
	var placed := 0
	var attempts := 0
	var limit := count * 45
	while placed < count and attempts < limit:
		attempts += 1
		var angle := _rng.randf_range(0.0, TAU)
		var radius := sqrt(_rng.randf()) * max_radius
		if radius < min_radius:
			continue
		var x := cos(angle) * radius
		var z := sin(angle) * radius
		if not _is_good_spot(x, z, min_h, max_h, spacing, min_normal):
			continue
		var variant := str(variants[_rng.randi_range(0, variants.size() - 1)])
		_spawn_resource(kind, variant, x, z)
		_placed_points.append(Vector2(x, z))
		placed += 1

func _is_good_spot(x: float, z: float, min_h: float, max_h: float, spacing: float, min_normal: float) -> bool:
	var h := sample_height(x, z)
	if h < min_h or h > max_h:
		return false
	if Vector2(x - spawn_point.x, z - spawn_point.z).length() < 6.5:
		return false
	if _normal_at(x, z).y < min_normal:
		return false
	var point := Vector2(x, z)
	for other in _placed_points:
		if point.distance_to(other) < spacing:
			return false
	return true

func _spawn_resource(kind: String, variant: String, x: float, z: float) -> void:
	var node: Node = RESOURCE_SCENE.instantiate()
	if not (node is Node3D):
		node.queue_free()
		return
	var resource := node as Node3D
	if resource.has_method("configure"):
		resource.call("configure", kind, variant, self, _rng.randi())
	resource.position = Vector3(x, sample_height(x, z), z)
	_resource_root.add_child(resource)

func _process(delta: float) -> void:
	if not game_active:
		return
	time_of_day += delta / DAY_LENGTH
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		day += 1
	_update_sun()
	var night := is_night()
	if night:
		_wolf_timer -= delta
		if _wolf_timer <= 0.0:
			_wolf_timer = 13.0
			_try_spawn_wolf()
	else:
		_wolf_timer = maxf(_wolf_timer, 3.0)
		if _was_night:
			_clear_wolves()
	_was_night = night

func _try_spawn_wolf() -> void:
	if get_tree().get_nodes_in_group("enemies").size() >= MAX_WOLVES:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	for attempt in range(10):
		var angle := _rng.randf_range(0.0, TAU)
		var distance := _rng.randf_range(16.0, 27.0)
		var x := player.global_position.x + cos(angle) * distance
		var z := player.global_position.z + sin(angle) * distance
		if Vector2(x, z).length() > 76.0:
			continue
		var h := sample_height(x, z)
		if h < 0.7:
			continue
		var node: Node = ENEMY_SCENE.instantiate()
		if not (node is Node3D):
			node.queue_free()
			return
		var wolf := node as Node3D
		wolf.position = Vector3(x, h + 0.1, z)
		_enemy_root.add_child(wolf)
		AudioManager.play_at("wolf", Vector3(x, h + 1.2, z), -8.0)
		return

func _clear_wolves() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			if enemy.has_method("despawn"):
				enemy.call("despawn")
			else:
				enemy.queue_free()

func is_night() -> bool:
	return time_of_day < 0.23 or time_of_day > 0.78

func get_spawn_point() -> Vector3:
	return spawn_point

func set_time(value: float) -> void:
	time_of_day = clampf(value, 0.0, 0.999)
	_update_sun()

func set_day(value: int) -> void:
	day = maxi(1, value)

func set_game_active(value: bool) -> void:
	game_active = value
	if not value:
		_clear_wolves()

func get_save_data() -> Dictionary:
	return {
		"seed": seed_value,
		"time": time_of_day,
		"day": day,
	}
