class_name IsoFrlParts
extends RefCounted
## Детали 3D блока подготовки воздуха (FRL) по референсу Festo MSB4-FRC.
## Размеры — из docs/qa/reviews/frl-3d-spec.md (каталог Festo, стр. 7 + чертёж).
## Оси: X вдоль потока (порт 1 слева), Y вверх (0 — ось портов), +Z — передняя грань.
## Все размеры в мм при body_s = 1; сборка вызывается из iso_frl.gd.
## Криволинейные детали (колбы, кожух, купол, манометр, рычаг, кронштейн) — тела вращения
## и призмы: lathe_mesh, bar_mesh, frame_mesh, extrude_mesh.

const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const IsoReg = preload("res://scripts/view3d/iso_regulator.gd")

## Шкала манометра: 0…16 бар, обход 270°. Раскладка — под взгляд со стороны +Z:
## 0 бар — внизу слева, 16 бар — внизу справа, рост по часовой стрелке.
const GAUGE_MAX_BAR := 16.0
const GAUGE_START_DEG := 135.0
const GAUGE_SWEEP_DEG := 270.0

## Кэш мешей модулей (ключ — размеры профиля).
static var _profile_meshes: Dictionary = {}


## Таблица размеров блока. Все значения — в метрах (мм × body_s).
## Значения по X в таблице — для полного состава; ниже раскладка пересчитывается по составу
## (has_shutoff / has_filter / has_lub): модули собираются по центру, снятые не строятся.
static func dims(body_s: float, has_shutoff: bool = true, has_filter: bool = true, has_lub: bool = true) -> Dictionary:
	var s: float = body_s
	var out: Dictionary = {
		"body_s": s,
		# Полугабарит корпуса — порты 1/2 на ±70 мм от центра при Ø6.
		"half_len": Parts.mm(60.3) * s,
		"port_y": 0.0,
		# Модули по X (слева направо): торцевая плита 1 → клапан → плита A →
		# фильтр-регулятор → плита B → лубрикатор → торцевая плита 2. Шаг модулей 40,2 мм.
		"end1_x0": Parts.mm(-60.3) * s,
		"end1_x1": Parts.mm(-56.3) * s,
		"shut_x0": Parts.mm(-56.3) * s,
		"shut_x1": Parts.mm(-20.1) * s,
		"conn_a_x0": Parts.mm(-20.1) * s,
		"conn_a_x1": Parts.mm(-18.1) * s,
		"fr_x0": Parts.mm(-18.1) * s,
		"fr_x1": Parts.mm(18.1) * s,
		"conn_b_x0": Parts.mm(18.1) * s,
		"conn_b_x1": Parts.mm(20.1) * s,
		"lub_x0": Parts.mm(20.1) * s,
		"lub_x1": Parts.mm(56.3) * s,
		"end2_x0": Parts.mm(56.3) * s,
		"end2_x1": Parts.mm(60.3) * s,
		# Корпус: высота 58,4 мм, глубина 42 мм, ось портов на 27 мм ниже верха.
		"body_top": Parts.mm(27.0) * s,
		"body_bot": Parts.mm(-31.4) * s,
		"body_d": Parts.mm(42.0) * s,
		"fillet_r": Parts.mm(4.0) * s,
		"chamfer": Parts.mm(2.0) * s,
		"plate_inset": Parts.mm(0.6) * s,
		# Секция регулятора: координаты локальные (ось секции на X = 0, sec_dy — подъём).
		# Кольцо фиксации, шейка и ручка уставки стоят на верхней грани корпуса.
		"sec_dy": Parts.mm(15.0) * s,
		"ring_r": Parts.mm(20.0) * s,
		"ring_h": Parts.mm(4.0) * s,
		"ring_cy": Parts.mm(14.0) * s,
		"neck_r": Parts.mm(12.5) * s,
		"neck_h": Parts.mm(16.6) * s,
		"neck_cy": Parts.mm(24.3) * s,
		"knob_y0": Parts.mm(32.6) * s,
		"knob_r": Parts.mm(18.5) * s,
		"knob_h": Parts.mm(39.4) * s,
		"rib_r": Parts.mm(19.4) * s,
		"knob_top": Parts.mm(87.0) * s,
		# Замок ручки слева: выступ на шейке, B6 = 29,7 мм от оси ручки до левого края.
		"lock_x": Parts.mm(-29.7) * s,
		"lock_cy": Parts.mm(29.0) * s,
		"lock_h": Parts.mm(5.6) * s,
		"lock_w": Parts.mm(8.0) * s,
		# Манометр на передней грани фильтра-редуктора: центр на оси портов и оси модуля.
		"gauge_x": 0.0,
		"gauge_y": 0.0,
		"gauge_r": Parts.mm(15.0) * s,
		# Колбы: фильтр (ось X = 0) и лубрикатор (ось X = +40,2).
		"filter_bowl_x": 0.0,
		"lub_bowl_x": Parts.mm(40.2) * s,
		"collar_r": Parts.mm(18.4) * s,
		"collar_y0": Parts.mm(-47.7) * s,
		"collar_y1": Parts.mm(-30.9) * s,
		"guard_r": Parts.mm(18.0) * s,
		"guard_y0": Parts.mm(-113.4) * s,
		"guard_y1": Parts.mm(-47.2) * s,
		"guard_t": Parts.mm(1.2) * s,
		"guard_rb": Parts.mm(7.0) * s,
		"guard_cup_h": Parts.mm(14.0) * s,
		"guard_hole_r": Parts.mm(5.0) * s,
		"guard_rib_w": Parts.mm(5.6) * s,
		"guard_rib_f": Parts.mm(3.6) * s,
		"slot_n": 8,
		"bowl_r": Parts.mm(15.5) * s,
		"bowl_rb": Parts.mm(6.0) * s,
		"level_r": Parts.mm(15.0) * s,
		"level_oil_top": Parts.mm(-82.0) * s,
		"level_cond_top": Parts.mm(-100.0) * s,
		"drain_y": Parts.mm(-130.7) * s,
		# Лубрикатор: купол-капельница и пробка заливки масла на верхней грани.
		"dome_x": Parts.mm(42.0) * s,
		"dome_r": Parts.mm(9.0) * s,
		"dome_top": Parts.mm(52.9) * s,
		"dome_cy": Parts.mm(44.8) * s,
		"dome_base_h": Parts.mm(4.0) * s,
		"dome_neck_h": Parts.mm(6.0) * s,
		"plug_x": Parts.mm(27.0) * s,
		"plug_r": Parts.mm(4.5) * s,
		"plug_h": Parts.mm(9.0) * s,
		# Отсечной клапан: шар на оси портов, шток, гайка и рычаг сверху.
		"valve_x": Parts.mm(-38.2) * s,
		"valve_ball_r": Parts.mm(6.0) * s,
		"valve_bore_r": Parts.mm(3.0) * s,
		"valve_bore_out": Parts.mm(1.2) * s,
		"valve_stem_r": Parts.mm(2.0) * s,
		"nut_r": Parts.mm(7.0) * s,
		"nut_h": Parts.mm(4.0) * s,
		"lever_y": Parts.mm(34.0) * s,
		"lever_len": Parts.mm(12.0) * s,
		"lever_hub_r": Parts.mm(5.2) * s,
		"lever_tip_r": Parts.mm(3.6) * s,
		"lever_pad_hx": Parts.mm(4.5) * s,
		"lever_pad_hz": Parts.mm(6.5) * s,
		"lever_pad_h": Parts.mm(6.5) * s,
		"hub_r": Parts.mm(4.5) * s,
		"hub_h": Parts.mm(6.0) * s,
		"lever_pick_r": Parts.mm(6.0) * s,
		"lever_arm_r": Parts.mm(5.0) * s,
		# Выход сброса — на задней грани корпуса фильтра-редуктора, ниже оси портов.
		"relief_r": Parts.mm(4.0) * s,
		"relief_h": Parts.mm(3.0) * s,
		"relief_y": Parts.mm(-17.5) * s,
		# Кронштейн: пластина на 23 мм позади задней грани, две полки к корпусу.
		"bracket_w": Parts.mm(26.0) * s,
		"bracket_y0": Parts.mm(-40.0) * s,
		"bracket_y1": Parts.mm(46.0) * s,
		"slot_w": Parts.mm(10.0) * s,
		"slot_h": Parts.mm(4.5) * s,
		"slot_y": Parts.mm(38.0) * s,
		"bracket_t": Parts.mm(3.0) * s,
		"bracket_z": Parts.mm(-44.0) * s,
		"bracket_web_w": Parts.mm(20.0) * s,
		"bracket_web_h": Parts.mm(4.0) * s,
		"bracket_web_y0": Parts.mm(-27.0) * s,
		"bracket_web_y1": Parts.mm(21.0) * s,
	}
	# Состав блока: модули собираются по центру, снятые — не строятся.
	var n_mod: int = 1 + (1 if has_shutoff else 0) + (1 if has_lub else 0)
	var mod_w: float = Parts.mm(36.2) * s
	var conn_w: float = Parts.mm(2.0) * s
	var end_w: float = Parts.mm(4.0) * s
	var total: float = end_w * 2.0 + mod_w * float(n_mod) + conn_w * float(n_mod - 1)
	var x_left: float = -total * 0.5
	out["has_shutoff"] = has_shutoff
	out["has_filter"] = has_filter
	out["has_lub"] = has_lub
	out["half_len"] = total * 0.5
	out["end1_x0"] = x_left
	out["end1_x1"] = x_left + end_w
	out["end2_x1"] = x_left + total
	out["end2_x0"] = x_left + total - end_w
	var idx: int = 0
	if has_shutoff:
		var cx: float = x_left + end_w + mod_w * 0.5
		out["shut_x0"] = cx - mod_w * 0.5
		out["shut_x1"] = cx + mod_w * 0.5
		out["valve_x"] = cx
		out["conn_a_x0"] = cx + mod_w * 0.5
		out["conn_a_x1"] = cx + mod_w * 0.5 + conn_w
		idx = 1
	var rx: float = x_left + end_w + mod_w * 0.5 + float(idx) * (mod_w + conn_w)
	out["reg_x"] = rx
	out["fr_x0"] = rx - mod_w * 0.5
	out["fr_x1"] = rx + mod_w * 0.5
	out["filter_bowl_x"] = rx
	out["gauge_x"] = rx
	if has_lub:
		var lx: float = rx + mod_w + conn_w
		out["lub_x0"] = lx - mod_w * 0.5
		out["lub_x1"] = lx + mod_w * 0.5
		out["conn_b_x0"] = rx + mod_w * 0.5
		out["conn_b_x1"] = rx + mod_w * 0.5 + conn_w
		out["lub_bowl_x"] = lx
		out["dome_x"] = lx + Parts.mm(1.8) * s
		out["plug_x"] = lx - Parts.mm(13.2) * s
	return out


