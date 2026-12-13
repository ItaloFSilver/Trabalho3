extends Control
## Tela inicial: Jogar / Créditos / Sair. A interface é montada por código.

const GAME_TITLE := "STAR FOX"
const SUBTITLE := "Derrote os inimigos e sobreviva!"

# Mantenha igual ao CREDITS.md. Preencha os nomes e os assets que o grupo usar.
const CREDITS_TEXT := """Projeto de jogo 3D em Godot 4 (trabalho em grupo)

Pessoa 1 - Nave e câmera: [nome]
Pessoa 2 - Inimigos e colisão: [nome]
Pessoa 3 - Tela inicial, HUD, objetivo e áudio: [nome]
Pessoa 4 - Cenário, integração e build: [nome]

Engine: Godot Engine (licença MIT) - godotengine.org

Sons (tiro, explosão, dano, clique): gerados por código com
tools/gen_sounds.py, criados pelo grupo (livres para uso).

Modelos, texturas e outros assets: [adicionar autor, fonte e licença]"""

var _menu_box: Control
var _credits_box: Control
var _play_button: Button
var _back_button: Button


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resized.connect(queue_redraw)
	_build_menu()
	_build_credits()
	_show_menu()


# Fundo escuro com estrelas fixas (sempre as mesmas, por causa da seed).
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.09))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 120:
		var pos := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var brightness := rng.randf_range(0.3, 1.0)
		var radius := rng.randf_range(0.8, 2.0)
		draw_circle(pos, radius, Color(brightness, brightness, 1.0, brightness))


func _build_menu() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_menu_box = center

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	var title := UIKit.make_label(GAME_TITLE, 96, Color(1.0, 0.85, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var subtitle := UIKit.make_label(SUBTITLE, 24, Color(0.8, 0.9, 1.0))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	box.add_child(spacer)

	_play_button = UIKit.make_button("Jogar", Game.start_game)
	box.add_child(_play_button)
	box.add_child(UIKit.make_button("Créditos", _show_credits))
	box.add_child(UIKit.make_button("Sair", get_tree().quit))


func _build_credits() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_credits_box = center

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)

	var title := UIKit.make_label("CRÉDITOS", 56, Color(1.0, 0.85, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var text := UIKit.make_label(CREDITS_TEXT, 22)
	text.custom_minimum_size = Vector2(760, 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)

	_back_button = UIKit.make_button("Voltar", _show_menu)
	box.add_child(_back_button)


func _show_menu() -> void:
	_credits_box.hide()
	_menu_box.show()
	_play_button.grab_focus()


func _show_credits() -> void:
	_menu_box.hide()
	_credits_box.show()
	_back_button.grab_focus()
