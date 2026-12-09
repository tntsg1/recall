class_name Build
extends Node2D
# The build's second layer (design/构筑系统方案_20261208.md):
# - tags: every school and most relics carry one or two; holding two of a tag
#   turns on a small bonus, four a bigger one;
# - evolutions: every school, at Lv3, offers one of two;
# - linking cards: relics that feed one another (a bounce is a split's food,
#   a kill makes a split...), cards that grow over the run, and cards that read
#   their place in the case, so the order of the relics matters.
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
	"shell_book": ["recall"], "epitaph": ["kill"], "metronome": ["timing"], "host_roll": ["control"], "resonance": ["timing"], "afterglow": ["timing"],
	"loop_mag": ["move"], "ignite": ["move"], "prey": ["kill", "control"], "all_in": ["kill"],
}
const EVOS := {"split": ["split_a", "split_b"], "bounce": ["bounce_a", "bounce_b"], "orbit": ["orbit_a", "orbit_b"],
	"magnet": ["magnet_a", "magnet_b"], "blast": ["blast_a", "blast_b"], "charge": ["charge_a", "charge_b"],
	"shadow": ["shadow_a", "shadow_b"], "chain": ["chain_a", "chain_b"], "possess": ["possess_a", "possess_b"], "walk": ["walk_a", "walk_b"]}
