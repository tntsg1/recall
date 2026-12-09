class_name Arms
extends Node2D
# The production union's floor (chapter 4): robot arms on the walls and the
# strategic reserve crate. Each arm in turn rises, marks the floor it will
# sweep, then sweeps it: it cuts you (a dash goes through) and plucks every
# round of yours embedded in that sector, carrying it off to the reserve crate.
# The round is not lost: it sits in the crate's wall, and a recall still
# brings it home, along a line from where you fired it to the crate.
# In the testbed-style last phase of the boss ("full-capacity production") the
# arms feed what the crate holds into the intake's mouth and shove enemies in.
# The belts are only the floor's motion; they carry ration boxes, not you.

enum { REST, RISE, SWEEP, BACK }

const L := 320.0
const HALF := deg_to_rad(92.0)   # the whole half-disc and a little more: the wall either side is in reach
const RISE_TIME := 1.0
const SWEEP_TIME := 0.85
const BACK_TIME := 1.0
const PERIOD := 9.0
const CARRY := 0.65
const CRATE := Rect2(220, 840, 190, 100)

var crate_r := CRATE      # where this room's reserve crate stands
var arms: Array = []      # {base, face, offset, mode, t, a, prev, ext}
var carry: Array = []     # [bullet, from, to, t, feed]
var crate: Array = []     # rounds sitting in the crate's wall
var belts: Array = []     # [from, to]
var t := 0.0
var feed_cd := 0.0
var crate_flash := 0.0    # the crate's seal lights as something is put in it
var game


func _init() -> void:
	z_index = 2
	z_as_relative = false


func setup(room: int) -> void:
	arms.clear()
	carry.clear()
	crate.clear()
	belts.clear()
	t = 0.0
	feed_cd = 6.0
	crate_r = CRATE
	if room == 2:
		for spec in [[Vector2(80, 540), Vector2.RIGHT, 0.0], [Vector2(1840, 380), Vector2.LEFT, 3.0], [Vector2(760, 1010), Vector2.UP, 6.0]]:
			var face: Vector2 = spec[1]
			arms.append({"base": spec[0], "face": face, "offset": spec[2], "mode": REST, "t": 0.0, "a": _rest(face), "prev": _rest(face), "ext": 0.45})
		belts.append([Vector2(250, 290), Vector2(760, 290)])
		belts.append([Vector2(1640, 290), Vector2(1160, 290)])
		belts.append([Vector2(560, 965), Vector2(1270, 965)])
	visible = not arms.is_empty()
	queue_redraw()


# A generated room's arms ([base, face, offset]), its crate and its belts.
func set_layout(specs: Array, crate_at: Rect2, belt_list: Array) -> void:
	arms.clear()
	carry.clear()
	crate.clear()
	belts.clear()
	t = 0.0
	feed_cd = 6.0
	crate_r = crate_at
	for spec: Array in specs:
		var face: Vector2 = spec[1]
		arms.append({"base": spec[0], "face": face, "offset": spec[2], "mode": REST, "t": 0.0, "a": _rest(face), "prev": _rest(face), "ext": 0.45})
	belts = belt_list.duplicate(true)
	visible = not arms.is_empty()
	queue_redraw()


# The climax: every arm at rest rises to sweep at once.
func surge() -> void:
	for arm in arms:
		if arm.mode == REST:
			arm.mode = RISE
			arm.t = 0.0
	if not arms.is_empty():
		game.sfx.play("windup", 0.7, -6.0)


func active() -> bool:
	return not arms.is_empty()


func _rest(face: Vector2) -> float:
	# folded along its wall, tilted a little into the room
	return face.angle() - PI / 2.0 + 0.14


