extends CharacterBody3D

# Emitido a cada batida (árvore, inimigo, tiro inimigo). Use para a vida/HUD.
signal took_damage(amount: int)
# Emitido quando a mira passa por cima de um inimigo ou obstáculo destrutível (para o cursor).
signal target_locked(is_locked: bool)

# --- CONFIGURAÇÕES DE MOVIMENTO ---
@export_group("Movimento")
@export var move_speed: float = 22.0
@export var forward_speed: float = 30.0
@export var max_bounds: Vector2 = Vector2(18.0, 10.0) # Limites da tela (X, Y)
@export var tilt_angle: float = 35.0 # Inclinação máxima nas curvas (graus)
@export var barrel_roll_cooldown: float = 0.85 # Tempo de recarga entre barrel-rolls (segundos)
@export var ground_push_speed: float = 12.0 # Velocidade máxima com que o terreno empurra a nave para cima
@export var ground_push_accel: float = 30.0 # Quão rápido o empurrão cresce (subida gradual)

# --- CONFIGURAÇÕES DE COMBATE & POOL ---
@export_group("Combate")
@export var bullet_pool: ObjectPool
@export var fire_rate: float = 0.25
@export var bullet_speed: float = 180.0 # Mesma velocidade configurada no PlayerBullet
@export var lock_radius_px: float = 42.0 # Raio em pixels na tela ao redor do cursor para travar no alvo
@export var default_aim_distance: float = 95.0 # Distância padrão quando não há alvo travado

# --- CONFIGURAÇÕES DE CÂMERA ---
@export_group("Câmera")
@export var camera_distance: float = 14.0 # Distância fixa atrás da nave
@export var camera_height: float = 2.5 # Altura acima da nave

# --- REFERÊNCIAS ---
@onready var rig: Node3D = get_parent()
@onready var camera: Camera3D = rig.get_node("Camera3D")
@onready var ship_mesh: Node3D = $ShipMesh
@onready var muzzle: Marker3D = $Muzzle
@onready var flame_cone: MeshInstance3D = get_node_or_null("ShipMesh/Thruster/FlameCone")
@onready var engine_light: OmniLight3D = get_node_or_null("ShipMesh/Thruster/EngineLight")

# --- VARIÁVEIS INTERNAS ---
var fire_timer: float = 0.0
var _flame_scale: float = 1.0

var is_barrel_rolling: bool = false
var roll_direction: int = 1
var current_roll_angle: float = 0.0
var _roll_cooldown_timer: float = 0.0
var aim_target_3d: Vector3 = Vector3.ZERO
var ground_push: float = 0.0
var _was_locked: bool = false


func _ready() -> void:
	add_to_group("player")
	
	if not bullet_pool:
		bullet_pool = rig.get_parent().get_node_or_null("PlayerBulletPool") as ObjectPool


func _physics_process(delta: float) -> void:
	# 1. Avanço constante do trilho (eixo -Z na Godot)
	rig.global_position.z -= forward_speed * delta
	
	_handle_movement(delta)
	_handle_aiming(delta)
	_handle_barrel_roll(delta)
	_handle_shooting(delta)
	_update_thruster_vfx(delta)
	_update_camera(delta)


func take_damage(amount: int) -> void:
	took_damage.emit(amount)


func is_deflecting_bullets() -> bool:
	return is_barrel_rolling


func get_barrel_roll_charge() -> float:
	if is_barrel_rolling:
		return 0.0
	if barrel_roll_cooldown <= 0.0 or _roll_cooldown_timer <= 0.0:
		return 1.0
	return clampf(1.0 - (_roll_cooldown_timer / barrel_roll_cooldown), 0.0, 1.0)


func _handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_down", "move_up")
	
	var target_vel := Vector3(input_dir.x * move_speed, input_dir.y * move_speed, 0.0)
	velocity = velocity.lerp(target_vel, 10.0 * delta)
	
	var z_before := position.z
	var top_limit := maxf(max_bounds.y, position.y)
	move_and_slide()

	var touching_ground := false
	for i in get_slide_collision_count():
		var collider := get_slide_collision(i).get_collider() as Node
		if collider and collider.is_in_group("ground"):
			touching_ground = true
			break
			
	var push_target := ground_push_speed if touching_ground else 0.0
	ground_push = move_toward(ground_push, push_target, ground_push_accel * delta)
	position.y += ground_push * delta

	position.z = z_before

	position.x = clamp(position.x, -max_bounds.x, max_bounds.x)
	position.y = maxf(position.y, -max_bounds.y)
	if not touching_ground and ground_push <= 0.0:
		position.y = minf(position.y, top_limit)
	
	if not is_barrel_rolling:
		var target_z_rot := deg_to_rad(-input_dir.x * tilt_angle)
		var target_x_rot := deg_to_rad(input_dir.y * (tilt_angle * 0.6))
		ship_mesh.rotation.z = lerp_angle(ship_mesh.rotation.z, target_z_rot, 4.0 * delta)
		ship_mesh.rotation.x = lerp_angle(ship_mesh.rotation.x, target_x_rot, 4.0 * delta)


