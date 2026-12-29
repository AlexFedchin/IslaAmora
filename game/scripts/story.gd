class_name Story
extends Node
## Reads data/story/*.txt and plays scenes.
##
##   == id | key=value | …        a scene; keys are used by game.gd (who, at, hours, day, aff)
##   marisol (laughing): Text      a voiced line; the words in brackets direct the actress
##   * Text                        narration        you: Text      what you say (not voiced)
##   ? fire | Text                 a choice; what follows from it is indented below. Tags: fire heart wit, or nothing.
##   ? gold wit 3 | Text           a choice that needs charm 3
##   ? silent | Say nothing.       after `! timed 7`: what happens when the time runs out (a choice like others if clocks are off)
##   ? if heart freya 4 | Text     a choice that is only there when the test is true
##   ~ if flag x / ~ if not flag x / ~ if aff marisol 40 / ~ if look 0.6 / ~ if item rose / ~ else
##   ! command …                   see _do()
##   -> id                         go on with another scene
## Indentation is tabs.

var scenes := {}                 # id -> {meta, body}
var speaking := ""               # who the camera is on
var last_look := 0.0
var last_mini := 0.0
var last_kiss := true             # false: you stayed where you were
var _clock := 0.0                # the next choice has this many seconds
var _scale := 1.0                # how well a line landed
var _scale_for := ""
var playing := false
var _stop := false
var fast := false                # self-test: no waiting, first or random choices
var trace: Array[String] = []

func read_all() -> void:
	for f in DirAccess.get_files_at("res://data/story"):
		if f.ends_with(".txt"):
			read(FileAccess.get_file_as_string("res://data/story/" + f), f)

func read(text: String, file: String) -> void:
	var cur := ""
	var lines: Array = []
	for l in (text + "\n== end_of_file").split("\n"):
		l = l.replace("\r", "")
		if l.begins_with("== "):
			if cur != "":
				var i := [0]
				scenes[cur]["body"] = _block(lines, i, 0, file)
			var p := l.substr(3).split("|")
			cur = p[0].strip_edges()
			if cur == "end_of_file":
				return
			var meta := {}
			for k in p.slice(1):
				meta[k.get_slice("=", 0).strip_edges()] = k.get_slice("=", 1).strip_edges()
			scenes[cur] = {"meta": meta, "body": [], "file": file}
			lines = []
		elif l.strip_edges() != "" and not l.strip_edges().begins_with("#"):
			lines.append(l)

static func _depth(l: String) -> int:
	var n := 0
	while n < l.length() and l[n] == "\t":
		n += 1
	return n

var _rx: RegEx
func _block(lines: Array, i: Array, depth: int, file: String) -> Array:
	if _rx == null:
		_rx = RegEx.create_from_string("^(\\w+)(?: \\(([^)]*)\\))?: (.*)$")
	var out := []
	while i[0] < lines.size():
		var l: String = lines[i[0]]
		var d := _depth(l)
		if d < depth:
			break
		if d > depth:
			push_error("%s: too deep: %s" % [file, l])
			i[0] += 1
			continue
		l = l.strip_edges()
		i[0] += 1
		if l.begins_with("? "):
			var p := l.substr(2).split("|", true, 1)
			var head := (p[0].strip_edges() if p.size() > 1 else "").split(" ", false)
			var c := {"text": p[p.size() - 1].strip_edges(), "tag": "", "need": 0, "test": PackedStringArray(), "body": _block(lines, i, depth + 1, file)}
			if head.size() and head[0] == "if":
				c["test"] = head.slice(1)
			elif head.size() and head[0] == "gold":
				c["tag"] = head[1]
				c["need"] = int(head[2])
			elif head.size():
				c["tag"] = head[0]
			if out.size() and out[-1]["k"] == "menu":
				out[-1]["options"].append(c)
			else:
				out.append({"k": "menu", "options": [c]})
		elif l.begins_with("~ if "):
			out.append({"k": "if", "test": l.substr(5).split(" ", false), "yes": _block(lines, i, depth + 1, file), "no": []})
		elif l == "~ else":
			out[-1]["no"] = _block(lines, i, depth + 1, file)
		elif l.begins_with("! "):
			out.append({"k": "do", "a": l.substr(2).split(" ", false)})
		elif l.begins_with("-> "):
			out.append({"k": "goto", "to": l.substr(3).strip_edges()})
		elif l.begins_with("* "):
			out.append({"k": "say", "who": "", "text": l.substr(2), "how": ""})
		else:
			var m := _rx.search(l)
			if m == null:
				push_error("%s: what is this: %s" % [file, l])
				continue
			out.append({"k": "say", "who": m.get_string(1), "how": m.get_string(2), "text": m.get_string(3)})
	return out