const EVO_TEXT := {
	"split_a": ["裂变", "FISSION", "射出的子弹分裂时分出 4 颗，单颗伤害降到 60%。", "A fired round splits into 4, each at 60% damage."],
	"split_b": ["归巢", "HOMING", "分裂弹出生后会拐向最近的敌人，回收时沿新路线返回。", "Split rounds bend toward the nearest enemy, and come home along the bent path."],
	"bounce_a": ["弹幕墙", "BARRAGE", "射出的子弹反弹次数 +3，每反弹一次，这颗子弹伤害 +10%。", "Fired rounds bounce 3 more times; each bounce raises that round's damage by 10%."],
	"bounce_b": ["折返", "RICOCHET", "子弹反弹时，会朝前方最近的敌人折射。", "A bouncing round turns toward the nearest enemy in front of the wall."],
	"orbit_a": ["卫星", "SATELLITES", "最多 6 颗环绕子弹常驻身边，不会到时离开；按左键照样能射出去。", "Up to 6 circling rounds stay with you for good; left click still fires them."],
	"orbit_b": ["投射", "SLINGSHOT", "环绕结束时，环绕的子弹全部射向最近的敌人，嵌在那里等你再回收。", "When the circling ends, every ring round flies at the nearest enemy and embeds there, ready to recall."],
	"magnet_a": ["黑洞", "BLACK HOLE", "嵌入的子弹周围 46 像素内的敌人，每秒受到 16 点伤害。", "Enemies within 46 px of an embedded round take 16 damage a second."],
	"magnet_b": ["排斥", "REPULSE", "回收贯穿时把敌人远远推开，撞上墙的敌人再受 30 点伤害。", "A returning pierce hurls the enemy away; one that hits a wall takes 30 more."],
	"blast_a": ["连环爆", "CHAIN BLAST", "每次爆炸后，范围外最近的一个敌人身上再炸一次，伤害相同（不再继续）。", "After each blast, the nearest enemy outside it blows up too, for the same damage (once)."],
	"blast_b": ["定向爆破", "SHAPED CHARGE", "爆炸改成沿返程方向的锥形，射程更远，伤害 ×2。", "The blast becomes a cone along the way home: longer reach, double damage."],
	"charge_a": ["满载", "FULL LOAD", "嵌入的前 3 秒不蓄能，之后蓄能速度 ×3，增幅上限提高到 +600%。", "No charge for the first 3 s embedded, then charge builds 3× as fast, up to +600%."],
	"charge_b": ["快充", "QUICK CHARGE", "蓄能速度 ×2，增幅上限不变（+200%）。", "Charge builds twice as fast, to the same +200% cap."],
	"shadow_a": ["双影", "TWIN SHADOW", "每颗影弹后面再跟 1 颗影弹（不再继续）。", "Every shadow round is followed by one more (once)."],
	"shadow_b": ["实影", "SOLID SHADOW", "影弹不跟着回来，而是留在原处嵌着，下次回收时再飞回来。", "Shadow rounds stay embedded where the round was, and fly home on your next recall."],
	"chain_a": ["闪电网", "LIGHTNING NET", "弹跳次数 +3，每跳伤害 50%。", "3 more arcs, each at 50% damage."],
	"chain_b": ["重锤", "SLEDGEHAMMER", "只跳 1 次，但这一跳伤害 200%。", "Only 1 arc, but it deals 200% damage."],
	"possess_a": ["群附", "SWARM SEIZE", "附身结束的自爆范围 ×1.5，并给炸到的敌人都打上标记。", "The shell's last blast is 1.5× as wide, and marks every enemy it catches."],
	"possess_b": ["深附", "DEEP SEIZE", "附身时间 ×2，招式伤害 +50%。", "Possession lasts twice as long, and its moves deal 50% more damage."],
	"walk_a": ["光速", "LIGHTSPEED", "穿行之后的冷却时间减半。", "The cooldown after a run is halved."],
	"walk_b": ["光墙", "LIGHT WALL", "光痕持续时间 ×3，碰到光痕的敌人移动速度减半。", "Light scars last 3× as long, and enemies touching one move at half speed."],
}
# What two and four of a tag give (shown on the tag's tooltip).
const TAG_BONUS := {
	"recall": ["返程速度 +15%", "每次回收的前 3 颗子弹各留 1 颗影弹", "Return speed +15%", "The first 3 rounds of each recall leave a shadow round each"],
	"path": ["反弹次数 +1", "每反弹或折一次，这颗子弹回收伤害 +15%", "+1 bounce", "Each bounce or bend adds 15% to that round's recall"],
	"split": ["分裂弹伤害 80% → 90%", "分裂弹击杀时再分出 2 颗", "Split rounds 80% → 90%", "A split round's kill splits off 2 more"],
	"kill": ["击杀时波次计时 −0.3 秒", "击杀时冲击波 20 伤害", "Each kill takes 0.3 s off the wave clock", "Each kill sends out a 20-damage shockwave"],
	"timing": ["踩点判定加宽 50%", "每 8 拍嵌入弹放一次脉冲", "Beat window 50% wider", "Every 8 beats the embedded rounds pulse"],
	"control": ["附身时间 +1 秒", "自爆伤害 ×2，标记时间 +50%", "Possession +1 s", "Shell blast ×2, marks last 50% longer"],
	"move": ["闪避冷却 −20%", "光痕持续 ×2，闪避穿过敌人造成 20 伤害", "Dash cooldown −20%", "Light scars last 2×, dashing through an enemy deals 20"],
	"guard": ["受伤后无敌 +0.5 秒", "每章 1 次免伤", "+0.5 s invulnerable after a hit", "One hit a chapter is cancelled"],
}
const ECHO_PER := 0.02        # echo room: +2% a stack on a recall
const PILE_FULL := 50
const NOTCH_LIFE := 20.0
const NOTCH_R := 24.0
const NOTCH_BLAST := 60.0
const NOTCH_DMG := 20.0
const FULL_AT := 10
const BOOK_PER := 0.0002      # shell book: +0.02% recall damage per round recalled (whole run)
const TOMB_PER := 0.001       # epitaph: +0.1% all damage per kill (whole run)
const METRO_PER := 0.15
const METRO_MAX := 10
const HOST_PER := 0.08
const AFTERGLOW := 0.3
const AFTERGLOW_T := 2.0
const LOOP_AT := 8
const ALL_IN := 3.0
const ENSEMBLE_PER := 0.05
const RESO_DMG := 8.0
const RESO_R := 40.0
const HOLE_R := 46.0
const HOLE_DPS := 16.0
const REPEL_DMG := 30.0
const SHOCK_DMG := 20.0
const SHOCK_R := 80.0
const DASH_DMG := 20.0
const SAT_MAX := 6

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
var shells := 0              # shell book: rounds recalled while it was held
var tomb := 0                # epitaph: kills while it was held
var metro := 0               # metronome: on-beat recalls in a row
var metro_live := 0          # ...as counted for the recall under way
var hosts: Array = []        # host roll: kinds seized while it was held
var guard_used := false      # four Guard: this chapter's hit already cancelled
var release_t := -99.0       # real time of the last recall (afterglow)
var all_in_shot := false     # the shot being fired is the magazine's last
var shock_busy := false      # a Kill shockwave's own kills send no more
var hole_t := 0.0
var dash_hit := {}           # four Movement: who this dash has already cut
var lit := {}                # tag -> real time its count last reached 2 or 4 (the HUD's flash)
var _last_counts := {}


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
	shells = 0
	tomb = 0
	metro = 0
	metro_live = 0
	hosts.clear()
	guard_used = false


