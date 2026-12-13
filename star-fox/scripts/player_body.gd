extends CharacterBody3D

# --- CONFIGURAÇÕES DE MOVIMENTO ---
@export_group("Movimento")
@export var move_speed: float = 22.0
@export var forward_speed: float = 30.0
@export var max_bounds: Vector2 = Vector2(18.0, 10.0) # Limites da tela (X, Y)
@export var tilt_angle: float = 35.0 # Inclinação máxima nas curvas (graus)

# --- CONFIGURAÇÕES DE COMBATE & POOL ---
@export_group("Combate")
@export var projectile_scene: PackedScene
@export var max_ammo: int = 25
@export var fire_rate: float = 0.12
@export var recharge_delay: float = 0.6 # Tempo após parar de atirar para recarregar
@export var recharge_rate: float = 12.0 # Tiros recuperados por segundo

# --- REFERÊNCIAS ---
@onready var rig: Node3D = get_parent()
@onready var camera: Camera3D = rig.get_node("Camera3D")
@onready var ship_mesh: Node3D = $ShipMesh
@onready var muzzle: Marker3D = $Muzzle

# --- VARIÁVEIS INTERNAS ---
var current_ammo: float = 25.0
var fire_timer: float = 0.0
var time_since_last_shot: float = 0.0
var projectile_pool: Array[Area3D] = []

var is_barrel_rolling: bool = false
var roll_direction: int = 1
var current_roll_angle: float = 0.0
var aim_target_3d: Vector3 = Vector3.ZERO

func _ready() -> void:
	pass

func _physics_process(delta: float) -> void:
	# 1. Avanço constante do trilho (eixo -Z na Godot)
	rig.global_position.z -= forward_speed * delta
	
	_handle_movement(delta)
	_handle_aiming(delta)
	_handle_barrel_roll(delta)
	_update_camera(delta)

func _handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_down", "move_up")
	
	# Calcula velocidade desejada no plano XY
	var target_vel := Vector3(input_dir.x * move_speed, input_dir.y * move_speed, 0.0)
	velocity = velocity.lerp(target_vel, 10.0 * delta)
	
	move_and_slide()
	
	# Prende a nave dentro da área visível da câmera (Clamp local)
	position.x = clamp(position.x, -max_bounds.x, max_bounds.x)
	position.y = clamp(position.y, -max_bounds.y, max_bounds.y)
	
	# Inclinação visual (Banking) baseada na velocidade horizontal e verticalwd
	if not is_barrel_rolling:
		var target_z_rot := deg_to_rad(-input_dir.x * tilt_angle)
		var target_x_rot := deg_to_rad(input_dir.y * (tilt_angle * 0.6))
		ship_mesh.rotation.z = lerp_angle(ship_mesh.rotation.z, target_z_rot, 4.0 * delta)
		ship_mesh.rotation.x = lerp_angle(ship_mesh.rotation.x, target_x_rot, 4.0 * delta)

func _handle_barrel_roll(delta: float) -> void:
	if Input.is_action_just_pressed("barrel_roll") and not is_barrel_rolling:
		is_barrel_rolling = true
		# Gira na direção em que está se movendo, ou para a direita por padrão
		var dir := Input.get_axis("move_left", "move_right")
		roll_direction = -1 if dir > 0 else 1
		current_roll_angle = 0.0
		# Dica: Aqui você pode ativar uma Area3D de escudo refletor!
		
	if is_barrel_rolling:
		var roll_speed := 1080.0 # Graus por segundo (3 voltas/seg = bem rápido)
		var step := roll_speed * delta
		current_roll_angle += step
		ship_mesh.rotate_z(deg_to_rad(step * roll_direction))
		
		if current_roll_angle >= 360.0:
			is_barrel_rolling = false
			ship_mesh.rotation.z = 0.0

func _handle_aiming(delta: float) -> void:
	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse_pos)
	var ray_dir := camera.project_ray_normal(mouse_pos)
	
	aim_target_3d = ray_origin + ray_dir * 100.0
	
	var look_point := global_position.lerp(aim_target_3d, 0.18)
	look_point.z = global_position.z - 20.0
	
	var current_scale := scale
	var current_rot := global_transform.basis.orthonormalized()
	var target_rot := global_transform.looking_at(look_point, Vector3.UP).basis.orthonormalized()
	
	global_transform.basis = current_rot.slerp(target_rot, 12.0 * delta)
	scale = current_scale

func _update_camera(delta: float) -> void:
	# A câmera segue a nave apenas parcialmente (fator 0.45), criando paralaxe e profundidade
	var target_cam_pos := Vector3(
		position.x * 0.45,
		(position.y * 0.45) + 2.5, # Ligeiramente acima da nave
		14.0 # Distância atrás da nave
	)
	
	# Adiciona um leve deslocamento baseado na posição do mouse na tela
	var viewport_size := get_viewport().get_visible_rect().size
	var normalized_mouse := (get_viewport().get_mouse_position() / viewport_size) * 2.0 - Vector2.ONE
	target_cam_pos.x += normalized_mouse.x * 2.5
	target_cam_pos.y -= normalized_mouse.y * 1.5
	
	camera.position = camera.position.lerp(target_cam_pos, 6.0 * delta)
	
	# A câmera olha um pouco à frente da nave e acompanha sutilmente a mira
	var cam_look := rig.to_global(Vector3(position.x * 0.6, position.y * 0.6, -30.0))
	cam_look = cam_look.lerp(aim_target_3d, 0.15)
	camera.look_at(cam_look, Vector3.UP)
