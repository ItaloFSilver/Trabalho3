extends CanvasLayer
## Controles de toque para Android:
## - Analógico flutuante (metade esquerda da tela): movimenta a nave.
## - Botão de tiro (direita): segurar atira; arrastar move a mira.
## - Botão de barrel roll (direita): mostra a recarga em volta do botão.
## Só aparece em dispositivos com tela de toque (ou com force_visible ligado).

@export var force_visible: bool = false
@export var stick_radius: float = 90.0
@export var knob_radius: float = 38.0
@export var roll_radius: float = 50.0
## Até onde a mira vai a partir do centro da tela (fração do tamanho da tela).
@export var aim_range: Vector2 = Vector2(0.42, 0.38)
@export var aim_follow_speed: float = 14.0
@export var aim_return_speed: float = 2.5
@export var dead_zone: float = 0.15

const MOVE_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]

var _canvas: Control
var _player: Node
var _active: bool = false
var _font: Font

var _move_finger: int = -1
var _move_center: Vector2 = Vector2.ZERO
var _move_vec: Vector2 = Vector2.ZERO

var _aim_finger: int = -1
var _aim_vec: Vector2 = Vector2.ZERO

var _roll_finger: int = -1

# Eventos de mouse removidos da ação "shoot" (o toque emula clique de mouse).
var _removed_shoot_events: Array[InputEvent] = []


func _ready() -> void:
	layer = 5
	_active = force_visible or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not _active:
		set_process(false)
		set_process_input(false)
		return

	_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)

	AimInput.use_virtual = true
	AimInput.virtual_pos = _screen_size() * 0.5
	_remove_mouse_from_shoot()

	Game.game_won.connect(_on_game_end)
	Game.game_lost.connect(_on_game_end)
	_find_player.call_deferred()


func _exit_tree() -> void:
	if not _active:
		return
	_release_all()
	AimInput.use_virtual = false
	for ev in _removed_shoot_events:
		InputMap.action_add_event("shoot", ev)
	_removed_shoot_events.clear()


func _find_player() -> void:
	_player = get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	var size := _screen_size()
	var center := size * 0.5
	if _aim_finger != -1:
		var target := center + _aim_vec * size * aim_range
		AimInput.virtual_pos = AimInput.virtual_pos.lerp(target, clampf(aim_follow_speed * delta, 0.0, 1.0))
	else:
		AimInput.virtual_pos = AimInput.virtual_pos.lerp(center, clampf(aim_return_speed * delta, 0.0, 1.0))
	_canvas.queue_redraw()


# --- Entrada de toque ---

func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_touch_down(event.index, event.position)
		else:
			_on_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_on_touch_drag(event.index, event.position)


func _on_touch_down(finger: int, pos: Vector2) -> void:
	var size := _screen_size()
	if _roll_finger == -1 and pos.distance_to(_roll_center(size)) <= roll_radius * 1.25:
		_roll_finger = finger
		Input.action_press("barrel_roll")
	elif _aim_finger == -1 and pos.distance_to(_fire_center(size)) <= stick_radius * 1.4:
		_aim_finger = finger
		Input.action_press("shoot")
		_update_aim(pos)
	elif _move_finger == -1 and pos.x < size.x * 0.5:
		_move_finger = finger
		_move_center = pos
		_move_vec = Vector2.ZERO
		_apply_move()


func _on_touch_drag(finger: int, pos: Vector2) -> void:
	if finger == _move_finger:
		_move_vec = ((pos - _move_center) / stick_radius).limit_length(1.0)
		_apply_move()
	elif finger == _aim_finger:
		_update_aim(pos)


func _on_touch_up(finger: int) -> void:
	if finger == _move_finger:
		_move_finger = -1
		_move_vec = Vector2.ZERO
		_apply_move()
	elif finger == _aim_finger:
		_aim_finger = -1
		_aim_vec = Vector2.ZERO
		Input.action_release("shoot")
	elif finger == _roll_finger:
		_roll_finger = -1
		Input.action_release("barrel_roll")


func _update_aim(pos: Vector2) -> void:
	_aim_vec = ((pos - _fire_center(_screen_size())) / stick_radius).limit_length(1.0)


func _apply_move() -> void:
	_set_axis("move_left", "move_right", _move_vec.x)
	# Na tela o Y cresce para baixo: arrastar para baixo = descer.
	_set_axis("move_up", "move_down", _move_vec.y)


