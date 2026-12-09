class_name IsoOpticalCompact
extends RefCounted
## Компактный оптический датчик (M12/M18): синий резьбовой корпус, две линзы, винт уставки.
## Только диффуз/рефлектор — без оптоволокна и без барьера.


const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const SensorParts = preload("res://scripts/view3d/iso_sensor_parts.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od_mm: float = maxf(float(el.body_od_mm), 12.0)
	var len_mm: float = maxf(float(el.stroke_mm), 50.0)
	var r: float = Parts.mm(od_mm * 0.5)
	var body_l: float = Parts.mm(len_mm)
	# Синий корпус как у Meandr / типового M18.
	var body_mat := Parts.mat("oc_body", Color(0.12, 0.38, 0.82), 0.12, 0.55)
	var tip_mat := Parts.mat("oc_tip", Color(0.08, 0.08, 0.1), 0.05, 0.7)
	var nut_mat := Parts.mat("oc_nut", Color(0.08, 0.08, 0.1), 0.15, 0.65)
	var sleeve := Parts.mat("oc_sleeve", Color(0.72, 0.74, 0.76), 0.7, 0.35)
	var lens_tx := Parts.mat("oc_tx", Color(0.95, 0.55, 0.95), 0.05, 0.25)
	var lens_rx := Parts.mat("oc_rx", Color(0.75, 0.55, 0.95), 0.05, 0.25)

	var rear_l: float = Parts.mm(10.0)
	var x_rear0: float = -body_l * 0.5
	var x_join: float = x_rear0 + rear_l
	var tip_h: float = Parts.mm(3.8)
	var x_tip: float = body_l * 0.5
	var blue_l: float = maxf(x_tip - tip_h * 0.5 - x_join, Parts.mm(22.0))
	var blue_c: float = x_join + blue_l * 0.5

	# Хвост / маркировка + синяя резьба.
	Parts.cyl(parent, r * 1.02, rear_l, Vector3(x_rear0 + rear_l * 0.5, 0.0, 0.0), "x", sleeve, 18, "shell")
	Parts.cyl(parent, r * 0.99, blue_l + Parts.mm(0.8), Vector3(blue_c - Parts.mm(0.4), 0.0, 0.0), "x", body_mat, 26, "shell")
	var n_rings: int = clampi(int(od_mm * 0.5), 5, 12)
	for i in n_rings:
		var t: float = float(i) / float(maxi(n_rings - 1, 1))
		var x: float = x_join + Parts.mm(2.0) + t * (blue_l - Parts.mm(6.0))
		Parts.cyl(parent, r * 1.03, Parts.mm(0.5), Vector3(x, 0.0, 0.0), "x", body_mat, 18, "shell")

	# Чёрная крышка с двумя утопленными «глазами».
	Parts.cyl(parent, r * 1.02, tip_h, Vector3(x_tip - tip_h * 0.35, 0.0, 0.0), "x", tip_mat, 22, "shell")
	var eye_r: float = r * 0.28
	var eye_off: float = r * 0.32
	var eye_x: float = x_tip - Parts.mm(2.6)
	Parts.cyl(parent, eye_r, Parts.mm(1.5), Vector3(eye_x, eye_off, 0.0), "x", lens_tx, 12, "shell")
	Parts.cyl(parent, eye_r, Parts.mm(1.5), Vector3(eye_x, -eye_off, 0.0), "x", lens_rx, 12, "shell")
	parent.set_meta("detect_material", "plastic")
	parent.set_meta("sense_face_local", Vector3(x_tip, 0.0, 0.0))

	SensorParts.add_hex_nut(parent, Vector3(x_join + blue_l * 0.28, 0.0, 0.0), r * 1.32, Parts.mm(3.2), nut_mat)
	SensorParts.add_hex_nut(parent, Vector3(x_join + blue_l * 0.55, 0.0, 0.0), r * 1.32, Parts.mm(3.2), nut_mat)

	# Кабель + винт уставки на заднем торце.
	var cable_r: float = Parts.mm(2.4)
	var cable_stub_l: float = Parts.mm(10.0)
	SensorParts.add_cable_tail(parent, info, x_rear0, cable_r, cable_stub_l, "oc_cable", ["+", "OUT", "0"])

	SensorParts.add_threshold_screw(parent, Vector3(x_rear0 - Parts.mm(1.2), r * 0.45, 0.0), el, "oc_thr")

	SensorParts.add_led(parent, Vector3(x_rear0 + rear_l * 0.55, r * 0.85, 0.0), Parts.mm(1.5))

	SensorParts.build_zone_mesh(parent, el, SensorParts.ZoneShape.CONE, 0.002, 18, 0.02, 0.1)

	SensorParts.add_tag(parent, el, Vector3(0.0, r + Parts.mm(12.0), 0.0))

	parent.set_meta("sensor_optical", true)
	parent.set_meta("sensor_optical_compact", true)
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
	SensorParts.apply_zone_viz(root, el, on, SensorParts.ZoneShape.CONE, 0.002)


static func apply_threshold_screw(root: Node3D, el) -> void:
	SensorParts.apply_threshold_screw(root, el)
