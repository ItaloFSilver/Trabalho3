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
@export var combat_speed: float = 12.0
@export var dodge_speed: float = 18.0
@export var gravity: float = 28.0
@export var target_z_offset: float = -35.0 # Distância à frente do jogador

@export_group("Combate")
@export var bullet_pool: ObjectPool # Opcional: pool de tiros do inimigo

var current_state: State = State.ENTRAR
var hp: int
var target_position: Vector3
var dodge_direction: float = 0.0
var pool_ref: ObjectPool # Referência para devolver este inimigo à enemyPool

@onready var hitbox: Area3D = $Hitbox
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var hitbox_collision: CollisionShape3D = $Hitbox/CollisionShape3D
@onready var shoot_timer: Timer = $ShootTimer
@onready var muzzle: Marker3D = $Muzzle


func _ready() -> void:
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)


# Chamado automaticamente pela ObjectPool ao ativar o inimigo
func on_spawn() -> void:
	hp = max_hp
	velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	dodge_direction = 0.0
	current_state = State.ENTRAR
	
	body_collision.set_deferred("disabled", false)
	hitbox_collision.set_deferred("disabled", false)
	shoot_timer.stop()


# Chamado automaticamente pela ObjectPool ao desativar o inimigo
func on_despawn() -> void:
	shoot_timer.stop()
	body_collision.set_deferred("disabled", true)
	hitbox_collision.set_deferred("disabled", true)


func _physics_process(delta: float) -> void:
	match current_state:
		State.ENTRAR:
			_process_enter(delta)
		State.ATIRAR:
			_process_shoot(delta)
		State.MORRER:
			_process_die(delta)

	move_and_slide()
	_check_body_collisions()


# --- ESTADOS DA MÁQUINA DE ESTADOS ---

func _process_enter(delta: float) -> void:
	# Move-se em direção à posição alvo na arena
	var dir := (target_position - global_position)
	if dir.length() > 1.5:
		velocity = dir.normalized() * enter_speed
	else:
		velocity = Vector3.ZERO
		current_state = State.ATIRAR
		shoot_timer.start()


func _process_shoot(delta: float) -> void:
	# Movimentação lateral simples (pode ser acionada pela detecção de tiro para desviar)
	velocity.x = lerpf(velocity.x, dodge_direction * dodge_speed, 5.0 * delta)
	velocity.y = sin(Time.get_ticks_msec() * 0.004) * 2.0 # Leve flutuação no ar
	velocity.z = 0.0


func _process_die(delta: float) -> void:
	# Aplica gravidade para despencar no chão e gira a nave
	velocity.y -= gravity * delta
	rotate_z(4.0 * delta)
	rotate_x(2.5 * delta)

	# Se encostou no chão (terreno) ou caiu demais, retorna para a pool
	if is_on_floor() or global_position.y < -50.0:
		_return_to_pool()


# --- COLISÕES, DANO E PONTOS ---

# 1. Tiro do jogador acertando o inimigo (via Area3D)
func _on_hitbox_area_entered(area: Area3D) -> void:
	if current_state == State.MORRER:
		return

	if area.is_in_group("player_bullet"):
		# Devolve o tiro para a pool do jogador (ou esconde se o dono cuidar disso)
		if area.has_method("despawn"):
			area.despawn()
		take_damage(1)


# 2. Nave do jogador encostando na hitbox do inimigo
func _on_hitbox_body_entered(body: Node3D) -> void:
	if current_state == State.MORRER:
		return

	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(contact_damage)
		die(false) # Morre sem dar pontos (ou mude para true se preferir)


# 3. Colisão física direta do CharacterBody3D (ex.: bater na nave ou no chão)
func _check_body_collisions() -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider and collider.is_in_group("player") and current_state != State.MORRER:
			if collider.has_method("take_damage"):
				collider.take_damage(contact_damage)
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
	hitbox_collision.set_deferred("disabled", true) # Evita tomar mais tiros enquanto cai
	
	# Impulso inicial para trás/cima antes de despencar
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
