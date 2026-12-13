class_name AimInput
extends RefCounted
## Fonte única da posição da mira na tela.
## No PC usa o mouse; no celular os controles de toque ativam a mira virtual.

static var use_virtual: bool = false
static var virtual_pos: Vector2 = Vector2.ZERO


static func get_screen_pos(viewport: Viewport) -> Vector2:
	if use_virtual:
		return virtual_pos
	return viewport.get_mouse_position()
