extends Node
## Speech. Lines are recorded by voice/bake_vo.py as assets/vo/<who>_<key>.ogg; the face
## follows assets/lips.bin, which voice/lips.py makes from the recordings.

var player: AudioStreamPlayer
var who := ""
var _names: PackedStringArray
var _lines := {}                # <who>_<key> -> [first frame, frames]
var _data: PackedByteArray      # how much of each expression, a byte for each, 30 times a second
var _fps := 30.0
var _line: Array = []
var _since := 0.0
var fake := 0.0                 # tests without sound: pretend to talk

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	add_child(player)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open("res://assets/lips.bin", FileAccess.READ)
	if f and f.get_buffer(4).get_string_from_ascii() == "LIPS":
		var h: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		for n in h["names"]:
			_names.append("a_" + n)
		_lines = h["lines"]
		_fps = h["fps"]
		_data = f.get_buffer(f.get_length() - f.get_position()).decompress(int(h["frames"]) * _names.size(), FileAccess.COMPRESSION_GZIP)

static func key(voice: String, text: String) -> String:
	return (voice + "|" + text).sha1_text().substr(0, 12)

func file(voice: String, text: String) -> String:
	return "res://assets/vo/%s_%s.ogg" % [voice, key(voice, text)]

func has(voice: String, text: String) -> bool:
	return ResourceLoader.exists(file(voice, text))

## Returns how long it lasts, 0 if there is no recording.
func say(voice: String, text: String) -> float:
	stop()
	who = voice
	_line = _lines.get(voice + "_" + key(voice, text), [])
	_since = 0.0
	if not has(voice, text):
		if Game.test:
			print("[voice] missing: %s: %s" % [voice, text])
		return 0.0
	var s: AudioStream = load(file(voice, text))
	player.stream = s
	player.play()
	return s.get_length()

func stop() -> void:
	player.stop()
	who = ""

func busy() -> bool:
	return player.playing or fake > 0.0

func _process(dt: float) -> void:
	player.stream_paused = get_tree().paused
	if player.stream_paused:
		return
	fake = maxf(0.0, fake - dt)
	_since += dt

## What the line does to her face at this moment: {expression: 0..1}, empty when nothing is said.
func track() -> Dictionary:
	if _line.is_empty() or _data.is_empty() or not (player.playing or fake > 0.0):
		return {}
	var t := _since
	if player.playing:              # what is heard now, a moment early: lips move before the sound
		t = player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() + 0.045
	var at := clampf(t * _fps, 0.0, float(_line[1]) - 1.001)
	var a := (int(_line[0]) + int(at)) * _names.size()
	var b := mini(a + _names.size(), _data.size() - _names.size())
	var k := at - floorf(at)
	var out := {}
	for i in _names.size():
		out[_names[i]] = lerpf(_data[a + i], _data[b + i], k) / 255.0
	return out
