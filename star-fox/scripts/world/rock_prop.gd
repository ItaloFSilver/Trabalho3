class_name RockProp
extends StaticBody3D

const ROCK_PATHS: PackedStringArray = [
	"res://assets/ambient/Rock_Medium_1.obj",
	"res://assets/ambient/Rock_Medium_2.obj",
	"res://assets/ambient/Rock_Medium_3.obj",
]

static var _cached_meshes: Array[Mesh] = []
static var _rock_material: StandardMaterial3D

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("obstacles")
	_ensure_shared_resources()


func on_spawn() -> void:
	_ensure_shared_resources()
	collision_shape.set_deferred("disabled", false)

	if not _cached_meshes.is_empty():
		var chosen := _cached_meshes[randi() % _cached_meshes.size()]
		mesh_instance.mesh = chosen
		for surface_idx in range(chosen.get_surface_count()):
			mesh_instance.set_surface_override_material(surface_idx, _rock_material)

	var s := randf_range(0.9, 1.9)
	mesh_instance.scale = Vector3.ONE * s
	mesh_instance.rotation.y = randf_range(0.0, TAU)
	collision_shape.scale = Vector3.ONE * s


func on_despawn() -> void:
	collision_shape.set_deferred("disabled", true)


static func _ensure_shared_resources() -> void:
	if _cached_meshes.is_empty():
		for path in ROCK_PATHS:
			if ResourceLoader.exists(path):
				var loaded := load(path) as Mesh
				if loaded:
					_cached_meshes.append(loaded)

	if not _rock_material:
		_rock_material = StandardMaterial3D.new()
		_rock_material.roughness = 0.92
		if ResourceLoader.exists("res://assets/Textures/Rocks_Diffuse.png"):
			_rock_material.albedo_texture = load("res://assets/Textures/Rocks_Diffuse.png")
		else:
			_rock_material.albedo_color = Color(0.45, 0.43, 0.40)
