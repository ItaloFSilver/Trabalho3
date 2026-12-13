class_name EnemySpawner
extends Node3D

signal score_changed(total_score: int)

@export_group("Referências")
@export var enemy_pool: ObjectPool
@export var enemy_bullet_pool: ObjectPool
@export var player: Node3D

@export_group("Configurações de Spawn")
@export var spawn_area_x: float = 18.0 
@export var min_spawn_y: float = 10.0  
@export var max_spawn_y: float = 22.0  
@export var combat_distance_z: float = 50.0 
@export var entry_offset_z: float = 55.0    
@export var player_forward_speed: float = 0.0 
@export var despawn_behind_distance: float = 15.0

var total_score: int = 0

@onready var spawn_timer: Timer = $SpawnTimer


func _ready() -> void:
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)


func _process(_delta: float) -> void:
	if not enemy_pool or not player:
		return

	var cutoff_z := player.global_position.z + despawn_behind_distance
	for child in enemy_pool.get_children():
		if child is Node3D and child.visible and child.global_position.z > cutoff_z:
			enemy_pool.return_to_pool(child)


func _on_spawn_timer_timeout() -> void:
	spawn_enemy()


func spawn_enemy() -> void:
	if not enemy_pool or not player:
		return

	var enemy := enemy_pool.get_from_pool() as Enemy
	if not enemy:
		return

	if not enemy.enemy_died.is_connected(_on_enemy_died):
		enemy.enemy_died.connect(_on_enemy_died)

	var target_x := randf_range(-spawn_area_x, spawn_area_x)
	var target_y := randf_range(min_spawn_y, max_spawn_y)
	var target_z := player.global_position.z - combat_distance_z
	var target_pos := Vector3(target_x, target_y, target_z)

	var start_x := target_x + randf_range(-15.0, 15.0)
	var start_y := target_y + randf_range(8.0, 18.0) # Surge de cima
	var start_z := target_z - entry_offset_z
	var start_pos := Vector3(start_x, start_y, start_z)

	
	enemy.global_position = start_pos
	enemy.target_position = target_pos
	enemy.forward_speed = player_forward_speed
	enemy.bullet_pool = enemy_bullet_pool


func _on_enemy_died(points: int) -> void:
	total_score += points
	score_changed.emit(total_score)
