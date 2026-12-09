class_name IsoThrottleCheck
extends RefCounted
## 3D дроссель с ОК: чёрный корпус с углублением и двумя крепёжными отверстиями
## сверху, общие цанговые штуцеры (те же, что у обратного клапана), латунный винт
## с накаткой и контргайкой сверху (+Y) — по оси иглы.
## Внутри два параллельных канала одного радиуса, соединённых вертикальными
## перемычками: верхний — дроссель (игла), нижний — обводной КО. Концы каналов и
## перемычек — на осях друг друга, в стыках сферы того же радиуса (чистые Т-стыки).
## КО: седло у порта 2; пружина со стороны порта 1; поток 2→1 (от ПЦ)
## давит на шар со стороны без пружины и отжимает его от седла.

const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const CsgBake = preload("res://scripts/view3d/csg_bake.gd")
const TubeFit = preload("res://scripts/domain/tube_fitting_catalog.gd")
const IsoThrottle = preload("res://scripts/view3d/iso_throttle.gd")



static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var fixed: bool = str(el.accessory_class) == "throttle_check_fixed"
	var od: float = TubeFit.port_tube_od(el, "")
	if od < 1.0:
		od = 6.0
	var thread: String = str(el.port_name) if str(el.port_name) != "" else TubeFit.thread_for_tube_od(od)
	var body_s: float = TubeFit.armature_body_scale(od)
	# Штуцеры — общие с обратным клапаном: тот же построитель, тот же каталог мешей.
	var fit_scale: float = TubeFit.fitting_scale(thread, od) * 0.55
	var body_l: float = Parts.mm(44.0) * body_s
	var body_h: float = Parts.mm(36.0) * body_s
	var body_d: float = Parts.mm(22.0) * body_s
	var fillet_r: float = Parts.mm(3.0) * body_s
	# Ось штуцеров и канала дросселя чуть выше центра корпуса; обводной КО ниже.
	var thr_y: float = Parts.mm(2.0) * body_s
	var chk_y: float = -Parts.mm(10.0) * body_s
	var black := Parts.black()
	# Общий радиус всех каналов: дроссель, перемычки и камера КО одного Ø.
	var ball_r: float = Parts.mm(2.6) * body_s
	var ch_r: float = ball_r * 1.15
	var seat_r: float = ball_r * 0.58
	# Седло у порта 2 (+X); камера шара слева; пружина ещё левее (порт 1).
	var seat_x: float = body_l * 0.12
	_build_body_csg(
		parent, fixed, body_l, body_h, body_d, fillet_r, black, body_s,
		thr_y, chk_y, seat_x, seat_r, ch_r
	)
	var end_len: float = Parts.add_pushin_ends(
		parent, body_l * 0.5, thr_y, fit_scale, Parts.pushin_collar(), Parts.pushin_collet()
	)
	info["ports"]["1"] = Vector3(-body_l * 0.5 - end_len + Parts.mm(1.2) * body_s, thr_y, 0.0)
	info["ports"]["2"] = Vector3(body_l * 0.5 + end_len - Parts.mm(1.2) * body_s, thr_y, 0.0)
	info["dirs"]["1"] = Vector3.LEFT
	info["dirs"]["2"] = Vector3.RIGHT
	_build_check_internals(parent, body_l, seat_x, ball_r, seat_r, ch_r, body_s, chk_y)
	var top_extra: float = 0.0
	if not fixed:
		top_extra = _build_throttle_screw(parent, body_h, body_s, thr_y, ch_r)
	parent.set_meta("thr_y", thr_y)
	parent.set_meta("chk_y", chk_y)
	parent.set_meta("throttle_fixed", fixed)
	parent.set_meta("accessory_throttle_check", true)
	parent.set_meta("body_s", body_s)
	apply_opening(parent, el)
	Parts.add_tag(parent, str(el.tag), body_h * 0.5 + top_extra + Parts.mm(6.0) * body_s)
	parent.set_meta("seat_aabb", AABB(
		Vector3(-body_l * 0.5 - end_len, -body_h * 0.5, -body_d * 0.5),
		Vector3(body_l + end_len * 2.0, body_h + top_extra, body_d)
	))
	return info


