class_name Build
extends Node2D
# The build's second layer (2026-12-08 sample, design/构筑系统方案_20261208.md):
# - tags: every school and most relics carry one or two; holding two of a tag
#   turns on a small bonus (four: later);
# - evolutions: the split and bounce schools, at Lv3, offer one of two;
# - linking cards: relics that feed one another (a bounce is a split's food,
#   a kill makes a split...), and two that read their neighbours in the case,
#   so the order of the relics matters.
# Counters that grow keep for the whole run (saved with it).

const TAG_ORDER := ["recall", "path", "split", "kill", "timing", "control", "move", "guard"]
const TAG_NAME := {"recall": ["回收", "RECALL"], "path": ["弹道", "TRAJECTORY"], "split": ["分裂", "SPLIT"], "kill": ["击杀", "KILL"],
	"timing": ["时机", "TIMING"], "control": ["操控", "CONTROL"], "move": ["身法", "MOVEMENT"], "guard": ["守护", "GUARD"]}
const SCHOOL_TAGS := {"bounce": ["path"], "split": ["split"], "orbit": ["guard"], "magnet": ["control"], "blast": ["kill"],
	"charge": ["timing"], "shadow": ["recall"], "chain": ["split"], "possess": ["control"], "walk": ["move"]}
const RELIC_TAGS := {
	"keen_edge": ["recall"], "zero_point": ["recall"], "chain": ["recall"], "zeroblade": ["recall"], "eclipse": ["recall"], "singularity": ["recall"], "encore": ["recall"],
	"edge": ["path"], "mirror": ["path"], "refract": ["path"], "sniper": ["path"], "long_barrel": ["path"], "crossfire": ["path"],
	"twin": ["split"], "homing_spark": ["split"], "overkill": ["split"], "spark": ["split"],
	"aftershock": ["kill"], "reaper": ["kill"], "hunter": ["kill"], "echo": ["kill"], "afterburn": ["kill"],
	"downbeat": ["timing"], "beat_heart": ["timing"], "crescendo": ["timing"], "focus_lens": ["timing"], "critical": ["timing"], "first_blood": ["timing"],
	"gravity": ["control"], "magnetic_tip": ["control"], "time_lord": ["control"], "leech_ward": ["control"], "stillheart": ["control"], "deep_focus": ["control"],
	"lightstep": ["move"], "swift_feet": ["move"], "lean": ["move"],
	"thick": ["guard"], "undying": ["guard"], "phoenix": ["guard"], "grit": ["guard"], "second_wind": ["guard"], "vampire": ["guard"], "fortress": ["guard"], "mirror_skin": ["guard"], "brace": ["guard"],
	# the linking cards
	"echo_room": ["path"], "fission_pile": ["split"], "notch": ["path"], "prism_split": ["split", "path"], "chain_react": ["kill", "split"], "full_house": ["recall"],
}
const EVOS := {"split": ["split_a", "split_b"], "bounce": ["bounce_a", "bounce_b"]}
const EVO_TEXT := {
	"split_a": ["裂变", "FISSION", "射出的子弹分裂时分出 4 颗，单颗伤害降到 60%。", "A fired round splits into 4, each at 60% damage."],
	"split_b": ["归巢", "HOMING", "分裂弹出生后会拐向最近的敌人，回收时沿新路线返回。", "Split rounds bend toward the nearest enemy, and come home along the bent path."],
	"bounce_a": ["弹幕墙", "BARRAGE", "射出的子弹反弹次数 +3，每反弹一次，这颗子弹伤害 +10%。", "Fired rounds bounce 3 more times; each bounce raises that round's damage by 10%."],
	"bounce_b": ["折返", "RICOCHET", "子弹反弹时，会朝前方最近的敌人折射。", "A bouncing round turns toward the nearest enemy in front of the wall."],
}
const ECHO_PER := 0.02        # echo room: +2% a stack on a recall
const PILE_FULL := 50
const NOTCH_LIFE := 20.0
const NOTCH_R := 24.0
const NOTCH_BLAST := 60.0
const NOTCH_DMG := 20.0
const FULL_AT := 10

var game
var evo := {}                # school -> chosen evolution id
var echo := 0                # echo room's stacks
var echo_k := 1.0            # this recall's echo multiplier
var pile := 0                # fission pile's count
var pile_ready := false
var pile_live := false       # this recall doubles split rounds
var notches: Array = []      # {p, age, used}
var full_on := false         # full house reached in this recall
var chain_n := 0             # trigger pops in a row (the pitch climbs)
var chain_t := -10.0


func _init() -> void:
	z_index = 2
	z_as_relative = false


