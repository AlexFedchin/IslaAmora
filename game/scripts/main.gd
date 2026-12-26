extends Node3D
## Starts everything: loading, title screen, the world, menus, tests.

var world: World
var ui: Ui
var player: Player
var menu: CanvasLayer
var args := {}

func _ready() -> void:
	Game.main = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	ui = Ui.new()
	add_child(ui)
	Game.ui = ui
	Game.mode = "load"
	menu = Menu.new()
	add_child(menu)
	add_child(DevMode.new())
	menu.loading(0.0, "Setting the table")
	await get_tree().process_frame
	await get_tree().process_frame
	Build.reset()
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.progress.connect(menu.loading)
	add_child(world)
	Game.world = world
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	Game.player = player
	player.free = false
	player.place(Vector3(0, 9.2, 5.8), PI)
	player.cam.make_current()
	await world.build()
	menu.loading(0.92, "Marisol is looking for her other shoe")
	await get_tree().process_frame
	for id in Game.IDS:
		var w := Woman.make(id)
		world.add_child(w)
		Game.women[id] = w
		w.visible = false
		await get_tree().process_frame
	Settings.apply()
	Game._marks()
	if args.has("selftest") or args.has("shots") or args.has("play"):
		var t: Node = load("res://scripts/selftest.gd").new()
		add_child(t)
		menu.hide_all()
		await t.run(self, args)
		return
	menu.title()

func shop() -> void:
	menu.shop()

func credits(after_ending := false) -> void:
	menu.credits(after_ending)