static func apply_opening(root: Node3D, el) -> void:
	if root == null or el == null:
		return
	if not bool(root.get_meta("throttle_fixed", false)):
		_apply_screw(root, el)
	var press = el.get("port_press")
	var p1: float = 101325.0
	var p2: float = 101325.0
	if press is Dictionary:
		p1 = float((press as Dictionary).get("1", 101325.0))
		p2 = float((press as Dictionary).get("2", 101325.0))
	var crack_bar: float = 0.2
	if el.get("crack_pressure_bar") != null:
		crack_bar = float(el.get("crack_pressure_bar"))
	var crack_pa: float = clampf(crack_bar, 0.01, 5.0) * 1.0e5
	# Открытие КО при давлении со стороны ПЦ (порт 2).
	var check_open: float = clampf(((p2 - p1) - crack_pa) / 0.30e5, 0.0, 1.0)
	var ball: Node3D = root.get_node_or_null("CheckBall") as Node3D
	if ball != null:
		var x0: float = float(ball.get_meta("x0", ball.position.x))
		var travel: float = float(ball.get_meta("travel", Parts.mm(6.0)))
		var chk_y: float = float(ball.get_meta("chk_y", ball.position.y))
		# От седла (справа) — влево, к пружине.
		ball.position = Vector3(x0 - check_open * travel, chk_y, 0.0)
	var spring: Node3D = root.get_node_or_null("CheckSpring") as Node3D
	if spring != null:
		_refresh_check_spring(spring, check_open)


## Винт сверху (+Y): закрытие (opening↓) — игла глубже в канал и по часовой,
## если смотреть на шляпку сверху.
static func _apply_screw(root: Node3D, el) -> void:
	var screw: Node3D = root.get_node_or_null("ThrottleScrew") as Node3D
	if screw == null:
		return
	var open: float = clampf(float(el.opening), 0.0, 1.0)
	var travel: float = float(screw.get_meta("travel", Parts.mm(4.8)))
	var y0: float = float(screw.get_meta("y0", screw.position.y))
	screw.set_meta("y0", y0)
	screw.position.y = y0 - (1.0 - open) * travel
	# Правая резьба: закрытие — по часовой сверху на шляпку (−Y в Godot).
	screw.rotation_degrees = Vector3(0.0, -(1.0 - open) * 900.0, 0.0)


## Захват винта — тот же расчёт, что у дросселя (ось Y).
static func pick_screw(root: Node3D, origin: Vector3, dir: Vector3) -> bool:
	return IsoThrottle.pick_screw(root, origin, dir)


## Радиус отверстия седла иглы (перемычка в канале дросселя).
static func _needle_seat_r(ch_r: float) -> float:
	return ch_r * 0.74


## Глубина углубления на верхней грани корпуса.
static func _pocket_depth(body_s: float) -> float:
	return Parts.mm(3.0) * body_s