func step(dt: float) -> void:
	if arms.is_empty():
		return
	t += dt
	var fighting: bool = game.wave_ctl.phase == Waves.FIGHT
	var full := _full_capacity()
	for arm in arms:
		var face: Vector2 = arm.face
		var a0: float = face.angle() - HALF
		var a1: float = face.angle() + HALF
		arm.prev = arm.a
		arm.t += dt
		# the arm unfolds to full reach to work and folds back to rest
		arm.ext = move_toward(arm.ext, 0.45 if arm.mode == REST else 1.0, dt * 2.2)
		match arm.mode:
			REST:
				arm.a = lerp_angle(arm.a, _rest(face), 1.0 - exp(-6.0 * dt))
				var ph := fmod(t + PERIOD - arm.offset, PERIOD)
				if fighting and ph < dt * 1.5 and t > 1.5:
					arm.mode = RISE
					arm.t = 0.0
					game.sfx.play("windup", 0.8, -9.0)
			RISE:
				arm.a = lerp_angle(_rest(face), a0, Pal.ease_io(clampf(arm.t / 0.4, 0.0, 1.0)))
				if arm.t >= RISE_TIME:
					arm.mode = SWEEP
					arm.t = 0.0
					game.sfx.play("dash_e", 0.6, -4.0)
			SWEEP:
				arm.a = lerpf(a0, a1, Pal.ease_io(clampf(arm.t / SWEEP_TIME, 0.0, 1.0)))
				_sweep(arm, full)
				if arm.t >= SWEEP_TIME:
					arm.mode = BACK
					arm.t = 0.0
			BACK:
				arm.a = lerp_angle(a1, _rest(face), Pal.ease_io(clampf(arm.t / BACK_TIME, 0.0, 1.0)))
				if arm.t >= BACK_TIME:
					arm.mode = REST
					arm.a = _rest(face)
	_step_carry(dt)
	crate_flash = maxf(0.0, crate_flash - dt / 0.5)
	if full:
		feed_cd -= dt
		if feed_cd <= 0.0:
			feed_cd = 6.0
			_feed()
	queue_redraw()


func _full_capacity() -> bool:
	return game.boss is Devourer and game.boss.state == Devourer.RUN and game.boss.phase >= 2


func claw(arm: Dictionary) -> Vector2:
	return (arm.base as Vector2) + Vector2.from_angle(arm.a) * L


# The swept slice since last frame: you, rounds in the wall, and (at full
# capacity) enemies, which get shoved toward the intake.
func _sweep(arm: Dictionary, full: bool) -> void:
	var base: Vector2 = arm.base
	var lo := minf(arm.prev, arm.a) - 0.04
	var hi := maxf(arm.prev, arm.a) + 0.04
	var p: Vector2 = game.player.pos
	if game.player.dash_t <= 0.0 and _in_slice(p - base, lo, hi, L + Player.R):
		var n := Vector2.from_angle(arm.a).orthogonal() * signf(arm.a - arm.prev)
		if game.on_player_hit(n, null):
			game.fx.sparks(p, n, 8, Pal.foe(1.0, 2.2), 420.0, 0.25, 1.0)
			game.cam.add_trauma(0.25)
		game.player.vel += n * 600.0
	for b in game.bullets.list:
		if b.state != Bullets.EMBED or b.foe or _carried(b) or crate.has(b):
			continue
		if _in_slice(b.pos - base, lo, hi, L + 34.0):
			_pluck(b, arm)
	if full:
		var to: Vector2 = game.boss.core_pos()
		for e in game.enemies.list:
			if e.state == Enemies.ALIVE and _in_slice(e.pos - base, lo, hi, L + e.r):
				e.knock += (to - e.pos).normalized() * 700.0


func _in_slice(v: Vector2, lo: float, hi: float, reach: float) -> bool:
	if v.length() > reach:
		return false
	var a := v.angle()
	var mid := (lo + hi) * 0.5
	return absf(wrapf(a - mid, -PI, PI)) <= (hi - lo) * 0.5


func _carried(b) -> bool:
	for c in carry:
		if c[0] == b:
			return true
	return false


# Take a round off the wall: its line now runs from where you fired it to
# the crate, and it rides the claw's arc over to it.
func _pluck(b, arm: Dictionary) -> void:
	var to := Vector2(randf_range(crate_r.position.x + 14.0, crate_r.end.x - 14.0), crate_r.position.y - 1.0)
	if randf() < 0.4:
		to = Vector2(crate_r.end.x + 1.0, randf_range(crate_r.position.y + 12.0, crate_r.end.y - 12.0))
	carry.append([b, b.pos, to, 0.0, false])
	game.fx.sparks(b.pos, -b.dir, 4, Pal.ink(0.9, 1.6), 260.0, 0.18, 0.9)
	game.sfx.play("p_hit", randf_range(1.3, 1.5), -12.0)


