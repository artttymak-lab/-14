extends Node

@export var music_bus: String = "Master"
@export var sfx_bus: String = "Master"

@export var sfx_paths: Dictionary = {
	"player_step": "res://audio/steps2.mp3",
	"snowball_hit": "res://audio/gg_punch.mp3",
	"mouse_attack": "res://audio/mouse_punch.mp3"
}

@export var music_paths: Dictionary = {
	"menu_music": "res://audio/start_music.mp3",
	"game_music": "res://audio/game_music.mp3",
	"boss_music": "res://audio/boss_music.mp3",
	"victory_music": "res://audio/victory_music.mp3",
	"defeat_music": "res://audio/defeat_music.mp3"
}

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _current_music_name: String = ""
var _stream_cache: Dictionary = {}


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = music_bus
	add_child(_music_player)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = sfx_bus
		add_child(p)
		_sfx_players.append(p)


func connect_buttons(_root: Node = null) -> void:
	pass


func play_music(music_name: String = "") -> void:
	if music_name.is_empty():
		return
	if music_name == _current_music_name and _music_player.playing:
		return

	_current_music_name = music_name
	var stream := _get_stream(music_name, music_paths)
	if stream == null:
		_music_player.stop()
		return

	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true

	_music_player.stream = stream
	_music_player.play()


func stop_music() -> void:
	_current_music_name = ""
	if _music_player != null:
		_music_player.stop()


func play_sfx(
	sfx_name: String = "",
	volume_db: float = 0.0,
	pitch_min: float = 1.0,
	pitch_max: float = 1.0
) -> void:
	if sfx_name.is_empty():
		return

	var stream := _get_stream(sfx_name, sfx_paths)
	if stream == null:
		return

	var player := _get_free_sfx_player()
	if player == null:
		return

	var low := minf(pitch_min, pitch_max)
	var high := maxf(pitch_min, pitch_max)
	if low < 0.35 and high < 0.35:
		low = 0.95
		high = 1.05

	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(low, high)
	player.play()


func _get_free_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_players:
		if not p.playing:
			return p
	return _sfx_players[0] if not _sfx_players.is_empty() else null


func _get_stream(sound_name: String, table: Dictionary) -> AudioStream:
	if _stream_cache.has(sound_name):
		return _stream_cache[sound_name] as AudioStream

	var path := str(table.get(sound_name, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null

	var loaded := load(path)
	if loaded is AudioStream:
		_stream_cache[sound_name] = loaded
		return loaded as AudioStream

	return null