static func _build_body_csg(
	parent: Node, fixed: bool, body_l: float, body_h: float, body_d: float,
	fillet_r: float, mat: Material, body_s: float,
	thr_y: float, chk_y: float, seat_x: float, seat_r: float, ch_r: float
) -> void:
	var comb := CSGCombiner3D.new()
	comb.name = "BodyCSG"
	var r: float = fillet_r
	var hl: float = body_l * 0.5
	var hh: float = body_h * 0.5
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	comb.add_child(CsgBake.box(Vector3(body_l - 2.0 * r, body_h, body_d), Vector3.ZERO))
	comb.add_child(CsgBake.box(Vector3(body_l, body_h - 2.0 * r, body_d), Vector3.ZERO))
	var corners: Array = [
		Vector3(-(hl - r), -(hh - r), 0.0),
		Vector3(hl - r, -(hh - r), 0.0),
		Vector3(-(hl - r), hh - r, 0.0),
		Vector3(hl - r, hh - r, 0.0),
	]
	for cpos in corners:
		comb.add_child(CsgBake.cyl(r, body_d, cpos as Vector3, "z", UNION, 12))

	# Углубление на верхней грани (реф) и два крепёжных отверстия в его дне.
	var pocket_l: float = body_l * 0.62
	var pocket_d: float = body_d * 0.72
	var pocket_depth: float = _pocket_depth(body_s)
	comb.add_child(CsgBake.box(
		Vector3(pocket_l, pocket_depth * 2.0, pocket_d), Vector3(0.0, hh, 0.0), SUB
	))
	# Отверстия глухие — до канала дросселя не доходят.
	var hole_r: float = Parts.mm(2.0) * body_s
	var hole_depth: float = Parts.mm(4.0) * body_s
	var hole_x: float = pocket_l * 0.5 - hole_r * 1.4
	for sgn in [-1.0, 1.0]:
		comb.add_child(CsgBake.cyl(
			hole_r, hole_depth + Parts.mm(1.0) * body_s,
			Vector3(float(sgn) * hole_x, hh - pocket_depth - hole_depth * 0.5 + Parts.mm(0.5) * body_s, 0.0),
			"y", SUB, 18
		))

	# Канал дросселя — сквозной, общий радиус.
	var tunnel_len: float = body_l + Parts.mm(2.0) * body_s
	comb.add_child(CsgBake.cyl(ch_r, tunnel_len, Vector3(0.0, thr_y, 0.0), "x", SUB, 20))

	# Канал КО: камера шара от левой перемычки до седла, узкое седло, выход до правой.
	var gal_x_l: float = -hl + Parts.mm(5.5) * body_s
	var gal_x_r: float = hl - Parts.mm(5.5) * body_s
	var seat_len: float = Parts.mm(3.2) * body_s
	var chamber_len: float = maxf(seat_x - gal_x_l, Parts.mm(4.0) * body_s)
	comb.add_child(CsgBake.cyl(
		ch_r, chamber_len, Vector3(gal_x_l + chamber_len * 0.5, chk_y, 0.0), "x", SUB, 18
	))
	# Узкое седло — единственная ступенька в канале.
	comb.add_child(CsgBake.cyl(
		seat_r, seat_len + Parts.mm(0.6) * body_s,
		Vector3(seat_x + seat_len * 0.5, chk_y, 0.0), "x", SUB, 16
	))
	var out_from: float = seat_x + seat_len
	var out_len: float = maxf(gal_x_r - out_from, Parts.mm(4.0) * body_s)
	comb.add_child(CsgBake.cyl(
		ch_r, out_len, Vector3(out_from + out_len * 0.5, chk_y, 0.0), "x", SUB, 18
	))

	# Вертикальные перемычки thr↔chk: концы на осях каналов, в стыках — сферы.
	var gal_h: float = absf(thr_y - chk_y)
	var gal_y: float = 0.5 * (thr_y + chk_y)
	for gx: float in [gal_x_l, gal_x_r]:
		comb.add_child(CsgBake.cyl(ch_r, gal_h, Vector3(gx, gal_y, 0.0), "y", SUB, 18))
		comb.add_child(CsgBake.sphere(ch_r, Vector3(gx, thr_y, 0.0), SUB, 18))
		comb.add_child(CsgBake.sphere(ch_r, Vector3(gx, chk_y, 0.0), SUB, 18))

	if fixed:
		var r_neck: float = Parts.mm(0.95) * body_s
		var gap: float = Parts.mm(3.5) * body_s
		comb.add_child(CsgBake.cyl(ch_r + Parts.mm(0.25) * body_s, gap, Vector3(0.0, thr_y, 0.0), "x", UNION, 20))
		comb.add_child(CsgBake.cyl(r_neck, gap + Parts.mm(1.0) * body_s, Vector3(0.0, thr_y, 0.0), "x", SUB, 16))
	else:
		var r_seat: float = _needle_seat_r(ch_r)
		var seat_gap: float = Parts.mm(9.0) * body_s
		comb.add_child(CsgBake.cyl(ch_r + Parts.mm(0.25) * body_s, seat_gap, Vector3(0.0, thr_y, 0.0), "x", UNION, 20))
		comb.add_child(CsgBake.cyl(r_seat, seat_gap + Parts.mm(1.0) * body_s, Vector3(0.0, thr_y, 0.0), "x", SUB, 16))
		# Колодец иглы — сверху (+Y), от дна углубления до оси канала дросселя.
		var well_r: float = r_seat + Parts.mm(0.35) * body_s
		var well_top: float = hh - pocket_depth + Parts.mm(0.5) * body_s
		var well_len: float = well_top - thr_y
		comb.add_child(CsgBake.cyl(
			well_r, well_len, Vector3(0.0, thr_y + well_len * 0.5, 0.0), "y", SUB, 18
		))
	CsgBake.attach(parent, comb, mat, "window")



