class_name DestructibleTree
extends RigidBody3D

const TREE_PATHS: PackedStringArray = [
	"res://assets/ambient/CommonTree_1.obj",
	"res://assets/ambient/CommonTree_2.obj",
	"res://assets/ambient/CommonTree_3.obj",
	"res://assets/ambient/CommonTree_4.obj",
	"res://assets/ambient/CommonTree_5.obj",
	"res://assets/ambient/Pine_1.obj",
	"res://assets/ambient/Pine_2.obj",
	"res://assets/ambient/Pine_3.obj",
	"res://assets/ambient/Pine_4.obj",
	"res://assets/ambient/Pine_5.obj",
	"res://assets/ambient/DeadTree_1.obj",
	"res://assets/ambient/DeadTree_2.obj",
	"res://assets/ambient/DeadTree_3.obj",
	"res://assets/ambient/DeadTree_4.obj",
	"res://assets/ambient/DeadTree_5.obj",
]

static var _cached_meshes: Array[Mesh] = []
static var _bark_material: StandardMaterial3D
static var _dead_bark_material: StandardMaterial3D
static var _leaves_material: StandardMaterial3D
static var _pine_material: StandardMaterial3D

# Velocidade (m/s) dada ao topo do tronco ao ser atingida: faz a árvore
# girar sobre o pé. É multiplicada pela massa, então não depende dela.
@export var fall_impulse: float = 5.0
# Torque extra opcional (0 = só o impulso no topo)
@export var fall_torque: float = 0.0
# Altura do centro de massa em fração da altura da árvore
@export_range(0.1, 0.9) var center_of_mass_ratio: float = 0.4
@export var contact_damage: int = 15

var is_falling: bool = false
var _top_height: float = 8.0 # Altura do topo do tronco (calculada pelo mesh)

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var hitbox: Area3D = $Hitbox
@onready var hitbox_collision: CollisionShape3D = $Hitbox/CollisionShape3D


func _ready() -> void:
	add_to_group("obstacles")
	hitbox.add_to_group("obstacle_hitbox")
	_ensure_shared_resources()
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM

	if body_collision.shape:
		body_collision.shape = body_collision.shape.duplicate()
	if hitbox_collision.shape:
		hitbox_collision.shape = hitbox_collision.shape.duplicate()

	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hitbox.body_entered.connect(_on_hitbox_body_entered)


func on_spawn() -> void:
	is_falling = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	freeze = true
	body_collision.set_deferred("disabled", false)
	hitbox_collision.set_deferred("disabled", false)

	_ensure_shared_resources()
	if not _cached_meshes.is_empty():
		for i in range(mesh_instance.get_surface_override_material_count()):
			mesh_instance.set_surface_override_material(i, null)
		var chosen := _cached_meshes[randi() % _cached_meshes.size()]
		mesh_instance.mesh = chosen
		_apply_materials(chosen)

	var s := randf_range(0.85, 1.35)
	mesh_instance.scale = Vector3.ONE * s
	mesh_instance.rotation.y = randf_range(0.0, TAU)
	hitbox.scale = Vector3.ONE
	body_collision.scale = Vector3.ONE
	hitbox_collision.scale = Vector3.ONE

	if mesh_instance.mesh:
		_fit_colliders_to_mesh(mesh_instance.mesh, s)


func on_despawn() -> void:
	is_falling = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	body_collision.set_deferred("disabled", true)
	hitbox_collision.set_deferred("disabled", true)


func topple(impact_direction: Vector3 = Vector3.FORWARD) -> void:
	if is_falling:
		return
	is_falling = true
	hitbox_collision.set_deferred("disabled", true)

	var push := impact_direction
	push.y = 0.0
	if push.length_squared() < 0.001:
		push = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	push = push.normalized()

	var torque_axis := Vector3.UP.cross(push).normalized()
	if torque_axis.length_squared() < 0.001:
		torque_axis = Vector3.RIGHT

	set_deferred("freeze", false)
	call_deferred("_apply_fall_forces", push, torque_axis)


func _apply_fall_forces(push: Vector3, torque_axis: Vector3) -> void:
	if freeze:
		return
	# Só horizontal e no topo do tronco: a árvore tomba como uma alavanca,
	# sem pular nem deslizar. A gravidade faz o resto.
	apply_impulse(push * fall_impulse * mass, Vector3.UP * _top_height)
	if fall_torque > 0.0:
		apply_torque_impulse(torque_axis * fall_torque)


func _on_hitbox_area_entered(area: Area3D) -> void:
	if is_falling or not area.visible:
		return

	if area.is_in_group("player_bullet"):
		var bullet_parent := area.get_parent()
		if bullet_parent is ObjectPool:
			bullet_parent.return_to_pool(area)
		elif area.has_method("despawn"):
			area.despawn()

		var dir := global_position - area.global_position
		topple(dir)
		return

	var owner_node := area.get_parent()
	if owner_node is Node3D:
		_on_hitbox_body_entered(owner_node)


func _on_hitbox_body_entered(body: Node3D) -> void:
	if is_falling:
		return

	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(contact_damage)
		topple(global_position - body.global_position)
	elif body.is_in_group("enemy"):
		if body.has_method("die") and body.get("current_state") != Enemy.State.MORRER:
			body.die(false)
		topple(global_position - body.global_position)


