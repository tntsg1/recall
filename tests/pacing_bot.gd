extends SceneTree
# Headless: the bot plays chapter 1 to its boss, once as the long wave (Waves.ARC)
# and once the old way, logging every quarter second: time, wave, phase,
# enemies alive, intensity. Checks the long wave: picks only after waves 2-4
# and the breather, three climax parts, the breather's three with the repair.
# -> proofs/pacing_arc.csv, proofs/pacing_old.csv (tools/pacing_chart.py draws them)
# With story=N (2-12) it plays that chapter's long wave only -> proofs/pacing_arc_sN.csv
# Usage: $G --headless --path . -s tests/pacing_bot.gd --fixed-fps 60 [-- story=N]

const ALL := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
var game
var brain
var frame := 0
var bot := {"move": Vector2.ZERO, "aim": Vector2(960, 300), "fire": false, "focus": false, "dash": false, "plain": true}
var mode := 0          # 0 the long wave, 1 the old way
var rows: Array = []
var picks := {}
var parts := {}
var rest_ids: Array = []
var was_picking := false
var bad := 0
var story := 1
var stalls := 0
var stall_wave := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("story="):
			story = int(a.substr(6))
	_start()


func _start() -> void:
	if game:
		game.queue_free()
	Waves.ARC = ALL if mode == 0 else []
	seed(77)
	Meta.next_seed = 7777
	game = load("res://scenes/main.tscn").instantiate()
	game.bot = bot
	root.add_child(game)
	brain = preload("res://tests/brain.gd").new(bot)
	game.dev_god = true
	frame = 0
	rows = ["t,wave,phase,alive,intens"]
	picks = {}
	parts = {}
	rest_ids = []
	was_picking = false


func _process(_dt: float) -> bool:
	frame += 1
	if game == null or not game.is_inside_tree():
		return false
	var w = game.wave_ctl
	if story > 1 and w.index < 0 and Chapters.story(game.chapter) < story:
		while Chapters.story(game.chapter) < story:
			game.next_chapter()
		w = game.wave_ctl
	brain.think(game)
	# a wave the bot cannot finish (a choir it never takes in one beat...): after
	# 100 s the test clears the floor and says so (not the game's fault)
	if w.phase == Waves.FIGHT and w.index < Waves.BOSS and w.index != stall_wave and w.t > 100.0:
		stall_wave = w.index
		stalls += 1
		var left := []
		for e in game.enemies.list:
			if e.state != Enemies.DEAD:
				left.append([e.kind, e.pos.round(), e.hp, e.rail, e.elite, game.arena.is_free(e.pos, 4.0)])
				e.state = Enemies.DEAD
		print("  stall at wave %d, cleared kinds %s" % [w.index, str(left)])
	if game.picking and not was_picking:
		picks[w.index] = picks.get(w.index, 0) + 1
		print("  pick at wave %d phase %d t %.1f bonus %d extra %s offers %s" % [w.index, w.phase, frame / 60.0, game.rooms.bonus, str(game.extra_pick), str(game.offers.map(func(o): return o.get("id", "?")))])
		if mode == 0 and w.index == Waves.REST:
			for o in game.offers:
				rest_ids.append(o.id)
	was_picking = game.picking
	if mode == 0 and w.index == Waves.CLIMAX and w.phase == Waves.FIGHT:
		parts[w.seg] = true
	if frame % 15 == 0:
		rows.append("%.2f,%d,%d,%d,%.3f" % [frame / 60.0, w.index, w.phase, game.enemies.remaining(), game.intens])
	# (a boss the bot downs inside that time: stop at its clear, before the ride on)
	var done: bool = w.index >= Waves.BOSS and (w.phase == Waves.CLEAR or (w.phase == Waves.FIGHT and w.t > 25.0))
	if done or game.lost or frame > 60 * 60 * 12:
		var f := FileAccess.open("res://proofs/pacing_%s.csv" % (("arc" if story == 1 else "arc_s%d" % story) if mode == 0 else "old"), FileAccess.WRITE)
		f.store_string("\n".join(rows))
		f.close()
		print("MODE %s story %d reached wave %d at %.0fs picks %s" % ["arc" if mode == 0 else "old", story, w.index, frame / 60.0, str(picks)])
		if mode == 0:
			print("  climax parts seen %s  breather offers %s" % [str(parts.keys()), str(rest_ids)])
			for k in picks:
				if not k in [2, 3, 4, Waves.REST]:
					bad += 1
			for k in [2, 3, 4, Waves.REST]:
				if not picks.has(k):
					bad += 1
			if parts.size() != 3 or not ("rest_mend" in rest_ids) or rest_ids.size() != 3:
				bad += 1
			if w.index < Waves.BOSS:
				bad += 1
		mode += 1
		if mode >= 2 or story > 1:
			Waves.ARC = ALL
			print("pacing story %d bad %d stalls %d" % [story, bad, stalls])
			print("pacing ok" if bad == 0 else "pacing FAIL")
			quit()
			return true
		_start()
	return false