## Винт сверху (+Y), по оси иглы: латунный фланец на дне углубления, стальная
## контргайка с накаткой, латунная головка с накаткой и шлицем. Игла входит в
## канал дросселя. Возвращает высоту сборки над верхней гранью корпуса.
static func _build_throttle_screw(
	parent: Node, body_h: float, body_s: float, thr_y: float, ch_r: float
) -> float:
	var brass: StandardMaterial3D = IsoThrottle._screw_brass()
	var steel: StandardMaterial3D = Parts.steel()
	var floor_y: float = body_h * 0.5 - _pocket_depth(body_s)
	var seat_r: float = _needle_seat_r(ch_r)
	var needle_r: float = seat_r * 0.95
	var travel: float = seat_r * 2.0 + Parts.mm(0.4) * body_s
	var flange_r: float = Parts.mm(5.6) * body_s
	var flange_h: float = Parts.mm(1.8) * body_s
	var nut_r: float = Parts.mm(4.4) * body_s
	var nut_h: float = Parts.mm(3.6) * body_s
	var neck_r: float = Parts.mm(2.9) * body_s
	# Шейка длиннее хода иглы: в закрытом положении головка не въезжает в контргайку.
	var neck_h: float = travel + Parts.mm(0.8) * body_s
	var head_r: float = Parts.mm(3.9) * body_s
	var head_h: float = Parts.mm(4.6) * body_s
	var y: float = floor_y
	# Фланец утоплен в дно углубления на 0,3 мм — нет совпадающих плоскостей с корпусом.
	var sink: float = Parts.mm(0.3) * body_s
	Parts.cyl(
		parent, flange_r, flange_h + sink,
		Vector3(0.0, y + flange_h * 0.5 - sink * 0.5, 0.0), "y", brass, 28, "control"
	)
	y += flange_h
	Parts.cyl(parent, nut_r, nut_h, Vector3(0.0, y + nut_h * 0.5, 0.0), "y", steel, 24, "control")
	Parts.add_knurl(parent, nut_r, nut_h, Vector3(0.0, y + nut_h * 0.5, 0.0), 22, steel, "control")
	y += nut_h
	var screw := Node3D.new()
	screw.name = "ThrottleScrew"
	screw.position = Vector3(0.0, y + neck_h + head_h * 0.5, 0.0)
	screw.set_meta("y0", screw.position.y)
	screw.set_meta("travel", travel)
	screw.set_meta("throttle_screw", true)
	parent.add_child(screw)
	# Шейка и головка — в узле винта: ездят и вращаются вместе с ним.
	Parts.cyl(screw, neck_r, neck_h, Vector3(0.0, -head_h * 0.5 - neck_h * 0.5, 0.0), "y", brass, 20, "control")
	var head_csg := CSGCombiner3D.new()
	head_csg.name = "HeadCSG"
	head_csg.add_child(CsgBake.cyl(head_r, head_h, Vector3.ZERO, "y", CSGShape3D.OPERATION_UNION, 28))
	# Шлиц на верхнем торце (+Y), длиннее диаметра головки — прорезает насквозь.
	head_csg.add_child(CsgBake.box(
		Vector3(head_r * 2.0 + Parts.mm(1.5) * body_s, Parts.mm(2.6) * body_s, Parts.mm(1.25) * body_s),
		Vector3(0.0, head_h * 0.5 - Parts.mm(0.35) * body_s, 0.0), CSGShape3D.OPERATION_SUBTRACTION
	))
	CsgBake.attach(screw, head_csg, brass, "control")
	# Накатка — ниже шлица: зубцы не перекрывают прорезь.
	var slot_depth: float = Parts.mm(1.65) * body_s
	var knurl_h: float = head_h - slot_depth - Parts.mm(0.2) * body_s
	Parts.add_knurl(
		screw, head_r, knurl_h,
		Vector3(0.0, -slot_depth * 0.5 - Parts.mm(0.1) * body_s, 0.0), 24, brass, "control"
	)
	# Игла: в открытом положении конец над отверстием седла (канал свободен),
	# в закрытом — ниже оси канала (отверстие перекрыто).
	var tip_y: float = thr_y + seat_r + Parts.mm(0.2) * body_s - screw.position.y
	var shaft_top: float = -head_h * 0.5
	var shaft_len: float = maxf(shaft_top - tip_y, Parts.mm(1.0) * body_s)
	Parts.cyl(screw, needle_r, shaft_len, Vector3(0.0, (shaft_top + tip_y) * 0.5, 0.0), "y", brass, 16, "control")
	return screw.position.y + head_h * 0.5 - body_h * 0.5