func _fit_colliders_to_mesh(mesh: Mesh, s: float) -> void:
	var aabb := mesh.get_aabb()
	var full_height := maxf(aabb.size.y * s, 2.0)
	var max_extent := maxf(
		maxf(absf(aabb.position.x), absf(aabb.end.x)),
		maxf(absf(aabb.position.z), absf(aabb.end.z))
	)
	var center_y := (aabb.position.y + aabb.size.y * 0.5) * s

	var base_y := aabb.position.y * s
	_top_height = base_y + full_height
	center_of_mass = Vector3(0.0, base_y + full_height * center_of_mass_ratio, 0.0)

	var body_shape := body_collision.shape as CylinderShape3D
	if body_shape:
		# Raio do tronco (não da copa): base estreita tomba com facilidade
		body_shape.radius = clampf(max_extent * 0.15 * s, 0.4, 0.8)
		# A base do colisor fica um pouco acima do chão para não nascer
		# enterrada em terreno inclinado (o que fazia a árvore pular).
		var lift := 0.3
		body_shape.height = maxf(full_height * 0.95 - lift, 1.0)
		body_collision.position.y = base_y + lift + body_shape.height * 0.5

	var hit_shape := hitbox_collision.shape as CylinderShape3D
	if hit_shape:
		hit_shape.height = full_height
		hit_shape.radius = clampf(max_extent * 0.75 * s, 1.4, 4.2)
		hitbox_collision.position.y = center_y


func _apply_materials(mesh: Mesh) -> void:
	for surface_idx in range(mesh.get_surface_count()):
		var mat_name := ""
		var surf_mat := mesh.surface_get_material(surface_idx)
		if surf_mat and not surf_mat.resource_name.is_empty():
			mat_name = surf_mat.resource_name
		else:
			mat_name = mesh.surface_get_name(surface_idx)

		if "DeadTree" in mat_name:
			mesh_instance.set_surface_override_material(surface_idx, _dead_bark_material)
		elif "Bark" in mat_name:
			mesh_instance.set_surface_override_material(surface_idx, _bark_material)
		elif "Pine" in mat_name:
			mesh_instance.set_surface_override_material(surface_idx, _pine_material)
		else:
			mesh_instance.set_surface_override_material(surface_idx, _leaves_material)


static func set_lite_mode(enabled: bool) -> void:
	_ensure_shared_resources()
	if _bark_material:
		_bark_material.normal_enabled = (not enabled) and (_bark_material.normal_texture != null)
	if _dead_bark_material:
		_dead_bark_material.normal_enabled = (not enabled) and (_dead_bark_material.normal_texture != null)


static func _ensure_shared_resources() -> void:
	if _cached_meshes.is_empty():
		for path in TREE_PATHS:
			if ResourceLoader.exists(path):
				var loaded := load(path) as Mesh
				if loaded:
					_cached_meshes.append(loaded)

	if not _bark_material:
		_bark_material = StandardMaterial3D.new()
		_bark_material.roughness = 0.95
		if ResourceLoader.exists("res://assets/Textures/Bark_NormalTree.png"):
			_bark_material.albedo_texture = load("res://assets/Textures/Bark_NormalTree.png")
		else:
			_bark_material.albedo_color = Color(0.36, 0.24, 0.15)
		if ResourceLoader.exists("res://assets/Textures/Bark_NormalTree_Normal.png"):
			_bark_material.normal_enabled = true
			_bark_material.normal_texture = load("res://assets/Textures/Bark_NormalTree_Normal.png")

	if not _dead_bark_material:
		_dead_bark_material = StandardMaterial3D.new()
		_dead_bark_material.roughness = 0.95
		if ResourceLoader.exists("res://assets/Textures/Bark_DeadTree.png"):
			_dead_bark_material.albedo_texture = load("res://assets/Textures/Bark_DeadTree.png")
		else:
			_dead_bark_material.albedo_color = Color(0.42, 0.36, 0.30)
		if ResourceLoader.exists("res://assets/Textures/Bark_DeadTree_Normal.png"):
			_dead_bark_material.normal_enabled = true
			_dead_bark_material.normal_texture = load("res://assets/Textures/Bark_DeadTree_Normal.png")

	if not _leaves_material:
		_leaves_material = StandardMaterial3D.new()
		_leaves_material.roughness = 0.85
		_leaves_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if ResourceLoader.exists("res://assets/Textures/Leaves_NormalTree_C.png"):
			_leaves_material.albedo_texture = load("res://assets/Textures/Leaves_NormalTree_C.png")
			_leaves_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			_leaves_material.alpha_scissor_threshold = 0.45
		else:
			_leaves_material.albedo_color = Color(0.20, 0.52, 0.22)

	if not _pine_material:
		_pine_material = StandardMaterial3D.new()
		_pine_material.roughness = 0.85
		_pine_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if ResourceLoader.exists("res://assets/Textures/Leaf_Pine_C.png"):
			_pine_material.albedo_texture = load("res://assets/Textures/Leaf_Pine_C.png")
			_pine_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			_pine_material.alpha_scissor_threshold = 0.45
		else:
			_pine_material.albedo_color = Color(0.13, 0.36, 0.18)