func reset() -> void:
	evo.clear()
	echo = 0
	echo_k = 1.0
	pile = 0
	pile_ready = false
	pile_live = false
	notches.clear()
	full_on = false


func save() -> Dictionary:
	return {"evo": evo.duplicate(), "echo": echo, "pile": pile, "pile_ready": pile_ready}


func load_from(d: Dictionary) -> void:
	evo = (d.get("evo", {}) as Dictionary).duplicate()
	echo = int(d.get("echo", 0))
	pile = int(d.get("pile", 0))
	pile_ready = bool(d.get("pile_ready", false))


# ---------------------------------------------------------------- tags
static func tags_of(type: String, id: String) -> Array:
	if type == "school":
		return SCHOOL_TAGS.get(id, [])
	if type == "relic":
		return RELIC_TAGS.get(id, [])
	return []


static func tag_name(tag: String) -> String:
	return TAG_NAME[tag][0] if Txt.zh else TAG_NAME[tag][1]


static func tags_text(type: String, id: String) -> String:
	var out: PackedStringArray = []
	for t in tags_of(type, id):
		out.append(tag_name(t))
	return "·".join(out)


func counts() -> Dictionary:
	var c := {}
	for k in Cards.SCHOOLS:
		if game.lv.get(k, 0) > 0:
			for t in SCHOOL_TAGS.get(k, []):
				c[t] = c.get(t, 0) + 1
	for id in game.relics:
		for t in RELIC_TAGS.get(id, []):
			c[t] = c.get(t, 0) + 1
	return c


func tag2(tag: String) -> bool:
	return counts().get(tag, 0) >= 2


# ---------------------------------------------------------------- the case's order
# How strongly a relic works: twice over with the photocopy on its right, a
# quarter more beside a parallel whose two neighbours share a tag.
func k(id: String) -> float:
	var r: Array = game.relics
	var i := r.find(id)
	if i < 0:
		return 1.0
	var m := 1.0
	if i + 1 < r.size() and r[i + 1] == "photocopy":
		m *= 2.0
	for p in r.size():
		if r[p] == "parallel" and (i == p - 1 or i == p + 1) and _parallel_on(p):
			m *= 1.25
	return m


func _parallel_on(p: int) -> bool:
	var r: Array = game.relics
	if p <= 0 or p + 1 >= r.size():
		return false
	for t in RELIC_TAGS.get(r[p - 1], []):
		if t in RELIC_TAGS.get(r[p + 1], []):
			return true
	return false


# A relic's number with its place in the case applied: a multiplier grows on
# what it adds (x1.5 copied is x2), anything else simply scales.
func scaled(id: String, v: float) -> float:
	var m := k(id)
	if m == 1.0:
		return v
	if Cards.STARS.has(id) and String(Cards.STARS[id][0]).begins_with("×"):
		return 1.0 + (v - 1.0) * m
	return v * m


# ---------------------------------------------------------------- what the tags and evolutions change
# Barrage's +3 is for the rounds you fire, not their split-offs (the screen
# filled with ricocheting fragments in the first test run).
func bounce_count(child: bool = false) -> int:
	return game.lv.bounce + (1 if tag2("path") else 0) + (3 if evo.get("bounce", "") == "bounce_a" and not child else 0)


func split_fall() -> float:
	if evo.get("split", "") == "split_a":
		return 0.6
	return 0.9 if tag2("split") else Bullets.SPLIT_FALL


# Fission makes four only out of a fired round; its split-offs split as before.
func split_n(lvl: int, gen: int = 0) -> int:
	if evo.get("split", "") == "split_a" and gen == 0:
		return 4
	return 3 if lvl >= 3 else 2


func split_gens() -> int:
	return 2


func return_speed() -> float:
	return 1.15 if tag2("recall") else 1.0


func homing() -> bool:
	return evo.get("split", "") == "split_b"


# ---------------------------------------------------------------- evolutions
func start_evo(school: String) -> void:
	var o: Array = []
	for id in EVOS[school]:
		o.append({"type": "evo", "id": id, "school": school})
	game.offers = o
	game.picking = true
	game.hud.show_cards(o)
	game.sfx.play("relic", 0.8, -2.0)


static func evo_name(id: String) -> String:
	return EVO_TEXT[id][0] if Txt.zh else EVO_TEXT[id][1]


static func evo_desc(id: String) -> String:
	return EVO_TEXT[id][2] if Txt.zh else EVO_TEXT[id][3]


func wants_evo(school: String) -> bool:
	return EVOS.has(school) and game.lv.get(school, 0) >= 3 and not evo.has(school)


