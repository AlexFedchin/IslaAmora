extends Node
## Sounds, ambience and music. Files: assets/sfx/<name>.ogg (variants <name>_1.. are picked at random), assets/music/<name>.ogg.

var _files := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool3: Array[AudioStreamPlayer3D] = []
var _loops := {}                 # ambience name -> [player, wanted volume]
var _music: Array[AudioStreamPlayer] = []
var _cur := 0
var track := ""
var mood := ""
var hold := ""                   # a scene keeps this music on
var _quiet := 0.0
var near := 0.0                  # 1: her face is right in front of you, and the island goes quiet
var duck := 0.0                  # 1 while somebody speaks

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for dir in ["res://assets/sfx/", "res://assets/music/"]:
		for f in ResourceLoader.list_directory(dir):
			if f.ends_with(".ogg"):
				var n := f.get_basename()
				_files[n] = dir + f
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_pool.append(p)
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Sfx"
		p.unit_size = 5.0
		p.max_distance = 60.0
		add_child(p)
		_pool3.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_music.append(p)

func _pick(n: String) -> AudioStream:
	if _files.has(n):
		return load(_files[n])
	var k := 1
	while _files.has("%s_%d" % [n, k + 1]):
		k += 1
	n = "%s_%d" % [n, randi_range(1, k)]
	return load(_files[n]) if _files.has(n) else null

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var s := _pick(n)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = db
			p.pitch_scale = pitch
			p.bus = "Ui" if n.begins_with("ui_") or n in ["notify", "heart_up", "heart_down", "quest_new", "quest_done"] else "Sfx"
			p.play()
			return

func at(n: String, where: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := _pick(n)
	if s == null:
		return
	for p in _pool3:
		if not p.playing:
			p.stream = s
			p.volume_db = db
			p.pitch_scale = pitch
			p.global_position = where
			p.play()
			return

func thunder() -> void:
	await get_tree().create_timer(randf_range(0.4, 2.0)).timeout
	play("thunder", randf_range(-4.0, 1.0), randf_range(0.85, 1.05))

## Ambience: name -> how loud (0..1). Loops not named fade out.
func ambience(want: Dictionary) -> void:
	for n in want:
		if not _loops.has(n) and float(want[n]) > 0.01 and _files.has(n + "_loop"):
			var p := AudioStreamPlayer.new()
			var s: AudioStreamOggVorbis = load(_files[n + "_loop"])
			s.loop = true
			p.stream = s
			p.bus = "Ambience"
			p.volume_db = -60.0
			add_child(p)
			p.play(randf() * s.get_length())
			_loops[n] = [p, 0.0, 0.0]
	for n in _loops:
		_loops[n][1] = float(want.get(n, 0.0))

func music(kind: String) -> void:            # "day", "night"…, or a file name; "" stops it
	mood = kind
	if kind == "":
		track = ""
		return
	if track == kind or (track.begins_with(kind + "_") and _music[_cur].playing):
		return
	var n := kind
	if not _files.has(n):
		var k := 1
		while _files.has("%s_%d" % [kind, k + 1]):
			k += 1
		n = "%s_%d" % [kind, randi_range(1, k)]
	if not _files.has(n):
		return
	track = n
	_cur = 1 - _cur
	var s: AudioStreamOggVorbis = load(_files[n])
	s.loop = false
	_music[_cur].stream = s
	_music[_cur].volume_db = -50.0
	_music[_cur].play()

func music_time() -> float:
	return _music[_cur].get_playback_position() + AudioServer.get_time_since_last_mix() if _music[_cur].playing else 0.0

func _process(dt: float) -> void:
	for n in _loops.keys():
		var l: Array = _loops[n]
		l[2] = move_toward(l[2], l[1], dt * 0.55)
		var p: AudioStreamPlayer = l[0]
		p.volume_db = linear_to_db(maxf(0.0005, l[2] * (1.0 if n == "heartbeat" else 1.0 - 0.72 * near)))
		if l[2] <= 0.0 and l[1] <= 0.0:
			p.queue_free()
			_loops.erase(n)
	duck = move_toward(duck, 1.0 if Voice.busy() else 0.0, dt * 3.0)
	for i in 2:
		var p := _music[i]
		var on := i == _cur and track != ""
		var to := lerpf(0.75, 0.30, duck) * (1.0 - 0.42 * near) if on else 0.0
		var now := db_to_linear(p.volume_db)
		now = move_toward(now, to, dt * 0.35)
		p.volume_db = linear_to_db(maxf(0.0005, now))
		if not on and now <= 0.001 and p.playing:
			p.stop()
	if track != "" and not _music[_cur].playing and mood != "":      # silence between two pieces
		_quiet += dt
		if _quiet > (1.0 if hold != "" else 14.0):
			_quiet = 0.0
			track = ""
			music(mood)
