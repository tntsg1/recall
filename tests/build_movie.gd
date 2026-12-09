extends SceneTree
# Records the bot playing chapter 1 with the build sample (scripts/build.gd):
# six linking cards in the case, split and bounce at Lv2, the first two picks
# taking them to Lv3 so both evolutions are offered. Ends after the climax.
# -> proofs/build_run.mp4
# Usage: tools/run_test.sh tests/build_movie.gd --fixed-fps 60 -- [out.mp4] [deck] [school1] [school2]
# (deck3 / deck4 are the second batch's samples; the two schools are the ones taken to Lv3)

const Rec = preload("res://tests/rec.gd")

var game
var rec
var brain
var frame := 0
var bot := {"move": Vector2.ZERO, "aim": Vector2(960, 300), "fire": false, "focus": false, "dash": false}
var out := "res://proofs/build_run.mp4"
var forced := 0
var was_picking := false
var deck := "deck"
var force: Array = ["split", "bounce"]


func _initialize() -> void:
	root.add_child(preload("res://tests/test_window.gd").new())
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		deck = args[1]
	if args.size() > 3:
		force = [args[2], args[3]]
	seed(202)
	Meta.test_mode = true
	game = load("res://scenes/main.tscn").instantiate()
	game.bot = bot
	root.add_child(game)
	brain = preload("res://tests/brain.gd").new(bot)
	rec = Rec.new()
	root.add_child(rec)


func _process(_dt: float) -> bool:
	frame += 1
	if frame == 2:
		rec.start(out, 60)
	if frame == 20:
		game.dev_god = true
		game.dev_action(deck, null)
	brain.think(game)
	# the first two picks: split, then bounce, to Lv3 (each opens its evolution)
	if game.picking and not was_picking and forced < 2 and game.offers.size() > 0 and game.offers[0].type != "evo":
		var sid: String = force[forced]
		forced += 1
		game.offers[0] = {"type": "school", "id": sid, "level": game.lv[sid]}
		game.hud.show_cards(game.offers)
		bot.erase("pick")
		bot["pick_wait"] = 50
	if game.picking and bot.has("pick_wait") and bot["pick_wait"] <= 1 and game.offers.size() > 0 and game.offers[0].type == "school" and forced > 0 and game.offers[0].id in force and game.lv[game.offers[0].id] == 2:
		bot.erase("pick_wait")
		bot["pick"] = 0
	was_picking = game.picking
	if frame > 1:
		rec.grab()
	var w = game.wave_ctl
	if (w.index >= Waves.REST and w.phase == Waves.CLEAR and w.t > 4.0) or frame > 60 * 60 * 4 or game.lost:
		rec.finish()
		print("BUILD MOVIE done at %.0fs  wave %d  evo %s  relics %s" % [frame / 60.0, w.index, str(game.build.evo), str(game.relics)])
		return true
	return false