func _step_carry(dt: float) -> void:
	var i := 0
	while i < carry.size():
		var c: Array = carry[i]
		var b = c[0]
		c[3] += dt / CARRY
		if b.state != Bullets.EMBED:
			# recalled or gone mid-carry: let it be
			carry.remove_at(i)
			continue
		var from: Vector2 = c[1]
		var to: Vector2 = game.boss.core_pos() if c[4] else c[2]
		var k := Pal.ease_io(clampf(c[3], 0.0, 1.0))
		var mid := from.lerp(to, 0.5) + (to - from).orthogonal().normalized() * from.distance_to(to) * 0.2
		var p := from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		if c.size() < 6:
			c.append(PackedVector2Array())
		var tr: PackedVector2Array = c[5]
		tr.append(p)
		if tr.size() > 22:
			tr.remove_at(0)
		c[5] = tr
		b.pos = p
		b.path = PackedVector2Array([b.path[0], p])
		b.cum = PackedFloat32Array([0.0, b.path[0].distance_to(p)])
		if b.settled:
			b.settled = false
			game.bullets.faint_dirty = true
		if c[3] >= 1.0:
			carry.remove_at(i)
			if c[4]:
				if game.boss is Devourer and game.boss.holds():
					game.bullets.capture(b, game.boss)
					# the mouth takes it: it flares white
					game.boss.flash = 1.0
					game.fx.ring(to, 10.0, 70.0, 0.3, Pal.ink(0.8, 2.0), 3.0)
					game.fx.flash(to, 50.0, 0.12, Pal.ink(0.5, 2.0))
					game.sfx.play("slam", randf_range(0.9, 1.1), -10.0)
			else:
				b.dir = (to - b.path[0]).normalized()
				crate.append(b)
				crate_flash = 1.0
				game.fx.sparks(to, Vector2.UP, 3, Pal.ink(0.8, 1.5), 200.0, 0.15, 1.0)
				game.fx.ring(to, 4.0, 26.0, 0.25, Pal.ink(0.7, 1.6), 2.0)
				game.sfx.play("embed", randf_range(0.8, 0.95), -12.0)
			continue
		i += 1
	# rounds that left the crate (recalled, expired) are no longer in it
	var j := 0
	while j < crate.size():
		if crate[j].state != Bullets.EMBED:
			crate.remove_at(j)
		else:
			j += 1


# Full capacity: the crate's whole stock goes into the intake's mouth.
func _feed() -> void:
	if crate.is_empty():
		return
	var n := 0
	for b in crate:
		carry.append([b, b.pos, Vector2.ZERO, -0.07 * n, true])
		n += 1
	crate.clear()
	game.sfx.play("focus", 0.5, -2.0)
	game.fx.flash(crate_r.get_center(), 90.0, 0.2, Pal.foe(0.4, 1.6))


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var f: float = game.focus if game else 0.0
	var dim := 1.0 - 0.45 * f
	_draw_belts(dim)
	for arm in arms:
		_draw_sector(arm, dim)
	for c in carry:
		if c.size() > 5 and (c[5] as PackedVector2Array).size() >= 2:
			var tr: PackedVector2Array = c[5]
			# a long trail that fades toward its tail
			var cols := PackedColorArray()
			var nn := tr.size()
			for q in nn:
				var u := float(q) / float(nn - 1)
				cols.append(Pal.ink(0.9 * u * u * dim, 2.0 if not c[4] else 2.6))
			draw_polyline_colors(tr, cols, 2.0 if not c[4] else 3.0)
	for arm in arms:
		_draw_arm(arm, dim)
	if _full_capacity():
		_draw_beacons(dim)


