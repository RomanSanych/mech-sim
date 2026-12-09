class_name IsoCheck
extends RefCounted
## 3D обратный клапан: никелированный ступенчатый корпус, синие цанговые кольца
## на обоих торцах (шестигранной гайки нет), гравировка и стрелка потока 1→2.
## Порт 1 (седло/треугольник, −X) → порт 2 (пружина, +X).
## Канал: у седла уже шара; дальше чуть шире шара. Масштаб от OD трубки.

const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const CsgBake = preload("res://scripts/view3d/csg_bake.gd")
const TubeFit = preload("res://scripts/domain/tube_fitting_catalog.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od: float = TubeFit.port_tube_od(el, "")
	if od < 1.0:
		od = 6.0
	var thread: String = str(el.port_name) if str(el.port_name) != "" else TubeFit.thread_for_tube_od(od)
	var body_s: float = TubeFit.armature_body_scale(od)
	var fit_scale: float = TubeFit.fitting_scale(thread, od) * 0.55
	var body_l: float = Parts.mm(36.0) * body_s
	var body_r: float = Parts.mm(9.0) * body_s
	var ball_r: float = Parts.mm(3.6) * body_s
	var seat_r: float = ball_r * 0.62
	var bore_r: float = ball_r * 1.12
	# Корпус: три цилиндра разного диаметра, ступенька посередине (реф: цанговый ОК).
	var r_big: float = body_r * 0.96
	var r_mid: float = body_r * 0.83
	var r_sml: float = body_r * 0.72
	var xa: float = -body_l * 0.5
	var xb: float = xa + body_l * 0.245
	var xc: float = xa + body_l * 0.55
	var xd: float = body_l * 0.5
	# Внутренняя часть: седло уже шара, шар в канале, пружина гонит шар в седло.
	var seat_x: float = -body_l * 0.20
	var travel: float = Parts.mm(7.0) * body_s
	var spring_end: float = body_l * 0.46
	# Шар опирается на обод седла: центр на sqrt(ball_r² − seat_r²) правее плоскости седла.
	var ball_x0: float = seat_x + sqrt(maxf(ball_r * ball_r - seat_r * seat_r, 0.0))
	_build_body(parent, xa, xb, xc, xd, r_sml, r_mid, r_big, bore_r)
	# Торцы — общие с дросселем с ОК: тот же построитель и каталог мешей.
	Parts.add_pushin_ends(
		parent, xd, 0.0, fit_scale, Parts.pushin_collar(), Parts.pushin_collet()
	)
	_build_seat(parent, seat_x, seat_r, bore_r, body_s)
	_build_marking(parent, xb, xc, xd, r_mid, r_big, body_s)
	# Порты — в цанговых кольцах: трубка садится в цангу.
	var end_l: float = xa - _end_len(fit_scale)
	var end_r: float = xd + _end_len(fit_scale)
	info["ports"]["1"] = Vector3(end_l + Parts.mm(1.2) * body_s, 0.0, 0.0)
	info["ports"]["2"] = Vector3(end_r - Parts.mm(1.2) * body_s, 0.0, 0.0)
	info["dirs"]["1"] = Vector3.LEFT
	info["dirs"]["2"] = Vector3.RIGHT
	_build_internals(parent, ball_r, ball_x0, travel, spring_end, bore_r, body_s)
	apply_opening(parent, el)
	Parts.add_tag(parent, str(el.tag), r_big + Parts.mm(14.0) * body_s)
	parent.set_meta("accessory_check", true)
	parent.set_meta("seat_aabb", AABB(
		Vector3(end_l, -r_big, -r_big),
		Vector3(end_r - end_l, r_big * 2.0, r_big * 2.0)
	))
	return info


static func apply_opening(root: Node3D, el) -> void:
	if root == null:
		return
	var open: float = clampf(float(el.opening), 0.0, 1.0)
	var ball: Node3D = root.get_node_or_null("CheckBall") as Node3D
	if ball != null:
		var x0: float = float(ball.get_meta("x0", ball.position.x))
		ball.set_meta("x0", x0)
		var travel: float = float(ball.get_meta("travel", Parts.mm(7.0)))
		ball.position.x = x0 + open * travel
	var spring: Node3D = root.get_node_or_null("CheckSpring") as Node3D
	if spring != null:
		_refresh_spring(spring, open)


## Никелированный корпус: сатин (реф — светлый матовый никель).
static func _body_silver() -> StandardMaterial3D:
	return Parts.mat("check_body", Color(0.70, 0.71, 0.73), 0.60, 0.30)


## Корпус: три цилиндра разного диаметра (ступенька посередине) + сквозной канал.
static func _build_body(
	parent: Node, xa: float, xb: float, xc: float, xd: float,
	r_sml: float, r_mid: float, r_big: float, bore_r: float
) -> void:
	var mat: Material = _body_silver()
	var comb := CSGCombiner3D.new()
	comb.name = "BodyCSG"
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	# Ступени: малая (у порта 1) → средняя → большая (у порта 2).
	comb.add_child(CsgBake.cyl(r_sml, xb - xa, Vector3((xa + xb) * 0.5, 0.0, 0.0), "x", UNION, 32))
	comb.add_child(CsgBake.cyl(r_mid, xc - xb, Vector3((xb + xc) * 0.5, 0.0, 0.0), "x", UNION, 32))
	comb.add_child(CsgBake.cyl(r_big, xd - xc, Vector3((xc + xd) * 0.5, 0.0, 0.0), "x", UNION, 32))
	# Сквозной канал: шире шара — шар ходит, пружина помещается.
	comb.add_child(CsgBake.cyl(
		bore_r, xd - xa + Parts.mm(2.0), Vector3((xa + xd) * 0.5, 0.0, 0.0), "x", SUB, 24
	))
	CsgBake.attach(parent, comb, mat, "window")


## Внутренняя часть: шар (CheckBall) + пружина (CheckSpring). Роли — internal (видно в рентгене).
static func _build_internals(
	parent: Node, ball_r: float, ball_x0: float, travel: float,
	spring_end: float, bore_r: float, body_s: float
) -> void:
	# Шар закрыт: опирается на обод седла (центр правее плоскости седла на sqrt(ball_r² − seat_r²)).
	var x0: float = ball_x0
	var ball := MeshInstance3D.new()
	ball.name = "CheckBall"
	ball.mesh = Parts.sphere_mesh(ball_r, 20, 12)
	ball.position = Vector3(x0, 0.0, 0.0)
	ball.set_meta("x0", x0)
	ball.set_meta("travel", travel)
	ball.set_meta("spring_end", spring_end)
	ball.material_override = Parts.mat("check_ball", Color(0.62, 0.63, 0.66), 0.9, 0.22)
	ball.set_meta("xray_role", "internal")
	parent.add_child(ball)
	var spring := Node3D.new()
	spring.name = "CheckSpring"
	spring.set_meta("xray_role", "internal")
	spring.set_meta("ball_r", ball_r)
	spring.set_meta("bore_r", bore_r)
	spring.set_meta("spring_end", spring_end)
	spring.set_meta("x0", x0)
	spring.set_meta("travel", travel)
	spring.set_meta("body_s", body_s)
	parent.add_child(spring)
	_refresh_spring(spring, 0.0)


## Пружина: от шара до упора в правом конце канала. Радиус витка — от bore_r (в канал входит).
static func _refresh_spring(spring: Node3D, open: float) -> void:
	var ball_r: float = float(spring.get_meta("ball_r", Parts.mm(3.6)))
	var bore_r: float = float(spring.get_meta("bore_r", Parts.mm(4.0)))
	var spring_end: float = float(spring.get_meta("spring_end", Parts.mm(10.0)))
	var x0: float = float(spring.get_meta("x0", 0.0))
	var travel: float = float(spring.get_meta("travel", Parts.mm(7.0)))
	var body_s: float = float(spring.get_meta("body_s", 1.0))
	var ball_x: float = x0 + clampf(open, 0.0, 1.0) * travel
	var x_start: float = ball_x + ball_r
	var x_end: float = spring_end
	if x_end < x_start + Parts.mm(2.0) * body_s:
		x_end = x_start + Parts.mm(2.0) * body_s
	var mi := spring.get_node_or_null("Coil") as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Coil"
		mi.material_override = Parts.mat("check_spring", Color(0.78, 0.72, 0.35), 0.92, 0.28)
		mi.set_meta("xray_role", "internal")
		spring.add_child(mi)
	var coil_r: float = bore_r * 0.64
	var wire_r: float = coil_r * 0.135
	mi.mesh = Parts.spring_mesh(
		x_start, x_end, coil_r, wire_r, 7
	)



## Наружная длина торцевой сборки (обойма + цанговое кольцо) от торца корпуса.
static func _end_len(fit_scale: float) -> float:
	return (Parts.mm(4.0) + Parts.mm(8.0)) * fit_scale


## Седло: вставка-кольцо в канале, отверстие уже шара (шар на нём и сидит). Роль internal.
static func _build_seat(
	parent: Node, seat_x: float, seat_r: float, bore_r: float, body_s: float
) -> void:
	var t: float = Parts.mm(0.9) * body_s
	var ring_r: float = bore_r * 0.94
	var comb := CSGCombiner3D.new()
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	# Кольцо целиком в канале; торц со стороны пружины (x = seat_x) — опора для шара.
	comb.add_child(CsgBake.cyl(ring_r, t, Vector3(seat_x - t * 0.5, 0.0, 0.0), "x", UNION, 24))
	comb.add_child(CsgBake.cyl(
		seat_r, t + Parts.mm(0.6) * body_s, Vector3(seat_x - t * 0.5, 0.0, 0.0), "x", SUB, 18
	))
	CsgBake.attach(parent, comb, Parts.mat("check_seat", Color(0.42, 0.44, 0.47), 0.55, 0.45), "internal")


## Гравировка на корпусе: стрелка потока 1→2 (учебно) и знак как на референсе.
static func _build_marking(
	parent: Node, xb: float, xc: float, xd: float, r_mid: float, r_big: float, body_s: float
) -> void:
	var mat: Material = Parts.mat("check_mark", Color(0.19, 0.2, 0.22), 0.35, 0.62)
	var thick: float = Parts.mm(0.3) * body_s
	var line: float = Parts.mm(0.52) * body_s
	# Стрелка потока 1→2 на большой ступени: по +X.
	var yb: float = r_big - Parts.mm(0.05) * body_s
	var tip_x: float = xd - Parts.mm(3.0) * body_s
	var head: float = Parts.mm(2.0) * body_s
	var tail_x: float = tip_x - Parts.mm(5.0) * body_s
	var shaft_end: float = tip_x - head * 0.55
	_mark_bar(parent, Vector3((tail_x + shaft_end) * 0.5, yb, 0.0), shaft_end - tail_x, line, thick, 0.0, mat)
	var d45: float = 0.7071068
	_mark_bar(parent, Vector3(tip_x - head * 0.5 * d45, yb, head * 0.5 * d45), head, line, thick, -135.0, mat)
	_mark_bar(parent, Vector3(tip_x - head * 0.5 * d45, yb, -head * 0.5 * d45), head, line, thick, 135.0, mat)
	# Знак с рефа (кольцо + риска + вилка) на средней ступени.
	var ym: float = r_mid - Parts.mm(0.05) * body_s
	var gx: float = (xb + xc) * 0.5 - Parts.mm(0.6) * body_s
	var ring_r: float = Parts.mm(1.25) * body_s
	var wire: float = Parts.mm(0.22) * body_s
	var ring := MeshInstance3D.new()
	ring.name = "MarkRing"
	var tm := TorusMesh.new()
	tm.inner_radius = ring_r - wire
	tm.outer_radius = ring_r + wire
	tm.rings = 12
	tm.ring_segments = 20
	ring.mesh = tm
	ring.position = Vector3(gx, ym, 0.0)
	ring.material_override = mat
	ring.set_meta("xray_role", "shell")
	parent.add_child(ring)
	_mark_bar(parent, Vector3(gx + Parts.mm(0.35) * body_s, ym, 0.0), Parts.mm(3.2) * body_s, line * 0.85, thick, 42.0, mat)
	_mark_bar(parent, Vector3(gx - Parts.mm(1.05) * body_s, ym, Parts.mm(0.42) * body_s), Parts.mm(2.6) * body_s, line * 0.85, thick, 196.0, mat)
	_mark_bar(parent, Vector3(gx - Parts.mm(1.05) * body_s, ym, -Parts.mm(0.42) * body_s), Parts.mm(2.6) * body_s, line * 0.85, thick, 164.0, mat)


## Рельефная риска на образующей цилиндра (гравировка/маркировка).
static func _mark_bar(
	parent: Node, center: Vector3, length: float, width: float, thick: float,
	angle_deg: float, mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(maxf(length, 0.0002), maxf(thick, 0.0002), maxf(width, 0.0002))
	mi.mesh = mesh
	mi.position = center
	mi.rotation_degrees = Vector3(0.0, angle_deg, 0.0)
	mi.material_override = mat
	mi.set_meta("xray_role", "shell")
	parent.add_child(mi)
