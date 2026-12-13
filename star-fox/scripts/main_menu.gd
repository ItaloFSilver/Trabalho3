extends Control
## Tela inicial: Jogar / Créditos / Sair. A interface é montada por código.

const GAME_TITLE := "STAR BATTLE"
const SUBTITLE := "Derrote os inimigos e sobreviva!"

# Mantenha igual ao CREDITS.md. Preencha os nomes e os assets que o grupo usar.
const CREDITS_TEXT := """Projeto de jogo 3D em Godot 4 (trabalho em grupo)

Pessoa 1 - Nave e câmera: Arthur
Pessoa 2 - Inimigos e colisão: Ítalo
Pessoa 3 - Tela inicial, HUD, objetivo e áudio: Nina
Pessoa 4 - Cenário, integração e build: Gustavo Bersan

Engine: Godot Engine (licença MIT) - godotengine.org
Sons (tiro, explosão, dano, clique): gerados com tools/gen_sounds.py pelo grupo (uso livre).
Modelos 3D e texturas: Quaternius (patreon.com/quaternius) - Licença CC0 1.0 Universal."""

var _menu_box: Control
var _credits_box: Control
var _play_button: Button
var _back_button: Button


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_background()
	_build_menu()
	_build_credits()
	_show_menu()


# Fundo escuro com estrelas fixas (sempre as mesmas, por causa da seed).
func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var area := get_viewport_rect().size
	for i in 120:
		var star := ColorRect.new()
		var s := rng.randf_range(1.5, 3.0)
		var b := rng.randf_range(0.3, 1.0)
		star.color = Color(b, b, 1.0, b)
		star.size = Vector2(s, s)
		star.position = Vector2(rng.randf() * area.x, rng.randf() * area.y)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(star)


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
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := UIKit.make_label("CRÉDITOS", 44, Color(1.0, 0.85, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(820, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var text := UIKit.make_label(CREDITS_TEXT, 19)
	text.custom_minimum_size = Vector2(800, 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(text)

	_back_button = UIKit.make_button("Voltar", _show_menu, 24)
	_back_button.custom_minimum_size = Vector2(260, 50)
	_back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_back_button)


func _show_menu() -> void:
	_credits_box.hide()
	_menu_box.show()
	_play_button.grab_focus()


func _show_credits() -> void:
	_menu_box.hide()
	_credits_box.show()
	_back_button.grab_focus()
