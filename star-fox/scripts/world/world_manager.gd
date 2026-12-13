class_name WorldManager
extends Node3D

@export_group("Performance")
## Reduz sombras, bloom, subdivisão do terreno, distância de visão e densidade de vegetação para máquinas mais fracas.
@export var lite_mode: bool = true

@export_group("Referências")
@export var follow_target: Node3D
@export var tree_pool: ObjectPool
@export var rock_pool: ObjectPool
@export var bush_pool: ObjectPool

@export_group("Chunks e Distância de Visão")
@export var chunk_width: float = 180.0
@export var chunk_length: float = 50.0
@export var chunks_ahead: int = 4
@export var chunks_behind: int = 1
@export var subdiv_x: int = 24
@export var subdiv_z: int = 10

@export_group("Relevo Procedural")
@export var terrain_seed: int = 42
@export var noise_frequency: float = 0.014
@export var base_amplitude: float = 12.0
@export var corridor_half_width: float = 20.0
@export var side_hill_height: float = 20.0

@export_group("Limites de Árvores, Arbustos e Rochas")
@export var trees_per_chunk: int = 18
@export var bushes_per_chunk: int = 16
@export var rocks_per_chunk: int = 4
@export var min_prop_slope_y: float = 0.72
@export var corridor_obstacle_chance: float = 0.20

var _noise: FastNoiseLite
var _terrain_material: StandardMaterial3D
var _chunks: Array[TerrainChunk] = []
var _active_center_index: int = 999999


func _enter_tree() -> void:
	if not lite_mode:
		return

	var tp := get_node_or_null("TreePool") as ObjectPool
	if tp:
		tp.pool_size = mini(tp.pool_size, 42)
	var bp := get_node_or_null("BushPool") as ObjectPool
	if bp:
		bp.pool_size = mini(bp.pool_size, 36)
	var rp := get_node_or_null("RockPool") as ObjectPool
	if rp:
		rp.pool_size = mini(rp.pool_size, 14)


func _ready() -> void:
	if not follow_target and get_parent():
		follow_target = get_parent().get_node_or_null("PlayerRig")

	if lite_mode:
		_apply_lite_mode_overrides()
	else:
		DestructibleTree.set_lite_mode(false)
	
	_setup_noise()
	_setup_terrain_material()
	_create_chunk_pool()
	_update_chunks(true)


func _apply_lite_mode_overrides() -> void:
	chunks_ahead = mini(chunks_ahead, 3)
	subdiv_x = mini(subdiv_x, 16)
	subdiv_z = mini(subdiv_z, 6)
	trees_per_chunk = mini(trees_per_chunk, 7)
	bushes_per_chunk = mini(bushes_per_chunk, 6)
	rocks_per_chunk = mini(rocks_per_chunk, 2)
	DestructibleTree.set_lite_mode(true)

	var parent := get_parent()
	if parent:
		var sun := parent.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		if sun:
			sun.shadow_enabled = false

		var world_env := parent.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if world_env and world_env.environment:
			var env := world_env.environment.duplicate() as Environment
			env.glow_enabled = false
			env.fog_depth_begin = 75.0
			env.fog_depth_end = 145.0
			world_env.environment = env

	if follow_target:
		var cam := follow_target.get_node_or_null("Camera3D") as Camera3D
		if cam:
			cam.far = 152.0
		var engine_light := follow_target.get_node_or_null("PlayerBody/ShipMesh/Thruster/EngineLight") as Node3D
		if engine_light:
			engine_light.visible = false
		var particles := follow_target.get_node_or_null("PlayerBody/ShipMesh/Thruster/ThrusterParticles") as GPUParticles3D
		if particles:
			particles.amount = 12


func _process(_delta: float) -> void:
	_update_chunks(false)


func get_height_at(world_x: float, world_z: float) -> float:
	var n := _noise.get_noise_2d(world_x, world_z)
	var abs_x := absf(world_x)

	# Mantém o corredor central mais suave para a navegação da nave e eleva encostas laterais
	var side_t := clampf((abs_x - corridor_half_width) / 45.0, 0.0, 1.0)
	var corridor_relief := n * (base_amplitude * 0.38)
	var hills_relief := ((n + 1.0) * 0.5) * side_hill_height * (side_t * side_t)

	return corridor_relief + hills_relief


func get_slope_y_at(world_x: float, world_z: float) -> float:
	var eps := 1.25
	var h_l := get_height_at(world_x - eps, world_z)
	var h_r := get_height_at(world_x + eps, world_z)
	var h_d := get_height_at(world_x, world_z + eps)
	var h_u := get_height_at(world_x, world_z - eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_u - h_d).normalized().y


func _setup_noise() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = terrain_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = noise_frequency
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 3
	_noise.fractal_gain = 0.45


