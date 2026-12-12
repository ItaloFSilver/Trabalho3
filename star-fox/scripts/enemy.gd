class_name Enemy
extends CharacterBody3D

signal enemy_died(points: int)

enum State { ENTRAR, ATIRAR, MORRER }

@export_group("Atributos")
@export var max_hp: int = 3
@export var points_value: int = 100
@export var contact_damage: int = 20

@export_group("Movimentação e Física")
@export var enter_speed: float = 25.0
@export var dodge_speed: float = 18.0
@export var gravity: float = 28.0
@export var min_flight_height: float = 8.0
@export var forward_speed: float = 0.0 # Preenchido pelo Spawner se o jogador avançar no eixo -Z

@export_group("Combate")
@export var bullet_pool: ObjectPool

var current_state: State = State.ENTRAR
var hp: int
var target_position: Vector3
var dodge_direction: Vector2 = Vector2.ZERO
var pool_ref: ObjectPool

@onready var hitbox: Area3D = $Hitbox
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var hitbox_collision: CollisionShape3D = $Hitbox/CollisionShape3D
@onready var dodge_sensor: Area3D = $DodgeSensor
@onready var shoot_timer: Timer = $ShootTimer
@onready var muzzle: Marker3D = $Muzzle


func _ready() -> void:
	add_to_group("enemy")
	if get_parent() is ObjectPool:
		pool_ref = get_parent()

	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	dodge_sensor.area_entered.connect(_on_dodge_sensor_area_entered)
	dodge_sensor.area_exited.connect(_on_dodge_sensor_area_exited)
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)


func on_spawn() -> void:
	hp = max_hp
	velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	dodge_direction = Vector2.ZERO
	current_state = State.ENTRAR

	body_collision.disabled = false
	hitbox_collision.disabled = false
	shoot_timer.stop()


func on_despawn() -> void:
	shoot_timer.stop()
	body_collision.set_deferred("disabled", true)
	hitbox_collision.set_deferred("disabled", true)


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or not visible or body_collision.disabled:
		return

	match current_state:
		State.ENTRAR:
			_process_enter(delta)
		State.ATIRAR:
			_process_shoot(delta)
		State.MORRER:
			_process_die(delta)

	if not visible or process_mode == Node.PROCESS_MODE_DISABLED:
		return

	move_and_slide()
	_check_body_collisions()


# --- MÁQUINA DE ESTADOS ---

func _process_enter(delta: float) -> void:
	# Se o jogador avança no cenário, o alvo acompanha o eixo Z
	target_position.z -= forward_speed * delta

	var dir := (target_position - global_position)
	if dir.length() > 1.5:
		velocity = dir.normalized() * enter_speed
	else:
		velocity = Vector3(0.0, 0.0, -forward_speed)
		current_state = State.ATIRAR
		shoot_timer.start()


func _process_shoot(delta: float) -> void:
	velocity.x = lerpf(velocity.x, dodge_direction.x * dodge_speed, 5.0 * delta)

	var hover_y := sin(Time.get_ticks_msec() * 0.004) * 2.0
	velocity.y = lerpf(velocity.y, (dodge_direction.y * dodge_speed) + hover_y, 5.0 * delta)
	velocity.z = -forward_speed


func _process_die(delta: float) -> void:
	velocity.y -= gravity * delta
	rotate_z(4.0 * delta)
	rotate_x(2.5 * delta)

	if is_on_floor() or global_position.y < -50.0:
		_return_to_pool()


# --- IA: SENSOR DE DESVIO ---

func _on_dodge_sensor_area_entered(area: Area3D) -> void:
	if current_state != State.ATIRAR or not area.is_in_group("player_bullet"):
		return

	var local_pos := to_local(area.global_position)
	var dir_x := -1.0 if local_pos.x >= 0.0 else 1.0
	var dir_y := -1.0 if local_pos.y >= 0.0 else 1.0

	if global_position.y < min_flight_height and dir_y < 0.0:
		dir_y = 1.0

	dodge_direction = Vector2(dir_x, dir_y).normalized()


func _on_dodge_sensor_area_exited(area: Area3D) -> void:
	if area.is_in_group("player_bullet"):
		dodge_direction = Vector2.ZERO


# --- COLISÕES, DANO E PONTOS ---

func _on_hitbox_area_entered(area: Area3D) -> void:
	if current_state == State.MORRER:
		return

	if area.is_in_group("player_bullet"):
		# Tenta devolver o projétil para a ObjectPool do jogador
		var bullet_parent := area.get_parent()
		if bullet_parent is ObjectPool:
			bullet_parent.return_to_pool(area)
		elif area.has_method("despawn"):
			area.despawn()

		take_damage(1)
	elif area.is_in_group("obstacle_hitbox"):
		var obstacle := area.get_parent()
		if obstacle and obstacle.has_method("topple"):
			obstacle.topple(obstacle.global_position - global_position)
		die(false)


func _on_hitbox_body_entered(body: Node3D) -> void:
	_handle_body_collision(body)


func _check_body_collisions() -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Node3D:
			_handle_body_collision(collider)


func _handle_body_collision(body: Node3D) -> void:
	if current_state == State.MORRER:
		return

	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(contact_damage)
		die(false)
	elif body.is_in_group("obstacles"):
		if body.has_method("topple"):
			body.topple(body.global_position - global_position)
		die(false)


func take_damage(amount: int) -> void:
	if current_state == State.MORRER:
		return

	hp -= amount
	if hp <= 0:
		die(true)


func die(give_points: bool = true) -> void:
	current_state = State.MORRER
	shoot_timer.stop()
	hitbox_collision.set_deferred("disabled", true)

	velocity = Vector3(randf_range(-5.0, 5.0), 6.0, -8.0)

	if give_points:
		enemy_died.emit(points_value)


func _on_shoot_timer_timeout() -> void:
	if current_state != State.ATIRAR or not bullet_pool:
		return

	var bullet := bullet_pool.get_from_pool()
	if bullet:
		bullet.global_transform = muzzle.global_transform


func _return_to_pool() -> void:
	if pool_ref:
		pool_ref.return_to_pool(self)
	else:
		hide()
		process_mode = Node.PROCESS_MODE_DISABLED