func save() -> Dictionary:
	return {"evo": evo.duplicate(), "echo": echo, "pile": pile, "pile_ready": pile_ready,
		"shells": shells, "tomb": tomb, "metro": metro, "hosts": hosts.duplicate(), "guard_used": guard_used}


func load_from(d: Dictionary) -> void:
	evo = (d.get("evo", {}) as Dictionary).duplicate()
	echo = int(d.get("echo", 0))
	pile = int(d.get("pile", 0))
	pile_ready = bool(d.get("pile_ready", false))
	shells = int(d.get("shells", 0))
	tomb = int(d.get("tomb", 0))
	metro = int(d.get("metro", 0))
	hosts = (d.get("hosts", []) as Array).duplicate()
	guard_used = bool(d.get("guard_used", false))


func ev(school: String) -> String:
	return evo.get(school, "")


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


static func tag_bonus(tag: String, four: bool) -> String:
	var b: Array = TAG_BONUS[tag]
	return b[(1 if four else 0) + (0 if Txt.zh else 2)]


func counts() -> Dictionary:
	var c := {}
	for k in Cards.SCHOOLS:
		if game.lv.get(k, 0) > 0:
			for t in SCHOOL_TAGS.get(k, []):
				c[t] = c.get(t, 0) + 1
	for id in game.relics:
		for t in RELIC_TAGS.get(id, []):
			c[t] = c.get(t, 0) + 1
	if last_train_on():
		# the last train: in the rightmost slot, every tag you hold counts one more
		for t in c:
			c[t] += 1
	return c


func last_train_on() -> bool:
	var r: Array = game.relics
	return r.size() == Cards.RELIC_SLOTS and r[Cards.RELIC_SLOTS - 1] == "last_train"


func tag2(tag: String) -> bool:
	return counts().get(tag, 0) >= 2


func tag4(tag: String) -> bool:
	return counts().get(tag, 0) >= 4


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


# The small number a growing card shows in its slot's corner ("" for none).
func badge(id: String) -> String:
	match id:
		"shell_book":
			return _pct(BOOK_PER * shells * k(id) * 100.0)
		"epitaph":
			return _pct(TOMB_PER * tomb * k(id) * 100.0)
		"metronome":
			return "+%d%%" % roundi(METRO_PER * metro * k(id) * 100.0) if metro > 0 else ""
		"host_roll":
			return "+%d%%" % roundi(HOST_PER * hosts.size() * k(id) * 100.0) if not hosts.is_empty() else ""
		"echo_room":
			return str(echo) if echo > 0 else ""
		"fission_pile":
			return "%d/%d" % [pile, PILE_FULL] if not pile_ready else "×2"
		"ensemble":
			return "+%d%%" % roundi(ENSEMBLE_PER * counts().size() * k(id) * 100.0)
	return ""


# A slot is 40 px wide: one decimal only while the number is small.
static func _pct(v: float) -> String:
	return "+%s%%" % (Cards.num(snappedf(v, 0.1)) if v < 10.0 else str(roundi(v)))


# ---------------------------------------------------------------- what the tags and evolutions change
# Barrage's +3 is for the rounds you fire, not their split-offs (the screen
# filled with ricocheting fragments in the first test run).
func bounce_count(child: bool = false) -> int:
	return game.lv.bounce + (1 if tag2("path") else 0) + (3 if ev("bounce") == "bounce_a" and not child else 0)


func split_fall() -> float:
	if ev("split") == "split_a":
		return 0.6
	return 0.9 if tag2("split") else Bullets.SPLIT_FALL


