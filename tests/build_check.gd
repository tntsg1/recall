extends SceneTree
# The build sample (design/构筑系统方案_20261208.md): tags and their twos, the
# split evolution offered at Lv3, the linking cards (echo chamber, fission
# pile, notch, chain reaction, full house), the case's order (photocopy,
# parallel), the pause swap, six relic slots and the save. Stills of an
# evolution offer and of the case with its tags. -> proofs/build_*.png
# Usage: tools/run_test.sh tests/build_check.gd --fixed-fps 60

const Cap = preload("res://tests/cap.gd")
var game
var bot := {"move": Vector2.ZERO, "aim": Vector2(960, 300), "fire": false, "focus": false, "dash": false, "possess": false}
var fails := 0


func _initialize() -> void:
	Meta.test_mode = true
	seed(4)
	root.add_child(preload("res://tests/test_window.gd").new())
	game = load("res://scenes/main.tscn").instantiate()
	game.bot = bot
	root.add_child(game)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func set_relics(ids: Array) -> void:
	for r in game.relics.duplicate():
		game._lose_relic(r)
	game.relics.clear()
	for id in ids:
		game._gain_relic(id)


func _run() -> void:
	await frames(2)
	game.dev_god = true
	var w = game.wave_ctl
	while w.phase != Waves.FIGHT:
		await frames(1)
	var b = game.build
	check(Cards.RELIC_SLOTS == 6, "six relic slots")
	# ---- tags
	game.lv.split = 1
	set_relics(["prism_split"])
	check(b.counts().get("split", 0) == 2 and b.tag2("split"), "split school + prism split make two Split tags")
	check(is_equal_approx(b.split_fall(), 0.9), "two Split tags: split rounds keep 90%")
	set_relics([])
	check(not b.tag2("split") and is_equal_approx(b.split_fall(), 0.8), "one Split tag: no bonus")
	# ---- photocopy and parallel
	set_relics(["whet", "photocopy"])
	check(is_equal_approx(game.sv("whet"), 100.0), "photocopy doubles the relic on its left (whet 50 -> 100)")
	set_relics(["zeroblade", "photocopy"])
	check(is_equal_approx(game.sv("zeroblade"), 1.16), "a copied multiplier doubles what it adds (x1.08 -> x1.16)")
	set_relics(["notch", "parallel", "echo_room"])
	check(is_equal_approx(b.k("notch"), 1.25) and is_equal_approx(b.k("echo_room"), 1.25), "parallel between two Trajectory cards raises both by 25%")
	set_relics(["notch", "parallel", "whet"])
	check(is_equal_approx(b.k("notch"), 1.0), "parallel between unlike cards does nothing")
	# ---- echo chamber
	set_relics(["echo_room"])
	b.echo = 0
	var fake = Bullets.B.new()
	for k in 10:
		b.on_bounce(fake, Vector2(400, 400))
	b.on_recall_start()
	check(is_equal_approx(b.echo_k, 1.2) and b.echo == 5, "echo chamber: 10 bounces make a recall +20 percent, then halve (echo %d, k %.2f)" % [b.echo, b.echo_k])
	# ---- fission pile
	set_relics(["fission_pile"])
	b.pile = 0
	b.pile_ready = false
	b.on_split(30)
	b.on_split(25)
	check(b.pile_ready, "fission pile fills at 50")
	b.on_recall_start()
	check(b.pile_live and not b.pile_ready and b.pile == 0, "the next recall doubles split rounds and the pile empties")
	# ---- notch
	set_relics(["notch"])
	b.notches.clear()
	var at := Vector2(900, 500)
	b.on_bounce(fake, at)
	var e = game.enemies.spawn(Enemies.CHASER, at + Vector2(30, 0), 0.0)
	e.state = Enemies.ALIVE
	e.hp = 500.0
	b.on_recall_start()
	b.notch_cross(at + Vector2(-40, 0), at + Vector2(40, 0))
	check(e.hp < 500.0, "a returning round across a notch sets it off (enemy hp %.0f)" % e.hp)
	b.notch_cross(at + Vector2(-40, 0), at + Vector2(40, 0))
	check(e.hp >= 480.0 - 0.1, "a notch goes off once a recall")
	# ---- chain reaction
	set_relics(["chain_react"])
	var n0: int = game.bullets.list.size()
	b.on_recall_kill(Vector2(700, 500))
	check(game.bullets.list.size() == n0 + 1, "chain reaction: a recall's kill throws a split round")
	# ---- full house
	set_relics(["full_house"])
	b.on_recall_start()
	game.pass_hits = 9
	var k9: float = b.ret_k()
	game.pass_hits = 10
	var k10: float = b.ret_k()
	check(is_equal_approx(k9, 1.0) and is_equal_approx(k10, 1.5), "full house: x1.5 from the 10th pierce of a recall")
	game.pass_hits = 0
	# ---- the split evolution at Lv3
	set_relics([])
	game.lv.split = 2
	game.offers = [{"type": "school", "id": "split", "level": 2}]
	game.picking = true
	game.wave_ctl.pick_state = 1
	game.choose(0)
	await frames(60)
	check(game.picking and game.offers.size() == 2 and game.offers[0].type == "evo", "Lv3 split: its two evolutions are offered")
	await frames(40)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/build_evo.png")
	game.choose(0)
	check(b.evo.get("split", "") == "split_a" and b.split_n(3) == 4 and is_equal_approx(b.split_fall(), 0.6), "fission chosen: 4 rounds at 60%")
	# ---- the case, its tags, the swap on the pause screen
	game.dev_action("deck", null)
	b.evo["split"] = "split_a"
	game.lv.bounce = 3
	game.lv.split = 3
	check(game.relics.size() == 6, "build sample 1 fills six slots")
	game.paused = true
	game.hud.paused = true
	game.hud.pause_open()
	var first: String = game.relics[0]
	var second: String = game.relics[1]
	game._swap_click(0)
	game._swap_click(1)
	check(game.relics[0] == second and game.relics[1] == first, "pause: two clicks swap two relics")
	game.hud.relic_sel = 2
	await frames(30)
	game.hud.relic_trigger(0, "+20%")
	game.hud.relic_trigger(5, "×1.5")
	await frames(10)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/build_case.png")
	# ---- the save keeps the build
	var snap: Dictionary = game.build.save()
	b.evo.clear()
	b.load_from(snap)
	check(b.evo.get("split", "") == "split_a", "the run save keeps the evolution")
	print("BUILD CHECK " + ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit()
