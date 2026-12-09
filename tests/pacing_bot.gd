extends SceneTree
# Headless: the bot plays chapter 1 to its boss, once as the long wave (Waves.ARC)
# and once the old way, logging every quarter second: time, wave, phase,
# enemies alive, intensity. Checks the long wave: picks only after waves 2-4
# and the breather, three climax parts, the breather's three with the repair.
# -> proofs/pacing_arc.csv, proofs/pacing_old.csv (tools/pacing_chart.py draws them)
# Usage: $G --headless --path . -s tests/pacing_bot.gd --fixed-fps 60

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


func _initialize() -> void:
	_start()


func _start() -> void:
	if game:
		game.queue_free()
	Waves.ARC = [1] if mode == 0 else []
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
	brain.think(game)
	var w = game.wave_ctl
	if game.picking and not was_picking:
		picks[w.index] = picks.get(w.index, 0) + 1
		if mode == 0 and w.index == Waves.REST:
			for o in game.offers:
				rest_ids.append(o.id)
	was_picking = game.picking
	if mode == 0 and w.index == Waves.CLIMAX and w.phase == Waves.FIGHT:
		parts[w.seg] = true
	if frame % 15 == 0:
		rows.append("%.2f,%d,%d,%d,%.3f" % [frame / 60.0, w.index, w.phase, game.enemies.remaining(), game.intens])
	var done: bool = w.index >= Waves.BOSS and w.phase == Waves.FIGHT and w.t > 25.0
	if done or game.lost or frame > 60 * 60 * 12:
		var f := FileAccess.open("res://proofs/pacing_%s.csv" % ("arc" if mode == 0 else "old"), FileAccess.WRITE)
		f.store_string("\n".join(rows))
		f.close()
		print("MODE %s reached wave %d at %.0fs picks %s" % ["arc" if mode == 0 else "old", w.index, frame / 60.0, str(picks)])
		if mode == 0:
			print("  climax parts seen %s  breather offers %s" % [str(parts.keys()), str(rest_ids)])
			if picks.has(0) or picks.has(1) or not picks.has(2) or not picks.has(4) or not picks.has(Waves.REST):
				bad += 1
			if parts.size() != 3 or not ("rest_mend" in rest_ids) or rest_ids.size() != 3:
				bad += 1
			if w.index < Waves.BOSS:
				bad += 1
		mode += 1
		if mode >= 2:
			Waves.ARC = [1]
			print("pacing bad ", bad)
			print("pacing ok" if bad == 0 else "pacing FAIL")
			quit()
			return true
		_start()
	return false
