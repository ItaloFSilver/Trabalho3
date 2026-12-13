extends Camera3D

# Arraste o nó PlayerBody aqui no Inspector
@export var player: Node3D

# Posição inicial relativa ao PlayerRig (atrás e levemente acima da nave)
@export var initial_offset: Vector3 = Vector3(0.0, 2.5, 12.0)

# Quanto a câmera acompanha o movimento X/Y da nave (0.0 = fixa no centro, 1.0 = colada na nave)
# Em Star Fox, valores entre 0.4 e 0.6 dão a melhor sensação de profundidade
@export_range(0.0, 1.0) var follow_ratio: float = 0.5

# Suavidade do acompanhamento (quanto maior, mais rápida a resposta)
@export var smooth_speed: float = 6.0

# Distância à frente da nave para onde a câmera aponta
@export var look_ahead_distance: float = 30.0

func _ready() -> void:
	# Define a posição inicial exata assim que o jogo começa
	if player:
		position = Vector3(
			player.position.x * follow_ratio,
			(player.position.y * follow_ratio) + initial_offset.y,
			initial_offset.z
		)
		_look_at_target()
	else:
		position = initial_offset

func _physics_process(delta: float) -> void:
	if not player:
		return

	# 1. Calcula a posição desejada baseada no deslocamento do player
	var target_pos := Vector3(
		player.position.x * follow_ratio,
		(player.position.y * follow_ratio) + initial_offset.y,
		initial_offset.z
	)

	# 2. Move a câmera suavemente até o alvo (efeito elástico/lag)
	position = position.lerp(target_pos, smooth_speed * delta)

	# 3. Atualiza a rotação para olhar levemente na direção do player
	_look_at_target()

func _look_at_target() -> void:
	# Ponto à frente no espaço local do PlayerRig
	var local_look_point := Vector3(
		player.position.x * 0.7,
		player.position.y * 0.7,
		-look_ahead_distance
	)
	
	# Converte para coordenada global e aponta a câmera
	var global_look_point: Vector3 = get_parent().to_global(local_look_point)
	look_at(global_look_point, Vector3.UP)
