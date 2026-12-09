extends SceneTree
# Three ways for the chapters' own enemies to wear colour, side by side: one of
# each chapter's in a row, held still, shot under each look.
# -> proofs/foes/look_<n>.png
# Usage: tools/run_test.sh tests/look_compare_shots.gd --fixed-fps 60

const Cap = preload("res://tests/cap.gd")
var game
var bot := {"move": Vector2.ZERO, "aim": Vector2(960, 300), "fire": false, "focus": false, "dash": false, "possess": false}
var held: Array = []


func _initialize() -> void:
	Meta.test_mode = true
	seed(5)
	root.add_child(preload("res://tests/test_window.gd").new())
	game = load("res://scenes/main.tscn").instantiate()
	game.bot = bot
	root.add_child(game)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func put(kind: int, at: Vector2):
	var e = game.enemies.spawn(kind, at, 0.0)
	held.append([e, at])
	return e


func _run() -> void:
	await frames(2)
	game.dev_god = true
	while game.wave_ctl.phase != Waves.FIGHT:
		await frames(1)
	game.hud.intro_t = -1.0
	game.hud.radio_t = -1.0
	game.wave_ctl.queue.clear()
	for e in game.enemies.list:
		e.state = Enemies.DEAD
	var y := 470.0
	var x0 := 330.0
	var dx := 160.0
	# a coupled pair, a queue, a hound, a forklift, a consist, a cabler, a subwoofer, a forger, a bootman
	var a = put(Enemies.COUPLER, Vector2(x0, y - 40))
	var b = put(Enemies.COUPLER, Vector2(x0 + 20, y + 70))
	a.link = b
	b.link = a
	var q = put(Enemies.QUEUE, Vector2(x0 + dx, y - 40))
	var ahead = q
	for j in 3:
		var sg = put(Enemies.QSEG, Vector2(x0 + dx, y - 10 + 26 * j))
		sg.link = ahead
		ahead = sg
	put(Enemies.HOUND, Vector2(x0 + dx * 2, y))
	put(Enemies.FORKLIFT, Vector2(x0 + dx * 3, y))
	var c = put(Enemies.CONSIST, Vector2(x0 + dx * 4, y - 50))
	var car = put(Enemies.CAR, Vector2(x0 + dx * 4, y + 0))
	car.link = c
	var cb = put(Enemies.CABLER, Vector2(x0 + dx * 5, y))
	for j in 10:
		cb.cable.append(Vector2(x0 + dx * 5 - 20 - 9 * j, y + 30 + 12 * sin(j * 0.8)))
		cb.cable_age.append(5.0 - j * 0.2)
	put(Enemies.SUBWOOFER, Vector2(x0 + dx * 6, y))
	put(Enemies.FORGER, Vector2(x0 + dx * 7, y))
	put(Enemies.BOOTMAN, Vector2(x0 + dx * 8, y))
	await frames(70)
	for look in 3:
		Enemies.LOOK = look
		for i in 20:
			for h in held:
				var e = h[0]
				e.pos = h[1]
				e.vel = Vector2.ZERO
				e.knock = Vector2.ZERO
				if e.kind == Enemies.CONSIST or e.kind == Enemies.CAR:
					e.rot = -PI * 0.5
				elif e.kind != Enemies.SUBWOOFER:
					e.rot = 0.0
			game.player.pos = Vector2(960, 900)
			game.wave_ctl.phase = Waves.FIGHT
			game.picking = false
			await process_frame
		await RenderingServer.frame_post_draw
		Cap.save(root, "res://proofs/foes/look_%d.png" % look)
	Enemies.LOOK = 2
	print("look shots ok")
	quit()
