extends CanvasLayer
## HUD (vida, munição, pontos, objetivo) + telas de vitória e derrota.
## Basta instanciar hud.tscn na cena principal. As ligações com a nave e o
## spawner são feitas aqui (sem precisar mexer nos scripts da Pessoa 1 e 2).

# Opcionais: se ficarem vazios, o HUD procura sozinho.
@export var spawner: EnemySpawner
@export var player: Node3D

var _player: Node
var _health_label: Label
var _health_bar: ProgressBar
var _health_fill: StyleBoxFlat
var _roll_box: Control
var _roll_bar: ProgressBar
var _roll_fill: StyleBoxFlat
var _ammo_box: Control
var _ammo_bar: ProgressBar
var _score_label: Label
var _objective_label: Label
var _flash: ColorRect
var _end_panel: Control
var _end_title: Label
var _end_stats: Label
var _restart_button: Button
var _last_health: int = -1


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS # continua ativo na tela de fim (jogo pausado)
	_build_hud()
	_build_end_screen()

	Game.health_changed.connect(_on_health_changed)
	Game.score_changed.connect(_on_score_changed)
	Game.kills_changed.connect(_on_kills_changed)
	Game.game_won.connect(_show_end.bind(true))
	Game.game_lost.connect(_show_end.bind(false))
	Game.emit_all()

	# Espera todos os nós da cena principal ficarem prontos antes de procurar.
	_connect_gameplay.call_deferred()


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if _roll_box.visible and _player.has_method("get_barrel_roll_charge"):
		var charge: float = _player.get_barrel_roll_charge()
		_roll_bar.value = charge
		_roll_fill.bg_color = Color(0.22, 0.74, 1.0) if charge >= 1.0 else Color(0.16, 0.45, 0.82)
	if _ammo_box.visible:
		_ammo_bar.value = _player.get("current_ammo")


# --- Ligação com o resto do jogo ---

func _connect_gameplay() -> void:
	_player = player if player else get_tree().get_first_node_in_group("player")
	if _player:
		if _player.has_signal("took_damage"):
			_player.connect("took_damage", Game.take_damage)
		else:
			push_warning("HUD: a nave não tem o sinal took_damage.")
		if _player.has_method("get_barrel_roll_charge"):
			_roll_box.show()
		if "current_ammo" in _player and "max_ammo" in _player:
			_ammo_bar.max_value = _player.get("max_ammo")
			_ammo_box.show()
	else:
		push_warning("HUD: nave não encontrada (grupo 'player').")

	var sp := spawner if spawner else _find_spawner()
	if sp:
		sp.score_changed.connect(Game.add_kill)
	else:
		push_warning("HUD: EnemySpawner não encontrado. Atribua o campo 'spawner'.")


func _find_spawner() -> EnemySpawner:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for node in scene.find_children("*", "Node3D", true, false):
		if node is EnemySpawner:
			return node
	return null


# --- Construção da interface ---

func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Flash vermelho ao tomar dano
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 0, 0, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# Vida e munição (canto superior esquerdo)
	var left := VBoxContainer.new()
	left.position = Vector2(24, 20)
	left.add_theme_constant_override("separation", 6)
	root.add_child(left)

	_health_label = UIKit.make_label("VIDA", 22)
	left.add_child(_health_label)
	_health_fill = StyleBoxFlat.new()
	_health_bar = _make_bar(_health_fill)
	left.add_child(_health_bar)

	_roll_box = VBoxContainer.new()
	_roll_box.add_theme_constant_override("separation", 3)
	_roll_box.hide()
	left.add_child(_roll_box)
	_roll_box.add_child(UIKit.make_label("BARREL ROLL [Q/E]", 15, Color(0.65, 0.88, 1.0)))
	_roll_fill = StyleBoxFlat.new()
	_roll_fill.bg_color = Color(0.22, 0.74, 1.0)
	_roll_bar = _make_bar(_roll_fill)
	_roll_bar.max_value = 1.0
	_roll_bar.step = 0.001
	_roll_bar.value = 1.0
	_roll_bar.custom_minimum_size = Vector2(300, 12)
	_roll_box.add_child(_roll_bar)

	_ammo_box = VBoxContainer.new()
	_ammo_box.hide()
	left.add_child(_ammo_box)
	_ammo_box.add_child(UIKit.make_label("MUNIÇÃO", 18, Color(0.7, 0.85, 1.0)))
	var ammo_fill := StyleBoxFlat.new()
	ammo_fill.bg_color = Color(0.3, 0.7, 1.0)
	_ammo_bar = _make_bar(ammo_fill)
	_ammo_bar.custom_minimum_size = Vector2(300, 14)
	_ammo_box.add_child(_ammo_bar)

	# Pontos (canto superior direito)
	_score_label = UIKit.make_label("PONTOS: 0", 32)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_score_label)
	_place(_score_label, Control.PRESET_TOP_RIGHT, -324, 20, -24, 64)

	# Objetivo (topo, centralizado)
	_objective_label = UIKit.make_label("", 26, Color(1.0, 0.9, 0.4))
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_objective_label)
	_place(_objective_label, Control.PRESET_CENTER_TOP, -300, 20, 300, 60)


func _build_end_screen() -> void:
	_end_panel = Control.new()
	_end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_panel.hide()
	add_child(_end_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.7)
	_end_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_panel.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	_end_title = UIKit.make_label("", 80)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_end_title)

	_end_stats = UIKit.make_label("", 30)
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_end_stats)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	box.add_child(spacer)

	_restart_button = UIKit.make_button("Jogar de novo", Game.start_game)
	box.add_child(_restart_button)
	box.add_child(UIKit.make_button("Menu principal", Game.go_to_menu))


func _make_bar(fill: StyleBoxFlat) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(300, 26)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(4)
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


# --- Reações aos eventos do jogo ---

func _on_health_changed(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "VIDA  %d / %d" % [current, maximum]

	var ratio := float(current) / float(maximum)
	if ratio > 0.5:
		_health_fill.bg_color = Color(0.25, 0.9, 0.35)
	elif ratio > 0.25:
		_health_fill.bg_color = Color(1.0, 0.8, 0.2)
	else:
		_health_fill.bg_color = Color(0.95, 0.2, 0.2)

	if _last_health >= 0 and current < _last_health:
		_flash.color.a = 0.35
		create_tween().tween_property(_flash, "color:a", 0.0, 0.3)
	_last_health = current


func _on_score_changed(total: int) -> void:
	_score_label.text = "PONTOS: %d" % total


func _on_kills_changed(kills: int, target: int) -> void:
	_objective_label.text = "OBJETIVO: derrote %d inimigos  (%d / %d)" % [target, kills, target]


func _show_end(won: bool) -> void:
	_end_title.text = "VITÓRIA!" if won else "DERROTA"
	_end_title.add_theme_color_override(
		"font_color", Color(0.4, 1.0, 0.5) if won else Color(1.0, 0.35, 0.35))
	_end_stats.text = "Pontos: %d\nInimigos derrotados: %d / %d" % [
		Game.score, Game.kills, Game.TARGET_KILLS]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_end_panel.show()
	_restart_button.grab_focus()