func meta(id: String) -> Dictionary:
	return scenes[id]["meta"] if scenes.has(id) else {}

# --------------------------------------------------------------- playing
func run(id: String) -> void:
	if not scenes.has(id):
		push_warning("no scene " + id)
		return
	trace.append(id)
	Game.heat.saw(id)
	playing = true
	_stop = false
	await _play(scenes[id]["body"])
	playing = false

func _play(body: Array) -> void:
	for n in body:
		if _stop:
			return
		match n["k"]:
			"say":
				await _say(n)
			"menu":
				await _menu(n["options"])
			"if":
				await _play(n["yes"] if _test(n["test"]) else n["no"])
			"do":
				await _do(n["a"])
				if n["a"][0] == "kiss" and not last_kiss:      # what follows was written for a kiss
					return
			"goto":
				if (n["to"] as String).ends_with("*"):          # after_*: hers, whoever you are closest to now
					n = {"k": "goto", "to": (n["to"] as String).replace("*", Game.closest())}
				if n["to"] == "end":
					_stop = true
				elif scenes.has(n["to"]):
					trace.append(n["to"])
					Game.heat.saw(n["to"])
					await _play(scenes[n["to"]]["body"])
				else:
					push_error("no scene " + n["to"])

func _test(t: PackedStringArray) -> bool:
	if t[0] == "not":
		return not _test(t.slice(1))
	match t[0]:
		"flag":
			return Game.s["flags"].has(t[1])
		"aff":
			return Game.s["aff"][t[1]] >= int(t[2])
		"heart":
			return Game.s["hearts"][t[1]] >= int(t[2])
		"look":
			return last_look >= float(t[1])
		"mini":
			return last_mini >= float(t[1])
		"item":
			return Game.s["bag"].get(t[1], 0) > 0
		"letters":
			return Game.s["letters"].size() >= int(t[1])
		"charm":
			return Game.s["charm"][t[1]] >= int(t[2])
		"day":
			return Game.s["day"] >= int(t[1])
		"closest":
			return Game.closest() == t[1]
		"free":                          # she would say yes on Lantern Night
			return Game.heat.ready_for(t[1])
		"rumour":
			return Game.heat.rumour(t[1])
		"with":
			return Game.s.get("with", "") == t[1]
	push_error("unknown test " + " ".join(t))
	return false

func _say(n: Dictionary) -> void:
	var who: String = n["who"]
	var text: String = n["text"]
	if who == "":
		await Game.ui.narrate(text)
		return
	if who == "you":
		await Game.ui.say("You", Color(0.93, 0.89, 0.82), text, 0.0)
		return
	var w: Woman = Game.women.get(who)
	if w and w.visible:
		if speaking != who:
			speaking = who
			Game.player.attend(w, near(w))
		w.face = mood_of(n["how"], w.face)
		w.talking = true
		if randf() < 0.45 and text.length() > 40 and w.speed < 0.1 and w.stand_clip in ["idle-subtle", "idle-a", "idle-listening", "idle-foldarms", "idle-talking"]:
			w.gesture("idle-talking")
	var len := Voice.say(who, text)
	var c: Dictionary = Game.WOMEN.get(who, {"name": "Lucia", "color": Color(0.80, 0.90, 0.78)})
	await Game.ui.say(c["name"], c["color"], text, len)
	if w:
		w.talking = false
	Voice.stop()

## How narrow the view of her is. In and over the water it is her face you see, not what is under the surface.
static func near(w: Woman) -> float:
	return 27.0 if w.swimming or w.stand_clip in ["swim-idle", "water-stand", "float-back"] else (34.0 if w.fixed() and w.stand_clip != "meditate" and not w.stand_clip.begins_with("sitting") else 42.0)

