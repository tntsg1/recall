class_name Waves
extends Node
# A chapter: a title, six waves drawn at random from a budget, then the boss.
# Each wave runs a clock from the first enemy to the last kill (+5 s per hit)
# and closes with an S / A / B stamp; a card pick follows every wave.

enum { INTRO, TITLE, FIGHT, CLEAR, DONE }

const C := Enemies.CHASER
const G := Enemies.GUARD
const H := Enemies.CHARGER
const P := Enemies.PRISM
const L := Enemies.LEECH
const U := Enemies.PULSE
const E := Enemies.ECHO
const I := Enemies.INSPECTOR
const W := Enemies.PROOFREADER
const X := Enemies.ESCORT
const F := Enemies.PHASE
const K := Enemies.COUPLER
const N := Enemies.SIGNAL
const Q := Enemies.QUEUE
const R := Enemies.REGISTRAR
const T := Enemies.TURNSTILE
const D := Enemies.HOUND
const B := Enemies.DUD
const Y := Enemies.BYSTANDER
const A := Enemies.HOPPER
const J := Enemies.FORKLIFT
const M := Enemies.SLED
const V := Enemies.CONSIST
const Z := Enemies.PANTO
const S := Enemies.SURGE
const O := Enemies.CABLER
const WF := Enemies.SUBWOOFER
const CR := Enemies.CHOIR
const FG := Enemies.FORGER
const RD := Enemies.REDACTOR
const DF := Enemies.DRIFTER
const BT := Enemies.BOOTMAN
const TK := Enemies.TANK
const COUNT := 7
const BOSS := 6
# The chapter as one long wave (2026-12-08, sample in chapter 1): warm-up,
# two teaching waves, a pressing wave, the climax in three parts, a breather
# room with a choice of three, then the boss. Picks only after waves 2-4.
static var ARC: Array = [1]
const CLIMAX := 4
const REST := 5
const SEG_MAX := 15.0         # a climax part ends when it is cleared, or after this long
const SEG_GAP := 3.0          # and the next comes after this lull
const ARC_NOTES := {1: {0: "note_guard", 1: "note_charger", 2: "note_coupler", 3: "note_signal", 4: "note_climax_1", 5: "note_rest"}}
const COST := {C: 1, G: 5, H: 4, P: 3, L: 3, U: 4, E: 3, I: 3, W: 3, X: 2, F: 3, K: 4, N: 3, Q: 5, R: 4, T: 5, D: 4, B: 3, Y: 0, A: 6, J: 5, M: 5, V: 7, Z: 4, S: 4, O: 3, WF: 5, CR: 9, FG: 5, RD: 5, DF: 1, BT: 5, TK: 2}
const BUDGET := [16, 22, 28, 32, 40, 48]
# the waves' own notes, by enemy pool (the boss wave's note comes from Chapters)
const NOTES := [{2: "note_guard", 3: "note_charger", 4: "note_coupler", 5: "note_signal"}, {0: "note_mirror", 1: "note_queue", 2: "note_turnstile", 3: "note_registrar", 4: "note_prism"}, {0: "note_arms", 1: "note_leech", 2: "note_hopper", 3: "note_forklift"}, {0: "note_rings", 1: "note_pulse", 2: "note_subwoofer", 3: "note_choir"}, {0: "note_nodes"}, {0: "note_rails", 1: "note_sled", 2: "note_consist", 3: "note_panto"}, {0: "note_lasers", 1: "note_echo", 2: "note_hound", 3: "note_dud", 4: "note_bystander"}, {0: "note_arcs", 1: "note_inspector", 2: "note_surge", 3: "note_cabler"}, {0: "note_shelves", 1: "note_proofreader", 2: "note_forger", 3: "note_redactor"}, {0: "note_vents", 1: "note_drifter", 2: "note_bootman", 3: "note_tank"}, {0: "note_plates", 1: "note_escort"}, {0: "note_stasis", 1: "note_phase"}]
const SIDES := ["T", "B", "L", "R"]

