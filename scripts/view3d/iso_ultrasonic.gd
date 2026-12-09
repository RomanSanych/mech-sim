class_name IsoUltrasonic
extends RefCounted
## 3D ультразвуковой аналоговый датчик: корпус, мембрана, дисплей мм/SET, кабель, LED, конус зоны.


const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const SensorDetect = preload("res://scripts/domain/sensor_detection.gd")
const DispFont = preload("res://scripts/domain/sensor_display_font.gd")
const SensorParts = preload("res://scripts/view3d/iso_sensor_parts.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od_mm: float = maxf(float(el.body_od_mm), 18.0)
	var len_mm: float = maxf(float(el.stroke_mm), 60.0)
	var body_l: float = Parts.mm(len_mm)
	var body_w: float = Parts.mm(maxf(od_mm * 1.15, 28.0))
	var body_h: float = Parts.mm(maxf(od_mm * 1.05, 26.0))
	var plastic := Parts.mat("us_body", Color(0.16, 0.18, 0.22), 0.08, 0.62)
	var accent := Parts.mat("us_accent", Color(0.88, 0.72, 0.12), 0.05, 0.5)
	var face_mat := Parts.mat("us_face", Color(0.12, 0.12, 0.14), 0.15, 0.7)
	var membrane := Parts.mat("us_mem", Color(0.55, 0.56, 0.58), 0.35, 0.55)
	var panel := Parts.mat("us_panel", Color(0.06, 0.07, 0.09), 0.05, 0.75)
	var btn := Parts.mat("us_btn", Color(0.22, 0.24, 0.28), 0.1, 0.55)

	Parts.box(parent, Vector3(body_l, body_h, body_w), Vector3.ZERO, plastic, "shell")
	# Жёлтая маркировка «акустический» торец (+X).
	Parts.box(
		parent,
		Vector3(Parts.mm(2.4), body_h * 0.72, body_w * 0.72),
		Vector3(body_l * 0.5 - Parts.mm(1.0), 0.0, 0.0),
		accent,
		"shell"
	)
	Parts.box(
		parent,
		Vector3(Parts.mm(1.6), body_h * 0.55, body_w * 0.55),
		Vector3(body_l * 0.5 + Parts.mm(0.4), 0.0, 0.0),
		face_mat,
		"shell"
	)
	# Мембрана / излучатель.
	Parts.cyl(
		parent,
		Parts.mm(maxf(od_mm * 0.28, 6.0)),
		Parts.mm(2.0),
		Vector3(body_l * 0.5 + Parts.mm(1.6), 0.0, 0.0),
		"x",
		membrane,
		16,
		"shell"
	)
	parent.set_meta("detect_material", "plastic")
	parent.set_meta("sense_face_local", Vector3(body_l * 0.5 + Parts.mm(2.0), 0.0, 0.0))

	# Панель: PV (дистанция) + SET (уставка switching distance) + кнопки.
	var pan_y: float = body_h * 0.5 + Parts.mm(0.5)
	Parts.box(
		parent,
		Vector3(body_l * 0.72, Parts.mm(1.0), body_w * 0.78),
		Vector3(0.0, pan_y, 0.0),
		panel,
		"control"
	)
	_add_digit_display(parent, "DispDist", Vector3(-Parts.mm(9.0), pan_y + Parts.mm(1.0), 0.0), Color(0.2, 0.95, 0.45))
	_add_digit_display(parent, "DispSET", Vector3(Parts.mm(9.0), pan_y + Parts.mm(1.0), 0.0), Color(1.0, 0.55, 0.12))
	var by: float = pan_y + Parts.mm(0.35)
	var bz: float = body_w * 0.28
	_add_panel_button(parent, "BtnSet", Vector3(-Parts.mm(12.0), by, bz), btn, Parts.mm(1.8))
	_add_panel_button(parent, "BtnPlus", Vector3(Parts.mm(4.0), by, bz), btn, Parts.mm(2.4))
	_add_panel_button(parent, "BtnMinus", Vector3(Parts.mm(13.0), by, bz), btn, Parts.mm(2.4))

	# Кабель сзади (−X).
	var cable_r: float = Parts.mm(2.6)
	var cable_stub_l: float = Parts.mm(12.0)
	var x_rear0: float = -body_l * 0.5
	SensorParts.add_cable_tail(parent, info, x_rear0, cable_r, cable_stub_l, "us_cable", ["+", "OUT", "0"])

	SensorParts.add_led(parent, Vector3(x_rear0 + Parts.mm(8.0), body_h * 0.42, body_w * 0.42), Parts.mm(1.7))

	SensorParts.build_zone_mesh(parent, el, SensorParts.ZoneShape.CONE, 0.003, 20, 0.04, 0.5)

	SensorParts.add_tag(parent, el, Vector3(0.0, body_h * 0.5 + Parts.mm(16.0), 0.0))

	parent.set_meta("sensor_ultrasonic", true)
	parent.set_meta("seat_aabb", AABB(
		Vector3(-body_l * 0.5 - Parts.mm(18.0), -body_h * 0.5 - Parts.mm(4.0), -body_w * 0.5 - Parts.mm(4.0)),
		Vector3(body_l + Parts.mm(36.0), body_h + Parts.mm(20.0), body_w + Parts.mm(8.0))
	))
	apply_led(parent, el)
	apply_zone_viz(parent, el, false)
	apply_display(parent, el, null)
	return info


static func _add_digit_display(parent: Node3D, name: String, center: Vector3, col: Color) -> void:
	var root := Node3D.new()
	root.name = name
	root.position = center
	parent.add_child(root)
	var frame := Parts.mat("us_disp_fr", Color(0.04, 0.05, 0.06), 0.05, 0.85)
	Parts.box(root, Vector3(Parts.mm(15.0), Parts.mm(0.7), Parts.mm(8.0)), Vector3.ZERO, frame, "control")
	var lab := Label3D.new()
	lab.name = "Text"
	lab.text = "----"
	lab.font = DispFont.get_font()
	lab.font_size = 24
	lab.pixel_size = 0.0002
	lab.modulate = col
	lab.position = Vector3(0.0, Parts.mm(0.9), 0.0)
	lab.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lab.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lab.set_meta("xray_role", "control")
	root.add_child(lab)


static func _add_panel_button(parent: Node3D, name: String, center: Vector3, mat: Material, radius: float) -> void:
	var n := Node3D.new()
	n.name = name
	n.position = center
	n.set_meta("amp_button", true)
	parent.add_child(n)
	Parts.cyl(n, radius, Parts.mm(1.8), Vector3.ZERO, "y", mat, 10, "control")


static func nudge_setpoint(el, delta_mm: int) -> void:
	if el == null or delta_mm == 0:
		return
	var cur: float = SensorDetect.ultrasonic_setpoint_mm(el)
	SensorDetect.set_ultrasonic_setpoint_mm(el, cur + float(delta_mm))


static func teach_setpoint(el, circuit) -> void:
	if el == null:
		return
	var dist_mm: float = -1.0
	if circuit != null:
		dist_mm = SensorDetect.ultrasonic_distance_mm(circuit, el)
	if dist_mm < 0.0:
		return
	SensorDetect.set_ultrasonic_setpoint_mm(el, dist_mm)


static func apply_display(root: Node3D, el, circuit = null) -> void:
	if root == null or el == null:
		return
	var set_mm: float = SensorDetect.ultrasonic_setpoint_mm(el)
	var disp_set: Node3D = root.get_node_or_null("DispSET") as Node3D
	if disp_set != null:
		var tset: Label3D = disp_set.get_node_or_null("Text") as Label3D
		if tset != null:
			tset.text = "%4.0f" % set_mm
			tset.modulate = Color(1.0, 0.55, 0.12)
	var disp: Node3D = root.get_node_or_null("DispDist") as Node3D
	if disp == null:
		return
	var lab: Label3D = disp.get_node_or_null("Text") as Label3D
	if lab == null:
		return
	if not bool(el.sensor_powered) and bool(el.sensor_active):
		lab.text = "----"
		lab.modulate = Color(0.45, 0.45, 0.48)
		return
	var dist_mm: float = -1.0
	if circuit != null:
		dist_mm = SensorDetect.ultrasonic_distance_mm(circuit, el)
	elif bool(el.sensor_target):
		dist_mm = set_mm
	if dist_mm < 0.0:
		lab.text = "----"
		lab.modulate = Color(0.55, 0.35, 0.15)
	else:
		lab.text = "%4.0f" % dist_mm
		lab.modulate = Color(0.2, 0.95, 0.45)


static func apply_led(root: Node3D, el) -> void:
	SensorParts.apply_led(root, el)


static func apply_zone_viz(root: Node3D, el, on: bool) -> void:
	SensorParts.apply_zone_viz(root, el, on, SensorParts.ZoneShape.CONE, 0.003)