## Угол поворота стрелки (вокруг Z; лезвие смотрит по локальной +Y) для давления:
## 0 бар → 135° (внизу слева при взгляде с +Z), 16 бар → −135° (внизу справа).
static func gauge_angle_deg(bar: float) -> float:
	var t: float = clampf(bar / GAUGE_MAX_BAR, 0.0, 1.0)
	return GAUGE_START_DEG - t * GAUGE_SWEEP_DEG


## Корпуса: торцевые и соединительные плиты, модули по составу блока, выход сброса.
static func build_bodies(parent: Node, d: Dictionary) -> void:
	var s: float = float(d["body_s"])
	var body_mat: StandardMaterial3D = Parts.mat("frl_body", Color(0.14, 0.15, 0.16), 0.20, 0.50)
	var valve_mat: StandardMaterial3D = Parts.mat("frl_valve", Color(0.18, 0.19, 0.21), 0.20, 0.50)
	var plate_mat: StandardMaterial3D = Parts.mat("frl_plate", Color(0.07, 0.075, 0.08), 0.25, 0.55)
	var top: float = float(d["body_top"])
	var bot: float = float(d["body_bot"])
	var depth: float = float(d["body_d"])
	var r: float = float(d["fillet_r"])
	var ch: float = float(d["chamfer"])
	var inset: float = float(d["plate_inset"])
	var pd: float = depth - inset * 2.0
	var pr: float = maxf(r - inset, Parts.mm(1.0) * s)
	var pch: float = minf(ch, Parts.mm(1.0) * s)
	var has_shut: bool = bool(d.get("has_shutoff", true))
	var has_lub: bool = bool(d.get("has_lub", true))
	var reg_x: float = float(d.get("reg_x", 0.0))
	# Торцевые плиты — на их гранях порты 1 (слева) и 2 (справа).
	module(parent, float(d["end1_x0"]), float(d["end1_x1"]), bot, top, pd, pr, pch, plate_mat, "shell")
	module(parent, float(d["end2_x0"]), float(d["end2_x1"]), bot, top, pd, pr, pch, plate_mat, "shell")
	# Соединительные плиты — тот же профиль, чуть уже модулей: стык читается канавкой.
	if has_shut:
		module(parent, float(d["conn_a_x0"]), float(d["conn_a_x1"]), bot, top, pd, pr, pch, plate_mat, "shell")
	if has_lub:
		module(parent, float(d["conn_b_x0"]), float(d["conn_b_x1"]), bot, top, pd, pr, pch, plate_mat, "shell")
	# Модули: отсечной клапан, фильтр-регулятор, лубрикатор.
	if has_shut:
		module(parent, float(d["shut_x0"]), float(d["shut_x1"]), bot, top, depth, r, ch, valve_mat, "window")
	module(parent, float(d["fr_x0"]), float(d["fr_x1"]), bot, top, depth, r, ch, body_mat, "window")
	if has_lub:
		module(parent, float(d["lub_x0"]), float(d["lub_x1"]), bot, top, depth, r, ch, body_mat, "window")
	# Выход сброса — бобышка на задней грани фильтра-редуктора (на 0,5 мм входит в корпус).
	var rh: float = float(d["relief_h"])
	Parts.cyl(
		parent, float(d["relief_r"]), rh,
		Vector3(reg_x, float(d["relief_y"]), -depth * 0.5 - rh * 0.5 + Parts.mm(0.5) * s),
		"z", Parts.black(), 20, "shell"
	)