# Full capacity: a red rotating beacon in each corner of the floor, its
# beam sweeping the walls.
func _draw_beacons(dim: float) -> void:
	var r := Arena.ROOM
	var k := 0
	for c: Vector2 in [r.position + Vector2(18, 18), Vector2(r.end.x - 18, r.position.y + 18), r.end - Vector2(18, 18), Vector2(r.position.x + 18, r.end.y - 18)]:
		var a := t * 4.0 + k * PI * 0.5
		var beam := PackedVector2Array([c, c + Vector2.from_angle(a - 0.22) * 260.0, c + Vector2.from_angle(a + 0.22) * 260.0])
		draw_polygon(beam, PackedColorArray([Pal.red(0.1 * dim, 1.2), Pal.red(0.0, 1.0), Pal.red(0.0, 1.0)]))
		draw_circle(c, 9.0, Pal.WALL)
		draw_arc(c, 6.0, 0.0, TAU, 14, Pal.red(0.55 * dim, 1.2), 2.0)
		k += 1


# The belts: two rails, slats running along, ration boxes riding.
func _draw_belts(dim: float) -> void:
	if belts.is_empty():
		return
	var rails := PackedVector2Array()
	var slats := PackedVector2Array()
	for bl in belts:
		var a: Vector2 = bl[0]
		var b: Vector2 = bl[1]
		var d := (b - a).normalized()
		var n := d.orthogonal()
		var span := a.distance_to(b)
		for side: float in [-1.0, 1.0]:
			rails.append(a + n * 20.0 * side)
			rails.append(b + n * 20.0 * side)
		var spd := 200.0 if _full_capacity() else 60.0
		var s := fmod(t * spd, 18.0)
		while s < span:
			slats.append(a + d * s + n * 17.0)
			slats.append(a + d * s - n * 17.0)
			s += 18.0
		# ration boxes, all heading the one way
		var bx := fmod(t * spd, 150.0)
		while bx < span - 20.0:
			var c := a + d * (bx + 10.0)
			draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), Color(0.07, 0.07, 0.075))
			draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), Pal.ink(0.4 * dim), false, 1.0)
			draw_line(c - Vector2(11, 0), c + Vector2(11, 0), Pal.ink(0.2 * dim), 1.0)
			bx += 150.0
	draw_multiline(slats, Pal.ink(0.08 * dim), 2.0)
	draw_multiline(rails, Pal.ink(0.3 * dim), 2.0)


# Before a sweep: the floor it will cover goes dark inside a ring of hazard
# tape, a ghost of the arm runs the sweep ahead of time to show the way
# it will go. During the sweep a short wake trails the arm.
func _draw_sector(arm: Dictionary, dim: float) -> void:
	if arm.mode != RISE and arm.mode != SWEEP:
		return
	var base: Vector2 = arm.base
	var face: Vector2 = arm.face
	var a0: float = face.angle() - HALF
	var a1: float = face.angle() + HALF
	var k: float = Pal.ease_out(clampf(arm.t / 0.35, 0.0, 1.0)) if arm.mode == RISE else 1.0
	var room := Arena.ROOM.grow(-2.0)
	var n := 48
	var r_out := L * (0.85 + 0.15 * k)
	var pts := PackedVector2Array([base])
	for j in n + 1:
		pts.append(base + Vector2.from_angle(lerpf(a0, a1, j / float(n))) * r_out)
	var box := PackedVector2Array([room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)])
	for poly: PackedVector2Array in Geometry2D.intersect_polygons(pts, box):
		draw_colored_polygon(poly, Color(0, 0, 0, 0.32 * k))
		draw_colored_polygon(poly, Pal.foe(0.01 * k))
	# the tape: red blocks round the rim, slanted like paint on a factory floor
	var tape := 46
	var live: bool = arm.mode == SWEEP
	var crawl := fmod(t * (0.6 if live else 0.25), 1.0)
	for j in tape:
		var u0 := (j + crawl) / float(tape)
		var u1 := u0 + 0.5 / float(tape)
		if u1 > 1.0:
			continue
		var g0 := lerpf(a0, a1, u0)
		var g1 := lerpf(a0, a1, u1)
		var q0 := base + Vector2.from_angle(g0) * (r_out - 9.0)
		var q1 := base + Vector2.from_angle(g1) * r_out
		if not room.has_point(q0) or not room.has_point(q1):
			continue
		var quad := PackedVector2Array([q0, base + Vector2.from_angle(g0 + 0.012) * r_out, q1, base + Vector2.from_angle(g1 - 0.012) * (r_out - 9.0)])
		draw_colored_polygon(quad, Pal.red((0.35 + 0.35 * k) * dim, 1.3))
	var rim := PackedVector2Array()
	for j in n + 1:
		var q := base + Vector2.from_angle(lerpf(a0, a1, j / float(n))) * (r_out + 4.0)
		if room.has_point(q):
			rim.append(q)
		else:
			if rim.size() >= 2:
				draw_polyline(rim, Pal.ink(0.35 * k * dim), 1.0)
			rim = PackedVector2Array()
	if rim.size() >= 2:
		draw_polyline(rim, Pal.ink(0.35 * k * dim), 1.0)
	if not live:
		# a ghost of the sweep, run ahead of time, shows the way it will go
		var u := fmod(arm.t * 1.4, 1.0)
		var ga := lerpf(a0, a1, Pal.ease_io(u))
		_wake(base, ga, 0.6, 0.22 * k * dim * (1.0 - u * 0.5))
	else:
		_wake(base, arm.a, 0.45, 0.32 * dim)