# Fission makes four only out of a fired round; its split-offs split as before.
func split_n(lvl: int, gen: int = 0) -> int:
	if ev("split") == "split_a" and gen == 0:
		return 4
	return 3 if lvl >= 3 else 2


func split_gens() -> int:
	return 2


func return_speed() -> float:
	return 1.15 if tag2("recall") else 1.0


func homing() -> bool:
	return ev("split") == "split_b"


# Charge school: how much harder a round comes back after `life` seconds in.
func charge_k(cl: int, life: float) -> float:
	match ev("charge"):
		"charge_a":
			return 1.0 + minf(6.0, 0.3 * maxf(0.0, life - 3.0))
		"charge_b":
			return 1.0 + minf(2.0, 0.2 * life)
	return 1.0 + 0.1 * minf(life, 10.0 if cl == 1 else 20.0)


# Chain school: [arcs, share of the hit each arc deals].
func chain_arcs(lvl: int) -> Array:
	match ev("chain"):
		"chain_a":
			return [lvl + 3, 0.5]
		"chain_b":
			return [1, 2.0]
	return [lvl, [0.0, 0.5, 0.6, 0.75][lvl]]


# Light scars (the Lightrun school), in sim seconds.
func burn_life() -> float:
	return Lightwalk.BURN_LIFE * (3.0 if ev("walk") == "walk_b" else 1.0) * (2.0 if tag4("move") else 1.0)


# Damage on everything (epitaph, ensemble), inside Game.gun_dmg.
func dmg_k() -> float:
	var m := 1.0
	if game.has("epitaph") and tomb > 0:
		m *= 1.0 + TOMB_PER * tomb * k("epitaph")
	if game.has("ensemble"):
		m *= 1.0 + ENSEMBLE_PER * counts().size() * k("ensemble")
	return m


# Outbound damage (afterglow, all-in), inside Game.out_dmg.
func out_k() -> float:
	var m := 1.0
	if game.has("afterglow") and game.real_time - release_t < AFTERGLOW_T:
		m *= 1.0 + AFTERGLOW * k("afterglow")
	if all_in_shot:
		m *= 1.0 + (ALL_IN - 1.0) * k("all_in")
	return m


# A seized shell's moves (host roll), inside Possess.power.
func possess_k() -> float:
	var m := 1.5 if ev("possess") == "possess_b" else 1.0
	if game.has("host_roll") and not hosts.is_empty():
		m *= 1.0 + HOST_PER * hosts.size() * k("host_roll")
	return m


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
	if ev("bounce") == "bounce_a":
		b.dmg *= 1.1


# Ricochet: a bounce turns toward the nearest enemy on the room's side of the wall.
func bounce_dir(at: Vector2, dir: Vector2, normal: Vector2) -> Vector2:
	if ev("bounce") != "bounce_b":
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


# Q let go, before the rounds leave their walls (resonance needs them still in).
func before_recall(on_beat: bool) -> void:
	if not (game.has("resonance") and on_beat):
		return
	var n := 0
	var dmg: float = RESO_DMG * k("resonance") * game.gun_dmg()
	for b in game.bullets.list:
		if b.state != Bullets.EMBED or b.foe or b.dark_by != 0:
			continue
		n += 1
		# every "when it embeds" effect goes again, and the round itself rings
		if game.has("spark"):
			game.on_embed(b, Vector2.UP)
		for e in game.enemies.list:
			if e.state == Enemies.ALIVE and e.pos.distance_to(b.pos) < RESO_R + e.r:
				game.enemies.blast_hit(e, (e.pos - b.pos).normalized(), dmg, false)
		if n <= 40:
			game.fx.ring(b.pos, 4.0, RESO_R, 0.25, Pal.red(0.8, 2.2), 1.5)
	if n > 0:
		pop("resonance", "×%d" % n)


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


# After the rounds are on their way (n of them), knowing whether it was on the beat.
func after_release(n: int, on_beat: bool) -> void:
	release_t = game.real_time
	if game.has("shell_book"):
		shells += n
		pop("shell_book", badge("shell_book"))
	metro_live = 0
	if game.has("metronome"):
		metro = mini(METRO_MAX, metro + 1) if on_beat else 0
		metro_live = metro
		if metro > 0:
			pop("metronome", badge("metronome"))
		else:
			pop("metronome", "0")
	if game.has("loop_mag") and n >= LOOP_AT and game.player.dash_cd > 0.0:
		game.player.dash_cd = 0.0
		pop("loop_mag", "↺")
	if game.has("afterglow"):
		pop("afterglow", "+%d%%" % roundi(AFTERGLOW * k("afterglow") * 100.0))


