extends SceneTree
# The build, second batch (design/构筑系统方案_20261208.md): the other eight
# schools' evolutions, the twelve linking cards that were left, and what four of
# a tag give. Stills of build samples 3 and 4 (growing numbers under their
# slots, a tag at four), a tag's tooltip and an evolution offer.
# -> proofs/build2_*.png
# Usage: tools/run_test.sh tests/build2_check.gd --fixed-fps 60

const Cap = preload("res://tests/cap.gd")
var game
var bot := {"move": Vector2.ZERO, "aim": Vector2(960, 300), "fire": false, "focus": false, "dash": false, "possess": false}
var fails := 0
var b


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


func schools(d: Dictionary) -> void:
	for s in game.lv:
		game.lv[s] = d.get(s, 0)


func foe(at: Vector2, hp: float = 1000.0):
	var e = game.enemies.spawn(Enemies.GUARD, at, 0.0)
	e.state = Enemies.ALIVE
	e.hp = hp
	e.maxhp = hp
	return e


func round_at(p: Vector2, st: int):
	var x = Bullets.B.new()
	x.pos = p
	x.path = PackedVector2Array([p - Vector2(200, 0), p])
	x.cum = PackedFloat32Array([0.0, 200.0])
	x.state = st
	x.seed = 1.0
	game.bullets.list.append(x)
	return x


func clear_field() -> void:
	game.bullets.list.clear()
	for e in game.enemies.list:
		if e.hp < 1e8:
			e.state = Enemies.DEAD
	game.possess.marks.clear()


