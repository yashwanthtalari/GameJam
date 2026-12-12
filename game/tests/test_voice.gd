extends SceneTree

## Piper neural voice validation (WINDOWED run required — synthesis is disabled headless).
## Speaks Narrator/Sam/Maya lines through the real AudioManager path and asserts the
## threaded synth produces playable cache WAVs. Run:
##   Godot_v4.8...exe --path game -s res://tests/test_voice.gd

var failures := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: " + msg)
	else:
		failures += 1
		printerr("FAIL: " + msg)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	await process_frame
	var AM: Node = root.get_node("AudioManager")
	_check(bool(AM.get("_piper_ready")), "Piper engine + narrator model found")
	var lines := {
		"Narrator": "In this town, the rule is simple: everything costs a favor.",
		"Sam": "Hey there, neighbor. My mobile order form is acting up.",
		"Maya": "Welcome to the coworking space. I can help you get connected.",
	}
	for speaker in lines.keys():
		AM.call("speak_line", speaker, lines[speaker])
		_check(int(AM.get("speak_count")) >= 1, "%s line counted" % speaker)
		# Poll for the threaded synth to land in cache.
		var waited := 0.0
		var path := ""
		while waited < 30.0:
			path = str(AM.call("_cache_path_for", speaker, lines[speaker]))
			if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 10000:
				break
			await create_timer(0.25).timeout
			waited += 0.25
		var bytes := 0
		if FileAccess.file_exists(path):
			bytes = FileAccess.get_file_as_bytes(path).size()
		_check(bytes > 10000, "%s synthesized %d-byte WAV" % [speaker, bytes])
		AM.call("stop_speaking")
		await process_frame
	print("VOICE SUMMARY: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
