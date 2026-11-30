extends Node
## Tiny global bridge between the touch HUD and the player.
## The HUD never needs a hard reference to the player, and keyboard input
## continues to work through the normal InputMap actions.

var move: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO

var _jump_queued: bool = false
var _attack_queued: bool = false
var _interact_queued: bool = false

func reset_state() -> void:
	move = Vector2.ZERO
	look_delta = Vector2.ZERO
	_jump_queued = false
	_attack_queued = false
	_interact_queued = false

func queue_jump() -> void:
	_jump_queued = true

func queue_attack() -> void:
	_attack_queued = true

func queue_interact() -> void:
	_interact_queued = true

func take_jump() -> bool:
	var value := _jump_queued
	_jump_queued = false
	return value

func take_attack() -> bool:
	var value := _attack_queued
	_attack_queued = false
	return value

func take_interact() -> bool:
	var value := _interact_queued
	_interact_queued = false
	return value

func consume_look() -> Vector2:
	var value := look_delta
	look_delta = Vector2.ZERO
	return value

func add_look(relative: Vector2) -> void:
	look_delta += relative
