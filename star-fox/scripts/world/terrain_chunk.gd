class_name TerrainChunk
extends StaticBody3D

var chunk_index: int = 0

var _mesh_instance: MeshInstance3D
var _collision_shape: CollisionShape3D
var _array_mesh: ArrayMesh
var _trimesh_shape: ConcavePolygonShape3D

var _spawned_trees: Array[Node3D] = []
var _spawned_rocks: Array[Node3D] = []
var _spawned_bushes: Array[Node3D] = []


func _ready() -> void:
	add_to_group("ground")
	# Camada 1 (compatível com Enemy) + Camada 5 (Ground)
	collision_layer = 17
	collision_mask = 0

	_mesh_instance = MeshInstance3D.new()
	add_child(_mesh_instance)

	_collision_shape = CollisionShape3D.new()
	_trimesh_shape = ConcavePolygonShape3D.new()
	_collision_shape.shape = _trimesh_shape
	add_child(_collision_shape)

	_array_mesh = ArrayMesh.new()
	_mesh_instance.mesh = _array_mesh


func build_chunk(
	index: int,
	chunk_width: float,
	chunk_length: float,
	subdiv_x: int,
	subdiv_z: int,
	height_fn: Callable,
	terrain_material: Material
) -> void:
	chunk_index = index
	var start_z := -float(index) * chunk_length
	global_position = Vector3(0.0, 0.0, start_z)

	var cols := subdiv_x + 1
	var rows := subdiv_z + 1
	var vert_count := cols * rows

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(vert_count)
	normals.resize(vert_count)
	tangents.resize(vert_count * 4)
	uvs.resize(vert_count)
	colors.resize(vert_count)

	var half_w := chunk_width * 0.5
	var step_x := chunk_width / float(subdiv_x)
	var step_z := chunk_length / float(subdiv_z)
	var normal_eps := 1.25
	var uv_scale := 0.085

	var v_idx := 0
	for j in range(rows):
		var local_z := -float(j) * step_z
		var world_z := start_z + local_z
		for i in range(cols):
			var local_x := -half_w + float(i) * step_x
			var h: float = height_fn.call(local_x, world_z)

			var h_l: float = height_fn.call(local_x - normal_eps, world_z)
			var h_r: float = height_fn.call(local_x + normal_eps, world_z)
			var h_d: float = height_fn.call(local_x, world_z + normal_eps)
			var h_u: float = height_fn.call(local_x, world_z - normal_eps)
			var n := Vector3(h_l - h_r, 2.0 * normal_eps, h_u - h_d).normalized()
			var t := Vector3(2.0 * normal_eps, h_r - h_l, 0.0)
			t = (t - n * n.dot(t)).normalized()

			vertices[v_idx] = Vector3(local_x, h, local_z)
			normals[v_idx] = n
			var t_idx := v_idx * 4
			tangents[t_idx] = t.x
			tangents[t_idx + 1] = t.y
			tangents[t_idx + 2] = t.z
			tangents[t_idx + 3] = -1.0
			uvs[v_idx] = Vector2(local_x * uv_scale, world_z * uv_scale)
			colors[v_idx] = _compute_vertex_color(h, n.y, absf(local_x))
			v_idx += 1

	var quad_count := subdiv_x * subdiv_z
	var indices := PackedInt32Array()
	var collision_faces := PackedVector3Array()
	indices.resize(quad_count * 6)
	collision_faces.resize(quad_count * 6)

	var idx := 0
	for j in range(subdiv_z):
		for i in range(subdiv_x):
			var i00 := j * cols + i
			var i10 := i00 + 1
			var i01 := i00 + cols
			var i11 := i01 + 1

			# Triângulo 1 (sentido horário visto de +Y, padrão front-face da Godot 4)
			indices[idx] = i00
			indices[idx + 1] = i11
			indices[idx + 2] = i10
			# Triângulo 2 (sentido horário visto de +Y)
			indices[idx + 3] = i00
			indices[idx + 4] = i01
			indices[idx + 5] = i11

			collision_faces[idx] = vertices[i00]
			collision_faces[idx + 1] = vertices[i11]
			collision_faces[idx + 2] = vertices[i10]
			collision_faces[idx + 3] = vertices[i00]
			collision_faces[idx + 4] = vertices[i01]
			collision_faces[idx + 5] = vertices[i11]

			idx += 6

	_array_mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if terrain_material:
		_array_mesh.surface_set_material(0, terrain_material)

	_trimesh_shape.set_faces(collision_faces)


func register_tree(tree_node: Node3D) -> void:
	_spawned_trees.append(tree_node)


func register_rock(rock_node: Node3D) -> void:
	_spawned_rocks.append(rock_node)


func register_bush(bush_node: Node3D) -> void:
	_spawned_bushes.append(bush_node)


func clear_props(tree_pool: ObjectPool, rock_pool: ObjectPool, bush_pool: ObjectPool = null) -> void:
	if tree_pool:
		for tree in _spawned_trees:
			if is_instance_valid(tree):
				tree_pool.return_to_pool(tree)
	_spawned_trees.clear()

	if rock_pool:
		for rock in _spawned_rocks:
			if is_instance_valid(rock):
				rock_pool.return_to_pool(rock)
	_spawned_rocks.clear()

	if bush_pool:
		for bush in _spawned_bushes:
			if is_instance_valid(bush):
				bush_pool.return_to_pool(bush)
	_spawned_bushes.clear()


func _compute_vertex_color(height: float, slope_y: float, abs_x: float) -> Color:
	var grass_low := Color(0.21, 0.48, 0.19)
	var grass_mid := Color(0.28, 0.50, 0.22)
	var cliff_rock := Color(0.42, 0.37, 0.31)
	var corridor_tint := Color(0.25, 0.44, 0.20)

	var base := grass_low.lerp(grass_mid, clampf((height + 4.0) / 16.0, 0.0, 1.0))
	if abs_x < 18.0:
		base = base.lerp(corridor_tint, 0.45)

	var rock_factor := clampf((0.86 - slope_y) * 4.5 + maxf(height - 14.0, 0.0) * 0.04, 0.0, 1.0)
	return base.lerp(cliff_rock, rock_factor)