# A fan behind the arm at angle a (the sweep runs toward larger angles),
# bright at the arm, fading out over span radians.
func _wake(base: Vector2, a: float, span: float, alpha: float) -> void:
	var steps := 10
	var poly := PackedVector2Array([base])
	var cols := PackedColorArray([Pal.foe(0.0)])
	for j in steps + 1:
		var u := j / float(steps)
		poly.append(base + Vector2.from_angle(a - span * (1.0 - u)) * L)
		cols.append(Pal.foe(alpha * u * u, 1.3))
	draw_polygon(poly, cols)
	draw_line(base, base + Vector2.from_angle(a) * L, Pal.foe(alpha * 1.6, 1.6), 1.5)


# One limb: a tapered beam with rounded ends, dark inside, outlined, with a
# seam and a row of bolts down it.
func _limb(p0: Vector2, p1: Vector2, w0: float, w1: float, col: Color, dim: float) -> void:
	var d := (p1 - p0).normalized()
	var nn := d.orthogonal()
	var poly := PackedVector2Array()
	for j in 9:
		var g := -PI * 0.5 + PI * j / 8.0
		poly.append(p1 + (d * cos(g) + nn * sin(g)) * w1)
	for j in 9:
		var g := PI * 0.5 + PI * j / 8.0
		poly.append(p0 + (d * cos(g) + nn * sin(g)) * w0)
	draw_colored_polygon(poly, Color(0.075, 0.075, 0.085))
	poly.append(poly[0])
	draw_polyline(poly, col, 2.0)
	draw_line(p0 + d * w0, p1 - d * w1, Pal.ink(0.18 * dim), 1.0)
	var span := p0.distance_to(p1)
	var b := w0 + 10.0
	while b < span - w1 - 6.0:
		var q := p0 + d * b
		var w := lerpf(w0, w1, b / span) - 4.0
		draw_circle(q + nn * w, 1.5, Pal.ink(0.35 * dim))
		draw_circle(q - nn * w, 1.5, Pal.ink(0.35 * dim))
		b += 26.0