var game
var phase := INTRO
var index := -1
var t := 0.0
var clock := 0.0
var penalty := 0.0
var queue: Array = []
var results: Array = []   # [time, grade]
var pick_state := 0       # 0 none yet, 1 cards up, 2 chosen
var pick_done_t := 0.0
var plan: Array = []      # per wave: {groups: [[delay, kind, count, side]], par: [S, A]}
var chapter := 0
var pool := 0                 # which enemies this chapter teaches and mixes (Chapters)
var chapter_log: Array = []   # finished chapters: [label, time, grades]
var seg := 0                  # the climax's part (0-2)
var seg_start := 0.0
var seg_gap := -1.0           # >= 0: the lull between two parts, counting up


func _ready() -> void:
	_build_plan()


func start_chapter(ch: int) -> void:
	chapter = ch
	pool = Chapters.pool(ch)
	index = -1
	phase = INTRO
	t = 0.0
	results.clear()
	queue.clear()
	pick_state = 0
	_build_plan()


# Random waves, with the two teaching waves keeping their new enemy.
func _build_plan() -> void:
	plan.clear()
	for i in BOSS:
		plan.append(_arc_plan(i, 1.0, false) if arc() else _wave_plan(i, 1.0, false))
	plan.append({"groups": [], "par": Chapters.at(chapter).par})