## Седло у +X (порт 2); упор пружины у порта 1 (−X).
static func _build_check_internals(
	parent: Node, body_l: float, seat_x: float, ball_r: float, seat_r: float,
	bore_r: float, body_s: float, chk_y: float
) -> void:
	var travel: float = Parts.mm(5.5) * body_s
	var abutment_x: float = -body_l * 0.28
	# Торец пружины на плоскости кольца-упора.
	var spring_end: float = abutment_x + Parts.mm(0.6) * body_s
	var seat_mat := Parts.mat("tc_seat", Color(0.38, 0.40, 0.43), 0.55, 0.42)
	var stop_mat := Parts.mat("tc_spring_stop", Color(0.55, 0.52, 0.42), 0.75, 0.38)
	# Кольцо-седло в канале: отверстие уже шара, шар опирается на его торец.
	var ring_t: float = Parts.mm(0.8) * body_s
	var seat_face_x: float = seat_x - ring_t
	_add_seat_ring(parent, seat_face_x, chk_y, bore_r, seat_r, body_s, seat_mat)
	# Упор пружины — кольцо с большим отверстием (воздух идёт сквозь центр).
	_add_spring_abutment_ring(parent, abutment_x, chk_y, bore_r, body_s, stop_mat)
	# Закрыт: шар слева, опирается на обод седла.
	var x0: float = seat_face_x - sqrt(maxf(ball_r * ball_r - seat_r * seat_r, 0.0))
	var ball := MeshInstance3D.new()
	ball.name = "CheckBall"
	ball.mesh = Parts.sphere_mesh(ball_r, 20, 12)
	ball.position = Vector3(x0, chk_y, 0.0)
	ball.set_meta("x0", x0)
	ball.set_meta("chk_y", chk_y)
	ball.set_meta("travel", travel)
	ball.set_meta("spring_end", spring_end)
	ball.material_override = Parts.mat("tc_ball", Color(0.62, 0.63, 0.66), 0.9, 0.22)
	ball.set_meta("xray_role", "internal")
	parent.add_child(ball)
	var spring := Node3D.new()
	spring.name = "CheckSpring"
	spring.position = Vector3(0.0, chk_y, 0.0)
	spring.set_meta("xray_role", "internal")
	spring.set_meta("ball_r", ball_r)
	spring.set_meta("bore_r", bore_r)
	spring.set_meta("spring_end", spring_end)
	spring.set_meta("x0", x0)
	spring.set_meta("travel", travel)
	spring.set_meta("body_s", body_s)
	spring.set_meta("chk_y", chk_y)
	parent.add_child(spring)
	_refresh_check_spring(spring, 0.0)


