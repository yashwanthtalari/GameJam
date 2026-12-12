extends Node

## Centralized audio: SFX, music (crossfade/state), ambience, and volume/mute controls.

var muted := false
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}

# Spoken voice lines via Piper neural TTS (offline, human-like VITS voices bundled in
# res://assets/voice). Each speaker maps to a voice model/speaker id + length scale so
# NPCs are recognisable by ear. Synthesis runs on a worker thread and results are
# cached in user://voice_cache/, so dialogue never freezes. If Piper is missing the
# game falls back to the OS text-to-speech engine, then to silent counting (headless).
var speak_count := 0
var last_spoken_speaker := ""
var last_spoken_text := ""
var _piper_exe := ""
var _piper_ready := false
var _os_tts_ready := false
var _os_tts_voice_id := ""
var _voice_player: AudioStreamPlayer
var _voice_token := 0
var _pending_task := -1
var _pending_path := ""
var _pending_token := -1

const VOICE_DIR := "res://assets/voice"
const VOICE_CACHE_DIR := "user://voice_cache"

## Cast: speaker -> {model, speaker (libritts id, -1 = single), speed (length_scale)}.
## Narrator = deep documentary lessac-high; Sam = warm ryan-high; the rest draw distinct
## readers from libritts-high's 904-speaker pool, with speed tweaks for age/energy.
const VOICE_CAST := {
	"Narrator": {"model": "en_US-lessac-high", "speaker": -1, "speed": 1.0},
	"Sam": {"model": "en_US-ryan-high", "speaker": -1, "speed": 1.0},
	"Maya": {"model": "en_US-libritts-high", "speaker": 100, "speed": 1.0},
	"Cafe Owner": {"model": "en_US-libritts-high", "speaker": 200, "speed": 1.12},
	"Cafe Barista": {"model": "en_US-libritts-high", "speaker": 300, "speed": 0.95},
	"Alex": {"model": "en_US-libritts-high", "speaker": 450, "speed": 0.95},
	"Leo": {"model": "en_US-libritts-high", "speaker": 600, "speed": 0.88},
	"Priya": {"model": "en_US-libritts-high", "speaker": 750, "speed": 1.0},
	"Elena": {"model": "en_US-libritts-high", "speaker": 150, "speed": 1.05},
	"Marcus": {"model": "en_US-libritts-high", "speaker": 250, "speed": 1.0},
	"Clara": {"model": "en_US-libritts-high", "speaker": 350, "speed": 0.95},
	"Devon": {"model": "en_US-libritts-high", "speaker": 500, "speed": 1.0},
	"Victor": {"model": "en_US-libritts-high", "speaker": 700, "speed": 1.08},
	"Nadia": {"model": "en_US-libritts-high", "speaker": 850, "speed": 0.92},
	"Arthur": {"model": "en_US-libritts-high", "speaker": 50, "speed": 1.12},
	"Your Laptop": {"model": "en_US-libritts-high", "speaker": 400, "speed": 0.8},
	"Your Bed": {"model": "en_US-libritts-high", "speaker": 800, "speed": 1.15},
}
const VOICE_DEFAULT := {"model": "en_US-libritts-high", "speaker": 0, "speed": 1.0}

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
	_setup_tts()
	play_music("menu")

## Locates the bundled Piper engine + voices and the OS TTS fallback once at boot.
## Headless runs enable NEITHER (tests still count lines) so suites stay silent & fast.
func _setup_tts() -> void:
	_piper_ready = false
	_os_tts_ready = false
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var exe_name := "piper.exe" if OS.has_feature("windows") else "piper"
	var exe_path := VOICE_DIR + "/tools/piper/" + exe_name
	if FileAccess.file_exists(exe_path):
		_piper_exe = ProjectSettings.globalize_path(exe_path)
		_voice_root_abs = ProjectSettings.globalize_path(VOICE_DIR)
		_piper_ready = FileAccess.file_exists(_model_path("en_US-lessac-high"))
	if not _piper_ready:
		# Exported builds: the PCK cannot execute binaries, so look for a real
		# assets/voice folder beside the executable (see assets/voice/README.md).
		var beside_root := OS.get_executable_path().get_base_dir() + "/assets/voice"
		var beside := beside_root + "/tools/piper/" + exe_name
		if FileAccess.file_exists(beside):
			_piper_exe = beside
			_voice_root_abs = beside_root
			_piper_ready = FileAccess.file_exists(beside_root + "/models/en_US-lessac-high.onnx")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_CACHE_DIR))
	if not _piper_ready and DisplayServer.has_method("tts_speak"):
		if DisplayServer.has_method("tts_get_voices"):
			var voices: Array = DisplayServer.tts_get_voices()
			if not voices.is_empty():
				_os_tts_voice_id = str((voices[0] as Dictionary).get("id", ""))
		_os_tts_ready = true

var _voice_root_abs := ""

func _model_path(model_id: String) -> String:
	if _voice_root_abs != "":
		return _voice_root_abs + "/models/" + model_id + ".onnx"
	return VOICE_DIR + "/models/" + model_id + ".onnx"

func _cast_for(speaker: String) -> Dictionary:
	return VOICE_CAST.get(speaker, VOICE_DEFAULT)

func _cache_path_for(speaker: String, plain: String) -> String:
	var cast: Dictionary = _cast_for(speaker)
	var key := "%s_%d_%s_%d" % [str(cast["model"]), int(cast["speaker"]), str(cast["speed"]), abs(plain.hash())]
	return VOICE_CACHE_DIR + "/" + key + ".wav"