# An arm: a hazard-striped mount on the wall, a turntable, a tapered upper arm
# with its hydraulic ram, an elbow, a forearm and a heavy two-jaw gripper.
func _draw_arm(arm: Dictionary, dim: float) -> void:
	var base: Vector2 = arm.base
	var face: Vector2 = arm.face
	var side := face.orthogonal()
	var live: bool = arm.mode == SWEEP
	var warn: bool = arm.mode == RISE
	var col := Pal.foe(dim, 1.7) if live else Pal.ink((0.95 if warn else 0.7) * dim)
	# the wall mount
	var plate := PackedVector2Array([base - side * 46.0 - face * 6.0, base + side * 46.0 - face * 6.0, base + side * 46.0 + face * 20.0, base - side * 46.0 + face * 20.0])
	draw_colored_polygon(plate, Pal.WALL)
	for j in 9:
		var s0 := base + side * (-40.0 + j * 10.0) - face * 4.0
		draw_line(s0, s0 + side * 6.0 + face * 10.0, Pal.red(0.45 * dim, 1.2), 3.0)
	plate.append(plate[0])
	draw_polyline(plate, Pal.ink(0.55 * dim), 1.5)
	var dir := Vector2.from_angle(arm.a)
	var sh := base + face * 18.0
	var ext: float = arm.ext
	var up_len := L * 0.52
	var elbow := sh + dir * up_len + dir.orthogonal() * 16.0
	# folding always brings the forearm back over the floor, never into the wall
	var fs := 1.0 if dir.rotated(2.4).dot(face) >= dir.rotated(-2.4).dot(face) else -1.0
	var fore := dir.rotated(fs * lerpf(2.4, 0.0, (ext - 0.45) / 0.55))
	var cl := elbow + fore * (L - up_len) if ext < 0.999 else base + dir * L
	var fd := (cl - elbow).normalized()
	# the hydraulic ram: a cylinder off the turntable, its rod into the upper arm
	var ud := (elbow - sh).normalized()
	var un := ud.orthogonal() * -fs
	var ram0 := sh + un * 22.0
	var ram1 := sh + ud * up_len * 0.62 + un * 13.0
	var ram_mid := ram0.lerp(ram1, 0.55)
	draw_line(ram0, ram_mid, Color(0.075, 0.075, 0.085), 11.0)
	draw_line(ram0, ram_mid, Pal.ink(0.55 * dim), 7.0)
	draw_line(ram0, ram_mid, Color(0.075, 0.075, 0.085), 4.0)
	draw_line(ram_mid, ram1, Pal.ink(0.8 * dim, 1.2), 3.0)
	draw_circle(ram1, 3.5, Pal.ink(0.7 * dim))
	_limb(sh, elbow, 17.0, 12.0, col, dim)
	_limb(elbow, cl - fd * 6.0, 11.0, 9.0, col, dim)
	# the turntable
	draw_circle(sh, 26.0, Color(0.09, 0.09, 0.1))
	draw_arc(sh, 26.0, 0.0, TAU, 32, col, 2.0)
	for j in 8:
		draw_circle(sh + Vector2.from_angle(arm.a + TAU * j / 8.0) * 20.0, 1.8, Pal.ink(0.5 * dim))
	draw_circle(sh, 9.0, Color(0.12, 0.12, 0.13))
	draw_arc(sh, 9.0, 0.0, TAU, 16, col, 1.5)
	# the elbow
	draw_circle(elbow, 14.0, Color(0.09, 0.09, 0.1))
	draw_arc(elbow, 14.0, 0.0, TAU, 24, col, 2.0)
	draw_circle(elbow, 4.5, col)
	# the gripper: a wrist block and two jaws, open on the way in
	var wn := fd.orthogonal()
	var wrist := PackedVector2Array([cl - fd * 12.0 + wn * 13.0, cl + fd * 6.0 + wn * 15.0, cl + fd * 6.0 - wn * 15.0, cl - fd * 12.0 - wn * 13.0])
	draw_colored_polygon(wrist, Color(0.09, 0.09, 0.1))
	wrist.append(wrist[0])
	draw_polyline(wrist, col, 2.0)
	var open := (0.5 if live else (0.32 if warn else 0.12)) + (0.05 * sin(t * 9.0) if live else 0.0)
	for s2: float in [-1.0, 1.0]:
		var root := cl + fd * 6.0 + wn * 10.0 * s2
		var jd := fd.rotated(open * s2)
		var jn := jd.orthogonal() * s2
		var tip := root + jd * 30.0 - jn * 4.0
		var jaw := PackedVector2Array([root + jn * 5.0, root + jd * 24.0 + jn * 3.0, tip, root + jd * 22.0 - jn * 6.0, root - jn * 5.0])
		draw_colored_polygon(jaw, Color(0.09, 0.09, 0.1))
		jaw.append(jaw[0])
		draw_polyline(jaw, col, 2.0)
	# its warning light: blinking while it rises, steady while it sweeps
	var lamp := cl - fd * 3.0
	var on := live or (warn and fmod(arm.t, 0.25) < 0.14)
	draw_circle(lamp, 4.0, Pal.red(dim, 3.0) if on else Pal.red(0.3 * dim, 1.0))
	if on:
		draw_circle(lamp, 11.0, Pal.red(0.18 * dim, 2.0))