## The face that goes with a stage direction.
static func mood_of(how: String, now: String) -> String:
	how = how.to_lower()
	var map := {"laugh": "laugh", "giggl": "laugh", "grin": "grin", "excited": "grin", "delight": "grin", "cheer": "grin", "teas": "smirk", "smirk": "smirk", "sly": "smirk", "dry": "smirk", "amused": "smirk",
		"flirt": "flirt", "seduc": "flirt", "purr": "flirt", "low": "flirt", "sultry": "flirt", "husky": "flirt", "playful": "flirt", "wicked": "flirt",
		"shy": "shy", "nervous": "shy", "embarrass": "shy", "fluster": "shy", "sad": "sad", "hurt": "sad", "broken": "sad", "tear": "sad", "whisper": "dreamy", "breath": "dreamy", "dream": "dreamy",
		"tender": "soft", "soft": "soft", "gentle": "soft", "warm": "smile", "smil": "smile", "happy": "smile", "surpris": "surprised", "gasp": "surprised", "angry": "cross", "annoy": "cross", "cold": "serious", "serious": "serious", "quiet": "soft", "sigh": "soft"}
	for k in map:
		if k in how:
			return map[k]
	return now if how == "" else "calm"

func _menu(options: Array) -> void:
	var open := []
	options = options.filter(func(o: Dictionary) -> bool: return o["test"].is_empty() or _test(o["test"]))
	var secs := _clock if Settings.v["timed"] else 0.0
	_clock = 0.0
	var quiet = null
	for o in options:
		if o["tag"] == "silent":
			quiet = o
	if quiet != null and secs > 0.0:
		options.erase(quiet)
	for o in options:
		open.append({"text": o["text"], "tag": o["tag"] if o["tag"] != "silent" else "", "need": o["need"], "locked": o["need"] > 0 and Game.s["charm"].get(o["tag"], 0) < o["need"]})
	if secs > 0.0:
		Game.guide.show("timed")
	elif open.any(func(o: Dictionary) -> bool: return o["need"] > 0):
		Game.guide.show("gold")
	elif open.any(func(o: Dictionary) -> bool: return o["tag"] != ""):
		Game.guide.show("choice")
	var i: int = await Game.ui.choose(open, secs)
	if i < 0:                             # you said nothing
		if quiet != null:
			await _play(quiet["body"])
		return
	var o: Dictionary = options[i]
	if o["tag"] in ["fire", "heart", "wit"]:
		Game.add_charm(o["tag"], 2 if o["need"] > 0 else 1)
	var who := speaking
	_scale = Game.heat.landing(who, o["tag"], o["need"] > 0, "" if trace.is_empty() else str(trace.back()), _simple(o["body"]))
	_scale_for = who
	if _scale <= 0.0:                     # too early for that: her own answer instead of the one it was written for
		_scale = 1.0
		_scale_for = ""
		Game.women[who].react("doubt")
		trace.append(who + "_miss_fire")
		await _play(scenes[who + "_miss_fire"]["body"])
		Game.add_aff(who, -3)                 # pushing costs
		Game.guide.show("soon")
		return
	_lands(o)
	await _play(o["body"])
	_scale_for = ""

## Nothing in it but her answer: it can be left out.
func _simple(body: Array) -> bool:
	return body.all(func(n: Dictionary) -> bool: return n["k"] == "say" and n["who"] in [speaking, ""] or n["k"] == "do" and n["a"][0] in ["aff", "charm", "react", "face"])

## What you said shows on her face before she answers.
func _lands(o: Dictionary) -> void:
	var w: Woman = Game.women.get(speaking)
	if w == null or not w.visible:
		return
	var up := 0
	for n in o["body"]:
		if n["k"] == "do" and n["a"][0] == "aff" and n["a"][1] == speaking:
			up += int(n["a"][2])
	if up < 0:
		w.react("hurt")
	elif o["tag"] in ["fire", "heart", "wit"]:
		w.react({"fire": "flutter", "heart": "touched", "wit": "amused"}[o["tag"]])
	elif up > 0:
		w.react("glad")
	else:
		w.react("think")