# Wave i drawn from its budget (times `more`). The harder way on brings an
# elite besides: one special, stronger, marked.
func _wave_plan(i: int, more: float, elite: bool) -> Dictionary:
	var scale := (1.0 + 0.3 * chapter) * Loadout.budget() * more
	var budget: int = int(BUDGET[i] * scale)
	var kinds: Array = []
	var left := budget
	match i:
		0:
			pass
		1 when pool == 0 or pool == 4:
			pass
		1 when pool == 1:
			# the hall: the queue first
			kinds.append(Q)
			left -= COST[Q]
		2 when pool == 1:
			kinds.append(T)
			kinds.append(T)
			left -= COST[T] * 2
		3 when pool == 1:
			kinds.append(R)
			kinds.append(R)
			kinds.append(Q)
			left -= COST[R] * 2 + COST[Q]
		4 when pool == 1:
			kinds.append(P)
			kinds.append(P)
			kinds.append(T)
			left -= COST[P] * 2 + COST[T]
		2 when pool == 6:
			for k in 3:
				kinds.append(D)
			left -= COST[D] * 3
		3 when pool == 6:
			for k in 3:
				kinds.append(B)
			left -= COST[B] * 3
		4 when pool == 6:
			kinds.append(D)
			kinds.append(B)
			left -= COST[D] + COST[B]
		4 when pool == 0:
			# the yard: coupled pairs (from the fifth wave, after the basics)
			kinds.append(K)
			kinds.append(K)
			left -= COST[K] * 2
		5 when pool == 0:
			kinds.append(N)
			kinds.append(H)
			kinds.append(H)
			left -= COST[N] + COST[H] * 2
		1 when pool == 2:
			kinds.append(L)
			kinds.append(L)
			kinds.append(L)
			left -= COST[L] * 3
		1 when pool == 3:
			for k in 3:
				kinds.append(U)
			left -= COST[U] * 3
		1 when pool == 6:
			for k in 3:
				kinds.append(E)
			left -= COST[E] * 3
		1 when pool == 7:
			for k in 3:
				kinds.append(I)
			left -= COST[I] * 3
		1 when pool == 8:
			for k in 3:
				kinds.append(W)
			left -= COST[W] * 3
		1 when pool == 10:
			# escorts round a guard, so there is something to guard
			kinds.append(G)
			for k in 4:
				kinds.append(X)
			left -= COST[G] + COST[X] * 4
		1 when pool == 11:
			for k in 3:
				kinds.append(F)
			left -= COST[F] * 3
		2 when pool == 2:
			# the union: the hopper first, so you learn to go for the source
			kinds.append(A)
			left -= COST[A]
		3 when pool == 2:
			kinds.append(J)
			kinds.append(J)
			left -= COST[J] * 2
		4 when pool == 2:
			kinds.append(A)
			kinds.append(J)
			kinds.append(L)
			left -= COST[A] + COST[J] + COST[L]
		1 when pool == 5:
			kinds.append(M)
			kinds.append(M)
			left -= COST[M] * 2
		2 when pool == 5:
			kinds.append(V)
			left -= COST[V]
		3 when pool == 5:
			kinds.append(Z)
			kinds.append(Z)
			kinds.append(M)
			left -= COST[Z] * 2 + COST[M]
		2 when pool == 7:
			kinds.append(S)
			kinds.append(S)
			left -= COST[S] * 2
		3 when pool == 7:
			for k in 3:
				kinds.append(O)
			left -= COST[O] * 3
		4 when pool == 7:
			kinds.append(S)
			kinds.append(O)
			kinds.append(I)
			left -= COST[S] + COST[O] + COST[I]
		2 when pool == 3:
			kinds.append(WF)
			kinds.append(WF)
			left -= COST[WF] * 2
		3 when pool == 3:
			kinds.append(CR)
			left -= COST[CR]
		4 when pool == 3:
			kinds.append(CR)
			kinds.append(WF)
			left -= COST[CR] + COST[WF]
		2 when pool == 8:
			kinds.append(FG)
			kinds.append(FG)
			left -= COST[FG] * 2
		3 when pool == 8:
			kinds.append(RD)
			kinds.append(RD)
			left -= COST[RD] * 2
		4 when pool == 8:
			kinds.append(FG)
			kinds.append(W)
			left -= COST[FG] + COST[W]
		1 when pool == 9:
			for k in 6:
				kinds.append(DF)
			left -= COST[DF] * 6
		2 when pool == 9:
			kinds.append(BT)
			kinds.append(TK)
			kinds.append(TK)
			left -= COST[BT] + COST[TK] * 2
		3 when pool == 9:
			kinds.append(TK)
			kinds.append(TK)
			kinds.append(BT)
			for k in 4:
				kinds.append(DF)
			left -= COST[TK] * 2 + COST[BT] + COST[DF] * 4
		1:
			pass
		2 when pool == 0:
			kinds.append(G)
			left -= COST[G]
		3 when pool == 0:
			kinds.append(H)
			kinds.append(H)
			left -= COST[H] * 2
		_:
			var specials := int((randi_range(2, 4) + chapter) * Loadout.specials())
			var mix: Array = [G, H]
			if pool == 1:
				mix = [G, H, P, Q, R, T]
			elif pool == 2:
				mix = [G, H, L, L, A, J, J]
			elif pool == 5:
				mix = [G, H, P, M, M, V, Z]
			elif pool == 3:
				mix = [G, H, L, U, U, WF, CR]
			elif pool == 6:
				mix = [G, H, P, E, D, D, B]
			elif pool == 7:
				mix = [G, H, L, I, S, S, O, O]
			elif pool == 8:
				mix = [G, H, L, E, W, FG, RD]
			elif pool == 9:
				mix = [G, H, P, L, DF, DF, DF, BT, TK, TK]
			elif pool == 10:
				mix = [G, G, H, P, L, U, E, X, X, X]
			elif pool == 11:
				mix = [G, H, P, L, U, E, I, W, X, F, F, F]
			elif pool == 4:
				# the last chapter: everything you have met
				mix = [G, H, P, L, U, E, I, W, X, F]
			for k in specials:
				var kind: int = mix[randi() % mix.size()]
				if left - COST[kind] >= 8:
					kinds.append(kind)
					left -= COST[kind]
	var groups: Array = []
	var delay := 0.0
	var side_i := randi() % 4
	for kind in kinds:
		groups.append([delay, kind, 1, SIDES[side_i]])
		side_i = (side_i + 1 + randi() % 3) % 4
		delay += randf_range(0.6, 1.4)
	# the rest are chasers, in packs of 4-8
	var chase := left
	delay = 0.0 if kinds.is_empty() else 1.0
	while chase > 0:
		var n := mini(chase, randi_range(4, 8))
		if chase - n < 3:
			n = chase
		groups.append([delay, C, n, SIDES[side_i]])
		side_i = (side_i + 1 + randi() % 3) % 4
		chase -= n
		delay += randf_range(2.0, 3.4)
	# the institute: passers-by walk through the later waves (they cost nothing, count for nothing)
	if pool == 6 and i >= 3:
		groups.append([randf_range(1.5, 4.0), Y, randi_range(3, 5), SIDES[randi() % 2 + 2]])
	var last := 0.0
	for g in groups:
		last = maxf(last, g[0])
	# (a stake's elite is worth about eight of budget in the time it takes)
	var s := roundf(3.0 + 0.26 * (budget + 8 * Loadout.elites()) + 0.45 * last)
	var elites := Loadout.elites() + (1 if elite else 0)
	if elites > 0:
		var ek: Array = []
		for g in groups:
			if g[1] != C and g[1] != Y:
				ek.append(g[1])
		# (a wave of chasers: the first chapters' get a chaser, not a shield yet)
		if ek.is_empty():
			ek.append(G if chapter >= 2 else C)
		for k in elites:
			groups.append([1.2 + k * 1.6, ek[randi() % ek.size()], 1, SIDES[randi() % 4], true])
	return {"groups": groups, "par": [s, roundf(s * 1.5)]}


