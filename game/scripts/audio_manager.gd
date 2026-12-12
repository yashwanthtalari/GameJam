extends Node

## Centralized audio: SFX, music (crossfade/state), ambience, and volume/mute controls.

var muted := false
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}

# music
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _inactive_music: AudioStreamPlayer
var _music_tracks: Dictionary = {}
var _current_music_name := ""
var _music_tween: Tween

# ambience
var _ambience: AudioStreamPlayer
var _ambience_tracks: Dictionary = {}

const SOUND_PATHS := {
	"click": "res://assets/audio/ui/click_002.ogg",
	"select": "res://assets/audio/ui/select_002.ogg",
	"open": "res://assets/audio/ui/open_002.ogg",
	"close": "res://assets/audio/ui/close_002.ogg",
	"tick": "res://assets/audio/ui/tick_001.ogg",
	"skill_up": "res://assets/audio/ui/maximize_006.ogg",
	"money": "res://assets/audio/ui/confirmation_004.ogg",
	"trust": "res://assets/audio/ui/confirmation_002.ogg",
	"sleep": "res://assets/audio/ui/minimize_006.ogg",
	"error": "res://assets/audio/ui/error_004.ogg",
	"level_complete": "res://assets/audio/ui/bong_001.ogg",
	"footstep": "res://assets/audio/ui/tick_002.ogg",
	"dialogue": "res://assets/audio/ui/click_004.ogg",
	"objective": "res://assets/audio/ui/confirmation_003.ogg",
	"type": "res://assets/audio/ui/tick_004.ogg",
	"ui_nav": "res://assets/audio/ui/rollover2.ogg",
}

const MUSIC_PATHS := {
	"menu": "res://assets/audio/music/menu.wav",
	"apartment": "res://assets/audio/music/apartment.wav",
	"learning": "res://assets/audio/music/learning.wav",
	"neighbourhood": "res://assets/audio/music/neighbourhood.wav",
	"dialogue": "res://assets/audio/music/dialogue.wav",
	"prototype": "res://assets/audio/music/prototype.wav",
	"victory": "res://assets/audio/music/victory.wav",
	"ending": "res://assets/audio/music/ending.wav",
	"downtown": "res://assets/audio/music/neighbourhood.wav",
}

const AMBIENCE_PATHS := {
	"apartment": "res://assets/audio/ambience/apartment.wav",
	"cafe": "res://assets/audio/ambience/cafe.wav",
	"downtown": "res://assets/audio/ambience/downtown.wav",
	"neighbourhood": "res://assets/audio/ambience/neighbourhood.wav",
	"rooftop": "res://assets/audio/ambience/downtown.wav",
}

var _current_ambience_name := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_load_streams()
	_setup_players()
	play_music("menu")

func _exit_tree() -> void:
	# Release shared audio resources and active playbacks before shutdown.
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null
	for player in _sfx_players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_music_a):
		_music_a.stop()
		_music_a.stream = null
	if is_instance_valid(_music_b):
		_music_b.stop()
		_music_b.stream = null
	if is_instance_valid(_ambience):
		_ambience.stop()
		_ambience.stream = null
	_sfx_players.clear()
	_streams.clear()
	_music_tracks.clear()
	_ambience_tracks.clear()
	_active_music = null
	_inactive_music = null
	_current_music_name = ""

func _ensure_buses() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_ensure_bus("Ambience")

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus(AudioServer.bus_count)
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")

func _load_streams() -> void:
	for key in SOUND_PATHS:
		var path: String = SOUND_PATHS[key]
		if ResourceLoader.exists(path):
			_streams[key] = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	for key in MUSIC_PATHS:
		var path: String = MUSIC_PATHS[key]
		if ResourceLoader.exists(path):
			var st = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
			# Ensure looping for WAV music
			if st is AudioStreamWAV:
				st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				st.loop_end = int(st.mix_rate * st.get_length())
			_music_tracks[key] = st
	for key in AMBIENCE_PATHS:
		var path: String = AMBIENCE_PATHS[key]
		if ResourceLoader.exists(path):
			var st = load(path)
			if st is AudioStreamWAV:
				st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				st.loop_end = int(st.mix_rate * st.get_length())
			_ambience_tracks[key] = st

func _setup_players() -> void:
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	_music_a.volume_db = -10.0
	add_child(_music_a)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	_music_b.volume_db = -40.0
	add_child(_music_b)
	_active_music = _music_a
	_inactive_music = _music_b
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Ambience"
	_ambience.volume_db = -18.0
	add_child(_ambience)

func play(sound_name: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if muted:
		return
	if not _streams.has(sound_name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.volume_db = volume_db
			p.pitch_scale = pitch_scale
			p.play()
			return
	# fallback: reuse first
	_sfx_players[0].stream = _streams[sound_name]
	_sfx_players[0].volume_db = volume_db
	_sfx_players[0].pitch_scale = pitch_scale
	_sfx_players[0].play()

func play_music(track_name: String, fade_sec: float = 1.2) -> void:
	if track_name == _current_music_name:
		return
	if not _music_tracks.has(track_name):
		return
	var stream = _music_tracks[track_name]
	_current_music_name = track_name
	# swap
	var old := _active_music
	var neu := _inactive_music
	neu.stream = stream
	neu.volume_db = -40.0
	neu.play()
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	_music_tween.tween_property(neu, "volume_db", -12.0, fade_sec)
	_music_tween.tween_property(old, "volume_db", -40.0, fade_sec)
	_music_tween.set_parallel(false)
	_music_tween.tween_callback(func():
		if old.playing:
			old.stop()
	)
	_active_music = neu
	_inactive_music = old

func stop_music(fade_sec: float = 0.8) -> void:
	_current_music_name = ""
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	_music_tween.tween_property(_music_a, "volume_db", -40.0, fade_sec)
	_music_tween.tween_property(_music_b, "volume_db", -40.0, fade_sec)

func play_ambience(amb_name: String, volume_db: float = -18.0) -> void:
	if amb_name == _current_ambience_name:
		return
	if not _ambience_tracks.has(amb_name):
		return
	_current_ambience_name = amb_name
	_ambience.stream = _ambience_tracks[amb_name]
	_ambience.volume_db = volume_db
	_ambience.play()

func stop_ambience() -> void:
	_current_ambience_name = ""
	if _ambience and _ambience.playing:
		_ambience.stop()

func toggle_mute() -> bool:
	muted = !muted
	var master := AudioServer.get_bus_index("Master")
	if master != -1:
		AudioServer.set_bus_mute(master, muted)
	return muted

func is_muted() -> bool:
	return muted

func set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clamp(linear, 0.001, 1.0)))

func get_bus_volume(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return 1.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))