func _run() -> void:
	await frames(2)
	game.dev_god = true
	var w = game.wave_ctl
	while w.phase != Waves.FIGHT:
		await frames(1)
	b = game.build
	# a body that never dies keeps the wave from clearing (and offering cards)
	var keeper = game.enemies.spawn(Enemies.GUARD, Vector2(1700, 200), 0.0)
	keeper.state = Enemies.ALIVE
	keeper.hp = 1e9
	keeper.maxhp = 1e9
	game.picking = false

	# ---- every school evolves at Lv3
	var all_evo := true
	for s in Cards.SCHOOLS:
		schools({s: 3})
		b.evo.clear()
		if not b.wants_evo(s):
			all_evo = false
			print("  no evolution for " + s)
	check(all_evo, "all ten schools offer an evolution at Lv3")
	b.evo.clear()

	# ---- orbit: satellites stay, the slingshot throws
	clear_field()
	schools({"orbit": 3})
	b.evo["orbit"] = "orbit_a"
	for i in 8:
		var o = round_at(game.player.pos + Vector2(60, 0), Bullets.EMBED)
		game.bullets._enter_orbit(o)
	var sats := 0
	for o in game.bullets.list:
		if o.sat:
			sats += 1
	check(sats == 6, "satellites: 6 of 8 ring rounds stay for good (%d)" % sats)
	await frames(300)
	var still := 0
	for o in game.bullets.list:
		if o.state == Bullets.ORBIT:
			still += 1
	check(still == 6, "satellites: after 5 s only the 6 still circle (%d)" % still)
	clear_field()
	b.evo["orbit"] = "orbit_b"
	var tgt = foe(game.player.pos + Vector2(300, -200))
	var sl = round_at(game.player.pos + Vector2(60, 0), Bullets.EMBED)
	game.bullets._enter_orbit(sl)
	sl.orbit_left = 0.05
	await frames(8)
	check(sl.state == Bullets.FLY or sl.state == Bullets.EMBED, "slingshot: a ring round whose time is up flies at an enemy (state %d)" % sl.state)
	b.evo.clear()

	# ---- magnet: black hole and repulse
	clear_field()
	schools({"magnet": 3})
	b.evo["magnet"] = "magnet_a"
	var hp0 := 1000.0
	var hole = foe(Vector2(800, 500))
	round_at(Vector2(820, 500), Bullets.EMBED)
	for i in 60:
		hole.pos = Vector2(800, 500)
		await process_frame
	check(hole.hp < hp0 - 10.0 and hole.hp > hp0 - 30.0, "black hole: about 16 a second beside an embedded round (lost %.1f)" % (hp0 - hole.hp))
	b.evo["magnet"] = "magnet_b"
	var slam = foe(Vector2(800, 500))
	b.repel_slam(slam, slam.pos, Vector2.LEFT)
	check(slam.hp < hp0 - 25.0, "repulse: a body thrown into a wall takes 30")
	b.evo.clear()

	# ---- blast: chain and shaped charge
	clear_field()
	schools({"blast": 3})
	b.evo["blast"] = "blast_a"
	var near = foe(Vector2(800, 500))
	var far = foe(Vector2(1050, 500))
	game.blast(Vector2(800, 500), 4)
	await frames(20)
	check(near.hp < hp0 and far.hp < hp0, "chain blast: the nearest enemy outside goes off too (%.0f / %.0f)" % [near.hp, far.hp])
	clear_field()
	b.evo["blast"] = "blast_b"
	var ahead = foe(Vector2(1000, 500))
	var behind = foe(Vector2(700, 500))
	game.blast(Vector2(800, 500), 4, Vector2.RIGHT)
	check(ahead.hp <= hp0 - 4 * 18.0 * 2.0 + 0.1 and is_equal_approx(behind.hp, hp0), "shaped charge: x2 in a cone ahead, nothing behind (%.0f / %.0f)" % [ahead.hp, behind.hp])
	b.evo.clear()

	# ---- charge
	b.evo["charge"] = "charge_a"
	check(is_equal_approx(b.charge_k(3, 2.0), 1.0) and is_equal_approx(b.charge_k(3, 13.0), 4.0) and is_equal_approx(b.charge_k(3, 60.0), 7.0), "full load: nothing for 3 s, then x3 speed, up to +600%")
	b.evo["charge"] = "charge_b"
	check(is_equal_approx(b.charge_k(3, 5.0), 2.0) and is_equal_approx(b.charge_k(3, 30.0), 3.0), "quick charge: twice as fast, same +200% cap")
	b.evo.clear()
	check(is_equal_approx(b.charge_k(3, 5.0), 1.5), "unevolved charge unchanged")

	# ---- shadow
	clear_field()
	schools({"shadow": 1})
	b.evo["shadow"] = "shadow_a"
	var src = round_at(Vector2(800, 500), Bullets.PULL)
	var arr: Array[Bullets.B] = [src]
	game.bullets._shadows(arr, 0.0)
	check(game.bullets.list.size() == 3, "twin shadow: one round makes two shadows (%d)" % (game.bullets.list.size() - 1))
	clear_field()
	b.evo["shadow"] = "shadow_b"
	src = round_at(Vector2(800, 500), Bullets.PULL)
	arr = [src]
	game.bullets._shadows(arr, 0.0)
	check(game.bullets.list.size() == 2 and game.bullets.list[1].state == Bullets.EMBED, "solid shadow: the shadow stays embedded for the next recall")
	b.evo.clear()

	# ---- chain, possess, walk
	b.evo["chain"] = "chain_a"
	check(b.chain_arcs(3) == [6, 0.5], "lightning net: 3 more arcs at 50%")
	b.evo["chain"] = "chain_b"
	check(b.chain_arcs(3) == [1, 2.0], "sledgehammer: 1 arc at 200%")
	schools({"possess": 3})
	var d0: float = game.possess.duration()
	var p0: float = game.possess.power()
	b.evo["possess"] = "possess_b"
	check(is_equal_approx(game.possess.duration(), d0 * 2.0) and is_equal_approx(game.possess.power(), p0 * 1.5), "deep seize: twice as long, moves +50%")
	b.evo["walk"] = "walk_b"
	check(is_equal_approx(b.burn_life(), Lightwalk.BURN_LIFE * 3.0), "light wall: scars last 3x")
	b.evo.clear()

	# ---- the growing cards
	clear_field()
	schools({})
	set_relics(["shell_book", "epitaph", "metronome", "host_roll"])
	b.shells = 0
	b.after_release(10, true)
	b.on_recall_start()
	check(b.shells == 10 and is_equal_approx(b.ret_k(), (1.0 + Build.BOOK_PER * 10) * (1.0 + Build.METRO_PER)), "shell book counts rounds; metronome +15 percent on the beat (k %.4f)" % b.ret_k())
	b.after_release(5, true)
	b.after_release(5, true)
	check(b.metro == 3, "metronome: three on the beat in a row")
	b.after_release(5, false)
	check(b.metro == 0 and b.metro_live == 0, "metronome: one off the beat resets it")
	b.tomb = 0
	var dk0: float = b.dmg_k()
	var dead = foe(Vector2(900, 400), 1.0)
	game.enemies.blast_hit(dead, Vector2.UP, 10.0)
	check(b.tomb == 1 and b.dmg_k() > dk0, "epitaph grows on a kill")
	b.hosts.clear()
	b.on_seize(Enemies.CHASER)
	b.on_seize(Enemies.CHASER)
	b.on_seize(Enemies.GUARD)
	check(b.hosts.size() == 2 and is_equal_approx(b.possess_k(), 1.16), "host roll: +8% per kind seized, each kind once")

	# ---- the trigger cards
	clear_field()
	set_relics(["resonance", "afterglow", "loop_mag", "all_in", "ensemble"])
	var ring = foe(Vector2(800, 500))
	round_at(Vector2(820, 500), Bullets.EMBED)
	b.before_recall(true)
	check(ring.hp < hp0, "resonance: an on-beat recall rings every embedded round")
	b.release_t = -99.0
	check(is_equal_approx(b.out_k(), 1.0), "afterglow off long after a recall")
	game.player.dash_cd = 1.0
	b.after_release(8, false)
	check(is_equal_approx(b.out_k(), 1.3), "afterglow: +30% for 2 s after a recall")
	check(game.player.dash_cd == 0.0, "loop magazine: 8 rounds at once reset the dash")
	b.all_in_shot = true
	check(is_equal_approx(b.out_k(), 1.3 * 3.0), "all in: the last round x3")
	b.all_in_shot = false
	check(is_equal_approx(b.dmg_k(), 1.0 + 0.05 * b.counts().size()), "ensemble: +5 percent per tag held (%d tags)" % b.counts().size())

	clear_field()
	set_relics(["ignite"])
	var rb = round_at(Vector2(800, 500), Bullets.RETURN)
	rb.dmg = 10.0
	game.lightwalk.burns.append({"pts": PackedVector2Array([Vector2(850, 400), Vector2(850, 600)]), "life": 1.0, "tick": 0.0})
	b.notch_cross(Vector2(900, 500), Vector2(800, 500), rb)
	check(rb.ignited and is_equal_approx(rb.dmg, 20.0), "ignite: a returning round across a light scar x2")
	b.notch_cross(Vector2(900, 500), Vector2(800, 500), rb)
	check(is_equal_approx(rb.dmg, 20.0), "ignite: once a recall")
	game.lightwalk.burns.clear()

	clear_field()
	schools({"possess": 1})
	set_relics(["prey"])
	for i in 4:
		round_at(Vector2(600 + i * 60, 300), Bullets.EMBED)
	var marked = foe(Vector2(700, 600), 1.0)
	game.possess.marks[marked.id] = [marked, 3.0]
	var nb: int = game.bullets.list.size()
	game.enemies.blast_hit(marked, Vector2.UP, 10.0)
	check(game.bullets.list.size() == nb + 3, "prey: a marked enemy's death draws 3 split rounds from the nearest embedded rounds")

	# ---- the last train and fours
	schools({"possess": 1, "magnet": 1})
	set_relics(["host_roll", "whet", "quick", "deepmag", "lean", "prey"])
	check(b.counts().get("control", 0) == 4 and b.tag4("control"), "four Control: two schools, host roll, prey")
	set_relics(["host_roll", "whet", "quick", "deepmag", "prey", "last_train"])
	check(b.counts().get("control", 0) == 5 and b.counts().get("kill", 0) == 2, "last train in the rightmost slot: every held tag +1")
	set_relics(["host_roll", "whet", "quick", "deepmag", "last_train", "prey"])
	check(b.counts().get("control", 0) == 4, "last train elsewhere: nothing")

	clear_field()
	schools({})
	set_relics(["thick", "undying", "phoenix", "grit"])
	check(b.tag4("guard"), "four Guard")
	b.guard_used = false
	check(b.guard_save() and not b.guard_save(), "four Guard: one hit a chapter is cancelled")
	b.guard_used = false

	set_relics(["aftershock", "reaper", "hunter", "echo"])
	var victim = foe(Vector2(900, 500), 1.0)
	var by = foe(Vector2(940, 500))
	game.enemies.blast_hit(victim, Vector2.UP, 10.0)
	check(by.hp < hp0, "four Kill: a kill sends a shockwave (%.0f)" % by.hp)

	clear_field()
	set_relics(["twin", "homing_spark", "overkill", "spark"])
	var nc: int = game.bullets.list.size()
	b.on_child_kill(Vector2(900, 500), Vector2.RIGHT)
	check(game.bullets.list.size() == nc + 2, "four Split: a split round's kill splits off 2")

	clear_field()
	set_relics(["keen_edge", "zero_point", "chain", "zeroblade"])
	src = round_at(Vector2(800, 500), Bullets.PULL)
	arr = [src]
	game.bullets._shadows(arr, 0.0)
	check(game.bullets.list.size() == 2, "four Recall: shadows without the Shadow school")

	set_relics(["lightstep", "swift_feet", "lean", "loop_mag"])
	check(is_equal_approx(b.burn_life(), Lightwalk.BURN_LIFE * 2.0), "four Movement: scars last 2x")

	# ---- stills: samples 3 and 4, a tag tooltip, an evolution offer
	clear_field()
	game.dev_action("deck3", null)
	b.shells = 1234
	b.tomb = 321
	b.metro = 4
	b.hosts = [Enemies.CHASER, Enemies.GUARD, Enemies.LEECH]
	await frames(30)
	game.hud.relic_trigger(1, "+32.1%")
	game.hud.relic_trigger(3, "+24%")
	await frames(4)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/build2_case3.png")
	var vp: Vector2 = game.hud.view.get_viewport_rect().size
	var rects: Array = game.hud._tag_rects(vp)
	for tr in rects:
		if tr[0] == "control":
			# the bot's aim is the reticle: put it on the tag, in world terms
			bot.aim = game.get_viewport().get_canvas_transform().affine_inverse() * (tr[1] as Rect2).get_center()
	await frames(40)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/build2_tagtip.png")
	bot.aim = Vector2(960, 300)
	game.dev_action("deck4", null)
	await frames(30)
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/build2_case4.png")
	game.lv.magnet = 2
	game.offers = [{"type": "school", "id": "magnet", "level": 2}]
	game.picking = true
	game.wave_ctl.pick_state = 1
	game.choose(0)
	await frames(100)
	check(game.picking and game.offers.size() == 2 and game.offers[0].id == "magnet_a", "Lv3 magnet: black hole or repulse")
	await RenderingServer.frame_post_draw
	Cap.save(root, "res://proofs/build2_evo.png")
	print("BUILD2 CHECK " + ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit()