# The harder way was taken into wave i's room: more of everything, and an elite.
func harder(i: int) -> void:
	if i < BOSS:
		plan[i] = _arc_plan(i, 1.3, true) if arc() else _wave_plan(i, 1.3, true)


func time_now() -> float:
	return clock + penalty


func par(i: int) -> Array:
	return plan[i].par


func grade_for(i: int, time: float) -> String:
	var p: Array = par(i)
	if time <= p[0]:
		return "S"
	if time <= p[1]:
		return "A"
	return "B"


func add_penalty(s: float) -> void:
	if phase == FIGHT:
		penalty += s


func step(dt: float) -> void:
	t += dt
	match phase:
		INTRO:
			if t >= 2.6:
				_next()
		TITLE:
			if t >= (2.6 if index == BOSS else 1.5):
				phase = FIGHT
				t = 0.0
				clock = 0.0
				penalty = 0.0
				queue = (plan[index].groups as Array).duplicate(true)
				seg = 0
				seg_start = 0.0
				seg_gap = -1.0
				game.on_wave_start()
				if arc() and index == CLIMAX:
					game.on_climax_part(0)
				if index == BOSS:
					game.boss.start()
		FIGHT:
			clock += dt
			var k := 0
			while k < queue.size():
				var q: Array = queue[k]
				var qs: int = q[5] if q.size() > 5 else 0
				if qs <= seg and seg_gap < 0.0 and t - seg_start >= q[0]:
					_spawn_group(q[1], q[2], q[3], q.size() > 4 and q[4])
					queue.remove_at(k)
				else:
					k += 1
			if arc() and index == CLIMAX:
				_step_parts(dt)
			var boss_up: bool = index == BOSS and game.boss.state != Boss.DEAD
			if queue.is_empty() and game.enemies.remaining() == 0 and not boss_up:
				var tm := time_now()
				var g := grade_for(index, tm)
				if arc() and index == REST:
					# the breather is not timed
					tm = 0.0
					g = "-"
				results.append([tm, g])
				phase = CLEAR
				if arc() and index == CLIMAX:
					game.on_climax_done()
				t = 0.0
				game.wave_half = false
				game.on_wave_clear(index, tm, g)
				if index == BOSS:
					game.on_chapter_clear()
					var sum := 0.0
					var grades := {"S": 0, "A": 0, "B": 0}
					for r in results:
						sum += r[0]
						if grades.has(r[1]):   # waves skipped in dev mode carry "-"
							grades[r[1]] += 1
					chapter_log.append([Chapters.label(chapter) + " · " + Chapters.title(chapter), sum, "S%d A%d B%d" % [grades.S, grades.A, grades.B]])
		CLEAR:
			# the run ends after the last chapter's boss; other bosses lead on
			var last: bool = index + 1 >= COUNT and chapter + 1 >= Chapters.count()
			if not last and pick_state == 0 and t >= 1.1:
				if arc() and index < 2:
					# the long wave: no pick after the warm-up and the first lesson
					pick_state = 2
					pick_done_t = t
				else:
					pick_state = 1
					game.start_pick()
			if pick_state == 1:
				return
			if t >= 2.4 and (last or t >= pick_done_t + 0.7):
				if last and Chapters.story(chapter) == 12 and not game.ending.finished():
					# the true ending plays out first
					if not game.ending.running():
						game.ending.start(game.boss.core_pos())
					return
				if last:
					phase = DONE
					t = 0.0
					game.on_run_done(chapter_log)
				elif index + 1 >= COUNT:
					# (the full game rides on to the next place first: Transit)
					if not game.transit.take(chapter):
						game.next_chapter()
				elif game.rooms.active and game.rooms.room_index == index and not game.rooms.lay.is_empty():
					# the ways on open; the next wave's title follows you through
					game.rooms.open_doors()
				else:
					_next()


