extends SceneTree
# Stills of chapter 1's long wave: the climax's second part (every signal red,
# the edges breathing red) and the breather room's choice of three.
# -> proofs/pacing_climax.png, proofs/pacing_rest.png
# Usage: tools/run_test.sh tests/pacing_shots.gd --fixed-fps 60

const Cap = preload("res://tests/cap.gd")
var game
var bot := {"move": Vector2.ZERO, "aim": Vector2(960, 300), "fire": false, "focus": false, "dash": false, "possess": false}


func _initialize() -> void:
	Meta.test_mode = true
	seed(9)
	root.add_child(preload("res://tests/test_window.gd").new())
	game = load("res://scenes/main.tscn").instantiate()
	game.bot = bot
	root.add_child(game)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await frames(2)
	game.dev_god = true
	var w = game.wave_ctl
	while w.phase != Waves.FIGHT:
		await frames(1)
	game.dev_jump(Waves.CLIMAX)
	while not (w.index == Waves.CLIMAX and w.phase == Waves.FIGHT):
		await frames(1)
	game.hud.radio_t = -1.0
	# clear the first part, let the lull run, into the second
	while w.seg < 1:
		await frames(30)
		if w.seg_gap < 0.0 and w.t > 7.0:
			for e in game.enemies.list:
				if e.state == Enemies.ALIVE:
					game.enemies.blast_hit(e, Vector2.UP, 9999.0)
	await frames(150)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/pacing_climax.png")
	print("climax part ", w.seg, " intens ", snappedf(game.intens, 0.01))
	game.dev_jump(Waves.REST)
	while not game.picking:
		await frames(1)
		if w.phase == Waves.CLEAR and w.t > 6.0:
			break
	await frames(60)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/pacing_rest.png")
	print("rest offers ", game.offers.map(func(o): return o.id))
	print("pacing shots ok")
	quit()