# Multiplier on returning hits from these cards (inside Game.ret_mult).
func ret_k() -> float:
	var m := echo_k
	if game.has("full_house") and game.pass_hits >= FULL_AT:
		if not full_on:
			full_on = true
			pop("full_house", "×" + str(snappedf(1.0 + 0.5 * k("full_house"), 0.01)))
		m *= 1.0 + 0.5 * k("full_house")
	if game.has("shell_book") and shells > 0:
		m *= 1.0 + BOOK_PER * shells * k("shell_book")
	if metro_live > 0 and game.has("metronome"):
		m *= 1.0 + METRO_PER * metro_live * k("metronome")
	return m


# A returning round crossing a notch sets it off, once a recall; crossing a
# light scar with ignite held, the round itself burns hotter.
func notch_cross(a: Vector2, b: Vector2, rb = null) -> void:
	if rb != null and game.has("ignite") and not rb.ignited:
		_ignite(a, b, rb)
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


func _ignite(a: Vector2, b: Vector2, rb) -> void:
	for br in game.lightwalk.burns:
		var pts: PackedVector2Array = br.pts
		for i in pts.size() - 1:
			var cp := Geometry2D.get_closest_points_between_segments(a, b, pts[i], pts[i + 1])
			if cp[0].distance_to(cp[1]) < Lightwalk.BURN_R:
				rb.ignited = true
				rb.dmg *= 1.0 + k("ignite")
				game.fx.flash(cp[0], 26.0, 0.15, Pal.red(0.8, 2.4))
				pop("ignite", "×%s" % Cards.num(1.0 + k("ignite")))
				return


func on_recall_kill(at: Vector2) -> void:
	if not game.has("chain_react"):
		return
	var away: Vector2 = (at - game.player.pos).normalized()
	for j in int(round(k("chain_react"))):
		game.bullets.spit(at, away.rotated(randf_range(-0.6, 0.6)))
	pop("chain_react", "+1")


# Any enemy's death (Enemies._die): the epitaph grows, a marked one is prey,
# and four Kill cards send a shockwave.
func on_die(e) -> void:
	if game.has("epitaph"):
		tomb += 1
		if tomb % 10 == 0:
			pop("epitaph", badge("epitaph"))
	if game.has("prey") and game.possess.marks.has(e.id):
		_prey(e.pos)
	if tag4("kill") and not shock_busy:
		shock_busy = true
		var dmg: float = SHOCK_DMG * game.gun_dmg()
		game.fx.ring(e.pos, 6.0, SHOCK_R, 0.25, Pal.ink(0.8, 1.8), 1.5)
		for o in game.enemies.list:
			if o != e and o.state == Enemies.ALIVE and o.pos.distance_to(e.pos) < SHOCK_R + o.r:
				game.enemies.blast_hit(o, (o.pos - e.pos).normalized(), dmg)
		shock_busy = false


# Prey: the three embedded rounds nearest a marked enemy's death each spit a split round at it.
func _prey(at: Vector2) -> void:
	var near: Array = []
	for b in game.bullets.list:
		if b.state == Bullets.EMBED and not b.foe:
			near.append(b)
	near.sort_custom(func(x, y) -> bool: return x.pos.distance_squared_to(at) < y.pos.distance_squared_to(at))
	var n := mini(3 * int(round(k("prey"))), near.size())
	for i in n:
		game.bullets.spit(near[i].pos, (at - near[i].pos).normalized())
	if n > 0:
		pop("prey", "+%d" % n)


# Four Split cards: a split round's kill splits off two more.
func on_child_kill(at: Vector2, dir: Vector2) -> void:
	for side in [-0.4, 0.4]:
		game.bullets.spit(at, dir.rotated(side))


func on_seize(kind: int) -> void:
	if game.has("host_roll") and not hosts.has(kind):
		hosts.append(kind)
		pop("host_roll", badge("host_roll"))