## Кольцо-седло: обод у стенки канала, отверстие уже шара. Геометрия запекается
## один раз на (радиус канала, радиус отверстия, толщина) и берётся из каталога.
static func _add_seat_ring(
	parent: Node, seat_face_x: float, y: float, ch_r: float, seat_r: float, body_s: float, mat: Material
) -> void:
	var t: float = Parts.mm(0.8) * body_s
	# Кольцо заходит в перемычку корпуса на 0,3 мм — его торец не совпадает с гранью канала.
	var ring_h: float = t + Parts.mm(0.3) * body_s
	var key: String = "tc_seat|%.5f|%.5f|%.5f" % [ch_r, seat_r, ring_h]
	CsgBake.attach_cached(parent, key, func() -> CSGCombiner3D:
		var comb := CSGCombiner3D.new()
		comb.add_child(CsgBake.cyl(ch_r * 0.98, ring_h, Vector3.ZERO, "x", CSGShape3D.OPERATION_UNION, 20))
		comb.add_child(CsgBake.cyl(
			seat_r * 1.02, ring_h + Parts.mm(0.6) * body_s, Vector3.ZERO, "x", CSGShape3D.OPERATION_SUBTRACTION, 16
		))
		return comb
	, mat, "internal", Transform3D(Basis.IDENTITY, Vector3(seat_face_x + ring_h * 0.5, y, 0.0)))


## Кольцо-упор: тонкий обод у стенки канала, центр открыт под воздух и пружину.
static func _add_spring_abutment_ring(
	parent: Node, x: float, y: float, bore_r: float, body_s: float, mat: Material
) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "SpringAbutment"
	# Как Parts.oring: inner/outer — крайние радиусы от оси тора (отверстие = inner).
	var minor: float = Parts.mm(0.55) * body_s
	var major: float = bore_r * 0.82
	ring.mesh = Parts.torus_mesh(
		maxf(major - minor, bore_r * 0.55), minf(major + minor, bore_r * 0.96), 18, 12
	)
	ring.material_override = mat
	ring.set_meta("xray_role", "internal")
	# Тор по умолчанию вокруг Y; ось канала = X → поворот как у Parts.oring.
	ring.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	ring.position = Vector3(x, y, 0.0)
	parent.add_child(ring)


## Пружина слева от шара: при открытии (шар ←) сжимается.
static func _refresh_check_spring(spring: Node3D, open: float) -> void:
	var ball_r: float = float(spring.get_meta("ball_r", Parts.mm(3.0)))
	var spring_end: float = float(spring.get_meta("spring_end", -0.01))
	var x0: float = float(spring.get_meta("x0", 0.0))
	var travel: float = float(spring.get_meta("travel", Parts.mm(5.5)))
	var body_s: float = float(spring.get_meta("body_s", 1.0))
	var ball_x: float = x0 - clampf(open, 0.0, 1.0) * travel
	var x_start: float = spring_end
	var x_end: float = ball_x - ball_r * 0.92
	if x_end < x_start + Parts.mm(2.0) * body_s:
		x_end = x_start + Parts.mm(2.0) * body_s
	var mi := spring.get_node_or_null("Coil") as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Coil"
		mi.material_override = Parts.mat("tc_spring", Color(0.78, 0.72, 0.35), 0.92, 0.28)
		mi.set_meta("xray_role", "internal")
		spring.add_child(mi)
	var bore_r: float = float(spring.get_meta("bore_r", Parts.mm(3.0)))
	mi.mesh = Parts.spring_mesh(
		x_start, x_end, bore_r * 0.78, Parts.mm(0.35) * body_s, 7
	)
