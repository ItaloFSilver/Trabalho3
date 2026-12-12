class_name BushProp
extends Node3D

const BUSH_CONFIGS: Array[Dictionary] = [
	{"path": "res://assets/ambient/Bush_Common.obj", "min_scale": 1.0, "max_scale": 1.8},
	{"path": "res://assets/ambient/Bush_Common_Flowers.obj", "min_scale": 1.0, "max_scale": 1.8},
	{"path": "res://assets/ambient/Plant_1_Big.obj", "min_scale": 0.7, "max_scale": 1.2},
	{"path": "res://assets/ambient/Fern_1.obj", "min_scale": 0.35, "max_scale": 0.55},
]

static var _cached_entries: Array[Dictionary] = []
static var _leaves_normal_mat: StandardMaterial3D
static var _leaves_twisted_mat: StandardMaterial3D
static var _leaves_generic_mat: StandardMaterial3D
static var _flowers_mat: StandardMaterial3D

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	_ensure_shared_resources()


func on_spawn() -> void:
	_ensure_shared_resources()
	if not _cached_entries.is_empty():
		for i in range(mesh_instance.get_surface_override_material_count()):
			mesh_instance.set_surface_override_material(i, null)
		var entry := _cached_entries[randi() % _cached_entries.size()]
		var chosen: Mesh = entry["mesh"]
		mesh_instance.mesh = chosen
		_apply_materials(chosen)

		var s := randf_range(entry["min_scale"], entry["max_scale"])
		mesh_instance.scale = Vector3.ONE * s
		mesh_instance.rotation.y = randf_range(0.0, TAU)


func _apply_materials(mesh: Mesh) -> void:
	for surface_idx in range(mesh.get_surface_count()):
		var mat_name := ""
		var surf_mat := mesh.surface_get_material(surface_idx)
		if surf_mat and not surf_mat.resource_name.is_empty():
			mat_name = surf_mat.resource_name
		else:
			mat_name = mesh.surface_get_name(surface_idx)

		if "Flowers" in mat_name:
			mesh_instance.set_surface_override_material(surface_idx, _flowers_mat)
		elif "TwistedTree" in mat_name:
			mesh_instance.set_surface_override_material(surface_idx, _leaves_twisted_mat)
		elif "NormalTree" in mat_name:
			mesh_instance.set_surface_override_material(surface_idx, _leaves_normal_mat)
		else:
			mesh_instance.set_surface_override_material(surface_idx, _leaves_generic_mat)


static func _make_foliage_material(tex_path: String, fallback_color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.45
	else:
		mat.albedo_color = fallback_color
	return mat


static func _ensure_shared_resources() -> void:
	if _cached_entries.is_empty():
		for cfg in BUSH_CONFIGS:
			var path: String = cfg["path"]
			if ResourceLoader.exists(path):
				var loaded := load(path) as Mesh
				if loaded:
					_cached_entries.append({
						"mesh": loaded,
						"min_scale": cfg["min_scale"],
						"max_scale": cfg["max_scale"],
					})

	if not _leaves_normal_mat:
		_leaves_normal_mat = _make_foliage_material("res://assets/Textures/Leaves_NormalTree_C.png", Color(0.20, 0.52, 0.22))
	if not _leaves_twisted_mat:
		_leaves_twisted_mat = _make_foliage_material("res://assets/Textures/Leaves_TwistedTree_C.png", Color(0.18, 0.48, 0.20))
	if not _leaves_generic_mat:
		_leaves_generic_mat = _make_foliage_material("res://assets/Textures/Leaves.png", Color(0.22, 0.54, 0.24))
	if not _flowers_mat:
		_flowers_mat = _make_foliage_material("res://assets/Textures/Flowers.png", Color(0.85, 0.45, 0.55))