# Four Guard cards: the chapter's first hit is cancelled.
func guard_save() -> bool:
	if guard_used or not tag4("guard"):
		return false
	guard_used = true
	game.player.invuln = 0.8
	game.hud.flash_text(tag_name("guard") + " ×4")
	game.fx.ring(game.player.pos, 10.0, 100.0, 0.4, Pal.ink(1.0, 2.0), 3.0)
	game.sfx.play("shield", 1.1, -2.0)
	return true


# Magnet's Repulse: a body thrown into a wall.
func repel_slam(e, at: Vector2, n: Vector2) -> void:
	game.fx.sparks(at, n, 8, Pal.red(1.0, 2.2), 480.0, 0.22, 0.9)
	game.fx.ring(at, 4.0, 36.0, 0.22, Pal.red(0.8, 2.0), 1.5)
	game.sfx.play("p_bounce", randf_range(0.95, 1.08), -6.0)
	game.cam.add_trauma(0.08)
	game.enemies.blast_hit(e, n * 0.2, REPEL_DMG * game.gun_dmg())


# ---------------------------------------------------------------- feedback
# A card in the case answers when it works: its slot shakes and rings, its
# number rises above it, and cards answering one after another climb in pitch.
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
	_watch_counts()
	if ev("magnet") == "magnet_a":
		_black_holes(dt)
	if tag4("move"):
		_dash_cut()
	if not notches.is_empty() or ev("magnet") == "magnet_a":
		queue_redraw()


# A tag reaching two or four: the HUD flashes it, and a tick sounds.
func _watch_counts() -> void:
	var c := counts()
	for t in c:
		var was: int = _last_counts.get(t, 0)
		var now: int = c[t]
		if (was < 2 and now >= 2) or (was < 4 and now >= 4):
			lit[t] = game.real_time
			game.sfx.play("tick", 1.5 if now >= 4 else 1.25, -5.0)
	_last_counts = c


func _black_holes(dt: float) -> void:
	hole_t -= dt
	if hole_t > 0.0:
		return
	hole_t += 0.25
	var dmg: float = HOLE_DPS * 0.25 * game.gun_dmg()
	for b in game.bullets.list:
		if b.state != Bullets.EMBED or b.foe:
			continue
		for e in game.enemies.list:
			if e.state == Enemies.ALIVE and e.pos.distance_to(b.pos) < HOLE_R + e.r:
				game.enemies.blast_hit(e, Vector2.ZERO, dmg, false)


func _dash_cut() -> void:
	var pl = game.player
	if pl.dash_t <= 0.0:
		dash_hit.clear()
		return
	for e in game.enemies.list:
		if e.state == Enemies.ALIVE and not dash_hit.has(e.id) and e.pos.distance_to(pl.pos) < Player.R + e.r:
			dash_hit[e.id] = true
			game.fx.sparks(e.pos, pl.dash_dir, 6, Pal.you(1.0, 2.0), 420.0, 0.18, 0.7)
			game.enemies.blast_hit(e, pl.dash_dir, DASH_DMG * game.gun_dmg())


func _draw() -> void:
	for n in notches:
		var a: float = (0.55 if not n.used else 0.2) * clampf((NOTCH_LIFE - n.age) / 2.0, 0.0, 1.0)
		var p: Vector2 = n.p
		draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), Pal.ink(a, 1.4), 2.0)
		draw_line(p + Vector2(-6, 6), p + Vector2(6, -6), Pal.ink(a * 0.6, 1.2), 1.2)
	if ev("magnet") == "magnet_a":
		# each embedded round turns slowly in a dark well of its own
		var t: float = game.real_time
		var k2 := 0
		for b in game.bullets.list:
			if b.state != Bullets.EMBED or b.foe:
				continue
			k2 += 1
			if k2 > 60:
				break
			var p: Vector2 = b.pos
			var a0: float = t * 2.2 + b.seed
			draw_arc(p, HOLE_R * 0.75, a0, a0 + 1.6, 12, Pal.red(0.35, 1.6), 1.4, true)
			draw_arc(p, HOLE_R * 0.5, -a0 * 1.3, -a0 * 1.3 + 1.2, 10, Pal.red(0.25, 1.4), 1.2, true)
