extends Control

@export var player: Node3D # Arraste o PlayerBody aqui no Inspector
@export var normal_color: Color = Color(0.2, 1.0, 0.4, 0.9) # Verde
@export var locked_color: Color = Color(1.0, 0.2, 0.2, 1.0) # Vermelho
@export var radius: float = 16.0
@export var thickness: float = 2.5

var _current_color: Color = normal_color
var _is_locked: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	
	var target_player := player
	if target_player and not target_player.has_signal("target_locked"):
		target_player = target_player.find_child("PlayerBody", true, false)
	
	# Fallback caso o campo fique vazio: busca pelo grupo "player"
	if not target_player:
		target_player = get_tree().get_first_node_in_group("player")
		
	if target_player and target_player.has_signal("target_locked"):
		target_player.target_locked.connect(_on_target_locked)

	Game.game_won.connect(hide)
	Game.game_lost.connect(hide)


func _notification(what: int) -> void:
	if AimInput.use_virtual:
		return
	# Garante que o cursor volte ao normal se o mouse sair da aba/janela do jogo
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hide()
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		if not is_inside_tree() or Game.finished or get_tree().paused:
			return
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		show()


func _process(delta: float) -> void:
	global_position = AimInput.get_screen_pos(get_viewport())
	
	var target_col := locked_color if _is_locked else normal_color
	_current_color = _current_color.lerp(target_col, 15.0 * delta)
	
	if _is_locked:
		rotation += 4.5 * delta
	else:
		rotation = lerp_angle(rotation, 0.0, 12.0 * delta)
		
	queue_redraw()


func _on_target_locked(locked: bool) -> void:
	_is_locked = locked


func _draw() -> void:
	var gap := radius * 0.45
	
	# Quatro traços da mira
	draw_line(Vector2(-radius, 0), Vector2(-gap, 0), _current_color, thickness)
	draw_line(Vector2(gap, 0), Vector2(radius, 0), _current_color, thickness)
	draw_line(Vector2(0, -radius), Vector2(0, -gap), _current_color, thickness)
	draw_line(Vector2(0, gap), Vector2(0, radius), _current_color, thickness)
	
	# Cantos externos estilo Star Fox quando trava no alvo
	if _is_locked:
		draw_arc(Vector2.ZERO, radius * 1.25, 0, TAU, 24, _current_color, 1.5)
	
	# Ponto central
	draw_circle(Vector2.ZERO, 2.0, _current_color)
