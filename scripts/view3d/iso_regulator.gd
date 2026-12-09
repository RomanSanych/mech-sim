class_name IsoRegulator
extends RefCounted
## 3D редуктор (КР) по референсу: чёрный блок с боковыми портами, верхний «колокол»
## пружинной камеры, красное кольцо фиксации и высокий рифлёный колпачок
## (клик = lock/unlock, drag = уставка). Манометра нет.
## Рентген: корпус — window; винт, пружина, мембрана и клапан — internal.

const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const CsgBake = preload("res://scripts/view3d/csg_bake.gd")
const TubeFit = preload("res://scripts/domain/tube_fitting_catalog.gd")

## 0 = полностью затянут (седло закрыто, питания 1→2 нет).
const SET_MIN_BAR := 0.0
const SET_MAX_BAR := 12.0
const SHUT_BAR := 0.05 # ниже — полное перекрытие питания
const KNOB_LIFT_MM := 8.0
const KNOB_TURNS := 2.5 # полных оборота от min до max
## Зона пропорциональности седла — как в circuit.gd (BAND_PA = 0,25 бар).
const BAND_PA := 2.5e4
## Ход мембраны и клапана (жёсткая связь штоком), мм.
const DIA_TRAVEL_MM := 2.4
## Ход винта уставки (сжатие пружины), мм.
const SCREW_TRAVEL_MM := 5.0
const ATM := 101325.0
## Сброс (relief): ход тарелки и закон открытия — как в физике (circuit.gd).
const RELIEF_TRAVEL_MM := 1.5
const RELIEF_BAND_PA := 1.5e5
const RELIEF_START_PA := 1.2e4
## Минимальная длина пружины: 4 витка × Ø проволоки 1,6 мм (витки не сходятся), мм.
const SPRING_MIN_MM := 6.4


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od: float = TubeFit.port_tube_od(el, "")
	if od < 1.0:
		od = 8.0
	var thread: String = str(el.port_name) if str(el.port_name) != "" else TubeFit.thread_for_tube_od(od)
	var body_s: float = TubeFit.armature_body_scale(od)
	var fit_scale: float = TubeFit.fitting_scale(thread, od) * 0.55
	var d: Dictionary = _dims(body_s)
	var black: StandardMaterial3D = Parts.black()
	var metal: StandardMaterial3D = Parts.steel()
	var knob_mat: StandardMaterial3D = Parts.mat("reg_knob", Color(0.10, 0.10, 0.11), 0.05, 0.62)
	_build_body(parent, d, black)
	var port_y: float = float(d["port_y"])
	var half_w: float = float(d["block_w"]) * 0.5
	# Торцы — общие с ОК/дросселем/ресивером: тот же построитель и каталог мешей.
	var end_l: Vector3 = Parts.add_pushin_end_x(
		parent, Vector3(-half_w, port_y, 0.0), fit_scale,
		Parts.pushin_collar(), Parts.pushin_collet(), -1.0
	)
	var end_r: Vector3 = Parts.add_pushin_end_x(
		parent, Vector3(half_w, port_y, 0.0), fit_scale,
		Parts.pushin_collar(), Parts.pushin_collet(), 1.0
	)
	# Порты — в цанговых кольцах: трубка садится в цангу.
	info["ports"]["1"] = end_l + Vector3(Parts.mm(1.2) * body_s, 0.0, 0.0)
	info["ports"]["2"] = end_r - Vector3(Parts.mm(1.2) * body_s, 0.0, 0.0)
	info["dirs"]["1"] = Vector3.LEFT
	info["dirs"]["2"] = Vector3.RIGHT
	_build_ring(parent, d)
	_build_knob(parent, d, knob_mat)
	_build_internals(parent, d, metal)
	apply_knob(parent, el)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = str(el.tag)
	tag.font_size = 18
	tag.pixel_size = 0.00028
	tag.modulate = Color(0.15, 0.17, 0.2)
	tag.position = Vector3(0.0, float(d["knob_y0"]) + float(d["knob_h"]) + Parts.mm(10.0) * body_s, 0.0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visible = false
	parent.add_child(tag)
	parent.set_meta("accessory_regulator", true)
	parent.set_meta("body_s", body_s)
	# Сброс (relief): из-под нижней бобышки вниз — видно, куда уходит давление.
	var boss_bot: float = float(d["boss_cy"]) - float(d["boss_h"]) * 0.5
	parent.set_meta("relief_local", Vector3(0.0, boss_bot - Parts.mm(1.0) * body_s, 0.0))
	parent.set_meta("relief_dir", Vector3.DOWN)
	# seat_aabb включает торцы, бобышку сброса и колпачок (в т.ч. поднятый при разблокировке).
	var knob_top: float = float(d["knob_y0"]) + float(d["knob_h"]) + Parts.mm(KNOB_LIFT_MM) * body_s
	parent.set_meta("seat_aabb", AABB(
		Vector3(end_l.x, boss_bot, -float(d["block_d"]) * 0.5),
		Vector3(end_r.x - end_l.x, knob_top - boss_bot, float(d["block_d"]) + Parts.mm(1.0) * body_s)
	))
	return info


static func apply_knob(root: Node3D, el) -> void:
	if root == null or el == null:
		return
	var body_s: float = float(root.get_meta("body_s", 1.0))
	var unlocked: bool = bool(el.regulator_unlocked) if "regulator_unlocked" in el else false
	var set_bar: float = clampf(float(el.set_pressure_bar), SET_MIN_BAR, SET_MAX_BAR)
	var t: float = (set_bar - SET_MIN_BAR) / (SET_MAX_BAR - SET_MIN_BAR)
	var knob: Node3D = root.get_node_or_null("RegulatorKnob") as Node3D
	if knob == null:
		return
	var y0: float = float(knob.get_meta("y0", knob.position.y))
	knob.set_meta("y0", y0)
	var lift: float = Parts.mm(KNOB_LIFT_MM) * body_s if unlocked else 0.0
	knob.position.y = y0 + lift
	# Правая резьба сверху: рост уставки = против часовой (−Y в Godot) — как «затягивание» пружины.
	knob.rotation_degrees = Vector3(0.0, -t * KNOB_TURNS * 360.0, 0.0)
	_apply_internals(root, el, set_bar)


static func pick_knob(root: Node3D, origin: Vector3, dir: Vector3) -> bool:
	if root == null:
		return false
	var knob: Node3D = root.get_node_or_null("RegulatorKnob") as Node3D
	if knob == null:
		return false
	var d: Dictionary = _dims(float(root.get_meta("body_s", 1.0)))
	var radius: float = float(d["knob_r"]) * 1.15
	var center: Vector3 = knob.global_position + Vector3(0.0, float(d["knob_h"]) * 0.5, 0.0)
	var w: Vector3 = origin - center
	var b: float = dir.dot(w)
	var c: float = w.dot(w) - radius * radius
	var disc: float = b * b - c
	if disc < 0.0:
		var local: Vector3 = root.to_local(origin + dir * origin.distance_to(center))
		var tip: Vector3 = root.to_local(center)
		return absf(local.x - tip.x) < radius * 1.2 and absf(local.z - tip.z) < radius * 1.2 \
				and local.y > tip.y - float(d["knob_h"]) * 0.6 and local.y < tip.y + float(d["knob_h"]) * 0.6
	var t: float = -b - sqrt(disc)
	if t < 0.0:
		t = -b + sqrt(disc)
	return t >= 0.0 and t < 2.5


static func _dims(body_s: float) -> Dictionary:
	var s: float = body_s
	return {
		"body_s": s,
		"block_w": Parts.mm(42.0) * s,
		"block_d": Parts.mm(42.0) * s,
		"block_h": Parts.mm(30.0) * s,
		"block_cy": Parts.mm(-9.0) * s,
		"block_top": Parts.mm(6.0) * s,
		"block_bot": Parts.mm(-24.0) * s,
		"fillet_r": Parts.mm(5.0) * s,
		"port_y": Parts.mm(-15.0) * s,
		"bell_r": Parts.mm(16.5) * s,
		"bell_h": Parts.mm(16.0) * s,
		"bell_cy": Parts.mm(14.0) * s,
		"boss_r": Parts.mm(7.0) * s,
		"boss_h": Parts.mm(8.0) * s,
		"boss_cy": Parts.mm(-28.0) * s,
		"chamber_r": Parts.mm(12.0) * s,
		"chamber_h": Parts.mm(18.0) * s,
		"chamber_cy": Parts.mm(-2.0) * s,
		"spring_r": Parts.mm(13.0) * s,
		"spring_h": Parts.mm(15.0) * s,
		"spring_cy": Parts.mm(13.5) * s,
		"inlet_r": Parts.mm(6.5) * s,
		"inlet_h": Parts.mm(8.0) * s,
		"inlet_cy": Parts.mm(-15.0) * s,
		"bore_r": Parts.mm(3.4) * s,
		"bore_in_x0": Parts.mm(-22.0) * s,
		"bore_in_x1": Parts.mm(-5.0) * s,
		"bore_out_x0": Parts.mm(11.0) * s,
		"bore_out_x1": Parts.mm(22.0) * s,
		"chan_r": Parts.mm(4.0) * s,
		"chan_x": Parts.mm(14.0) * s,
		"chan_h": Parts.mm(16.0) * s,
		"chan_cy": Parts.mm(-10.0) * s,
		"seat_y": Parts.mm(-11.0) * s,
		"seat_r": Parts.mm(7.0) * s,
		"seat_hole_r": Parts.mm(4.0) * s,
		"seat_h": Parts.mm(1.0) * s,
		"valve_r": Parts.mm(5.6) * s,
		"valve_h": Parts.mm(2.6) * s,
		"stem_r": Parts.mm(1.6) * s,
		"dia_y0": Parts.mm(6.0) * s,
		"dia_r": Parts.mm(11.6) * s,
		"dia_h": Parts.mm(1.2) * s,
		"plate_r": Parts.mm(9.0) * s,
		"plate_h": Parts.mm(1.4) * s,
		"spring_top_y0": Parts.mm(20.0) * s,
		"coil_r": Parts.mm(7.0) * s,
		"wire_r": Parts.mm(0.8) * s,
		"screw_r": Parts.mm(3.0) * s,
		"screw_seat_r": Parts.mm(7.5) * s,
		"screw_seat_h": Parts.mm(1.2) * s,
		"screw_len": Parts.mm(24.0) * s,
		"ring_r": Parts.mm(18.0) * s,
		"ring_h": Parts.mm(5.0) * s,
		"ring_cy": Parts.mm(24.5) * s,
		"neck_r": Parts.mm(12.0) * s,
		"neck_h": Parts.mm(2.0) * s,
		"neck_cy": Parts.mm(28.0) * s,
		"knob_y0": Parts.mm(29.0) * s,
		"knob_r": Parts.mm(13.0) * s,
		"knob_h": Parts.mm(26.0) * s,
		"rib_r": Parts.mm(13.9) * s,
		# Сброс: камера над тарелкой, канал в бобышке, канал от выходной камеры.
		"relief_ch_r": Parts.mm(3.6) * s,
		"relief_ch_y0": Parts.mm(-24.5) * s,
		"relief_ch_y1": Parts.mm(-20.5) * s,
		"relief_bore_r": Parts.mm(2.6) * s,
		"relief_bore_y1": Parts.mm(-32.5) * s,
		"relief_chan_r": Parts.mm(1.4) * s,
		"relief_chan_x": Parts.mm(8.8) * s,
		"relief_chan_y0": Parts.mm(-10.8) * s,
		"relief_chan_y1": Parts.mm(-21.5) * s,
		"relief_hy": Parts.mm(-21.5) * s,
		# Шток: буртик над головкой клапана и фланец под тарелкой сброса.
		"collar_r": Parts.mm(2.2) * s,
		"collar_h": Parts.mm(0.8) * s,
		"flange_r": Parts.mm(2.3) * s,
		"flange_h": Parts.mm(0.8) * s,
		"poppet_r": Parts.mm(3.2) * s,
		"poppet_h": Parts.mm(1.6) * s,
	}


## Корпус: блок + «колокол» + бобышка сброса; полости под механику. Роль — window.
static func _build_body(parent: Node, d: Dictionary, black: Material) -> void:
	var comb := CSGCombiner3D.new()
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	var block_w: float = float(d["block_w"])
	var block_d: float = float(d["block_d"])
	var block_h: float = float(d["block_h"])
	var block_cy: float = float(d["block_cy"])
	comb.add_child(CsgBake.box(Vector3(block_w, block_h, block_d), Vector3(0.0, block_cy, 0.0), UNION))
	var fillet_r: float = float(d["fillet_r"])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			# Центр на расстоянии ровно fillet_r от граней — скругление касается их, без выпуклости.
			var cx: float = sx * (block_w * 0.5 - fillet_r)
			var cz: float = sz * (block_d * 0.5 - fillet_r)
			comb.add_child(CsgBake.cyl(fillet_r, block_h * 0.98, Vector3(cx, block_cy, cz), "y", UNION))
	comb.add_child(CsgBake.cyl(
		float(d["bell_r"]), float(d["bell_h"]), Vector3(0.0, float(d["bell_cy"]), 0.0), "y", UNION
	))
	comb.add_child(CsgBake.cyl(
		float(d["boss_r"]), float(d["boss_h"]), Vector3(0.0, float(d["boss_cy"]), 0.0), "y", UNION
	))
	# Полости: камера клапана, камера пружины, входная полость под седлом, каналы портов.
	comb.add_child(CsgBake.cyl(
		float(d["chamber_r"]), float(d["chamber_h"]), Vector3(0.0, float(d["chamber_cy"]), 0.0), "y", SUB
	))
	comb.add_child(CsgBake.cyl(
		float(d["spring_r"]), float(d["spring_h"]), Vector3(0.0, float(d["spring_cy"]), 0.0), "y", SUB
	))
	comb.add_child(CsgBake.cyl(
		float(d["inlet_r"]), float(d["inlet_h"]), Vector3(0.0, float(d["inlet_cy"]), 0.0), "y", SUB
	))
	var port_y: float = float(d["port_y"])
	var bore_r: float = float(d["bore_r"])
	var in_x0: float = float(d["bore_in_x0"])
	var in_x1: float = float(d["bore_in_x1"])
	comb.add_child(CsgBake.cyl(
		bore_r, in_x1 - in_x0, Vector3((in_x0 + in_x1) * 0.5, port_y, 0.0), "x", SUB
	))
	var out_x0: float = float(d["bore_out_x0"])
	var out_x1: float = float(d["bore_out_x1"])
	comb.add_child(CsgBake.cyl(
		bore_r, out_x1 - out_x0, Vector3((out_x0 + out_x1) * 0.5, port_y, 0.0), "x", SUB
	))
	comb.add_child(CsgBake.cyl(
		float(d["chan_r"]), float(d["chan_h"]), Vector3(float(d["chan_x"]), float(d["chan_cy"]), 0.0), "y", SUB
	))
	# Тракт сброса: выходная камера → вниз → к оси → тарелка → канал в бобышке → атмосфера.
	comb.add_child(CsgBake.cyl(
		float(d["relief_chan_r"]), float(d["relief_chan_y1"]) - float(d["relief_chan_y0"]),
		Vector3(float(d["relief_chan_x"]), (float(d["relief_chan_y0"]) + float(d["relief_chan_y1"])) * 0.5, 0.0), "y", SUB
	))
	comb.add_child(CsgBake.cyl(
		float(d["relief_chan_r"]), float(d["relief_chan_x"]),
		Vector3(float(d["relief_chan_x"]) * 0.5, float(d["relief_hy"]), 0.0), "x", SUB
	))
	# Колено: сфера в стыке — канал читается единым трактом, а не двумя цилиндрами.
	comb.add_child(CsgBake.sphere(
		float(d["relief_chan_r"]), Vector3(float(d["relief_chan_x"]), float(d["relief_hy"]), 0.0), SUB, 20
	))
	comb.add_child(CsgBake.cyl(
		float(d["relief_ch_r"]), float(d["relief_ch_y1"]) - float(d["relief_ch_y0"]),
		Vector3(0.0, (float(d["relief_ch_y0"]) + float(d["relief_ch_y1"])) * 0.5, 0.0), "y", SUB
	))
	comb.add_child(CsgBake.cyl(
		float(d["relief_bore_r"]), float(d["relief_ch_y0"]) - float(d["relief_bore_y1"]),
		Vector3(0.0, (float(d["relief_ch_y0"]) + float(d["relief_bore_y1"])) * 0.5, 0.0), "y", SUB
	))
	CsgBake.attach(parent, comb, black, "window")


## Красное кольцо фиксации и шейка под колпачком. Роль — shell.
static func _build_ring(parent: Node, d: Dictionary) -> void:
	var red: StandardMaterial3D = Parts.mat("reg_ring_red", Color(0.80, 0.10, 0.10), 0.05, 0.42)
	Parts.cyl(
		parent, float(d["ring_r"]), float(d["ring_h"]),
		Vector3(0.0, float(d["ring_cy"]), 0.0), "y", red, 32, "shell"
	)
	Parts.cyl(
		parent, float(d["neck_r"]), float(d["neck_h"]),
		Vector3(0.0, float(d["neck_cy"]), 0.0), "y",
		Parts.mat("reg_neck", Color(0.12, 0.12, 0.13), 0.08, 0.7), 24, "shell"
	)


## Колпачок-ручка: высокий рифлёный цилиндр. Роль — control (в рентгене непрозрачен).
static func _build_knob(parent: Node, d: Dictionary, knob_mat: Material) -> void:
	var knob := Node3D.new()
	knob.name = "RegulatorKnob"
	var y0: float = float(d["knob_y0"])
	knob.position = Vector3(0.0, y0, 0.0)
	knob.set_meta("y0", y0)
	knob.set_meta("xray_role", "control")
	parent.add_child(knob)
	var s: float = float(d["body_s"])
	var knob_h: float = float(d["knob_h"])
	var cap := MeshInstance3D.new()
	cap.name = "Cap"
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = float(d["knob_r"])
	cap_mesh.bottom_radius = float(d["knob_r"]) * 1.03
	cap_mesh.height = knob_h
	cap_mesh.radial_segments = 32
	cap.mesh = cap_mesh
	cap.material_override = knob_mat
	cap.position = Vector3(0.0, knob_h * 0.5, 0.0)
	cap.set_meta("xray_role", "control")
	knob.add_child(cap)
	var ribs: int = 24
	var rib_r: float = float(d["rib_r"])
	for i in ribs:
		var ang: float = TAU * float(i) / float(ribs)
		var rib := MeshInstance3D.new()
		var rib_mesh := BoxMesh.new()
		# X = радиальная толщина, Y = высота, Z = ширина по касательной.
		rib_mesh.size = Vector3(Parts.mm(1.2) * s, knob_h * 0.92, Parts.mm(1.6) * s)
		rib.mesh = rib_mesh
		rib.material_override = knob_mat
		rib.position = Vector3(cos(ang) * rib_r, knob_h * 0.5, sin(ang) * rib_r)
		# Поворот вокруг Y на −ang: локальная +X ложится на радиаль (cos, 0, sin).
		rib.rotation = Vector3(0.0, -ang, 0.0)
		rib.set_meta("xray_role", "control")
		knob.add_child(rib)


## Механика внутри: седло, клапан со штоком, мембрана с опорной шайбой, пружина, винт уставки.
static func _build_internals(parent: Node, d: Dictionary, metal: Material) -> void:
	var s: float = float(d["body_s"])
	var UNION := CSGShape3D.OPERATION_UNION
	var SUB := CSGShape3D.OPERATION_SUBTRACTION
	# Седло: кольцо между входной полостью и камерой клапана.
	var seat := CSGCombiner3D.new()
	seat.add_child(CsgBake.cyl(
		float(d["seat_r"]), float(d["seat_h"]), Vector3(0.0, float(d["seat_y"]), 0.0), "y", UNION, 24
	))
	seat.add_child(CsgBake.cyl(
		float(d["seat_hole_r"]), float(d["seat_h"]) + Parts.mm(0.6) * s,
		Vector3(0.0, float(d["seat_y"]), 0.0), "y", SUB, 18
	))
	CsgBake.attach(parent, seat, Parts.mat("reg_seat", Color(0.42, 0.44, 0.47), 0.55, 0.45), "internal")
	# Шток: от мембраны вниз до тарелки сброса (жёстко с мембраной).
	var head_y0: float = float(d["seat_y"]) - float(d["seat_h"]) * 0.5 - Parts.mm(0.1) * s
	var relief_y0: float = float(d["relief_ch_y0"])
	var stem_n := Node3D.new()
	stem_n.name = "RegStem"
	stem_n.set_meta("xray_role", "internal")
	parent.add_child(stem_n)
	var stem_len: float = float(d["dia_y0"]) - relief_y0 + float(d["flange_h"])
	var stem := MeshInstance3D.new()
	stem.name = "Rod"
	stem.mesh = Parts.cyl_mesh(float(d["stem_r"]), stem_len, 12)
	stem.material_override = metal
	stem.position = Vector3(0.0, -stem_len * 0.5, 0.0)
	stem.set_meta("xray_role", "internal")
	stem_n.add_child(stem)
	# Буртик над головкой: шток вниз — толкает головку, седло открыто.
	var collar := MeshInstance3D.new()
	collar.name = "Collar"
	collar.mesh = Parts.cyl_mesh(float(d["collar_r"]), float(d["collar_h"]), 16)
	collar.material_override = metal
	collar.position = Vector3(0.0, head_y0 - float(d["dia_y0"]) + float(d["collar_h"]) * 0.5, 0.0)
	collar.set_meta("xray_role", "internal")
	stem_n.add_child(collar)
	# Фланец под тарелкой сброса: шток вверх — поднимает тарелку, сброс открыт.
	var flange := MeshInstance3D.new()
	flange.name = "Flange"
	flange.mesh = Parts.cyl_mesh(float(d["flange_r"]), float(d["flange_h"]), 16)
	flange.material_override = metal
	flange.position = Vector3(0.0, relief_y0 - float(d["dia_y0"]) - float(d["flange_h"]) * 0.5, 0.0)
	flange.set_meta("xray_role", "internal")
	stem_n.add_child(flange)
	stem_n.position = Vector3(0.0, float(d["dia_y0"]), 0.0)
	stem_n.set_meta("y0", float(d["dia_y0"]))
	# Головка клапана: на штоке свободно — закрыта давлением питания, открывается только вниз.
	var head_n := Node3D.new()
	head_n.name = "RegValveHead"
	head_n.set_meta("xray_role", "internal")
	parent.add_child(head_n)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = Parts.cyl_mesh(float(d["valve_r"]), float(d["valve_h"]), 24)
	head.material_override = Parts.brass()
	head.position = Vector3(0.0, -float(d["valve_h"]) * 0.5, 0.0)
	head.set_meta("xray_role", "internal")
	head_n.add_child(head)
	head_n.position = Vector3(0.0, head_y0, 0.0)
	head_n.set_meta("y0", head_y0)
	# Тарелка сброса: закрывает канал в бобышке, пока шток не поднимется.
	var poppet_n := Node3D.new()
	poppet_n.name = "RegPoppet"
	poppet_n.set_meta("xray_role", "internal")
	parent.add_child(poppet_n)
	var poppet := MeshInstance3D.new()
	poppet.name = "Poppet"
	poppet.mesh = Parts.cyl_mesh(float(d["poppet_r"]), float(d["poppet_h"]), 20)
	poppet.material_override = Parts.brass()
	poppet.position = Vector3(0.0, float(d["poppet_h"]) * 0.5, 0.0)
	poppet.set_meta("xray_role", "internal")
	poppet_n.add_child(poppet)
	poppet_n.position = Vector3(0.0, relief_y0, 0.0)
	poppet_n.set_meta("y0", relief_y0)
	# Мембрана + опорная шайба сверху.
	var dia := Node3D.new()
	dia.name = "RegDiaphragm"
	dia.set_meta("xray_role", "internal")
	parent.add_child(dia)
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	disc.mesh = Parts.cyl_mesh(float(d["dia_r"]), float(d["dia_h"]), 32)
	disc.material_override = Parts.mat("reg_diaphragm", Color(0.72, 0.70, 0.62), 0.05, 0.75)
	disc.set_meta("xray_role", "internal")
	dia.add_child(disc)
	var plate := MeshInstance3D.new()
	plate.name = "Plate"
	plate.mesh = Parts.cyl_mesh(float(d["plate_r"]), float(d["plate_h"]), 24)
	plate.material_override = metal
	plate.position = Vector3(0.0, float(d["dia_h"]) * 0.5 + float(d["plate_h"]) * 0.5, 0.0)
	plate.set_meta("xray_role", "internal")
	dia.add_child(plate)
	dia.position = Vector3(0.0, float(d["dia_y0"]), 0.0)
	dia.set_meta("y0", float(d["dia_y0"]))
	# Винт уставки: опорная шайба пружины + стержень в колпачок.
	var screw := Node3D.new()
	screw.name = "RegScrew"
	screw.set_meta("xray_role", "internal")
	parent.add_child(screw)
	var seat_disc := MeshInstance3D.new()
	seat_disc.name = "Seat"
	seat_disc.mesh = Parts.cyl_mesh(float(d["screw_seat_r"]), float(d["screw_seat_h"]), 24)
	seat_disc.material_override = metal
	seat_disc.set_meta("xray_role", "internal")
	screw.add_child(seat_disc)
	var rod := MeshInstance3D.new()
	rod.name = "Rod"
	rod.mesh = Parts.cyl_mesh(float(d["screw_r"]), float(d["screw_len"]), 16)
	rod.material_override = metal
	rod.position = Vector3(0.0, float(d["screw_len"]) * 0.5, 0.0)
	rod.set_meta("xray_role", "internal")
	screw.add_child(rod)
	screw.position = Vector3(0.0, float(d["spring_top_y0"]), 0.0)
	screw.set_meta("y0", float(d["spring_top_y0"]))
	# Пружина: от опорной шайбы мембраны до шайбы винта.
	var spring := Node3D.new()
	spring.name = "RegSpring"
	spring.set_meta("xray_role", "internal")
	parent.add_child(spring)
	_refresh_spring(spring, float(d["dia_y0"]) + float(d["dia_h"]) * 0.5 + float(d["plate_h"]),
		float(d["spring_top_y0"]) - float(d["screw_seat_h"]) * 0.5, d)


## Пружина вдоль Y: меш строится вдоль X и поворачивается на +90° вокруг Z.
static func _refresh_spring(spring: Node3D, y_bot: float, y_top: float, d: Dictionary) -> void:
	var s: float = float(d["body_s"])
	var mi := spring.get_node_or_null("Coil") as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Coil"
		mi.material_override = Parts.mat("reg_spring", Color(0.78, 0.72, 0.35), 0.92, 0.28)
		mi.set_meta("xray_role", "internal")
		spring.add_child(mi)
	var span: float = maxf(y_top - y_bot, Parts.mm(2.0) * s)
	mi.mesh = Parts.spring_mesh(0.0, span, float(d["coil_r"]), float(d["wire_r"]), 4)
	mi.position = Vector3(0.0, y_bot, 0.0)
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)