## Модуль одним мешем: скруглённый прямоугольный профиль (XZ) вдоль Y с фасками
## сверху и снизу. Одна замкнутая поверхность — совпадающих граней нет.
static func module(
	parent: Node, x0: float, x1: float, y0: float, y1: float, depth: float,
	r: float, chamfer: float, mat: Material, role: String
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = module_mesh((x1 - x0) * 0.5, depth * 0.5, y0, y1, r, chamfer)
	mi.position = Vector3((x0 + x1) * 0.5, 0.0, 0.0)
	mi.material_override = mat
	mi.set_meta("xray_role", role)
	parent.add_child(mi)


## Меш модуля: кольца профиля на четырёх высотах (нижняя фаска, стенка, верхняя фаска)
## и две крышки. Нормали — аналитические: на скруглениях плавные, на гранях плоские.
static func module_mesh(hx: float, hz: float, y0: float, y1: float, r: float, chamfer: float) -> ArrayMesh:
	var key: String = "frlmod|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f" % [hx, hz, y0, y1, r, chamfer]
	if _profile_meshes.has(key):
		return _profile_meshes[key] as ArrayMesh
	# Радиус скругления не может превышать полуразмеры профиля (узкие плиты — стыки).
	var rr0: float = minf(r, minf(hx, hz))
	var c: float = clampf(chamfer, 0.0, minf((y1 - y0) * 0.45, rr0 * 0.9))
	var segs: int = 6
	var n: int = 4 * (segs + 1)
	var ring_y: Array = [y0, y0 + c, y1 - c, y1]
	var ring_in: Array = [c, 0.0, 0.0, c]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var outs := PackedVector3Array()
	var rings: Array = []
	for k in 4:
		var ring := PackedVector3Array()
		var rr: float = maxf(rr0 - float(ring_in[k]), 0.0002)
		var y: float = float(ring_y[k])
		for q in 4:
			var cx: float = (hx - rr0) * (1.0 if (q == 0 or q == 3) else -1.0)
			var cz: float = (hz - rr0) * (1.0 if q < 2 else -1.0)
			for j in segs + 1:
				var a: float = deg_to_rad(90.0 * float(q) + 90.0 * float(j) / float(segs))
				var dir := Vector3(cos(a), 0.0, sin(a))
				ring.append(Vector3(cx + dir.x * rr, y, cz + dir.z * rr))
				if k == 0:
					outs.append(dir)
		rings.append(ring)
	# Полосы: нижняя фаска, стенка, верхняя фаска.
	for k in 3:
		var ra: PackedVector3Array = rings[k]
		var rb: PackedVector3Array = rings[k + 1]
		var tilt := Vector3(0.0, -1.0 if k == 0 else (1.0 if k == 2 else 0.0), 0.0)
		for i in n:
			var i1: int = (i + 1) % n
			var nrm: Vector3 = (outs[i] + tilt).normalized()
			var base: int = verts.size()
			verts.append(ra[i])
			verts.append(ra[i1])
			verts.append(rb[i1])
			verts.append(rb[i])
			for _q in 4:
				norms.append(nrm)
			_push_quad(verts, norms, idx, base, base + 1, base + 2, base + 3)
	# Крышки: нижняя и верхняя — веер из центра.
	for cap in 2:
		var ring_c: PackedVector3Array = rings[0] if cap == 0 else rings[3]
		var y_c: float = float(ring_y[0]) if cap == 0 else float(ring_y[3])
		var n_c := Vector3(0.0, -1.0 if cap == 0 else 1.0, 0.0)
		var center: int = verts.size()
		verts.append(Vector3(0.0, y_c, 0.0))
		norms.append(n_c)
		for i in n:
			verts.append(ring_c[i])
			norms.append(n_c)
		for i in n:
			_push_tri(verts, norms, idx, center, center + 1 + i, center + 1 + (i + 1) % n)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_profile_meshes[key] = mesh
	return mesh


## Два треугольника квада с лицевой стороной наружу (в Godot лицевая — обход по часовой).
static func _push_quad(
	verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array,
	a: int, b: int, c: int, d: int
) -> void:
	_push_tri(verts, norms, idx, a, b, c)
	_push_tri(verts, norms, idx, a, c, d)


## Треугольник с лицевой стороной по нормали вершин.
static func _push_tri(
	verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array,
	a: int, b: int, c: int
) -> void:
	var geo: Vector3 = (verts[b] - verts[a]).cross(verts[c] - verts[a])
	var want: Vector3 = norms[a] + norms[b] + norms[c]
	if geo.dot(want) >= 0.0:
		idx.append(a)
		idx.append(c)
		idx.append(b)
	else:
		idx.append(a)
		idx.append(b)
		idx.append(c)


## Квад по четырём вершинам с их нормалями.
static func _quad(
	verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array,
	p: Array, n: Array
) -> void:
	var base: int = verts.size()
	for i in 4:
		verts.append(p[i])
		norms.append(n[i])
	_push_quad(verts, norms, idx, base, base + 1, base + 2, base + 3)


## Точки дуги профиля (r, y): центр (cx, cy), радиус rad, углы a0…a1 в градусах.
static func arc_pts(cx: float, cy: float, rad: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a: float = deg_to_rad(lerpf(a0, a1, float(i) / float(n)))
		out.append(Vector2(cx + cos(a) * rad, cy + sin(a) * rad))
	return out


## Тело вращения вокруг Y. Профиль — точки (r, y) в порядке обхода сечения против часовой
## (снизу вверх по наружной поверхности): нормаль грани — справа от направления хода.
## По окружности нормали плавные; по профилю плавные там, где излом меньше smooth_deg.
static func lathe_mesh(profile: PackedVector2Array, segs: int, smooth_deg: float = 35.0) -> ArrayMesh:
	var key: String = "frllathe|%s|%d|%.1f" % [str(profile), segs, smooth_deg]
	if _profile_meshes.has(key):
		return _profile_meshes[key] as ArrayMesh
	var n: int = profile.size()
	var face_n: Array = []
	for i in n - 1:
		var dv: Vector2 = profile[i + 1] - profile[i]
		face_n.append(Vector2(dv.y, -dv.x).normalized() if dv.length_squared() > 1e-16 else Vector2(1.0, 0.0))
	var cos_lim: float = cos(deg_to_rad(smooth_deg))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in n - 1:
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		if p0.distance_squared_to(p1) < 1e-16:
			continue
		var n0: Vector2 = face_n[i]
		var n1: Vector2 = face_n[i]
		if i > 0 and (face_n[i - 1] as Vector2).dot(n0) > cos_lim:
			n0 = ((face_n[i - 1] as Vector2) + n0).normalized()
		if i < n - 2 and (face_n[i + 1] as Vector2).dot(n1) > cos_lim:
			n1 = ((face_n[i + 1] as Vector2) + n1).normalized()
		for j in segs:
			var a0: float = TAU * float(j) / float(segs)
			var a1: float = TAU * float(j + 1) / float(segs)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var base: int = verts.size()
			verts.append(Vector3(p0.x * d0.x, p0.y, p0.x * d0.z))
			verts.append(Vector3(p0.x * d1.x, p0.y, p0.x * d1.z))
			verts.append(Vector3(p1.x * d1.x, p1.y, p1.x * d1.z))
			verts.append(Vector3(p1.x * d0.x, p1.y, p1.x * d0.z))
			norms.append(Vector3(n0.x * d0.x, n0.y, n0.x * d0.z))
			norms.append(Vector3(n0.x * d1.x, n0.y, n0.x * d1.z))
			norms.append(Vector3(n1.x * d1.x, n1.y, n1.x * d1.z))
			norms.append(Vector3(n1.x * d0.x, n1.y, n1.x * d0.z))
			if p0.x > 1e-7:
				_push_tri(verts, norms, idx, base, base + 1, base + 2)
			if p1.x > 1e-7:
				_push_tri(verts, norms, idx, base, base + 2, base + 3)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_profile_meshes[key] = mesh
	return mesh


## Узел тела вращения вокруг Y в точке center.
static func lathe(
	parent: Node, profile: PackedVector2Array, segs: int, center: Vector3,
	mat: Material, role: String
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = lathe_mesh(profile, segs)
	mi.position = center
	mi.material_override = mat
	mi.set_meta("xray_role", role)
	parent.add_child(mi)
	return mi


## Полоса кожуха: участок тела вращения с толщиной (r_in…r_out) и переменной полушириной
## по касательной. rows — точки (y, полуширина) снизу вверх. Строится вокруг угла 0 (ось +X),
## узел поворачивается на свой угол.
static func bar_mesh(r_in: float, r_out: float, rows: PackedVector2Array, segs: int) -> ArrayMesh:
	var key: String = "frlbar|%.5f|%.5f|%s|%d" % [r_in, r_out, str(rows), segs]
	if _profile_meshes.has(key):
		return _profile_meshes[key] as ArrayMesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var nr: int = rows.size()
	var slope: Array = []
	for k in nr:
		var k0: int = maxi(k - 1, 0)
		var k1: int = mini(k + 1, nr - 1)
		var dy: float = rows[k1].x - rows[k0].x
		slope.append((rows[k1].y - rows[k0].y) / dy if absf(dy) > 1e-9 else 0.0)
	for k in nr - 1:
		var ya: float = rows[k].x
		var yb: float = rows[k + 1].x
		var ha: float = rows[k].y / r_out
		var hb: float = rows[k + 1].y / r_out
		var sa: float = slope[k]
		var sb: float = slope[k + 1]
		for j in segs:
			var aa0: float = lerpf(-ha, ha, float(j) / float(segs))
			var aa1: float = lerpf(-ha, ha, float(j + 1) / float(segs))
			var ab0: float = lerpf(-hb, hb, float(j) / float(segs))
			var ab1: float = lerpf(-hb, hb, float(j + 1) / float(segs))
			var da0 := Vector3(cos(aa0), 0.0, sin(aa0))
			var da1 := Vector3(cos(aa1), 0.0, sin(aa1))
			var db0 := Vector3(cos(ab0), 0.0, sin(ab0))
			var db1 := Vector3(cos(ab1), 0.0, sin(ab1))
			var oa0 := Vector3(da0.x * r_out, ya, da0.z * r_out)
			var oa1 := Vector3(da1.x * r_out, ya, da1.z * r_out)
			var ob0 := Vector3(db0.x * r_out, yb, db0.z * r_out)
			var ob1 := Vector3(db1.x * r_out, yb, db1.z * r_out)
			var ia0 := Vector3(da0.x * r_in, ya, da0.z * r_in)
			var ia1 := Vector3(da1.x * r_in, ya, da1.z * r_in)
			var ib0 := Vector3(db0.x * r_in, yb, db0.z * r_in)
			var ib1 := Vector3(db1.x * r_in, yb, db1.z * r_in)
			_quad(verts, norms, idx, [oa0, oa1, ob1, ob0], [da0, da1, db1, db0])
			_quad(verts, norms, idx, [ia0, ia1, ib1, ib0], [-da0, -da1, -db1, -db0])
		# Боковые грани: нормаль — касательная, повёрнутая по наклону контура.
		for side: float in [-1.0, 1.0]:
			var an: float = side * ha
			var bn: float = side * hb
			var na: Vector3 = (Vector3(-sin(an), 0.0, cos(an)) * side + Vector3(0.0, -sa, 0.0)).normalized()
			var nb: Vector3 = (Vector3(-sin(bn), 0.0, cos(bn)) * side + Vector3(0.0, -sb, 0.0)).normalized()
			_quad(verts, norms, idx,
				[
					Vector3(cos(an) * r_out, ya, sin(an) * r_out), Vector3(cos(an) * r_in, ya, sin(an) * r_in),
					Vector3(cos(bn) * r_in, yb, sin(bn) * r_in), Vector3(cos(bn) * r_out, yb, sin(bn) * r_out)
				],
				[na, na, nb, nb])
	# Торцы: нижний и верхний.
	for cap in 2:
		var k: int = 0 if cap == 0 else nr - 1
		var y: float = rows[k].x
		var h: float = rows[k].y / r_out
		var nc := Vector3(0.0, -1.0 if cap == 0 else 1.0, 0.0)
		for j in segs:
			var a0: float = lerpf(-h, h, float(j) / float(segs))
			var a1: float = lerpf(-h, h, float(j + 1) / float(segs))
			_quad(verts, norms, idx,
				[
					Vector3(cos(a0) * r_out, y, sin(a0) * r_out), Vector3(cos(a1) * r_out, y, sin(a1) * r_out),
					Vector3(cos(a1) * r_in, y, sin(a1) * r_in), Vector3(cos(a0) * r_in, y, sin(a0) * r_in)
				],
				[nc, nc, nc, nc])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_profile_meshes[key] = mesh
	return mesh


## Нормали контура в плоскости XZ — наружу (контур выпуклый, без совпадающих точек).
static func outline_normals(loop: PackedVector2Array) -> PackedVector2Array:
	var n: int = loop.size()
	var c := Vector2.ZERO
	for p in loop:
		c += p
	c /= float(n)
	var en: Array = []
	for i in n:
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % n]
		var e: Vector2 = (b - a).normalized()
		var nn := Vector2(e.y, -e.x)
		if nn.dot((a + b) * 0.5 - c) < 0.0:
			nn = -nn
		en.append(nn)
	var out := PackedVector2Array()
	for i in n:
		out.append(((en[(i + n - 1) % n] as Vector2) + (en[i] as Vector2)).normalized())
	return out


## Контур скруглённого прямоугольника в плоскости XZ: центр (cx, cz), полуразмеры hx × hz,
## радиус r (должен быть меньше полуразмеров), segs точек на каждый угол.
static func rrect_loop(cx: float, cz: float, hx: float, hz: float, r: float, segs: int) -> PackedVector2Array:
	var rr: float = minf(r, minf(hx, hz))
	var out := PackedVector2Array()
	var centers: Array = [
		Vector2(cx + hx - rr, cz + hz - rr), Vector2(cx - hx + rr, cz + hz - rr),
		Vector2(cx - hx + rr, cz - hz + rr), Vector2(cx + hx - rr, cz - hz + rr)
	]
	for q in 4:
		for j in segs + 1:
			var a: float = deg_to_rad(90.0 * float(q) + 90.0 * float(j) / float(segs))
			out.append((centers[q] as Vector2) + Vector2(cos(a), sin(a)) * rr)
	return out


## Пластина с отверстием: внешний и внутренний контуры в плоскости XZ (одинаковое число точек,
## один порядок обхода), толщина по Y от y0 до y1, фаска по внешнему контуру.
static func frame_mesh(
	outer: PackedVector2Array, inner: PackedVector2Array, y0: float, y1: float, chamfer: float
) -> ArrayMesh:
	var key: String = "frlframe|%s|%s|%.5f|%.5f|%.5f" % [str(outer), str(inner), y0, y1, chamfer]
	if _profile_meshes.has(key):
		return _profile_meshes[key] as ArrayMesh
	var n: int = outer.size()
	var on: PackedVector2Array = outline_normals(outer)
	var inn: PackedVector2Array = outline_normals(inner)
	var c: float = clampf(chamfer, 0.0, (y1 - y0) * 0.45)
	var ys: Array = [y0, y0 + c, y1 - c, y1]
	var ins: Array = [c, 0.0, 0.0, c]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in 3:
		var ya: float = ys[k]
		var yb: float = ys[k + 1]
		var tilt := Vector3(0.0, -1.0 if k == 0 else (1.0 if k == 2 else 0.0), 0.0)
		for i in n:
			var i1: int = (i + 1) % n
			var a: Vector2 = outer[i] - on[i] * float(ins[k])
			var b: Vector2 = outer[i1] - on[i1] * float(ins[k])
			var cc: Vector2 = outer[i1] - on[i1] * float(ins[k + 1])
			var dd: Vector2 = outer[i] - on[i] * float(ins[k + 1])
			var ni: Vector3 = (Vector3(on[i].x, 0.0, on[i].y) + tilt).normalized()
			var ni1: Vector3 = (Vector3(on[i1].x, 0.0, on[i1].y) + tilt).normalized()
			_quad(verts, norms, idx,
				[Vector3(a.x, ya, a.y), Vector3(b.x, ya, b.y), Vector3(cc.x, yb, cc.y), Vector3(dd.x, yb, dd.y)],
				[ni, ni1, ni1, ni])
	# Стенка отверстия — нормали в отверстие.
	for i in n:
		var i1: int = (i + 1) % n
		var nrm := Vector3(-inn[i].x, 0.0, -inn[i].y)
		_quad(verts, norms, idx,
			[
				Vector3(inner[i].x, y0, inner[i].y), Vector3(inner[i1].x, y0, inner[i1].y),
				Vector3(inner[i1].x, y1, inner[i1].y), Vector3(inner[i].x, y1, inner[i].y)
			],
			[nrm, nrm, nrm, nrm])
	# Нижняя и верхняя грани: полоса между внешним контуром (с фаской) и отверстием.
	for cap in 2:
		var y: float = y0 if cap == 0 else y1
		var nc := Vector3(0.0, -1.0 if cap == 0 else 1.0, 0.0)
		for i in n:
			var i1: int = (i + 1) % n
			var a: Vector2 = outer[i] - on[i] * c
			var b: Vector2 = outer[i1] - on[i1] * c
			_quad(verts, norms, idx,
				[
					Vector3(a.x, y, a.y), Vector3(b.x, y, b.y),
					Vector3(inner[i1].x, y, inner[i1].y), Vector3(inner[i].x, y, inner[i].y)
				],
				[nc, nc, nc, nc])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_profile_meshes[key] = mesh
	return mesh


## Призма: выпуклый контур в плоскости XZ, вытянутый по Y от y0 до y1, фаска сверху и снизу.
static func extrude_mesh(loop: PackedVector2Array, y0: float, y1: float, chamfer: float) -> ArrayMesh:
	var key: String = "frlextr|%s|%.5f|%.5f|%.5f" % [str(loop), y0, y1, chamfer]
	if _profile_meshes.has(key):
		return _profile_meshes[key] as ArrayMesh
	var n: int = loop.size()
	var on: PackedVector2Array = outline_normals(loop)
	var c: float = clampf(chamfer, 0.0, (y1 - y0) * 0.45)
	var ys: Array = [y0, y0 + c, y1 - c, y1]
	var ins: Array = [c, 0.0, 0.0, c]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in 3:
		var ya: float = ys[k]
		var yb: float = ys[k + 1]
		var tilt := Vector3(0.0, -1.0 if k == 0 else (1.0 if k == 2 else 0.0), 0.0)
		for i in n:
			var i1: int = (i + 1) % n
			var a: Vector2 = loop[i] - on[i] * float(ins[k])
			var b: Vector2 = loop[i1] - on[i1] * float(ins[k])
			var cc: Vector2 = loop[i1] - on[i1] * float(ins[k + 1])
			var dd: Vector2 = loop[i] - on[i] * float(ins[k + 1])
			var ni: Vector3 = (Vector3(on[i].x, 0.0, on[i].y) + tilt).normalized()
			var ni1: Vector3 = (Vector3(on[i1].x, 0.0, on[i1].y) + tilt).normalized()
			_quad(verts, norms, idx,
				[Vector3(a.x, ya, a.y), Vector3(b.x, ya, b.y), Vector3(cc.x, yb, cc.y), Vector3(dd.x, yb, dd.y)],
				[ni, ni1, ni1, ni])
	# Крышки: веер из центра.
	var cen := Vector2.ZERO
	for p in loop:
		cen += p
	cen /= float(n)
	for cap in 2:
		var y: float = y0 if cap == 0 else y1
		var nc := Vector3(0.0, -1.0 if cap == 0 else 1.0, 0.0)
		var center: int = verts.size()
		verts.append(Vector3(cen.x, y, cen.y))
		norms.append(nc)
		for i in n:
			var p: Vector2 = loop[i] - on[i] * c
			verts.append(Vector3(p.x, y, p.y))
			norms.append(nc)
		for i in n:
			_push_tri(verts, norms, idx, center, center + 1 + i, center + 1 + (i + 1) % n)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_profile_meshes[key] = mesh
	return mesh


## Контур «капли»: окружности (c0, r0) и (c1, r1), соединённые касательными.
static func capsule_loop(c0: Vector2, r0: float, c1: Vector2, r1: float, segs: int) -> PackedVector2Array:
	var u: Vector2 = (c1 - c0).normalized()
	var w := Vector2(-u.y, u.x)
	var th: float = acos(clampf((r0 - r1) / c0.distance_to(c1), -1.0, 1.0))
	var out := PackedVector2Array()
	for i in segs + 1:
		var a: float = lerpf(th, -th, float(i) / float(segs))
		out.append(c1 + (u * cos(a) + w * sin(a)) * r1)
	for i in segs + 1:
		var a: float = lerpf(-th, th - TAU, float(i) / float(segs))
		out.append(c0 + (u * cos(a) + w * sin(a)) * r0)
	return out


## Кольцо (тор) с осью по X/Y/Z: Parts.oring жёстко ставит роль internal — свой вариант.
static func ring(
	parent: Node, r_mid: float, tube_r: float, center: Vector3, axis: String,
	mat: Material, role: String
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.torus_mesh(maxf(r_mid - tube_r, 0.0002), r_mid + tube_r, 48, 20)
	mi.position = center
	mi.material_override = mat
	mi.set_meta("xray_role", role)
	match axis:
		"x":
			mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		"z":
			mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_:
			mi.rotation_degrees = Vector3.ZERO
	parent.add_child(mi)


## Цанговый торец порта: металлическая обойма + синие кольца цанги.
## Длина сборки — 12 мм × масштаб фитинга; масштаб задаёт сборка (iso_frl.gd) — штуцер 9,7 мм × body_s.
static func build_port_end(
	parent: Node, d: Dictionary, x_face: float, sign: float, fit_scale: float
) -> Vector3:
	var steel_m: StandardMaterial3D = Parts.pushin_collar()
	var blue_m: StandardMaterial3D = Parts.pushin_collet()
	var py: float = float(d["port_y"])
	var collar_h: float = Parts.mm(4.0) * fit_scale
	var b1_h: float = Parts.mm(3.0) * fit_scale
	var b2_h: float = Parts.mm(3.8) * fit_scale
	var b3_h: float = Parts.mm(1.2) * fit_scale
	var x: float = x_face
	Parts.cyl(parent, Parts.mm(11.5) * fit_scale, collar_h, Vector3(x + sign * collar_h * 0.5, py, 0.0), "x", steel_m, 24, "shell")
	x += sign * collar_h
	Parts.cyl(parent, Parts.mm(13.4) * fit_scale, b1_h, Vector3(x + sign * b1_h * 0.5, py, 0.0), "x", blue_m, 26, "shell")
	x += sign * b1_h
	Parts.cyl(parent, Parts.mm(14.0) * fit_scale, b2_h, Vector3(x + sign * b2_h * 0.5, py, 0.0), "x", blue_m, 26, "shell")
	x += sign * b2_h
	Parts.cyl(parent, Parts.mm(12.6) * fit_scale, b3_h, Vector3(x + sign * b3_h * 0.5, py, 0.0), "x", blue_m, 26, "shell")
	x += sign * b3_h
	return Vector3(x, py, 0.0)


## Секция регулятора на оси фильтра-редуктора: механика из iso_regulator.gd,
## красное кольцо фиксации, шейка и чёрная рифлёная ручка уставки (узел RegulatorKnob).
static func build_regulator_section(parent: Node, d: Dictionary, metal: Material) -> void:
	var s: float = float(d["body_s"])
	var sec := Node3D.new()
	sec.name = "RegSection"
	sec.position = Vector3(float(d.get("reg_x", 0.0)), float(d["sec_dy"]), 0.0)
	sec.set_meta("body_s", s)
	parent.add_child(sec)
	var rd: Dictionary = IsoReg._dims(s)
	IsoReg._build_internals(sec, rd, metal)
	var lock: StandardMaterial3D = Parts.mat("frl_lock_ring", Color(0.78, 0.10, 0.09), 0.05, 0.45)
	Parts.cyl(
		sec, float(d["ring_r"]), float(d["ring_h"]),
		Vector3(0.0, float(d["ring_cy"]), 0.0), "y", lock, 36, "control"
	)
	Parts.cyl(
		sec, float(d["neck_r"]), float(d["neck_h"]),
		Vector3(0.0, float(d["neck_cy"]), 0.0), "y",
		Parts.mat("frl_neck", Color(0.09, 0.09, 0.10), 0.10, 0.60), 28, "shell"
	)
	# Замок ручки слева: выступ на шейке (не вращается вместе с ручкой), на 1 мм ниже её торца.
	var lug_x0: float = -float(d["neck_r"]) + Parts.mm(2.0) * s
	var lug_x1: float = float(d["lock_x"])
	Parts.box(
		sec, Vector3(lug_x0 - lug_x1, float(d["lock_h"]), float(d["lock_w"])),
		Vector3((lug_x0 + lug_x1) * 0.5, float(d["lock_cy"]), 0.0),
		Parts.mat("frl_neck", Color(0.09, 0.09, 0.10), 0.10, 0.60), "control"
	)
	var knob_mat: StandardMaterial3D = Parts.mat("frl_knob", Color(0.13, 0.135, 0.145), 0.08, 0.55)
	IsoReg._build_knob(sec, d, knob_mat)


## Колба фильтра или лубрикатора: воротник-гайка под корпусом, кожух с вертикальными
## прорезями и скруглённым дном, прозрачная колба внутри, уровень (масло/конденсат).
## У фильтра снизу слив. Воротник, колба и уровень — тела вращения.
static func build_bowl(parent: Node, d: Dictionary, bx: float, oil: bool) -> void:
	var s: float = float(d["body_s"])
	var guard_mat: StandardMaterial3D = Parts.mat("frl_guard", Color(0.11, 0.115, 0.125), 0.15, 0.55)
	var collar_mat: StandardMaterial3D = Parts.mat("frl_collar", Color(0.21, 0.22, 0.23), 0.45, 0.45)
	var glass_mat: StandardMaterial3D = _glass_mat(Color(0.93, 0.94, 0.90), 0.16, 0.12)
	var cy0: float = float(d["collar_y0"])
	var cy1: float = float(d["collar_y1"])
	var gy0: float = float(d["guard_y0"])
	var gt: float = float(d["guard_t"])
	var c := Vector3(bx, 0.0, 0.0)
	# Воротник — тело вращения со скруглённой нижней кромкой; верх на 0,5 мм входит в корпус.
	var cr: float = float(d["collar_r"])
	var crb: float = Parts.mm(1.2) * s
	var collar := PackedVector2Array()
	collar.append(Vector2(0.0, cy0))
	collar.append_array(arc_pts(cr - crb, cy0 + crb, crb, -90.0, 0.0, 4))
	collar.append(Vector2(cr, cy1))
	collar.append(Vector2(0.0, cy1))
	lathe(parent, collar, 40, c, collar_mat, "shell").name = "BowlCollar"
	# Прозрачная колба: цилиндр со скруглённым дном, верх на 0,5 мм входит в воротник.
	var r: float = float(d["bowl_r"])
	var rb: float = float(d["bowl_rb"])
	var by0: float = gy0 + gt + Parts.mm(0.6) * s
	var by1: float = cy0 + Parts.mm(0.5) * s
	var glass := PackedVector2Array()
	glass.append(Vector2(0.0, by0))
	glass.append_array(arc_pts(r - rb, by0 + rb, rb, -90.0, 0.0, 8))
	glass.append(Vector2(r, by1))
	lathe(parent, glass, 40, c, glass_mat, "window").name = "BowlGlass"
	# Кожух с прорезями — уровень виден сквозь них.
	build_guard(parent, d, bx, guard_mat)
	# Уровень: масло в лубрикаторе выше, конденсат в фильтре ниже; дно повторяет колбу.
	var level_mat: StandardMaterial3D = Parts.mat("frl_oil", Color(0.85, 0.65, 0.20), 0.1, 0.35) if oil \
		else Parts.mat("frl_cond", Color(0.55, 0.72, 0.82), 0.1, 0.3)
	var lr: float = float(d["level_r"])
	var lrb: float = rb - Parts.mm(0.5) * s
	var ly0: float = by0 + Parts.mm(0.5) * s
	var ly1: float = float(d["level_oil_top"]) if oil else float(d["level_cond_top"])
	var level := PackedVector2Array()
	level.append(Vector2(0.0, ly0))
	level.append_array(arc_pts(lr - lrb, ly0 + lrb, lrb, -90.0, 0.0, 8))
	level.append(Vector2(lr, ly1))
	level.append(Vector2(0.0, ly1))
	lathe(parent, level, 36, c, level_mat, "internal").name = "BowlLevel"
	if not oil:
		# Слив конденсата под дном колбы фильтра (у лубрикатора слива нет).
		Parts.cyl(
			parent, Parts.mm(3.5) * s, Parts.mm(12.0) * s,
			Vector3(bx, gy0 - Parts.mm(6.0) * s, 0.0), "y", Parts.steel(), 20, "shell"
		)
		Parts.cyl(
			parent, Parts.mm(2.5) * s, Parts.mm(5.3) * s,
			Vector3(bx, gy0 - Parts.mm(14.65) * s, 0.0), "y", Parts.plastic_blue(), 16, "shell"
		)
## Кожух колбы: верхний обруч, нижняя чашка со скруглённым дном и отверстием под слив,
## 8 полос между ними. Полосы — участки тела вращения с толщиной; у концов они расширяются
## по дуге, поэтому прорези получаются со скруглёнными концами.
static func build_guard(parent: Node, d: Dictionary, bx: float, mat: Material) -> void:
	var s: float = float(d["body_s"])
	var top_y: float = float(d["guard_y1"])
	var bot_y: float = float(d["guard_y0"])
	var r_out: float = float(d["guard_r"])
	var t: float = float(d["guard_t"])
	var r_in: float = r_out - t
	var rb: float = float(d["guard_rb"])
	var cup_top: float = bot_y + float(d["guard_cup_h"])
	var ring_bot: float = top_y - Parts.mm(6.0) * s
	var hole_r: float = float(d["guard_hole_r"])
	var c := Vector3(bx, 0.0, 0.0)
	# Верхний обруч: замкнутое сечение, фаска по нижней наружной кромке.
	var ring := PackedVector2Array()
	ring.append(Vector2(r_in, ring_bot))
	ring.append(Vector2(r_out - t * 0.4, ring_bot))
	ring.append(Vector2(r_out, ring_bot + t * 0.4))
	ring.append(Vector2(r_out, top_y))
	ring.append(Vector2(r_in, top_y))
	ring.append(Vector2(r_in, ring_bot))
	lathe(parent, ring, 40, c, mat, "window").name = "GuardRing"
	# Нижняя чашка: дно со скруглением, стенка, внутренняя поверхность, отверстие под слив.
	var cup := PackedVector2Array()
	cup.append(Vector2(hole_r, bot_y))
	cup.append_array(arc_pts(r_out - rb, bot_y + rb, rb, -90.0, 0.0, 8))
	cup.append(Vector2(r_out, cup_top))
	cup.append(Vector2(r_in, cup_top))
	cup.append_array(arc_pts(r_out - rb, bot_y + rb, rb - t, 0.0, -90.0, 8))
	cup.append(Vector2(hole_r, bot_y + t))
	cup.append(Vector2(hole_r, bot_y))
	lathe(parent, cup, 40, c, mat, "window").name = "GuardCup"
	# Полосы: утоплены на 0,3 мм относительно обручей, на 1 мм входят в обруч и чашку.
	var n: int = int(d["slot_n"])
	var w: float = float(d["guard_rib_w"])
	var f: float = float(d["guard_rib_f"])
	var y0: float = cup_top - Parts.mm(1.0) * s
	var y1: float = ring_bot + Parts.mm(1.0) * s
	var rows := PackedVector2Array()
	for i in 5:
		var ph: float = deg_to_rad(90.0 * float(i) / 4.0)
		rows.append(Vector2(y0 + f * (1.0 - cos(ph)), w * 0.5 + f * (1.0 - sin(ph))))
	for i in 5:
		var ph: float = deg_to_rad(90.0 * float(i) / 4.0)
		rows.append(Vector2(y1 - f * (1.0 - sin(ph)), w * 0.5 + f * (1.0 - cos(ph))))
	var bar: ArrayMesh = bar_mesh(r_in + Parts.mm(0.1) * s, r_out - Parts.mm(0.3) * s, rows, 3)
	for i in n:
		var mi := MeshInstance3D.new()
		mi.name = "GuardBar%d" % i
		mi.mesh = bar
		mi.position = c
		mi.rotation = Vector3(0.0, -TAU * float(i) / float(n), 0.0)
		mi.material_override = mat
		mi.set_meta("xray_role", "window")
		parent.add_child(mi)
static func build_lubricator_top(parent: Node, d: Dictionary) -> void:
	var s: float = float(d["body_s"])
	var dx: float = float(d["dome_x"])
	var dr: float = float(d["dome_r"])
	var top: float = float(d["body_top"])
	var base_h: float = float(d["dome_base_h"])
	var neck_h: float = float(d["dome_neck_h"])
	# Кольцо-основание и шейка купола — на верхней грани корпуса.
	Parts.cyl(
		parent, dr * 1.1, base_h,
		Vector3(dx, top + base_h * 0.5, 0.0), "y", Parts.black(), 28, "shell"
	)
	Parts.cyl(
		parent, dr * 0.82, neck_h,
		Vector3(dx, top + base_h + neck_h * 0.5, 0.0), "y", Parts.black(), 24, "shell"
	)
	# Прозрачный купол: стенка от шейки, плечо по дуге и сфероидная вершина (тело вращения).
	var cy: float = float(d["dome_cy"])
	var b: float = float(d["dome_top"]) - cy
	var nr: float = dr * 0.82
	var sh: float = dr - nr
	var glass := PackedVector2Array()
	glass.append(Vector2(nr, top + base_h + neck_h - Parts.mm(0.5) * s))
	glass.append_array(arc_pts(nr, cy, sh, -90.0, 0.0, 4))
	for i in range(1, 11):
		var a: float = deg_to_rad(9.0 * float(i))
		glass.append(Vector2(dr * cos(a), cy + b * sin(a)))
	var dome: MeshInstance3D = lathe(
		parent, glass, 32, Vector3(dx, 0.0, 0.0),
		_glass_mat(Color(0.93, 0.94, 0.90), 0.18, 0.10), "window"
	)
	dome.name = "OilDome"
	# Масло внутри купола — заполняет нижнюю часть.
	var oa: float = dr * 0.80
	var ob: float = b * 0.80
	var ocy: float = cy - Parts.mm(0.4) * s
	var lvl_y: float = cy + Parts.mm(0.3) * s
	var t1: float = asin(clampf((lvl_y - ocy) / ob, -1.0, 1.0))
	var oil_p := PackedVector2Array()
	for i in 9:
		var a: float = lerpf(-PI * 0.5, t1, float(i) / 8.0)
		oil_p.append(Vector2(oa * cos(a), ocy + ob * sin(a)))
	oil_p.append(Vector2(0.0, lvl_y))
	var oil: MeshInstance3D = lathe(
		parent, oil_p, 28, Vector3(dx, 0.0, 0.0),
		Parts.mat("frl_oil_dome", Color(0.85, 0.62, 0.18), 0.1, 0.3), "internal"
	)
	oil.name = "OilInDome"
	# Пробка заливки масла — слева от купола, на корпусе; стальная головка на пробке.
	var px: float = float(d["plug_x"])
	var ph: float = float(d["plug_h"])
	Parts.cyl(
		parent, float(d["plug_r"]), ph,
		Vector3(px, top + ph * 0.5, 0.0), "y", Parts.black(), 20, "control"
	)
	Parts.cyl(
		parent, float(d["plug_r"]) * 1.25, Parts.mm(1.2) * s,
		Vector3(px, top + ph + Parts.mm(0.6) * s, 0.0), "y", Parts.steel(), 20, "control"
	)


## Манометр на передней грани фильтра-редуктора: резьбовой выступ, корпус, чёрный безель,
## белый циферблат со шкалой 0…16 бар (красная зона выше 12 бар), стрелка и стекло.
## Выступает из грани на 15 мм (B4 = 57 мм при глубине корпуса 42 мм).
static func build_gauge(parent: Node, d: Dictionary) -> void:
	var s: float = float(d["body_s"])
	var gx: float = float(d["gauge_x"])
	var gy: float = float(d["gauge_y"])
	var r: float = float(d["gauge_r"])
	var face_z: float = float(d["body_d"]) * 0.5
	var dial_mat: StandardMaterial3D = Parts.mat("frl_dial", Color(0.94, 0.94, 0.91), 0.05, 0.55)
	var tick_mat: StandardMaterial3D = Parts.mat("frl_tick", Color(0.08, 0.08, 0.10), 0.0, 0.6)
	var red_mat: StandardMaterial3D = Parts.mat("frl_gauge_red", Color(0.80, 0.10, 0.09), 0.05, 0.45)
	var needle_mat: StandardMaterial3D = Parts.mat("frl_needle", Color(0.08, 0.08, 0.10), 0.05, 0.4)
	# Резьбовой выступ — манометр вкручен в переднюю грань.
	Parts.cyl(
		parent, Parts.mm(6.0) * s, Parts.mm(5.0) * s,
		Vector3(gx, gy, face_z + Parts.mm(2.5) * s), "z", Parts.steel(), 20, "shell"
	)
	# Корпус с безелем — одно тело вращения: скруглённая спинка, стенка, ступенька безеля,
	# скруглённая кромка и внутренняя стенка до циферблата. Ось тела — Y, узел повёрнут на +Z.
	var br: float = r + Parts.mm(0.6) * s
	var ir: float = r - Parts.mm(1.2) * s
	var lip: float = Parts.mm(0.8) * s
	var h_front: float = Parts.mm(15.6) * s
	var case_p := PackedVector2Array()
	case_p.append(Vector2(0.0, Parts.mm(4.5) * s))
	case_p.append_array(arc_pts(
		r - Parts.mm(2.5) * s, Parts.mm(7.0) * s, Parts.mm(2.5) * s, -90.0, 0.0, 5
	))
	case_p.append(Vector2(r, Parts.mm(12.4) * s))
	case_p.append(Vector2(br, Parts.mm(12.4) * s))
	case_p.append(Vector2(br, h_front - lip))
	case_p.append_array(arc_pts(br - lip, h_front - lip, lip, 0.0, 90.0, 4))
	case_p.append(Vector2(ir, h_front))
	case_p.append(Vector2(ir, Parts.mm(13.4) * s))
	var case_mi: MeshInstance3D = lathe(
		parent, case_p, 48, Vector3(gx, gy, face_z),
		Parts.mat("frl_gauge_case", Color(0.06, 0.06, 0.07), 0.25, 0.42), "shell"
	)
	case_mi.name = "GaugeCase"
	case_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	# Циферблат.
	Parts.cyl(
		parent, r * 0.97, Parts.mm(0.8) * s,
		Vector3(gx, gy, face_z + Parts.mm(13.0) * s), "z", dial_mat, 36, "shell"
	)
	var face: Vector3 = Vector3(gx, gy, face_z + Parts.mm(13.5) * s)
	var tick_r: float = r * 0.80
	for bar_i: int in range(0, int(GAUGE_MAX_BAR) + 1):
		var ang: float = deg_to_rad(gauge_angle_deg(float(bar_i)))
		var major: bool = (bar_i % 2) == 0
		var t_len: float = Parts.mm(2.2) * s if major else Parts.mm(1.2) * s
		var t_w: float = Parts.mm(0.7) * s if major else Parts.mm(0.45) * s
		_gauge_tick(parent, face, ang, tick_r, t_len, t_w, Parts.mm(0.2) * s, tick_mat)
	# Красная зона: выше 12 бар — дуга по краю шкалы.
	var red_steps: int = 9
	for i: int in range(0, red_steps):
		var f: float = float(i) / float(red_steps - 1)
		var ang_r: float = deg_to_rad(lerpf(gauge_angle_deg(12.0), gauge_angle_deg(16.0), f))
		_gauge_band(
			parent, face + Vector3(0.0, 0.0, Parts.mm(0.1) * s), ang_r,
			r * 0.84, Parts.mm(1.8) * s, Parts.mm(2.0) * s, Parts.mm(0.2) * s, red_mat
		)
	# Стрелка на оси: пивот GaugeNeedle, лезвие, хвост и ступица.
	var needle := Node3D.new()
	needle.name = "GaugeNeedle"
	needle.position = Vector3(gx, gy, face_z + Parts.mm(14.1) * s)
	needle.rotation_degrees = Vector3(0.0, 0.0, GAUGE_START_DEG)
	needle.set_meta("xray_role", "shell")
	parent.add_child(needle)
	var n_len: float = Parts.mm(10.4) * s
	var blade := MeshInstance3D.new()
	blade.name = "Blade"
	blade.mesh = Parts.box_mesh(Vector3(Parts.mm(1.2) * s, n_len, Parts.mm(0.5) * s))
	blade.position = Vector3(0.0, n_len * 0.5 - Parts.mm(1.6) * s, 0.0)
	blade.material_override = needle_mat
	blade.set_meta("xray_role", "shell")
	needle.add_child(blade)
	var tail := MeshInstance3D.new()
	tail.name = "Tail"
	tail.mesh = Parts.box_mesh(Vector3(Parts.mm(2.6) * s, Parts.mm(3.2) * s, Parts.mm(0.5) * s))
	tail.position = Vector3(0.0, -Parts.mm(2.9) * s, 0.0)
	tail.material_override = needle_mat
	tail.set_meta("xray_role", "shell")
	needle.add_child(tail)
	Parts.cyl(
		needle, Parts.mm(2.0) * s, Parts.mm(0.8) * s,
		Vector3(0.0, 0.0, Parts.mm(0.3) * s), "z", Parts.steel(), 16, "shell"
	)

	# Защитное стекло — утоплено в безель.
	Parts.cyl(
		parent, r * 0.913, Parts.mm(0.6) * s,
		Vector3(gx, gy, face_z + Parts.mm(15.0) * s), "z",
		_glass_mat(Color(0.92, 0.94, 0.96), 0.16, 0.10), 36, "window"
	)


## Деление шкалы: длинная ось вдоль радиуса, от центра к краю.
static func _gauge_tick(
	parent: Node, center: Vector3, ang: float, r_out: float,
	length: float, width: float, depth: float, mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.box_mesh(Vector3(width, length, depth))
	var dir := Vector3(-sin(ang), cos(ang), 0.0)
	mi.position = center + dir * (r_out - length * 0.5)
	mi.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(ang))
	mi.material_override = mat
	mi.set_meta("xray_role", "shell")
	parent.add_child(mi)


## Элемент дуги (красная зона): длинная ось по касательной, ширина — по радиусу.
static func _gauge_band(
	parent: Node, center: Vector3, ang: float, radius: float,
	width: float, seg_len: float, depth: float, mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.box_mesh(Vector3(seg_len, width, depth))
	var dir := Vector3(-sin(ang), cos(ang), 0.0)
	mi.position = center + dir * radius
	mi.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(ang))
	mi.material_override = mat
	mi.set_meta("xray_role", "shell")
	parent.add_child(mi)


## Прозрачный материал (стенка колбы, стекло манометра): прозрачность материала, не рентген.
static func _glass_mat(color: Color, alpha: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.0
	m.roughness = rough
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


## Отсечной клапан: шар с каналом на оси портов, шток, гайка на верхней грани модуля
## и красный рычаг над корпусом (поворачивается на 90° вместе с шаром).
static func build_shutoff(parent: Node, d: Dictionary) -> void:
	var s: float = float(d["body_s"])
	var vx: float = float(d["valve_x"])
	var top: float = float(d["body_top"])
	var nut_h: float = float(d["nut_h"])
	# Гайка штока — на верхней грани модуля клапана.
	Parts.cyl(
		parent, float(d["nut_r"]), nut_h,
		Vector3(vx, top + nut_h * 0.5, 0.0), "y", Parts.steel(), 20, "shell"
	)
	# Шар с каналом: канал вдоль X — открыто, поперёк потока — закрыто.
	var ball := Node3D.new()
	ball.name = "ShutoffBall"
	ball.position = Vector3(vx, 0.0, 0.0)
	ball.set_meta("xray_role", "internal")
	parent.add_child(ball)
	var ball_r: float = float(d["valve_ball_r"])
	var ball_body := MeshInstance3D.new()
	ball_body.name = "BallBody"
	ball_body.mesh = Parts.sphere_mesh(ball_r, 24, 14)
	# Шар виден только в рентгене — светлый хром, чтобы читался на корпусе.
	ball_body.material_override = Parts.mat("frl_ball", Color(0.86, 0.88, 0.91), 0.90, 0.18)
	ball_body.set_meta("xray_role", "internal")
	ball.add_child(ball_body)
	# Канал шара — светлая трубка сквозь шар: открыт — вдоль потока (X), закрыт — торцом к зрителю.
	Parts.cyl(
		ball, float(d["valve_bore_r"]), (ball_r + float(d["valve_bore_out"])) * 2.0,
		Vector3.ZERO, "x", Parts.mat("frl_bore", Color(0.62, 0.72, 0.85), 0.50, 0.35), 14, "internal"
	)
	# Шток: от шара к гайке — внутри корпуса модуля.
	var stem_bot: float = ball_r * 0.9
	var stem_top: float = top + nut_h * 0.5
	var stem_h: float = stem_top - stem_bot
	Parts.cyl(
		parent, float(d["valve_stem_r"]), stem_h,
		Vector3(vx, stem_bot + stem_h * 0.5, 0.0), "y",
		Parts.mat("frl_stem", Color(0.55, 0.56, 0.58), 0.85, 0.3), 14, "internal"
	)
	# Ручка-рычаг: шарнир над гайкой; открыто — рычаг вдоль потока, закрыто — поперёк.
	var handle := Node3D.new()
	handle.name = "ShutoffHandle"
	handle.position = Vector3(vx, float(d["lever_y"]), 0.0)
	handle.set_meta("xray_role", "control")
	handle.set_meta("pick_r", float(d["lever_pick_r"]))
	handle.set_meta("arm_len", float(d["lever_len"]))
	handle.set_meta("arm_r", float(d["lever_arm_r"]))
	parent.add_child(handle)
	Parts.cyl(
		handle, float(d["hub_r"]), float(d["hub_h"]),
		Vector3.ZERO, "y", Parts.steel(), 16, "control"
	)
	# Рычаг вдоль −X (открыто): каплевидная рукоятка от шарнира к хвату (призма с фаской)
	# и площадка-хват на конце — красные, читаются с фронта.
	var lever_mat: StandardMaterial3D = Parts.mat("frl_lever", Color(0.72, 0.11, 0.09), 0.05, 0.45)
	var ll: float = float(d["lever_len"])
	var arm := MeshInstance3D.new()
	arm.name = "LeverArm"
	arm.mesh = extrude_mesh(
		capsule_loop(
			Vector2.ZERO, float(d["lever_hub_r"]), Vector2(-ll, 0.0), float(d["lever_tip_r"]), 8
		),
		-Parts.mm(2.2) * s, Parts.mm(2.2) * s, Parts.mm(0.7) * s
	)
	arm.material_override = lever_mat
	arm.set_meta("xray_role", "control")
	handle.add_child(arm)
	var pad := MeshInstance3D.new()
	pad.name = "LeverGrip"
	var pad_h: float = float(d["lever_pad_h"])
	pad.mesh = module_mesh(
		float(d["lever_pad_hx"]), float(d["lever_pad_hz"]), -pad_h * 0.5, pad_h * 0.5,
		Parts.mm(2.4) * s, Parts.mm(1.0) * s
	)
	pad.position = Vector3(-ll - Parts.mm(1.0) * s, 0.0, 0.0)
	pad.material_override = lever_mat
	pad.set_meta("xray_role", "control")
	handle.add_child(pad)
	# Винт на шарнире.
	Parts.cyl(
		handle, Parts.mm(2.4) * s, Parts.mm(1.4) * s,
		Vector3(0.0, float(d["hub_h"]) * 0.5 + Parts.mm(0.7) * s, 0.0), "y",
		Parts.mat("frl_lever_screw", Color(0.30, 0.31, 0.33), 0.85, 0.35), 16, "control"
	)


## Кронштейн: пластина на 23 мм позади задней грани фильтра-редуктора (B5 = 44 мм от оси
## портов) со скруглёнными углами и пазом под винт над корпусом, две полки к корпусу.
static func build_bracket(parent: Node, d: Dictionary) -> void:
	var s: float = float(d["body_s"])
	var back_z: float = -float(d["body_d"]) * 0.5
	var bz: float = float(d["bracket_z"])
	var bt: float = float(d["bracket_t"])
	var mat: StandardMaterial3D = Parts.mat("frl_bracket", Color(0.10, 0.105, 0.11), 0.55, 0.45)
	var reg_x: float = float(d.get("reg_x", 0.0))
	var y0: float = float(d["bracket_y0"])
	var y1: float = float(d["bracket_y1"])
	var cy: float = (y0 + y1) * 0.5
	var slot_h: float = float(d["slot_h"])
	# Пластина: контур в плоскости XZ, толщина по Y; узел повёрнут так, что толщина смотрит
	# по Z, а паз оказывается над корпусом.
	var outer: PackedVector2Array = rrect_loop(
		0.0, 0.0, float(d["bracket_w"]) * 0.5, (y1 - y0) * 0.5, Parts.mm(3.0) * s, 6
	)
	var inner: PackedVector2Array = rrect_loop(
		0.0, -(float(d["slot_y"]) - cy), float(d["slot_w"]) * 0.5, slot_h * 0.5,
		slot_h * 0.5 - Parts.mm(0.05) * s, 6
	)
	var plate := MeshInstance3D.new()
	plate.name = "BracketPlate"
	plate.mesh = frame_mesh(outer, inner, -bt * 0.5, bt * 0.5, Parts.mm(0.5) * s)
	plate.position = Vector3(reg_x, cy, bz)
	plate.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	plate.material_override = mat
	plate.set_meta("xray_role", "shell")
	parent.add_child(plate)
	# Винт в пазу: полукруглая головка на передней стороне пластины.
	var head_r: float = Parts.mm(3.4) * s
	var head := PackedVector2Array()
	head.append(Vector2(0.0, -Parts.mm(0.5) * s))
	head.append(Vector2(head_r, -Parts.mm(0.5) * s))
	head.append(Vector2(head_r, Parts.mm(1.0) * s))
	head.append_array(arc_pts(
		head_r - Parts.mm(0.8) * s, Parts.mm(1.0) * s, Parts.mm(0.8) * s, 0.0, 90.0, 4
	))
	head.append(Vector2(0.0, Parts.mm(1.8) * s))
	var screw: MeshInstance3D = lathe(
		parent, head, 20, Vector3(reg_x, float(d["slot_y"]), bz + bt * 0.5), Parts.steel(), "shell"
	)
	screw.name = "BracketScrew"
	screw.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	# Полки: от передней грани пластины до задней грани корпуса (на 0,5 мм входят в корпус).
	var z0: float = bz + bt * 0.5 - Parts.mm(0.5) * s
	var z1: float = back_z + Parts.mm(0.5) * s
	for wy: float in [float(d["bracket_web_y0"]), float(d["bracket_web_y1"])]:
		Parts.box(
			parent, Vector3(float(d["bracket_web_w"]), float(d["bracket_web_h"]), z1 - z0),
			Vector3(reg_x, wy, (z0 + z1) * 0.5), mat, "shell"
		)


## Трубка между двумя точками: цилиндр вдоль Y, повёрнутый к направлению a→b.
static func tube(
	parent: Node, a: Vector3, b: Vector3, r: float, mat: Material, role: String = "duct"
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var dir: Vector3 = b - a
	var length: float = dir.length()
	mi.mesh = Parts.cyl_mesh(r, length, 16)
	mi.material_override = mat
	mi.set_meta("xray_role", role)
	mi.position = (a + b) * 0.5
	if length > 1.0e-7:
		var n: Vector3 = dir / length
		var up := Vector3.UP
		if absf(n.dot(up)) > 0.9999:
			mi.basis = Basis.IDENTITY if n.y > 0.0 else Basis(Vector3.RIGHT, PI)
		else:
			mi.basis = Basis(up.cross(n).normalized(), up.angle_to(n))
	parent.add_child(mi)
	return mi


## Шар-стык в повороте канала (радиус трубки).
static func joint(parent: Node, c: Vector3, r: float, mat: Material, role: String = "duct") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.sphere_mesh(r, 16, 10)
	mi.position = c
	mi.material_override = mat
	mi.set_meta("xray_role", role)
	parent.add_child(mi)


## Канал по точкам: трубки между соседними точками и шары-стыки в поворотах.
static func pipe(parent: Node, pts: Array, r: float, mat: Material, role: String = "duct") -> void:
	for i in pts.size() - 1:
		tube(parent, pts[i], pts[i + 1], r, mat, role)
	for i in range(1, pts.size() - 1):
		joint(parent, pts[i], r, mat, role)


## Тракт воздуха и внутренние узлы (рентген): вход → шар клапана → колба фильтра с картриджем →
## седло и мембрана регулятора → отвод к манометру → колба лубрикатора → выход; канал сброса.
## Каналы — трубки Ø 6 (магистраль) и Ø 4 (отводы) со стыками-шарами, роль duct:
## в обычном режиме не видны, в рентгене читаются как путь воздуха.
## Ось X под седлом занята тарелкой сброса редуктора, поэтому трубка от картриджа к седлу идёт
## рядом с осью (x = −7,6 мм), а не по ней.
static func build_air_path(parent: Node, d: Dictionary, port_x: float) -> void:
	var s: float = float(d["body_s"])
	var air: StandardMaterial3D = Parts.mat("frl_air", Color(0.62, 0.72, 0.85), 0.50, 0.35)
	var oil_m: StandardMaterial3D = Parts.mat("frl_oil", Color(0.85, 0.65, 0.20), 0.10, 0.35)
	var cart_m: StandardMaterial3D = Parts.mat("frl_cartridge", Color(0.86, 0.84, 0.78), 0.05, 0.80)
	var path := Node3D.new()
	path.name = "AirPath"
	parent.add_child(path)
	var rd: Dictionary = IsoReg._dims(s)
	var oy: float = float(d["sec_dy"])
	var has_shut: bool = bool(d.get("has_shutoff", true))
	var has_filt: bool = bool(d.get("has_filter", true))
	var has_lub: bool = bool(d.get("has_lub", true))
	var vx: float = float(d["valve_x"])
	var ball_r: float = float(d["valve_ball_r"])
	var fx: float = float(d.get("reg_x", 0.0))
	var lx: float = float(d.get("lub_bowl_x", 0.0))
	var back_z: float = -float(d["body_d"]) * 0.5
	var r_main: float = Parts.mm(3.0) * s
	var r_branch: float = Parts.mm(2.0) * s
	var y_out: float = oy + (float(rd["seat_y"]) + float(rd["dia_y0"])) * 0.5 + Parts.mm(0.5) * s
	var y_relief: float = oy + (float(rd["relief_ch_y0"]) + float(rd["relief_ch_y1"])) * 0.5
	var y_poppet: float = oy + float(rd["relief_ch_y0"])
	var down_x: float = fx - Parts.mm(13.2) * s
	var rise_x: float = fx - Parts.mm(7.6) * s
	var lub_down_x: float = lx - Parts.mm(8.0) * s
	# Точка подвода к седлу регулятора (ось под седлом занята тарелкой сброса).
	var seat_in_x: float = fx - Parts.mm(2.5) * s
	var inlet_x: float = down_x if has_filt else seat_in_x
	# 1. Вход: порт 1 → шар клапана; 2. шар → корпус регулятора.
	if has_shut:
		pipe(path, [Vector3(-port_x, 0.0, 0.0), Vector3(vx - ball_r, 0.0, 0.0)], r_main, air)
		pipe(path, [Vector3(vx + ball_r, 0.0, 0.0), Vector3(inlet_x, 0.0, 0.0)], r_main, air)
	else:
		pipe(path, [Vector3(-port_x, 0.0, 0.0), Vector3(inlet_x, 0.0, 0.0)], r_main, air)
	if has_filt:
		joint(path, Vector3(down_x, 0.0, 0.0), r_main, air)
		# 3. Канал вниз в колбу фильтра — в кольцевой зазор между картриджем и стенкой.
		pipe(path, [Vector3(down_x, 0.0, 0.0), Vector3(down_x, Parts.mm(-60.0) * s, 0.0)], r_branch, air)
		# 4. Картридж Ø 22 × 40.
		var cart := MeshInstance3D.new()
		cart.name = "FilterCartridge"
		cart.mesh = Parts.cyl_mesh(Parts.mm(11.0) * s, Parts.mm(40.0) * s, 32)
		cart.position = Vector3(fx, Parts.mm(-75.0) * s, 0.0)
		cart.material_override = cart_m
		cart.set_meta("xray_role", "internal")
		path.add_child(cart)
		# 5. Из-под картриджа вверх к седлу (рядом с осью — на оси тарелка сброса).
		pipe(path, [
			Vector3(rise_x, Parts.mm(-95.0) * s, 0.0), Vector3(rise_x, 0.0, 0.0),
			Vector3(seat_in_x, 0.0, 0.0)
		], r_main, air)
	# 6. Выход регулятора: над седлом, под мембраной.
	if has_lub:
		# …вниз в колбу лубрикатора.
		pipe(path, [
			Vector3(fx + Parts.mm(3.5) * s, y_out, 0.0), Vector3(lub_down_x, y_out, 0.0),
			Vector3(lub_down_x, Parts.mm(-88.0) * s, 0.0)
		], r_main, air)
	else:
		# Без лубрикатора: выходная камера возвращается на ось портов внутри модуля регулятора.
		pipe(path, [
			Vector3(fx + Parts.mm(3.5) * s, y_out, 0.0), Vector3(fx + Parts.mm(14.0) * s, y_out, 0.0),
			Vector3(fx + Parts.mm(14.0) * s, 0.0, 0.0), Vector3(port_x, 0.0, 0.0)
		], r_main, air)
	# 7. Отвод к манометру (Ø 4).
	pipe(path, [
		Vector3(fx + Parts.mm(5.0) * s, y_out, 0.0),
		Vector3(float(d["gauge_x"]), float(d["gauge_y"]), float(d["body_d"]) * 0.5)
	], r_branch, air)
	# 8. Сброс: от выходной камеры к тарелке сброса и через бобышку на задней грани.
	pipe(path, [
		Vector3(fx + Parts.mm(9.5) * s, y_out, 0.0),
		Vector3(fx + Parts.mm(9.5) * s, y_relief, 0.0),
		Vector3(fx + float(rd["poppet_r"]), y_relief, 0.0)
	], float(rd["relief_chan_r"]), air)
	pipe(path, [
		Vector3(fx, y_poppet, 0.0), Vector3(fx, float(d["relief_y"]), 0.0),
		Vector3(fx, float(d["relief_y"]), back_z - float(d["relief_h"]))
	], float(rd["relief_bore_r"]), air)
	if has_lub:
		# 9. Лубрикатор: воздух из масла вверх по центральной трубке и в порт 2.
		pipe(path, [
			Vector3(lx, Parts.mm(-95.0) * s, 0.0), Vector3(lx, 0.0, 0.0), Vector3(port_x, 0.0, 0.0)
		], r_main, air)
		# 10. Капельная трубка: от купола к маслу в колбе.
		var drip_x: float = float(d["dome_x"]) + Parts.mm(5.0) * s
		var drip_z: float = Parts.mm(-4.5) * s
		pipe(path, [
			Vector3(drip_x, float(d["dome_cy"]) - Parts.mm(3.8) * s, drip_z),
			Vector3(drip_x, Parts.mm(-78.0) * s, drip_z)
		], Parts.mm(1.2) * s, oil_m)
