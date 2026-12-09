extends RefCounted
## Общий слой 3D-датчиков: LED, кабельный хвост, тег, винт уставки, гайка, зона детекта.
## Вынесено из iso_inductive / iso_capacitive / iso_reed / iso_optical_compact /
## iso_ultrasonic / iso_optical — раньше эти блоки были раскопированы побайтово.
## Контракт не меняется: имена узлов (SensorLed, SenseZone, ThresholdScrew, Tag),
## meta-ключи (detect_material, sense_face_local, cable_exit_local, cable_exit_dir,
## field_viz, xray_role, threshold_screw) и геометрия остаются как были.


const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const SensorDetect = preload("res://scripts/domain/sensor_detection.gd")

## Форма зоны детекта.
enum ZoneShape {
	CYL,    ## цилиндр: оба радиуса равны (индуктивный, ёмкостный)
	CONE,   ## усечённый конус: узкий у лица, широкий на конце (оптика compact, УЗ)
	SPHERE, ## сфера (геркон)
}


## LED-индикатор состояния: сфера + emissive-материал. Узел называется SensorLed.
## radius_m — радиус сферы в метрах (высота = 2 * радиус).
static func add_led(parent: Node3D, pos: Vector3, radius_m: float) -> void:
	var led := MeshInstance3D.new()
	led.name = "SensorLed"
	var sph := SphereMesh.new()
	sph.radius = radius_m
	sph.height = radius_m * 2.0
	led.mesh = sph
	led.position = pos
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.35, 0.08, 0.08)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.15, 0.02, 0.02)
	led_mat.emission_energy_multiplier = 0.2
	led.material_override = led_mat
	led.set_meta("xray_role", "control")
	parent.add_child(led)


## Подсветка LED по состоянию элемента (lit / pressed).
static func apply_led(root: Node3D, el) -> void:
	if root == null:
		return
	var led: MeshInstance3D = root.get_node_or_null("SensorLed") as MeshInstance3D
	if led == null:
		return
	var mat: StandardMaterial3D = led.material_override as StandardMaterial3D
	if mat == null:
		return
	var on: bool = bool(el.lit) or bool(el.pressed)
	if on:
		mat.albedo_color = Color(1.0, 0.15, 0.08)
		mat.emission = Color(1.0, 0.25, 0.05)
		mat.emission_energy_multiplier = 3.5
	else:
		mat.albedo_color = Color(0.35, 0.08, 0.08)
		mat.emission = Color(0.12, 0.02, 0.02)
		mat.emission_energy_multiplier = 0.15


## Кабельный «хвост» с торца −X: оболочка + торцевая шайба, meta выхода оболочки
## и логические порты (все в одной точке выхода, направление LEFT).
## Возвращает точку выхода оболочки.
static func add_cable_tail(
	parent: Node3D,
	info: Dictionary,
	x_rear0: float,
	cable_r: float,
	stub_l: float,
	mat_key: String,
	port_names: Array
) -> Vector3:
	var cable_mat: Material = Parts.mat(mat_key, Color(0.08, 0.08, 0.1), 0.02, 0.7)
	var cable_c: float = x_rear0 - stub_l * 0.45
	Parts.cyl(parent, cable_r, stub_l, Vector3(cable_c, 0.0, 0.0), "x", cable_mat, 12, "shell")
	# Явная торцевая шайба на свободном конце (CylinderMesh иногда читается пустым с торца).
	var cable_tip := Vector3(x_rear0 - stub_l * 0.95, 0.0, 0.0)
	Parts.cyl(parent, cable_r * 1.02, Parts.mm(1.2), cable_tip + Vector3(Parts.mm(0.4), 0.0, 0.0), "x", cable_mat, 14, "shell")
	parent.set_meta("cable_exit_local", cable_tip)
	parent.set_meta("cable_exit_dir", Vector3.LEFT)
	for pname in port_names:
		var key: String = str(pname)
		info["ports"][key] = cable_tip
		info["dirs"][key] = Vector3.LEFT
	return cable_tip


## Табличка-тег над корпусом (скрыта по умолчанию, билборд).
static func add_tag(parent: Node3D, el, pos: Vector3) -> void:
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = str(el.tag)
	tag.font_size = 16
	tag.pixel_size = 0.00028
	tag.modulate = Color(0.15, 0.17, 0.2)
	tag.position = pos
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visible = false
	parent.add_child(tag)


