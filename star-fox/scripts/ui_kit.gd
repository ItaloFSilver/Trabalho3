class_name UIKit
extends RefCounted
## Pequenas funções para criar Labels/Botões com o mesmo visual (e som de clique).


static func make_label(text: String, font_size: int = 24, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(2, int(font_size * 0.125)))
	return label


static func _play_click() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var sfx := tree.root.get_node_or_null("Sfx")
	if sfx:
		sfx.play("click")


static func make_button(text: String, on_pressed: Callable, font_size: int = 28) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 60)
	button.add_theme_font_size_override("font_size", font_size)
	var handler := func() -> void:
		_play_click()
		on_pressed.call()
	button.pressed.connect(handler)
	return button