func _do(a: PackedStringArray) -> void:
	var rest := " ".join(a.slice(1))
	var w: Woman = Game.women.get(a[1]) if a.size() > 1 else null
	match a[0]:
		"aff":
			var n := int(a[2])
			Game.add_aff(a[1], maxi(1, roundi(n * _scale)) if n > 0 and a[1] == _scale_for else n)
		"timed":                         # the next choice has a clock
			_clock = float(a[1])
		"chosen":
			Game.heat.chosen(a[1])
		"search":
			await Game.heat.search()
		"hold":                          # your hand in hers
			await Game.hands.hold(a[1])
		"hair":                          # a strand behind her ear
			await Game.hands.hair(a[1])
		"charm":
			Game.add_charm(a[1], int(a[2]))
		"face":
			if w: w.face = a[2]
			elif speaking != "": Game.women[speaking].face = a[1]
		"act":
			if w: w.act(a[2])
			elif speaking != "": Game.women[speaking].act(a[1])
		"pose":
			if w: w.stand(a[2])
		"wet":                           # wet who 0..1
			if w: w.wet = float(a[2])
		"seat":                          # how much lower your eyes are
			Game.player.seated = float(a[1])
		"nod":
			if w: w.nod()
		"react":                         # react who what (REACT in face.gd)
			if w: w.react(a[2])
		"shy":
			if w: w.shy_eyes = float(a[2])
		"wear":
			if w: w.wear(a[2])
		"on":                            # look at somebody else
			if w:
				speaking = a[1]
				Game.player.attend(w, float(a[2]) if a.size() > 2 else 42.0)
		"off":
			speaking = ""
			Game.player.attend(null)
		"view":                          # look at a place: view x y z [fov]
			speaking = ""
			Game.player.attend(Vector3(float(a[1]), float(a[2]), float(a[3])), float(a[4]) if a.size() > 4 else 55.0)
		"scene":                         # scene mark who,who [hour]: everyone goes there, through black
			speaking = ""                  # whoever speaks next is looked at anew
			await Game.stage(a[1], a[2] if a.size() > 2 else "", float(a[3]) if a.size() > 3 else -1.0)
		"put":                           # put who mark
			Game.put_at(a[1], a[2])
		"hide":
			if w: w.visible = false
		"wait":
			await Game.wait(float(a[1]))
		"fade":
			await Game.ui.fade(a[1] == "out", float(a[2]) if a.size() > 2 else 0.8)
		"music":
			Sfx.hold = rest
			Sfx.music(rest)
		"sound":
			Sfx.play(a[1], float(a[2]) if a.size() > 2 else 0.0)
		"flag":
			Game.s["flags"][a[1]] = true
		"unflag":
			Game.s["flags"].erase(a[1])
		"give":
			Game.give(a[1], int(a[2]) if a.size() > 2 else 1)
		"take":
			Game.give(a[1], -1)
		"letter":
			await Game.find_letter(int(a[1]))
		"quest":
			Game.quest(a[1], a[2] if a.size() > 2 else "on")
		"phone":
			Game.message(a[1], " ".join(a.slice(2)))
		"look":                          # look who seconds
			last_look = await Game.the_look(a[1], float(a[2]) if a.size() > 2 else 9.0)
		"mini":                          # mini kind [args]
			last_mini = await Game.play_mini(a[1], {"who": a[2] if a.size() > 2 else speaking, "level": int(a[3]) if a.size() > 3 else 1})
		"kiss":
			last_kiss = await Game.kiss(a[1], rest.get_slice(" ", 1) if a.size() > 2 else "")
		"memory":
			await Game.memory(a[1], " ".join(a.slice(2)))
		"close":
			Game.player.attend(Game.women[speaking] if speaking != "" else null, float(a[1]))
		"house":                         # the old house as it is now
			World.me.nooks.refresh()
		"near":                          # step closer: near who metres
			Game.come_near(a[1], float(a[2]))
		"sit":
			Game.player.seated = float(a[1])
		"storm":
			World.me.set_storm(float(a[1]), a.size() > 2)
		"power":
			World.me.power = a[1] == "on"
			World.me.light_lamps()
		"shower":
			World.me.shower = float(a[1])
			World.me.set_hour(World.me.hour)
		"hour":
			Game.set_hour(float(a[1]))
		"lanterns":
			World.me.places.lantern_night()
		"fireworks":
			Game.fireworks(int(a[1]))
		"title":
			await Game.ui.card(rest, "")
		"ending":
			Game.s["ending"] = a[1]
		"with":
			Game.s["with"] = a[1] if a.size() > 1 else ""
		"end":
			_stop = true
		_:
			push_error("unknown command " + " ".join(a))
