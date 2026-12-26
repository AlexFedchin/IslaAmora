extends Node
## Speech. Lines are recorded by voice/bake_vo.py as assets/vo/<who>_<key>.ogg; the mouth
## follows what is heard.

var player: AudioStreamPlayer
var who := ""
var _an: AudioEffectSpectrumAnalyzerInstance
var _m := Vector4.ZERO
var fake := 0.0                 # tests without sound: pretend to talk

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	add_child(player)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var b := AudioServer.get_bus_index("Voice")
	if b >= 0:
		var fx := AudioEffectSpectrumAnalyzer.new()
		fx.buffer_length = 0.1
		fx.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(b, fx)
		_an = AudioServer.get_bus_effect_instance(b, AudioServer.get_bus_effect_count(b) - 1)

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
	var to := Vector4.ZERO
	if fake > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		to = Vector4(maxf(0.0, sin(t * 13.0)) * 0.7, maxf(0.0, sin(t * 5.1)) * 0.5, maxf(0.0, sin(t * 4.3 + 1.0)) * 0.5, 0.0)
	elif player.playing and _an:
		var lvl := func(a: float, b: float) -> float: return clampf(inverse_lerp(-62.0, -20.0, linear_to_db(_an.get_magnitude_for_frequency_range(a, b).length() + 0.000001)), 0.0, 1.0)
		var low: float = lvl.call(180.0, 520.0)
		var mid: float = lvl.call(560.0, 1300.0)
		var high: float = lvl.call(1700.0, 3200.0)
		var hiss: float = lvl.call(4500.0, 9000.0)
		to = Vector4(clampf(mid * 1.25 - 0.25, 0.0, 1.0), clampf(high * 1.3 - mid * 0.45, 0.0, 1.0), clampf(low * 1.15 - high * 0.75 - 0.1, 0.0, 1.0), clampf(hiss * 1.5 - mid, 0.0, 1.0))
	_m = _m.lerp(to, 1.0 - exp(-dt * 28.0))

func mouth() -> Vector4:
	return _m