# ---------------------------------------------------------------- events
func on_bounce(b, at: Vector2) -> void:
	if game.has("echo_room"):
		echo += int(round(k("echo_room")))
	if game.has("notch") and not b.foe:
		notches.append({"p": at, "age": 0.0, "used": false})
		if notches.size() > 40:
			notches.remove_at(0)
	if evo.get("bounce", "") == "bounce_a":
		b.dmg *= 1.1


# Ricochet: a bounce turns toward the nearest enemy on the room's side of the wall.
func bounce_dir(at: Vector2, dir: Vector2, normal: Vector2) -> Vector2:
	if evo.get("bounce", "") != "bounce_b":
		return dir
	var best = null
	var bd := 700.0
	for e in game.enemies.list:
		if e.state == Enemies.ALIVE and (e.pos - at).dot(normal) > 0.0 and e.pos.distance_to(at) < bd:
			bd = e.pos.distance_to(at)
			best = e
	return (best.pos - at).normalized() if best != null else dir


func on_split(n: int) -> void:
	if game.has("fission_pile") and not pile_ready:
		pile += n
		if pile >= PILE_FULL:
			pile_ready = true
			pop("fission_pile", Txt.t("pile_full"))


# The moment you let go of Q, before the rounds turn home.
func on_recall_start() -> void:
	echo_k = 1.0
	if game.has("echo_room") and echo > 0:
		echo_k = 1.0 + ECHO_PER * echo
		pop("echo_room", "+%d%%" % roundi((echo_k - 1.0) * 100.0))
		echo = echo / 2
	pile_live = pile_ready
	if pile_live:
		pile_ready = false
		pile = 0
		pop("fission_pile", "×2")
	full_on = false
	for n in notches:
		n.used = false


# Multiplier on returning hits from these cards (inside Game.ret_mult).
func ret_k() -> float:
	var m := echo_k
	if game.has("full_house") and game.pass_hits >= FULL_AT:
		if not full_on:
			full_on = true
			pop("full_house", "×" + str(snappedf(1.0 + 0.5 * k("full_house"), 0.01)))
		m *= 1.0 + 0.5 * k("full_house")
	return m


# A returning round crossing a notch sets it off, once a recall.
func notch_cross(a: Vector2, b: Vector2) -> void:
	if notches.is_empty() or not game.has("notch"):
		return
	for n in notches:
		if n.used:
			continue
		var p: Vector2 = n.p
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < NOTCH_R:
			n.used = true
			var dmg := NOTCH_DMG * k("notch")
			for e in game.enemies.list:
				if e.state == Enemies.ALIVE and e.pos.distance_to(p) < NOTCH_BLAST + e.r:
					game.enemies.blast_hit(e, (e.pos - p).normalized(), dmg)
			game.fx.ring(p, 6.0, NOTCH_BLAST, 0.3, Pal.red(0.9, 2.4), 2.5)
			game.fx.flash(p, NOTCH_BLAST * 0.8, 0.15, Pal.red(0.5, 2.0))
			game.sfx.play("p_hit", 1.4, -8.0)
			pop("notch", "%d" % roundi(dmg))


func on_recall_kill(at: Vector2) -> void:
	if not game.has("chain_react"):
		return
	var away: Vector2 = (at - game.player.pos).normalized()
	for j in int(round(k("chain_react"))):
		game.bullets.spit(at, away.rotated(randf_range(-0.6, 0.6)))
	pop("chain_react", "+1")


# ---------------------------------------------------------------- feedback
# A card in the case answers when it works: its slot rings, its number rises
# above it, and cards answering one after another climb in pitch.
func pop(id: String, text: String) -> void:
	var i: int = game.relics.find(id)
	if i < 0:
		return
	game.hud.relic_trigger(i, text)
	var now: float = game.real_time
	chain_n = mini(chain_n + 1, 10) if now - chain_t < 0.7 else 0
	chain_t = now
	game.sfx.play("tick", 1.0 + 0.08 * chain_n, -7.0)


func step(dt: float) -> void:
	var i := 0
	while i < notches.size():
		notches[i].age += dt
		if notches[i].age > NOTCH_LIFE:
			notches.remove_at(i)
		else:
			i += 1
	if not notches.is_empty():
		queue_redraw()


func _draw() -> void:
	if notches.is_empty():
		return
	for n in notches:
		var a: float = (0.55 if not n.used else 0.2) * clampf((NOTCH_LIFE - n.age) / 2.0, 0.0, 1.0)
		var p: Vector2 = n.p
		draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), Pal.ink(a, 1.4), 2.0)
		draw_line(p + Vector2(-6, 6), p + Vector2(6, -6), Pal.ink(a * 0.6, 1.2), 1.2)
