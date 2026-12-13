extends Node
## Autoload "Game": estado da partida (vida, pontos, objetivo) e troca de cenas.
## Registrar em Projeto > Configurações do Projeto > Globais (Autoload) com o nome "Game".

signal health_changed(current: int, maximum: int)
signal score_changed(total: int)
signal kills_changed(kills: int, target: int)
signal game_won
signal game_lost

# AJUSTAR: caminhos das cenas (a cena principal é montada pela Pessoa 4).
const MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

# Regras da partida (mexa aqui para balancear).
const MAX_HEALTH := 100
const TARGET_KILLS := 10

var health: int = MAX_HEALTH
var score: int = 0
var kills: int = 0
var finished: bool = false


func _ready() -> void:
	# Precisa continuar funcionando com o jogo pausado (telas de vitória/derrota).
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset()


func reset() -> void:
	health = MAX_HEALTH
	score = 0
	kills = 0
	finished = false
	emit_all()


# Reenvia todos os valores atuais (o HUD chama isso ao nascer).
func emit_all() -> void:
	health_changed.emit(health, MAX_HEALTH)
	score_changed.emit(score)
	kills_changed.emit(kills, TARGET_KILLS)


# --- Fluxo de cenas ---

func start_game() -> void:
	reset()
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


func go_to_menu() -> void:
	reset()
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


# --- Eventos do jogo ---

# Ligado em player.took_damage (feito pelo HUD).
func take_damage(amount: int) -> void:
	if finished:
		return
	health = maxi(health - amount, 0)
	Sfx.play("damage")
	health_changed.emit(health, MAX_HEALTH)
	if health == 0:
		_finish(false)


# Ligado em spawner.score_changed(total_score): um sinal = um inimigo morto.
func add_kill(total_score: int) -> void:
	if finished:
		return
	kills += 1
	score = total_score
	Sfx.play("explosion")
	score_changed.emit(score)
	kills_changed.emit(kills, TARGET_KILLS)
	if kills >= TARGET_KILLS:
		_finish(true)


func _finish(won: bool) -> void:
	finished = true
	get_tree().paused = true
	if won:
		game_won.emit()
	else:
		game_lost.emit()