func pick_done() -> void:
	if game.rooms.bonus > 0:
		# the harder way's reward: another pick straight after
		game.rooms.bonus -= 1
		pick_state = 0
		game.extra_pick = true
		return
	game.extra_pick = false
	pick_state = 2
	pick_done_t = t


func _next() -> void:
	pick_state = 0
	index += 1
	phase = TITLE
	t = 0.0
	var note: String = Chapters.at(chapter).note if index == BOSS else (NOTES[pool] as Dictionary).get(index, "")
	if arc() and index != BOSS:
		note = (ARC_NOTES[Chapters.story(chapter)] as Dictionary).get(index, "")
	game.on_wave_title(index, note)
	if index == BOSS:
		game.boss.begin_track()


func _spawn_group(kind: int, count: int, side: String, elite := false) -> void:
	var room := Arena.ROOM.grow(-70)
	var pl: Vector2 = game.player.pos
	var center := Vector2.ZERO
	var gate: Vector2 = game.rooms.gate_for(side, pl)
	for tries in (0 if gate.x >= 0.0 else 40):
		match side:
			"T":
				center = Vector2(randf_range(room.position.x + 200, room.end.x - 200), room.position.y + 40)
			"B":
				center = Vector2(randf_range(room.position.x + 200, room.end.x - 200), room.end.y - 40)
			"L":
				center = Vector2(room.position.x + 40, randf_range(room.position.y + 150, room.end.y - 150))
			_:
				center = Vector2(room.end.x - 40, randf_range(room.position.y + 150, room.end.y - 150))
		if center.distance_to(pl) > 420.0:
			break
	if gate.x >= 0.0:
		center = gate
	var spec: Dictionary = Enemies.SPEC[kind]
	var placed: Array[Vector2] = []
	for i in count:
		var p := center
		for tries in 30:
			p = center + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 30.0 + count * 14.0)
			p = p.clamp(room.position, room.end)
			var ok: bool = game.arena.is_free(p, spec.r + 6.0) and p.distance_to(pl) > 300.0
			for o in placed:
				if o.distance_to(p) < spec.r * 2.6:
					ok = false
			if ok:
				break
		placed.append(p)
		var e = game.enemies.spawn(kind, p, i * 0.07)
		if elite:
			game.enemies.make_elite(e)
		if kind == K:
			# a coupled pair: the other half a little way off, on the chain
			var o = game.enemies.spawn(K, (p + Vector2.from_angle(randf() * TAU) * 120.0).clamp(room.position, room.end), i * 0.07 + 0.05)
			e.link = o
			o.link = e
			o.seed = e.seed + 1.0
		elif kind == Q:
			# the queue: four behind the head, away from you
			var back: Vector2 = (p - pl).normalized()
			var ahead = e
			for j in 4:
				var sg = game.enemies.spawn(Enemies.QSEG, (p + back * (26.0 + 22.0 * j)).clamp(room.position, room.end), i * 0.07 + 0.05 * (j + 1))
				sg.link = ahead
				ahead = sg
		elif kind == CR:
			# the choir: four singers in a diamond round this one
			var members: Array = [e]
			for j in 3:
				var at2: Vector2 = (p + Vector2.from_angle((j + 1) * PI * 0.5) * 48.0).clamp(room.position, room.end)
				members.append(game.enemies.spawn(CR, at2, i * 0.07 + 0.05 * (j + 1)))
			game.enemies.form_choir(members)
		elif kind == V:
			# the consist: three cars behind the engine
			var back2: Vector2 = (p - pl).normalized()
			var ahead2 = e
			for j in 3:
				var car = game.enemies.spawn(Enemies.CAR, (p + back2 * (40.0 + 36.0 * j)).clamp(room.position, room.end), i * 0.07 + 0.05 * (j + 1))
				car.link = ahead2
				ahead2 = car



