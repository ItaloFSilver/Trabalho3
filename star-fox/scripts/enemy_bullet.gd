class_name EnemyBullet
extends Area3D

@export var speed: float = 65.0
@export var lifetime: float = 2.5
@export var damage: int = 10

var _age: float = 0.0
var _deflected: bool = false
var _speed_mult: float = 1.0
var _pool_ref: ObjectPool

@onready var collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("enemy_bullet")
	if get_parent() is ObjectPool:
		_pool_ref = get_parent()
	body_entered.connect(_on_body_entered)


func on_spawn() -> void:
	_age = 0.0
	_deflected = false
	_speed_mult = 1.0
	collision_shape.disabled = false


func on_despawn() -> void:
	collision_shape.set_deferred("disabled", true)


func despawn() -> void:
	_return_to_pool()


func _physics_process(delta: float) -> void:
	global_position += global_transform.basis.z * (speed * _speed_mult) * delta
	_age += delta
	if _age >= lifetime:
		_return_to_pool()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		if _deflected:
			return
		if body.has_method("is_deflecting_bullets") and body.is_deflecting_bullets():
			_deflect()
			return
		if body.has_method("take_damage"):
			body.take_damage(damage)
		_return_to_pool()
	elif body.is_in_group("ground") or body.is_in_group("obstacles"):
		_return_to_pool()


func _deflect() -> void:
	_deflected = true
	_speed_mult = 1.7
	var bounce_dir := Vector3(
		randf_range(-0.9, 0.9),
		randf_range(-0.45, 0.75),
		-1.0
	).normalized()
	global_transform.basis = Basis.looking_at(bounce_dir, Vector3.UP, true)
	_age = maxf(_age, lifetime - 0.65)


func _return_to_pool() -> void:
	if _pool_ref:
		_pool_ref.return_to_pool(self)
	else:
		hide()
		process_mode = Node.PROCESS_MODE_DISABLED