func _handle_barrel_roll(delta: float) -> void:
	if not is_barrel_rolling and _roll_cooldown_timer > 0.0:
		_roll_cooldown_timer = maxf(_roll_cooldown_timer - delta, 0.0)

	if Input.is_action_just_pressed("barrel_roll") and not is_barrel_rolling and _roll_cooldown_timer <= 0.0:
		is_barrel_rolling = true
		var dir := Input.get_axis("move_left", "move_right")
		roll_direction = -1 if dir > 0 else 1
		current_roll_angle = 0.0
		
	if is_barrel_rolling:
		var roll_speed := 1080.0
		var step := roll_speed * delta
		current_roll_angle += step
		ship_mesh.rotate_z(deg_to_rad(step * roll_direction))
		
		if current_roll_angle >= 360.0:
			is_barrel_rolling = false
			ship_mesh.rotation.z = 0.0
			_roll_cooldown_timer = barrel_roll_cooldown


func _handle_aiming(delta: float) -> void:
	var mouse_pos := AimInput.get_screen_pos(get_viewport())
	var ray_origin := camera.project_ray_origin(mouse_pos)
	var ray_dir := camera.project_ray_normal(mouse_pos)
	
	# Ponto padrão caso não haja inimigo sob o cursor
	var exact_target := ray_origin + ray_dir * default_aim_distance
	if exact_target.z > muzzle.global_position.z - 8.0:
		exact_target = muzzle.global_position + (-global_transform.basis.z * default_aim_distance)
	
	var is_locked := false
	var best_enemy: Node3D = null
	var best_dist_px := lock_radius_px
	
	# Procura o inimigo mais próximo do cursor na tela (independente de Collision Mask!)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not enemy is Node3D:
			continue
		var enemy_node := enemy as Node3D
		# Ignora inimigos que já passaram da nave ou estão muito perto/atrás
		if enemy_node.global_position.z > muzzle.global_position.z - 5.0:
			continue
		if camera.is_position_behind(enemy_node.global_position):
			continue
			
		var screen_pos := camera.unproject_position(enemy_node.global_position)
		var dist_px := mouse_pos.distance_to(screen_pos)
		if dist_px < best_dist_px:
			best_dist_px = dist_px
			best_enemy = enemy_node
	
	if best_enemy:
		is_locked = true
		# Predição de movimento (Lead Target): calcula onde o inimigo estará quando a bala chegar
		var dist_to_enemy := muzzle.global_position.distance_to(best_enemy.global_position)
		var time_to_hit := dist_to_enemy / maxf(bullet_speed, 1.0)
		var enemy_vel := Vector3.ZERO
		if "velocity" in best_enemy:
			enemy_vel = best_enemy.velocity
		exact_target = best_enemy.global_position + (enemy_vel * time_to_hit)
	
	# Atualiza aim_target_3d sem atraso de lerp para o tiro ir exatamente onde você clicou
	aim_target_3d = exact_target
	
	if is_locked != _was_locked:
		_was_locked = is_locked
		target_locked.emit(is_locked)
	
	# Apenas a inclinação visual da nave continua suavizada com slerp
	var look_point := global_position.lerp(aim_target_3d, 0.18)
	look_point.z = global_position.z - 20.0
	
	var current_scale := scale
	var current_rot := global_transform.basis.orthonormalized()
	var target_rot := global_transform.looking_at(look_point, Vector3.UP).basis.orthonormalized()
	
	global_transform.basis = current_rot.slerp(target_rot, 12.0 * delta)
	scale = current_scale


func _handle_shooting(delta: float) -> void:
	if fire_timer > 0.0:
		fire_timer -= delta
		
	if Input.is_action_pressed("shoot") and fire_timer <= 0.0:
		_fire_bullet()
		fire_timer = fire_rate


func _fire_bullet() -> void:
	if not bullet_pool:
		return
		
	var bullet := bullet_pool.get_from_pool() as PlayerBullet
	if not bullet:
		return
		
	Sfx.play("shoot")
	var origin := muzzle.global_position
	var safe_target := aim_target_3d
	
	if safe_target.z > origin.z - 5.0:
		safe_target = origin + (-global_transform.basis.z * default_aim_distance)
		
	bullet.global_position = origin
	bullet.look_at(safe_target, Vector3.UP)


func _update_thruster_vfx(delta: float) -> void:
	var input_strength := Input.get_vector("move_left", "move_right", "move_down", "move_up").length()
	var target_flame := 1.0 + input_strength * 0.30 + (0.45 if is_barrel_rolling else 0.0)
	_flame_scale = lerpf(_flame_scale, target_flame, 10.0 * delta)

	if flame_cone and flame_cone.mesh:
		var mat := flame_cone.mesh.surface_get_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("flame_length_scale", _flame_scale)

	if engine_light:
		var flicker := sin(Time.get_ticks_msec() * 0.045) * 0.18
		engine_light.light_energy = 1.45 * _flame_scale + flicker


func _update_camera(delta: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var normalized_mouse := (AimInput.get_screen_pos(get_viewport()) / viewport_size) * 2.0 - Vector2.ONE
	
	var target_cam_pos := Vector3(
		(position.x * 0.45) + (normalized_mouse.x * 2.5),
		(position.y * 0.45) + camera_height - (normalized_mouse.y * 1.5),
		position.z + camera_distance
	)
	
	camera.position = camera.position.lerp(target_cam_pos, 6.0 * delta)
	camera.position.z = target_cam_pos.z
	
	# Olha para um ponto fixo à frente sem depender do Raycast (quebra o loop de tremor!)
	var cam_look := rig.to_global(Vector3(
		(position.x * 0.6) + (normalized_mouse.x * 4.0),
		(position.y * 0.6) - (normalized_mouse.y * 2.5),
		position.z - 30.0
	))
	camera.look_at(cam_look, Vector3.UP)