func has_voice() -> bool:
	return (_piper_ready or _os_tts_ready) and not muted

func is_speaking() -> bool:
	if _voice_player and _voice_player.playing:
		return true
	if _pending_task >= 0:
		return true
	if _os_tts_ready and DisplayServer.has_method("tts_is_speaking"):
		return bool(DisplayServer.tts_is_speaking())
	return false

## Speaks one line in the speaker's voice (BBCode-stripped). Cached lines play
## instantly; new lines synthesize on a worker thread, then play when ready.
func speak_line(speaker: String, text: String) -> void:
	var plain := _strip_bbcode(text).strip_edges()
	if plain == "":
		return
	speak_count += 1
	last_spoken_speaker = speaker
	last_spoken_text = plain
	if muted or DisplayServer.get_name().to_lower().contains("headless"):
		return
	_voice_token += 1
	if _voice_player:
		_voice_player.stop()
	if _piper_ready:
		var path := _cache_path_for(speaker, plain)
		if FileAccess.file_exists(path):
			_play_cached(path)
		else:
			_start_synth(speaker, plain, path, _voice_token, true)
	elif _os_tts_ready:
		_os_speak(speaker, plain)

## Synthesizes a line into cache WITHOUT playing it (cinematic next-line pre-warm).
func prewarm_line(speaker: String, text: String) -> void:
	if not _piper_ready or muted:
		return
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var plain := _strip_bbcode(text).strip_edges()
	if plain == "":
		return
	var path := _cache_path_for(speaker, plain)
	if FileAccess.file_exists(path) or _pending_path == path:
		return
	_start_synth(speaker, plain, path, -1, false)

func _start_synth(speaker: String, plain: String, out_path: String, token: int, play_when_done: bool) -> void:
	var cast: Dictionary = _cast_for(speaker)
	var model_abs := ProjectSettings.globalize_path(_model_path(str(cast["model"])))
	var out_abs := ProjectSettings.globalize_path(out_path)
	var text_abs := ProjectSettings.globalize_path(VOICE_CACHE_DIR + "/_last_line.txt")
	var spk := int(cast["speaker"])
	var speed := float(cast["speed"])
	var task_id := WorkerThreadPool.add_task(_synth_worker.bind(model_abs, spk, speed, plain, text_abs, out_abs))
	if play_when_done:
		_pending_task = task_id
		_pending_path = out_path
		_pending_token = token

## Worker-thread body: writes the line to a temp text file and runs Piper through
## say.bat (Piper reads stdin; cmd redirects the file in). Blocking is fine off-thread.
func _synth_worker(model_abs: String, speaker_id: int, speed: float, plain: String, text_abs: String, out_abs: String) -> void:
	var f := FileAccess.open(text_abs, FileAccess.WRITE)
	if f:
		f.store_string(plain)
		f.close()
	var bat_abs := (_voice_root_abs + "/tools/say.bat") if _voice_root_abs != "" else ProjectSettings.globalize_path(VOICE_DIR + "/tools/say.bat")
	OS.execute(bat_abs, [model_abs, str(speaker_id), str(speed), text_abs, out_abs], [], true)

func _process(_delta: float) -> void:
	if _pending_task >= 0 and WorkerThreadPool.is_task_completed(_pending_task):
		var done_path := _pending_path
		var done_token := _pending_token
		_pending_task = -1
		_pending_path = ""
		_pending_token = -1
		if done_token == _voice_token and FileAccess.file_exists(done_path):
			_play_cached(done_path)

func _play_cached(path: String) -> void:
	if not _voice_player:
		return
	var stream := _load_wav_stream(path)
	if stream:
		_voice_player.stream = stream
		_voice_player.volume_db = -4.0
		_voice_player.play()

## How long this exact line will sound when spoken: real WAV length when cached,
## otherwise a speaking-rate estimate (~13 chars/sec). The intro film uses this to
## hold each camera shot until the narration line has fully finished.
func voice_duration_for(speaker: String, text: String) -> float:
	if not _piper_ready:
		return 0.0
	var plain := _strip_bbcode(text).strip_edges()
	if plain == "":
		return 0.0
	var path := _cache_path_for(speaker, plain)
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			var secs := float(maxi(0, f.get_length() - 44)) / (22050.0 * 2.0)
			f.close()
			return secs
	return clampf(plain.length() / 13.5, 1.2, 12.0)

func _load_wav_stream(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var bytes := f.get_buffer(f.get_length())
	f.close()
	if bytes.size() < 44:
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	stream.data = bytes
	return stream

func _os_speak(speaker: String, plain: String) -> void:
	if DisplayServer.has_method("tts_stop"):
		DisplayServer.tts_stop()
	DisplayServer.call("tts_speak", plain, _os_tts_voice_id)

## Stops any in-progress spoken line (dialogue advance, close, cinematic skip).
## A synth already running off-thread still finishes into the cache but is not played.
func stop_speaking() -> void:
	_voice_token += 1
	_pending_task = -1
	_pending_path = ""
	if _voice_player:
		_voice_player.stop()
	if _os_tts_ready and DisplayServer.has_method("tts_stop"):
		DisplayServer.tts_stop()

func _strip_bbcode(s: String) -> String:
	var out := ""
	var in_tag := false
	for i in s.length():
		var ch := s[i]
		if ch == "[":
			in_tag = true
		elif ch == "]":
			in_tag = false
		elif not in_tag:
			out += ch
	return out

func _exit_tree() -> void:
	stop_speaking()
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
	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "SFX"
	_voice_player.volume_db = -4.0
	add_child(_voice_player)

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
	if muted:
		stop_speaking()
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