func _setup_terrain_material() -> void:
	var grass_noise := FastNoiseLite.new()
	grass_noise.seed = terrain_seed + 101
	grass_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grass_noise.frequency = 0.085
	grass_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	grass_noise.fractal_octaves = 3
	grass_noise.fractal_lacunarity = 2.2
	grass_noise.fractal_gain = 0.55

	var detail_gradient := Gradient.new()
	detail_gradient.set_color(0, Color(0.72, 0.78, 0.68))
	detail_gradient.set_color(1, Color(1.0, 1.0, 0.94))

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 256
	albedo_tex.height = 256
	albedo_tex.seamless = true
	albedo_tex.noise = grass_noise
	albedo_tex.color_ramp = detail_gradient

	_terrain_material = StandardMaterial3D.new()
	_terrain_material.vertex_color_use_as_albedo = true
	_terrain_material.albedo_texture = albedo_tex
	if not lite_mode:
		var normal_tex := NoiseTexture2D.new()
		normal_tex.width = 256
		normal_tex.height = 256
		normal_tex.seamless = true
		normal_tex.as_normal_map = true
		normal_tex.bump_strength = 3.5
		normal_tex.noise = grass_noise
		_terrain_material.normal_enabled = true
		_terrain_material.normal_texture = normal_tex
		_terrain_material.normal_scale = 0.45
	_terrain_material.roughness = 0.92


func _create_chunk_pool() -> void:
	var total_chunks := chunks_ahead + chunks_behind + 1
	for i in range(total_chunks):
		var chunk := TerrainChunk.new()
		chunk.name = "TerrainChunk_%d" % i
		add_child(chunk)
		_chunks.append(chunk)


func _update_chunks(force_rebuild: bool) -> void:
	var target_z := follow_target.global_position.z if follow_target else 0.0
	var center_index := int(floor(-target_z / chunk_length))

	if not force_rebuild and center_index == _active_center_index:
		return

	_active_center_index = center_index
	var min_idx := center_index - chunks_behind
	var max_idx := center_index + chunks_ahead

	var needed_indices: Dictionary = {}
	for idx in range(min_idx, max_idx + 1):
		needed_indices[idx] = true

	var reusable_chunks: Array[TerrainChunk] = []
	for chunk in _chunks:
		if not force_rebuild and needed_indices.has(chunk.chunk_index):
			needed_indices.erase(chunk.chunk_index)
		else:
			chunk.clear_props(tree_pool, rock_pool, bush_pool)
			reusable_chunks.append(chunk)

	var remaining_keys := needed_indices.keys()
	for i in range(mini(reusable_chunks.size(), remaining_keys.size())):
		var chunk := reusable_chunks[i]
		var idx_to_build: int = remaining_keys[i]
		_build_and_populate_chunk(chunk, idx_to_build)


func _build_and_populate_chunk(chunk: TerrainChunk, index: int) -> void:
	chunk.build_chunk(
		index,
		chunk_width,
		chunk_length,
		subdiv_x,
		subdiv_z,
		get_height_at,
		_terrain_material
	)
	_populate_chunk_props(chunk, index)


func _populate_chunk_props(chunk: TerrainChunk, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(terrain_seed, index))

	var start_z := -float(index) * chunk_length
	var half_x := (chunk_width * 0.5) - 6.0

	_spawn_prop_batch(rng, tree_pool, trees_per_chunk, start_z, half_x, min_prop_slope_y, -0.15, chunk.register_tree)
	_spawn_prop_batch(rng, bush_pool, bushes_per_chunk, start_z, half_x, min_prop_slope_y, -0.10, chunk.register_bush)
	_spawn_prop_batch(rng, rock_pool, rocks_per_chunk, start_z, half_x, 0.60, -0.25, chunk.register_rock)


func _spawn_prop_batch(
	rng: RandomNumberGenerator,
	pool: ObjectPool,
	target_count: int,
	start_z: float,
	half_x: float,
	min_slope_y: float,
	y_offset: float,
	register_fn: Callable
) -> void:
	if not pool or target_count <= 0:
		return

	var spawned := 0
	var attempts := 0
	var max_attempts := target_count * 3
	while spawned < target_count and attempts < max_attempts:
		attempts += 1
		var wx := _pick_prop_x(rng, half_x)
		var wz := start_z - rng.randf_range(2.0, chunk_length - 2.0)
		if get_slope_y_at(wx, wz) < min_slope_y:
			continue

		var prop := pool.get_from_pool()
		if not prop:
			break
		prop.global_position = Vector3(wx, get_height_at(wx, wz) + y_offset, wz)
		register_fn.call(prop)
		spawned += 1


func _pick_prop_x(rng: RandomNumberGenerator, half_x: float) -> float:
	if rng.randf() < corridor_obstacle_chance:
		return rng.randf_range(-corridor_half_width, corridor_half_width)

	var side := -1.0 if rng.randf() < 0.5 else 1.0
	return side * rng.randf_range(corridor_half_width + 2.0, half_x)
