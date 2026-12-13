class_name PlayerBullet
extends Area3D

@export var speed: float = 180.0
@export var lifetime: float = 1.6
@export var damage: int = 1
@export var impact_force: float = 18.0

var _age: float = 0.0
var _pool_ref: ObjectPool

@onready var collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("player_bullet")
	if get_parent() is ObjectPool:
		_pool_ref = get_parent()
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func on_spawn() -> void:
	_age = 0.0
	collision_shape.set_deferred("disabled", false)


func on_despawn() -> void:
	collision_shape.set_deferred("disabled", true)


func despawn() -> void:
	_return_to_pool()


func _physics_process(delta: float) -> void:
	# Avança no -Z (padrão da Godot para Basis.looking_at sem o 3º parâmetro)
	global_position += -global_transform.basis.z * speed * delta
	_age += delta
	if _age >= lifetime:
		_return_to_pool()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		return
	_handle_hit(body)


func _on_area_entered(area: Area3D) -> void:
	if area.is_in_group("player") or area.is_in_group("player_bullet"):
		return
	_handle_hit(area)


func _handle_hit(target: Node) -> void:
	var hit_impulse := -global_transform.basis.z * impact_force
	
	# Se acertou uma Area3D (ex: Hitbox do Enemy ou obstacle_hitbox), verifica o pai também
	var parent := target.get_parent()
	
	if target.has_method("take_hit"):
		target.take_hit(hit_impulse)
	elif parent and parent.has_method("take_hit"):
		parent.take_hit(hit_impulse)
	elif target.has_method("topple"):
		target.topple(hit_impulse)
	elif parent and parent.has_method("topple"):
		parent.topple(hit_impulse)
		
	# Só aplica take_damage se não for a Hitbox do Enemy (que já dá dano no próprio Enemy.gd)
	if target.has_method("take_damage") and not target.is_in_group("enemy"):
		target.take_damage(damage)
		
	if (
		target.is_in_group("enemy")
		or (parent and parent.is_in_group("enemy"))
		or target.is_in_group("obstacles")
		or target.is_in_group("obstacle_hitbox")
		or (parent and parent.is_in_group("obstacles"))
		or target.is_in_group("destructible")
		or target.is_in_group("ground")
	):
		_return_to_pool()


func _return_to_pool() -> void:
	if _pool_ref:
		_pool_ref.return_to_pool(self)
	else:
		hide()
		process_mode = Node.PROCESS_MODE_DISABLED
