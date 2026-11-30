extends Node3D
## Game flow: title, new game, continue, autosave, pause, death and reset.

@onready var world: Node3D = $World
@onready var player: CharacterBody3D = $Player
@onready var build_system: Node3D = $BuildSystem
@onready var hud: Control = $HUD

var _session_started: bool = false
var _autosave_left: float = 45.0

func _ready() -> void:
	randomize()
	AudioManager.start_ambient()
	hud.setup(player, world, build_system)
	hud.new_game_requested.connect(_start_new_game)
	hud.continue_requested.connect(_continue_game)
	hud.save_requested.connect(_on_manual_save)
	hud.reset_requested.connect(_reset_island)
	hud.respawn_requested.connect(_on_respawn)
	hud.title_requested.connect(_return_to_title)
	hud.quit_requested.connect(_quit_game)
	hud.pause_changed.connect(_on_pause_changed)

	var initial_seed := randi_range(1000, 999999)
	var saved_seed := SaveManager.peek_seed()
	if saved_seed != 0:
		initial_seed = saved_seed
	world.generate(initial_seed)
	world.set_game_active(false)
	player.reset_player(world.get_spawn_point())
	player.controls_enabled = false
	hud.show_title()

func _process(delta: float) -> void:
	if not _session_started:
		return
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		_autosave_left = 45.0
		_save_now(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_save_now(false)

func _start_new_game() -> void:
	get_tree().paused = false
	_session_started = true
	_autosave_left = 45.0
	Inventory.reset_to_start()
	build_system.clear_all()
	var new_seed := randi_range(1000, 999999)
	world.generate(new_seed)
	world.set_time(0.30)
	world.set_day(1)
	player.reset_player(world.get_spawn_point())
	player.controls_enabled = true
	world.set_game_active(true)
	hud.begin_session()
	hud.toast("You washed ashore. Gather wood and stone before dark.")
	_save_now(false)

func _continue_game() -> void:
	var data := SaveManager.read_save()
	if data.is_empty():
		_start_new_game()
		return
	get_tree().paused = false
	_session_started = true
	_autosave_left = 45.0
	var world_data: Dictionary = {}
	var world_value: Variant = data.get("world", {})
	if world_value is Dictionary:
		world_data = world_value
	var seed_value := int(world_data.get("seed", data.get("seed", 424242)))
	world.generate(seed_value)
	world.set_time(float(world_data.get("time", 0.32)))
	world.set_day(int(world_data.get("day", 1)))
	build_system.clear_all()
	var inventory_value: Variant = data.get("inventory", {})
	if inventory_value is Dictionary:
		Inventory.apply_save_data(inventory_value)
	var structures_value: Variant = data.get("structures", [])
	if structures_value is Array:
		build_system.load_structures(structures_value)
	var player_value: Variant = data.get("player", {})
	if player_value is Dictionary:
		player.apply_save_data(player_value)
	else:
		player.reset_player(world.get_spawn_point())
	player.controls_enabled = true
	world.set_game_active(true)
	hud.begin_session()
	hud.toast("Welcome back to the island.")

func _save_now(announce: bool = false) -> void:
	if not _session_started:
		return
	if float(player.get("health")) <= 0.0:
		return
	var data := {
		"seed": int(world.get("seed_value")),
		"world": world.call("get_save_data"),
		"player": player.call("get_save_data"),
		"inventory": Inventory.get_save_data(),
		"structures": build_system.call("get_save_data"),
	}
	if SaveManager.write_save(data):
		if announce:
			hud.toast("Game saved.")
	else:
		if announce:
			hud.toast("Could not save the game.")

func _on_manual_save() -> void:
	_save_now(true)

func _on_pause_changed(paused: bool) -> void:
	if paused:
		_save_now(false)

func _on_respawn() -> void:
	get_tree().paused = false
	hud.hide_death()
	player.respawn(world.get_spawn_point())
	world.set_game_active(true)
	hud.toast("You wake up on the beach. Your pack survived.")

func _reset_island() -> void:
	get_tree().paused = false
	SaveManager.clear_save()
	Inventory.reset_to_start()
	build_system.clear_all()
	var new_seed := randi_range(1000, 999999)
	world.generate(new_seed)
	world.set_time(0.30)
	world.set_day(1)
	player.reset_player(world.get_spawn_point())
	player.controls_enabled = true
	world.set_game_active(true)
	_session_started = true
	_autosave_left = 45.0
	hud.begin_session()
	hud.toast("A fresh island. Everything you built is gone.")
	_save_now(false)

func _return_to_title() -> void:
	_save_now(false)
	_session_started = false
	world.set_game_active(false)
	player.controls_enabled = false
	TouchInput.reset_state()
	hud.show_title()

func _quit_game() -> void:
	_save_now(false)
	get_tree().quit()
