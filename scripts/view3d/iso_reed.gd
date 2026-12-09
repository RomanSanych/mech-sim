class_name IsoReed
extends RefCounted
## 3D геркон (Т-паз / хомут на гильзу ПЦ): корпус, кабель, LED, сфера SenseZone.


const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const SensorParts = preload("res://scripts/view3d/iso_sensor_parts.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od_mm: float = maxf(float(el.body_od_mm), 6.0)
	var len_mm: float = maxf(float(el.stroke_mm), 28.0)
	var r: float = Parts.mm(od_mm * 0.5)
	var body_l: float = Parts.mm(len_mm)
	var body := Parts.mat("reed_body", Color(0.12, 0.14, 0.18), 0.08, 0.62)
	var accent := Parts.mat("reed_accent", Color(0.18, 0.55, 0.42), 0.12, 0.5)
	var clamp_m := Parts.mat("reed_clamp", Color(0.72, 0.74, 0.76), 0.85, 0.3)
	var cable_mat: Material = Parts.mat("reed_cable", Color(0.08, 0.08, 0.1), 0.02, 0.7)

	# Узкий брусок вдоль оси гильзы (локаль X); «вход» в Т-паз снизу.
	var half_l: float = body_l * 0.5
	Parts.box(parent, Vector3(body_l, r * 1.55, r * 1.35), Vector3.ZERO, body, "shell")
	Parts.box(parent, Vector3(body_l * 0.55, r * 0.35, r * 1.5), Vector3(0.0, -r * 0.95, 0.0), accent, "shell")
	# Хомут / губки крепления к профилю.
	Parts.box(parent, Vector3(Parts.mm(6.0), r * 0.9, r * 2.4), Vector3(-half_l * 0.35, -r * 0.2, 0.0), clamp_m, "shell")
	Parts.box(parent, Vector3(Parts.mm(6.0), r * 0.9, r * 2.4), Vector3(half_l * 0.35, -r * 0.2, 0.0), clamp_m, "shell")

	parent.set_meta("detect_material", "plastic")
	parent.set_meta("sense_face_local", Vector3.ZERO)

	# Кабель с торца (−X), как у индуктивного.
	var cable_r: float = Parts.mm(2.2)
	var cable_stub_l: float = Parts.mm(12.0)
	# Сухой контакт: 2 жилы (OUT / 0), без Uпит головки.
	var x_rear0: float = -half_l
	SensorParts.add_cable_tail(parent, info, x_rear0, cable_r, cable_stub_l, "reed_cable", ["OUT", "0"])

	SensorParts.add_led(parent, Vector3(half_l * 0.15, r * 0.95, 0.0), Parts.mm(1.4))

	SensorParts.build_zone_mesh(parent, el, SensorParts.ZoneShape.SPHERE, 0.0, 20, 0.018, 0.004, 12)

	SensorParts.add_tag(parent, el, Vector3(0.0, r + Parts.mm(10.0), 0.0))

	parent.set_meta("sensor_reed", true)
	parent.set_meta("seat_aabb", AABB(
		Vector3(x_rear0 - Parts.mm(14.0), -r * 2.2, -r * 2.0),
		Vector3(body_l + Parts.mm(26.0), r * 4.0, r * 4.0)
	))
	apply_led(parent, el)
	apply_zone_viz(parent, el, false)
	return info


static func apply_led(root: Node3D, el) -> void:
	SensorParts.apply_led(root, el)


static func apply_zone_viz(root: Node3D, el, on: bool) -> void:
	SensorParts.apply_zone_viz(root, el, on, SensorParts.ZoneShape.SPHERE)