func _set_axis(negative: String, positive: String, value: float) -> void:
	if value < -dead_zone:
		Input.action_press(negative, -value)
		Input.action_release(positive)
	elif value > dead_zone:
		Input.action_press(positive, value)
		Input.action_release(negative)
	else:
		Input.action_release(negative)
		Input.action_release(positive)


func _release_all() -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)
	Input.action_release("shoot")
	Input.action_release("barrel_roll")
	_move_finger = -1
	_aim_finger = -1
	_roll_finger = -1
	_move_vec = Vector2.ZERO
	_aim_vec = Vector2.ZERO


func _remove_mouse_from_shoot() -> void:
	if not InputMap.has_action("shoot"):
		return
	for ev in InputMap.action_get_events("shoot"):
		if ev is InputEventMouseButton:
			_removed_shoot_events.append(ev)
			InputMap.action_erase_event("shoot", ev)


func _on_game_end() -> void:
	_release_all()
	_canvas.hide()


# --- Layout ---

func _screen_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _move_rest_center(size: Vector2) -> Vector2:
	return Vector2(stick_radius + 70.0, size.y - stick_radius - 70.0)


func _fire_center(size: Vector2) -> Vector2:
	return Vector2(size.x - stick_radius - 80.0, size.y - stick_radius - 70.0)


func _roll_center(size: Vector2) -> Vector2:
	return _fire_center(size) + Vector2(-(stick_radius + roll_radius + 45.0), -(stick_radius * 0.55))


# --- Desenho ---

func _on_canvas_draw() -> void:
	var size := _screen_size()

	# Analógico de movimento
	var move_base := _move_center if _move_finger != -1 else _move_rest_center(size)
	var move_alpha := 0.35 if _move_finger != -1 else 0.2
	_canvas.draw_circle(move_base, stick_radius, Color(1, 1, 1, move_alpha * 0.4))
	_canvas.draw_arc(move_base, stick_radius, 0.0, TAU, 48, Color(1, 1, 1, move_alpha + 0.15), 3.0)
	_canvas.draw_circle(move_base + _move_vec * stick_radius, knob_radius, Color(1, 1, 1, move_alpha + 0.2))

	# Botão de tiro / mira
	var fire_c := _fire_center(size)
	var firing := _aim_finger != -1
	var fire_col := Color(1.0, 0.35, 0.3, 0.32 if firing else 0.16)
	_canvas.draw_circle(fire_c, stick_radius, fire_col)
	_canvas.draw_arc(fire_c, stick_radius, 0.0, TAU, 48, Color(1.0, 0.45, 0.4, 0.75 if firing else 0.45), 3.0)
	_canvas.draw_circle(fire_c + _aim_vec * stick_radius, knob_radius, Color(1.0, 0.4, 0.35, 0.7 if firing else 0.45))
	_draw_centered_text("FOGO", fire_c + _aim_vec * stick_radius, 18)

	# Botão de barrel roll com anel de recarga
	var roll_c := _roll_center(size)
	var charge := 1.0
	if is_instance_valid(_player) and _player.has_method("get_barrel_roll_charge"):
		charge = _player.get_barrel_roll_charge()
	var ready := charge >= 1.0
	var pressed := _roll_finger != -1
	_canvas.draw_circle(roll_c, roll_radius, Color(0.2, 0.6, 1.0, 0.35 if pressed else (0.22 if ready else 0.1)))
	_canvas.draw_arc(roll_c, roll_radius, 0.0, TAU, 48, Color(0.3, 0.7, 1.0, 0.25), 3.0)
	if charge > 0.0:
		_canvas.draw_arc(roll_c, roll_radius, -PI * 0.5, -PI * 0.5 + TAU * charge, 48,
			Color(0.35, 0.85, 1.0, 0.95 if ready else 0.55), 5.0)
	_draw_centered_text("ROLL", roll_c, 16, 1.0 if ready else 0.5)


func _draw_centered_text(text: String, center: Vector2, font_size: int, alpha: float = 1.0) -> void:
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := center + Vector2(-text_size.x * 0.5, text_size.y * 0.3)
	_canvas.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.6 * alpha))
	_canvas.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1, 1, 1, alpha))