## Винт уставки на торце: вал вдоль X, шлиц на торце. Узел ThresholdScrew.
## mat_key — ключ материала корпуса винта (слот — mat_key + "_slot").
static func add_threshold_screw(parent: Node3D, center: Vector3, el, mat_key: String) -> void:
	var screw := Node3D.new()
	screw.name = "ThresholdScrew"
	screw.position = center
	parent.add_child(screw)
	var metal := Parts.mat(mat_key, Color(0.72, 0.74, 0.76), 0.9, 0.22)
	Parts.cyl(screw, Parts.mm(2.2), Parts.mm(4.0), Vector3.ZERO, "-x", metal, 8, "control")
	Parts.cyl(screw, Parts.mm(3.0), Parts.mm(1.3), Vector3(-Parts.mm(2.2), 0.0, 0.0), "-x", metal, 6, "control")
	# Шлиц на торце — видно вращение вокруг оси вала (X).
	Parts.box(
		screw,
		Vector3(Parts.mm(0.35), Parts.mm(2.4), Parts.mm(0.55)),
		Vector3(-Parts.mm(2.85), 0.0, 0.0),
		Parts.mat(mat_key + "_slot", Color(0.12, 0.12, 0.14), 0.15, 0.75),
		"control"
	)
	screw.set_meta("threshold_screw", true)
	apply_threshold_screw(parent, el)


## Поворот винта уставки: 0…100 % → 0…360° вокруг оси вала (X).
static func apply_threshold_screw(root: Node3D, el) -> void:
	if root == null or el == null:
		return
	var screw: Node3D = root.get_node_or_null("ThresholdScrew") as Node3D
	if screw == null:
		return
	screw.rotation_degrees = Vector3(clampf(float(el.threshold_pct), 0.0, 100.0) * 3.6, 0.0, 0.0)


## Шестигранная гайка на резьбовом корпусе (ось X).
static func add_hex_nut(parent: Node, center: Vector3, across_r: float, thick: float, mat: Material) -> void:
	Parts.cyl(parent, across_r, thick, center, "x", mat, 6, "shell")


## Меш зоны детекта (узел SenseZone, скрыт по умолчанию).
## bottom_r — радиус узкого торца для CONE (для CYL не используется).
## def_radius / def_length — значения по умолчанию, если zone_desc не отдала их.
static func build_zone_mesh(
	parent: Node3D,
	el,
	shape: int,
	bottom_r: float = 0.0,
	segments: int = 20,
	def_radius: float = 0.01,
	def_length: float = 0.004,
	rings: int = 12
) -> void:
	var z: Dictionary = SensorDetect.zone_desc(el)
	if z.is_empty():
		return
	var zone := MeshInstance3D.new()
	zone.name = "SenseZone"
	var rad: float = float(z.get("radius", def_radius))
	if shape == ZoneShape.SPHERE:
		var sph := SphereMesh.new()
		sph.radius = rad
		sph.height = rad * 2.0
		sph.radial_segments = segments
		sph.rings = rings
		zone.mesh = sph
	else:
		var cyl := CylinderMesh.new()
		cyl.top_radius = rad
		cyl.bottom_radius = rad if shape == ZoneShape.CYL else bottom_r
		cyl.height = maxf(float(z.get("length", def_length)), 0.001)
		cyl.radial_segments = segments
		zone.mesh = cyl
		zone.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	zone.position = z.get("origin", Vector3.ZERO) as Vector3
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = SensorDetect.zone_viz_color(el)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	zone.material_override = mat
	zone.visible = false
	# Не internal: рентген иначе форсит visible и «белит» корпус сферой зоны.
	zone.set_meta("field_viz", true)
	zone.set_meta("xray_role", "control")
	parent.add_child(zone)


## Показ / скрытие зоны детекта с подтягиванием размеров и цвета.
static func apply_zone_viz(root: Node3D, el, on: bool, shape: int, bottom_r: float = 0.0) -> void:
	if root == null:
		return
	var zone: MeshInstance3D = root.get_node_or_null("SenseZone") as MeshInstance3D
	if zone == null:
		return
	zone.set_meta("field_viz", true)
	zone.set_meta("xray_role", "control")
	zone.visible = bool(on)
	if not on:
		return
	var z: Dictionary = SensorDetect.zone_desc(el)
	if not z.is_empty():
		if shape == ZoneShape.SPHERE:
			var sph: SphereMesh = zone.mesh as SphereMesh
			if sph != null:
				var rad: float = float(z.get("radius", sph.radius))
				sph.radius = rad
				sph.height = rad * 2.0
				zone.position = z.get("origin", zone.position) as Vector3
		else:
			var cyl: CylinderMesh = zone.mesh as CylinderMesh
			if cyl != null:
				cyl.top_radius = float(z.get("radius", cyl.top_radius))
				if shape == ZoneShape.CYL:
					cyl.bottom_radius = float(z.get("radius", cyl.bottom_radius))
				else:
					cyl.bottom_radius = bottom_r
				cyl.height = maxf(float(z.get("length", cyl.height)), 0.001)
				zone.position = z.get("origin", zone.position) as Vector3
	var mat: StandardMaterial3D = zone.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = SensorDetect.zone_viz_color(el)