class_name IsoReservoir
extends RefCounted
## 3D пневмоаккумулятор (ресивер): баллон-капсула; порты 1 и 2 — боковые отводы на днищах
## (как на УГО по ГОСТ 2.780-96 п. 5), порты 3…5 — бобышки сверху. Цанговые торцы общие.
## Габарит: длина из каталога (Festo CRVZS), диаметр из объёма (V = π·r²·(L − 2r/3)).
## Динамики внутри нет — без xray-window.


const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const TubeFit = preload("res://scripts/domain/tube_fitting_catalog.gd")
const AccLib = preload("res://scripts/domain/accessory_library.gd")
const CsgBake = preload("res://scripts/view3d/csg_bake.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var dims: Dictionary = AccLib.reservoir_dims(el)
	var body_d: float = Parts.mm(float(dims.get("diameter_mm", 100.0)))
	var body_l: float = Parts.mm(float(dims.get("length_mm", 260.0)))
	var od: float = TubeFit.port_tube_od(el, "")
	if od < 1.0:
		od = float(dims.get("tube_od_mm", 6.0))
	var thread: String = str(el.port_name) if str(el.port_name) != "" else str(dims.get("thread", TubeFit.thread_for_tube_od(od)))
	var fit_scale: float = TubeFit.fitting_scale(thread, od) * 0.55
	var body_s: float = TubeFit.armature_body_scale(od)
	var end_len: float = Parts.mm(12.0) * fit_scale
	var r: float = body_d * 0.5
	var n: int = AccLib.reservoir_port_count(el)
	var foot_s: float = clampf(r / Parts.mm(50.0), 0.5, 2.5)
	var foot_h: float = Parts.mm(6.0) * foot_s
	_build_tank(parent, body_l, r)
	_build_feet(parent, body_l, r, foot_s)
	# Патрубки считаются от резьбы ISO 228; цанговый торец — общий построитель.
	var major_mm: float = _thread_major_mm(thread)
	var stub_od: float = Parts.mm(major_mm * 1.18)
	var stub_id: float = Parts.mm(major_mm * 0.86)
	var stub_h: float = maxf(Parts.mm(16.0), stub_od * 0.9)
	var side_n: int = mini(n, 2)
	var top_n: int = n - side_n
	var top_y: float = r + stub_h if top_n > 0 else r
	var span: float = body_l * 0.55 if top_n > 1 else 0.0
	var steel: Material = _steel()
	# Боковые отводы (порты 1 и 2) — на вершинах днищ вдоль оси баллона.
	for i in side_n:
		var sgn: float = -1.0 if i == 0 else 1.0
		var x_weld: float = sgn * body_l * 0.5
		var half: float = stub_od * 0.5
		var sag: float = r - sqrt(maxf(r * r - half * half, 0.0))
		var x_in: float = x_weld - sgn * (sag + Parts.mm(1.5))
		var x_out: float = x_weld + sgn * stub_h
		_build_stub_x(parent, x_in, x_out, x_weld, stub_od, stub_id, steel)
		# Общий цанговый торец на боковом патрубке (ось ±X).
		var fit_origin_x := Vector3(x_out - sgn * Parts.mm(1.0), 0.0, 0.0)
		var outer_x: Vector3 = Parts.add_pushin_end_x(
			parent, fit_origin_x, fit_scale, Parts.pushin_collar(), Parts.pushin_collet(), sgn
		)
		var pname_x: String = str(i + 1)
		# Порт — в цанговом кольце: трубка садится в цангу.
		info["ports"][pname_x] = outer_x - Vector3(sgn * Parts.mm(1.2) * body_s, 0.0, 0.0)
		info["dirs"][pname_x] = Vector3(sgn, 0.0, 0.0)
	# Верхние отводы (порты 3…n).
	for i in top_n:
		var x: float = 0.0
		if top_n > 1:
			x = lerpf(-span * 0.5, span * 0.5, float(i) / float(top_n - 1))
		# Низ патрубка — ниже поверхности баллона на его краю (иначе зазор на скруглении).
		var half: float = stub_od * 0.5
		var sag: float = r - sqrt(maxf(r * r - half * half, 0.0))
		_build_stub(parent, x, r - sag - Parts.mm(1.5), top_y, r, stub_od, stub_id, steel)
		# Общий цанговый торец на верхнем торце (ось +Y).
		var fit_origin := Vector3(x, top_y - Parts.mm(1.0), 0.0)
		var outer: Vector3 = Parts.add_pushin_end_y(
			parent, fit_origin, fit_scale, Parts.pushin_collar(), Parts.pushin_collet()
		)
		var pname: String = str(side_n + i + 1)
		# Порт — в цанговом кольце: трубка садится в цангу.
		info["ports"][pname] = outer - Vector3(0.0, Parts.mm(1.2) * body_s, 0.0)
		info["dirs"][pname] = Vector3.UP
	# Боковые отводы удлиняют габарит по X — seat_aabb должен их включать.
	var side_ext: float = (stub_h + end_len) if side_n > 0 else 0.0
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = str(el.tag)
	tag.font_size = 18
	tag.pixel_size = 0.00028
	tag.modulate = Color(0.15, 0.17, 0.2)
	tag.position = Vector3(0.0, top_y + end_len + Parts.mm(18.0), 0.0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visible = false
	parent.add_child(tag)
	parent.set_meta("accessory_reservoir", true)
	parent.set_meta("seat_aabb", AABB(
		Vector3(-body_l * 0.5 - side_ext - Parts.mm(8.0), -r - foot_h - Parts.mm(2.0), -r),
		Vector3(body_l + 2.0 * (side_ext + Parts.mm(8.0)), top_y + end_len + r + foot_h + Parts.mm(2.0), body_d)
	))
	return info


static func _steel() -> StandardMaterial3D:
	return Parts.mat("res_steel", Color(0.72, 0.74, 0.76), 0.88, 0.28)


## Наружный диаметр резьбы ISO 228 (мм): бобышка считается от резьбы, а не от трубки.
static func _thread_major_mm(thread: String) -> float:
	match str(thread):
		"M5":
			return 5.0
		"G1/8":
			return 9.728
		"G1/4":
			return 13.157
		"G3/8":
			return 16.662
		"G1/2":
			return 20.955
		"G3/4":
			return 26.441
		"G1":
			return 33.249
	return 9.728


## Патрубок: наружный цилиндр минус внутренний канал (приваренная трубка).
## od/id — диаметры; y_weld — уровень поверхности баллона (кольцо сварки).
static func _build_stub(
	parent: Node, x: float, y_bottom: float, y_top: float, y_weld: float,
	od: float, id: float, mat: Material
) -> void:
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	var comb := CSGCombiner3D.new()
	comb.name = "StubCSG"
	var h: float = maxf(y_top - y_bottom, Parts.mm(1.0))
	var center := Vector3(x, (y_top + y_bottom) * 0.5, 0.0)
	comb.add_child(CsgBake.cyl(od * 0.5, h, center, "y", UNION, 18))
	# Канал сквозь патрубок (чуть длиннее — чистый вырез на торцах).
	comb.add_child(CsgBake.cyl(id * 0.5, h + Parts.mm(2.0), center, "y", SUB, 14))
	# Кольцо «сварки» у корня.
	var weld_h: float = Parts.mm(2.4)
	comb.add_child(CsgBake.cyl(
		od * 0.5 * 1.22, weld_h,
		Vector3(x, y_weld + weld_h * 0.35, 0.0), "y", UNION, 14
	))
	CsgBake.attach(parent, comb, mat, "shell")


## Боковой патрубок (ось X): od/id — диаметры; x_weld — вершина днища (кольцо сварки).
static func _build_stub_x(
	parent: Node, x_inner: float, x_outer: float, x_weld: float,
	od: float, id: float, mat: Material
) -> void:
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	var comb := CSGCombiner3D.new()
	comb.name = "StubXCSG"
	var h: float = maxf(absf(x_outer - x_inner), Parts.mm(1.0))
	var center := Vector3((x_outer + x_inner) * 0.5, 0.0, 0.0)
	comb.add_child(CsgBake.cyl(od * 0.5, h, center, "x", UNION, 18))
	# Канал сквозь патрубок (чуть длиннее — чистый вырез на торцах).
	comb.add_child(CsgBake.cyl(id * 0.5, h + Parts.mm(2.0), center, "x", SUB, 14))
	# Кольцо «сварки» у корня — снаружи днища.
	var weld_h: float = Parts.mm(2.4)
	var sgn: float = 1.0 if x_weld >= 0.0 else -1.0
	comb.add_child(CsgBake.cyl(
		od * 0.5 * 1.22, weld_h,
		Vector3(x_weld + sgn * weld_h * 0.35, 0.0, 0.0), "x", UNION, 14
	))
	CsgBake.attach(parent, comb, mat, "shell")


static func _build_tank(parent: Node, body_l: float, r: float) -> void:
	var mat: Material = _steel()
	# Цилиндр + два полусферических днища: объём π·r²·(L − 2r/3) равен номиналу (D считается из V и L).
	var cyl_l: float = maxf(body_l - 2.0 * r, body_l * 0.05)
	Parts.cyl(parent, r, cyl_l, Vector3.ZERO, "x", mat, 28, "shell")
	_hemisphere(parent, Vector3(-cyl_l * 0.5, 0.0, 0.0), r, mat)
	_hemisphere(parent, Vector3(cyl_l * 0.5, 0.0, 0.0), r, mat)
	Parts.cyl(
		parent, r * 1.02, Parts.mm(2.2),
		Vector3(-cyl_l * 0.28, 0.0, 0.0), "x",
		Parts.mat("res_weld", Color(0.55, 0.57, 0.6), 0.7, 0.45),
		20, "shell"
	)
	Parts.cyl(
		parent, r * 1.02, Parts.mm(2.2),
		Vector3(cyl_l * 0.28, 0.0, 0.0), "x",
		Parts.mat("res_weld", Color(0.55, 0.57, 0.6), 0.7, 0.45),
		20, "shell"
	)


static func _hemisphere(parent: Node, center: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = r
	sph.height = r * 2.0
	sph.radial_segments = 20
	sph.rings = 10
	mi.mesh = sph
	mi.position = center
	mi.material_override = mat
	mi.set_meta("xray_role", "shell")
	parent.add_child(mi)


static func _build_feet(parent: Node, body_l: float, r: float, s: float) -> void:
	var foot_mat: Material = Parts.mat("res_foot", Color(0.35, 0.37, 0.4), 0.4, 0.55)
	var h: float = Parts.mm(6.0) * s
	var y: float = -r - h * 0.5
	var half: float = body_l * 0.28
	for sx in [-1.0, 1.0]:
		Parts.box(
			parent,
			Vector3(Parts.mm(18.0) * s, h, Parts.mm(22.0) * s),
			Vector3(sx * half, y, 0.0),
			foot_mat,
			"shell"
		)
