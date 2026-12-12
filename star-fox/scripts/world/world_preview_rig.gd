class_name WorldPreviewRig
extends Node3D

## Rig temporário de câmera para navegar e inspecionar o mundo procedural antes da nave do jogador.
@export var world_manager: WorldManager
@export var auto_forward_speed: float = 24.0
@export var lateral_speed: float = 26.0
@export var vertical_speed: float = 18.0
@export var min_clearance_above_ground: float = 5.0
@export var max_lateral_offset: float = 38.0

var auto_fly: bool = true


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_accept"):
		auto_fly = not auto_fly

	var move_x := Input.get_axis("ui_left", "ui_right")
	var move_y := Input.get_axis("ui_down", "ui_up")

	var speed_mult := 2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	if auto_fly:
		global_position.z -= auto_forward_speed * speed_mult * delta

	global_position.x = clampf(
		global_position.x + move_x * lateral_speed * delta,
		-max_lateral_offset,
		max_lateral_offset
	)
	global_position.y += move_y * vertical_speed * delta

	if world_manager:
		var ground_y := world_manager.get_height_at(global_position.x, global_position.z)
		global_position.y = maxf(global_position.y, ground_y + min_clearance_above_ground)