func arc() -> bool:
	return Chapters.story(chapter) in ARC


# The climax: a part ends once its enemies are all in and down (or it has run
# SEG_MAX); a short lull; then the next part comes in.
func _step_parts(dt: float) -> void:
	if seg >= 2:
		return
	if seg_gap >= 0.0:
		seg_gap += dt
		if seg_gap >= SEG_GAP:
			seg += 1
			seg_start = t
			seg_gap = -1.0
			game.on_climax_part(seg)
		return
	var waiting := false
	for q in queue:
		if (q[5] if q.size() > 5 else 0) <= seg:
			waiting = true
	if not waiting and (game.enemies.remaining() == 0 or t - seg_start > SEG_MAX):
		seg_gap = 0.0


func _arc_par(budget: float, last: float) -> Array:
	var s := roundf(3.0 + 0.26 * (budget + 8 * Loadout.elites()) + 0.45 * last)
	return [s, roundf(s * 1.5)]


# Chapter 1's long wave. Groups: [delay, kind, count, side, elite, part].
func _arc_plan(i: int, more: float, elite: bool) -> Dictionary:
	var sc := (1.0 + 0.3 * chapter) * Loadout.budget() * more
	var g: Array = []
	var sd := func(): return SIDES[randi() % 4]
	match i:
		0:
			# warm-up: chasers, and one guard to walk round
			g = [[0.0, C, int(6 * sc), sd.call(), false, 0], [1.2, G, 1, sd.call(), false, 0], [4.0, C, int(4 * sc), sd.call(), false, 0]]
		1:
			# first lesson: the chargers on their rails
			g = [[0.0, H, 2, sd.call(), false, 0], [1.5, C, int(6 * sc), sd.call(), false, 0]]
		2:
			# second lesson: coupled pairs
			g = [[0.0, K, 2, sd.call(), false, 0], [2.0, C, int(6 * sc), sd.call(), false, 0], [5.0, C, int(4 * sc), sd.call(), false, 0]]
		3:
			# pressing: everything the yard has, and a signalman behind it
			g = [[0.0, G, 1, sd.call(), false, 0], [0.8, K, 1, sd.call(), false, 0], [1.6, N, 1, sd.call(), false, 0],
				[2.2, H, 2, sd.call(), false, 0], [3.0, C, int(8 * sc), sd.call(), false, 0], [6.5, C, int(6 * sc), sd.call(), false, 0]]
		CLIMAX:
			# 1: coupled pairs flood in from both sides
			g = [[0.0, K, 2, "L", false, 0], [0.4, K, 2, "R", false, 0], [2.5, C, int(8 * sc), sd.call(), false, 0], [5.0, K, 1, sd.call(), false, 0]]
			# 2: every signal red: signalmen, a row of chargers
			g += [[0.0, N, 2, sd.call(), false, 1], [0.6, H, 3, sd.call(), false, 1], [2.0, C, int(8 * sc), sd.call(), false, 1], [4.5, G, 1, sd.call(), false, 1]]
			# 3: the last train: a flood of chasers and an elite pair
			g += [[0.0, C, int(8 * sc), "T", false, 2], [0.5, C, int(8 * sc), "B", false, 2], [2.0, K, 1, sd.call(), true, 2], [3.5, C, int(8 * sc), sd.call(), false, 2], [5.0, H, 2, sd.call(), false, 2]]
		REST:
			return {"groups": [], "par": [0.0, 0.0]}
	if elite:
		g.append([1.2, G if i >= 2 else C, 1, sd.call(), true, 0])
	for k in Loadout.elites():
		if i >= 2:
			g.append([1.2 + k * 1.6, [G, H, K][randi() % 3], 1, sd.call(), true, 2 if i == CLIMAX else 0])
	var budget := 0.0
	var last := 0.0
	for q in g:
		budget += COST.get(q[1], 1) * q[2]
		last = maxf(last, q[0] + (12.0 + SEG_GAP) * q[5])
	return {"groups": g, "par": _arc_par(budget, last)}
