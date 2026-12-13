extends Node
## Autoload "Sfx": toca efeitos sonoros rápidos. Uso: Sfx.play("shoot")
## Registrar em Globais (Autoload) com o nome "Sfx".

const SOUNDS := {
	"shoot": "res://assets/audio/shoot.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"damage": "res://assets/audio/damage.wav",
	"click": "res://assets/audio/click.wav",
}
# Volume de cada som (dB) para equilibrar a mixagem.
const VOLUME_DB := {
	"shoot": -10.0,
	"explosion": -4.0,
	"damage": -3.0,
	"click": -8.0,
}
const VOICES := 12 # quantos sons podem tocar ao mesmo tempo

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	for key in SOUNDS:
		var path: String = SOUNDS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
		else:
			push_warning("Sfx: arquivo de som não encontrado: %s" % path)


func play(sound: String, pitch_variation: float = 0.06) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	var player := _get_player()
	player.stream = stream
	player.volume_db = VOLUME_DB.get(sound, 0.0)
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()


# Pega um player livre; se todos estiverem ocupados, reaproveita o mais antigo.
func _get_player() -> AudioStreamPlayer:
	for i in VOICES:
		var p := _players[(_next + i) % VOICES]
		if not p.playing:
			_next = (_next + i + 1) % VOICES
			return p
	var stolen := _players[_next]
	_next = (_next + 1) % VOICES
	return stolen