## Механика по состоянию: подпитка — как в физике (зона 0,25 бар); сброс — тарелка на штоке.
static func _apply_internals(root: Node3D, el, set_bar: float) -> void:
	var dia: Node3D = root.get_node_or_null("RegDiaphragm") as Node3D
	var stem_n: Node3D = root.get_node_or_null("RegStem") as Node3D
	var head_n: Node3D = root.get_node_or_null("RegValveHead") as Node3D
	var poppet_n: Node3D = root.get_node_or_null("RegPoppet") as Node3D
	var screw: Node3D = root.get_node_or_null("RegScrew") as Node3D
	var spring: Node3D = root.get_node_or_null("RegSpring") as Node3D
	if dia == null or stem_n == null or head_n == null or poppet_n == null or screw == null or spring == null:
		return
	var d: Dictionary = _dims(float(root.get_meta("body_s", 1.0)))
	var s: float = float(d["body_s"])
	var p2: float = ATM
	if el.get("port_press") != null:
		p2 = float(el.port_press.get("2", ATM))
	var p_set: float = (set_bar + 1.01325) * 1.0e5
	# Подпитка: седло открыто пропорционально недобору до уставки (как в физике, circuit.gd).
	var open_v: float = 0.0
	if set_bar > SHUT_BAR:
		open_v = clampf((p_set - p2) / BAND_PA, 0.0, 1.0)
	# Сброс: при переборе над уставкой мембрана идёт вверх и шток поднимает тарелку в бобышке.
	var relief_v: float = 0.0
	if p2 > p_set + RELIEF_START_PA:
		relief_v = clampf((p2 - p_set) / RELIEF_BAND_PA, 0.08, 1.0)
	var drop: float = open_v * Parts.mm(DIA_TRAVEL_MM) * s
	var t: float = (set_bar - SET_MIN_BAR) / (SET_MAX_BAR - SET_MIN_BAR)
	var screw_y: float = float(screw.get_meta("y0", screw.position.y)) - t * Parts.mm(SCREW_TRAVEL_MM) * s
	var dia_y0: float = float(dia.get_meta("y0", dia.position.y))
	# Ход вверх ограничен длиной пружины — иначе витки сойдутся.
	var span_free: float = (screw_y - float(d["screw_seat_h"]) * 0.5) \
			- (dia_y0 + float(d["dia_h"]) * 0.5 + float(d["plate_h"])) - Parts.mm(SPRING_MIN_MM) * s
	var lift: float = minf(relief_v * Parts.mm(RELIEF_TRAVEL_MM) * s, maxf(span_free, 0.0))
	var dia_y: float = dia_y0 - drop + lift
	dia.position.y = dia_y
	stem_n.position.y = float(stem_n.get_meta("y0", stem_n.position.y)) - drop + lift
	# Головка клапана — только вниз вместе со штоком; при сбросе остаётся на седле.
	head_n.position.y = float(head_n.get_meta("y0", head_n.position.y)) - drop
	# Тарелка сброса — только вверх вместе со штоком.
	poppet_n.position.y = float(poppet_n.get_meta("y0", poppet_n.position.y)) + lift
	screw.position.y = screw_y
	_refresh_spring(
		spring,
		dia_y + float(d["dia_h"]) * 0.5 + float(d["plate_h"]),
		screw_y - float(d["screw_seat_h"]) * 0.5,
		d
	)
