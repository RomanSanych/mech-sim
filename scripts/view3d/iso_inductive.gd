class_name IsoInductive
extends RefCounted
## 3D индуктивный БВ: резьбовой цилиндр, синий торец (non-flush), гайки, кабель, LED.


const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const SensorParts = preload("res://scripts/view3d/iso_sensor_parts.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od_mm: float = maxf(float(el.body_od_mm), 8.0)
	var len_mm: float = maxf(float(el.stroke_mm), 40.0)
	var r: float = Parts.mm(od_mm * 0.5)
	var body_l: float = Parts.mm(len_mm)
	var metal := Parts.mat("ind_body", Color(0.78, 0.80, 0.82), 0.88, 0.28)
	var tip_col := Color(0.25, 0.62, 0.92)
	var tip_mat := Parts.mat("ind_tip", tip_col, 0.05, 0.55)
	var plastic := Parts.mat("ind_rear", Color(0.12, 0.14, 0.18), 0.05, 0.65)
	var nut_mat := Parts.mat("ind_nut", Color(0.7, 0.72, 0.74), 0.75, 0.35)

	# Непрерывный корпус: пластиковый хвост стыкуется с металлом без зазора.
	var rear_l: float = Parts.mm(11.0)
	var x_rear0: float = -body_l * 0.5
	var x_join: float = x_rear0 + rear_l # стык пластик→металл
	var tip_h: float = Parts.mm(3.2)
	var x_tip: float = body_l * 0.5
	var metal_l: float = maxf(x_tip - tip_h * 0.5 - x_join, Parts.mm(20.0))
	var metal_c: float = x_join + metal_l * 0.5

	Parts.cyl(parent, r * 1.04, rear_l, Vector3(x_rear0 + rear_l * 0.5, 0.0, 0.0), "x", plastic, 20, "shell")
	# Небольшой нахлёст металла на пластик (1 мм) — без щели.
	Parts.cyl(parent, r * 0.99, metal_l + Parts.mm(1.0), Vector3(metal_c - Parts.mm(0.5), 0.0, 0.0), "x", metal, 28, "shell")

	var n_rings: int = clampi(int(od_mm * 0.55), 6, 14)
	for i in n_rings:
		var t: float = float(i) / float(maxi(n_rings - 1, 1))
		var x: float = x_join + Parts.mm(2.0) + t * (metal_l - Parts.mm(6.0))
		Parts.cyl(parent, r * 1.03, Parts.mm(0.55), Vector3(x, 0.0, 0.0), "x", metal, 20, "shell")

	Parts.cyl(parent, r * 1.02, tip_h, Vector3(x_tip - tip_h * 0.35, 0.0, 0.0), "x", tip_mat, 24, "shell")
	parent.set_meta("detect_material", "plastic")
	parent.set_meta("sense_face_local", Vector3(x_tip, 0.0, 0.0))

	SensorParts.add_hex_nut(parent, Vector3(x_join + metal_l * 0.28, 0.0, 0.0), r * 1.35, Parts.mm(3.5), nut_mat)
	SensorParts.add_hex_nut(parent, Vector3(x_join + metal_l * 0.55, 0.0, 0.0), r * 1.35, Parts.mm(3.5), nut_mat)

	# Кабельный вывод — оболочка со сплошным торцом (без «дыры» в конце цилиндра).
	var cable_r: float = Parts.mm(2.6)
	var cable_stub_l: float = Parts.mm(10.0)
	SensorParts.add_cable_tail(parent, info, x_rear0, cable_r, cable_stub_l, "ind_cable", ["+", "OUT", "0"])

	# Винт уставки на заднем торце (рядом с выходом кабеля, наружу по −X).
	SensorParts.add_threshold_screw(parent, Vector3(x_rear0 - Parts.mm(1.2), r * 0.45, 0.0), el, "ind_thr")

	SensorParts.add_led(parent, Vector3(x_rear0 + rear_l * 0.55, r * 0.9, 0.0), Parts.mm(1.6))

	SensorParts.build_zone_mesh(parent, el, SensorParts.ZoneShape.CYL, 0.0, 20, 0.01, 0.004)

	SensorParts.add_tag(parent, el, Vector3(0.0, r + Parts.mm(12.0), 0.0))

	parent.set_meta("sensor_inductive", true)
	parent.set_meta("seat_aabb", AABB(
		Vector3(x_rear0 - Parts.mm(16.0), -r * 1.5, -r * 1.5),
		Vector3(body_l + Parts.mm(28.0), r * 3.0, r * 3.0)
	))
	apply_led(parent, el)
	apply_zone_viz(parent, el, false)
	apply_threshold_screw(parent, el)
	return info


static func apply_led(root: Node3D, el) -> void:
	SensorParts.apply_led(root, el)


static func apply_zone_viz(root: Node3D, el, on: bool) -> void:
	SensorParts.apply_zone_viz(root, el, on, SensorParts.ZoneShape.CYL)


static func apply_threshold_screw(root: Node3D, el) -> void:
	SensorParts.apply_threshold_screw(root, el)
