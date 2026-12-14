class_name IsoFrl
extends RefCounted
## 3D блок подготовки воздуха (FRL) по референсу Festo MSB4-FRC (чёрный корпус):
## модули одного профиля в ряд — отсечной клапан (у входа, порт 1), фильтр-регулятор
## и лубрикатор; стык — через соединительные плиты того же профиля, торцы — плиты с портами.
## Состав — галочки окна свойств (frl_has_shutoff / frl_has_filter / frl_has_lubricator):
## снятый модуль не строится, блок сжимается по длине, порты подтягиваются к торцам.
## Каждый модуль — один меш (скруглённый профиль с фасками), без совпадающих граней.
## Корпус 40,2 × 42 × 58,4 мм, ось портов на 27 мм ниже верха; колбы Ø 36 в кожухах
## с прорезями стоят под корпусами на осях модулей; у фильтра снизу слив конденсата.
## Редуктор: чёрная рифлёная ручка уставки на красном кольце фиксации.
## Манометр Ø 30 на передней грани (+Z — сторона камеры 3D-вида), центр на оси портов.
## Лубрикатор: прозрачный купол-капельница сверху (внутри янтарное масло) и пробка заливки.
## Отсечной клапан: красный рычаг над корпусом — открыт вдоль потока, закрыт поперёк.
## Сброс: бобышка на задней грани фильтра-регулятора, ниже оси портов.
## Кронштейн: пластина на 23 мм позади задней грани, две полки к корпусу.
## Размеры и состав узлов — docs/qa/reviews/frl-3d-spec.md; геометрия — в iso_frl_parts.gd.
##
## Механика регулятора и его ручка переиспользованы из iso_regulator.gd: секция смещена
## по Y, поэтому ручка уставки работает через IsoRegulator.apply_knob (см. apply_knob ниже).
## Тракт воздуха (полный состав): вход → шар клапана → колба фильтра с картриджем → седло
## и мембрана → отвод к манометру → колба лубрикатора → выход; канал сброса на заднюю грань.
## Без клапана вход идёт прямо под седло; без влагоотделителя нет колбы и картриджа;
## без лубрикатора выход возвращается на ось портов внутри модуля регулятора.
## Рентген: корпуса модулей, кожухи и стекло — window; уровни, шар и шток клапана —
## internal; ручки управления (ручка уставки, рычаг клапана, пробка) — control;
## плиты, штуцеры, манометр, кронштейн — shell.
const Parts = preload("res://scripts/view3d/pneumo_parts.gd")
const TubeFit = preload("res://scripts/domain/tube_fitting_catalog.gd")
const IsoReg = preload("res://scripts/view3d/iso_regulator.gd")
const FrlParts = preload("res://scripts/view3d/iso_frl_parts.gd")
const AccLib = preload("res://scripts/domain/accessory_library.gd")


static func build(parent: Node3D, el) -> Dictionary:
	var info := {"ports": {}, "dirs": {}}
	var od: float = TubeFit.port_tube_od(el, "")
	if od < 1.0:
		od = 8.0
	var thread: String = str(el.port_name) if str(el.port_name) != "" else TubeFit.thread_for_tube_od(od)
	var body_s: float = TubeFit.armature_body_scale(od)
	# Состав блока: отсечной клапан, влагоотделитель, лубрикатор (окно свойств элемента).
	var has_shut: bool = AccLib.frl_has_shutoff(el)
	var has_filt: bool = AccLib.frl_has_filter(el)
	var has_lub: bool = AccLib.frl_has_lubricator(el)
	var d: Dictionary = FrlParts.dims(body_s, has_shut, has_filt, has_lub)
	var metal: StandardMaterial3D = Parts.steel()
	FrlParts.build_bodies(parent, d)
	# Порты — на торцевых плитах, общие цанговые торцы (как у редуктора). Штуцер выступает
	# на 9,7 мм × body_s от торца плиты (при Ø6 — 10,9 мм): длина постоянна, порты идут
	# за длиной блока — при полном составе ±70 мм.
	var port_y: float = float(d["port_y"])
	var hl: float = float(d["half_len"])
	var tip: float = hl + Parts.mm(9.7) * body_s
	var fit_scale: float = (tip + Parts.mm(1.2) * body_s - hl) / Parts.mm(12.0)
	var end_l: Vector3 = FrlParts.build_port_end(parent, d, -hl, -1.0, fit_scale)
	var end_r: Vector3 = FrlParts.build_port_end(parent, d, hl, 1.0, fit_scale)
	info["ports"]["1"] = end_l + Vector3(Parts.mm(1.2) * body_s, 0.0, 0.0)
	info["ports"]["2"] = end_r - Vector3(Parts.mm(1.2) * body_s, 0.0, 0.0)
	info["dirs"]["1"] = Vector3.LEFT
	info["dirs"]["2"] = Vector3.RIGHT
	# Секция регулятора, колбы, верх лубрикатора, манометр, клапан, кронштейн.
	FrlParts.build_regulator_section(parent, d, metal)
	if has_filt:
		FrlParts.build_bowl(parent, d, float(d["filter_bowl_x"]), false)
	if has_lub:
		FrlParts.build_bowl(parent, d, float(d["lub_bowl_x"]), true)
		FrlParts.build_lubricator_top(parent, d)
	FrlParts.build_gauge(parent, d)
	if has_shut:
		FrlParts.build_shutoff(parent, d)
	FrlParts.build_bracket(parent, d)
	# Тракт воздуха и внутренние узлы (рентген): каналы, картридж, капельная трубка, канал сброса.
	FrlParts.build_air_path(parent, d, tip)
	apply_knob(parent, el)
	if has_shut:
		apply_shutoff(parent, el)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = str(el.tag)
	tag.font_size = 18
	tag.pixel_size = 0.00028
	tag.modulate = Color(0.15, 0.17, 0.2)
	tag.position = Vector3(float(d["reg_x"]), float(d["knob_top"]) + Parts.mm(10.0) * body_s, 0.0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visible = false
	parent.add_child(tag)
	parent.set_meta("body_s", body_s)
	# Сброс: из бобышки на задней грани фильтра-редуктора, назад (−Z).
	var relief_z: float = -float(d["body_d"]) * 0.5 - float(d["relief_h"])
	parent.set_meta("relief_local", Vector3(float(d["reg_x"]), float(d["relief_y"]), relief_z - Parts.mm(1.0) * body_s))
	parent.set_meta("relief_dir", Vector3(0.0, 0.0, -1.0))
	var z0: float = float(d["bracket_z"]) - float(d["bracket_t"]) * 0.5 - Parts.mm(2.0) * body_s
	var z1: float = float(d["body_d"]) * 0.5 + Parts.mm(17.0) * body_s
	# Низ габарита: дно колб со сливом; без колб — низ кронштейна.
	var y_low: float = float(d["drain_y"]) if (has_filt or has_lub) else float(d["bracket_y0"])
	parent.set_meta("seat_aabb", AABB(
		Vector3(end_l.x, y_low - Parts.mm(2.0) * body_s, z0),
		Vector3(end_r.x - end_l.x, float(d["knob_top"]) - y_low + Parts.mm(12.0) * body_s, z1 - z0)
	))
	return info
## Ручка уставки FRL: та же логика редуктора, но на узле секции.
static func apply_knob(root: Node3D, el) -> void:
	if root == null or el == null:
		return
	var sec: Node3D = root.get_node_or_null("RegSection") as Node3D
	if sec == null:
		return
	if not ("set_pressure_bar" in el):
		return
	IsoReg.apply_knob(sec, el)


## Клик/зацеп по ручке уставки FRL: та же проверка, что у редуктора, но по размерам
## ручки блока (она крупнее редукторной).
static func pick_knob(root: Node3D, origin: Vector3, dir: Vector3) -> bool:
	if root == null:
		return false
	var knob: Node3D = root.get_node_or_null("RegSection/RegulatorKnob") as Node3D
	if knob == null:
		return false
	var d: Dictionary = FrlParts.dims(float(root.get_meta("body_s", 1.0)))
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
## Стрелка манометра по давлению на выходе: 0 бар — начало шкалы, 16 бар — конец.
static func apply_gauge(root: Node3D, p2_bar: float) -> void:
	if root == null:
		return
	var needle: Node3D = root.get_node_or_null("GaugeNeedle") as Node3D
	if needle == null:
		return
	needle.rotation_degrees = Vector3(0.0, 0.0, FrlParts.gauge_angle_deg(p2_bar))
## Поза отсечного клапана: ручка и шар поворачиваются на 90° между закрытым и открытым.
## valve_pos: 0 — закрыт, 1 — открыт; opening — текущая поза анимации (нет поля — берём valve_pos).
static func apply_shutoff(root: Node3D, el) -> void:
	if root == null or el == null:
		return
	var pos: int = 0
	if "valve_pos" in el:
		pos = clampi(int(el.valve_pos), 0, 1)
	var open: float = float(pos)
	if "opening" in el:
		open = clampf(float(el.opening), 0.0, 1.0)
	var deg: float = (1.0 - open) * 90.0
	var handle: Node3D = root.get_node_or_null("ShutoffHandle") as Node3D
	if handle != null:
		handle.rotation_degrees = Vector3(0.0, deg, 0.0)
	var ball: Node3D = root.get_node_or_null("ShutoffBall") as Node3D
	if ball != null:
		ball.rotation_degrees = Vector3(0.0, deg, 0.0)


## Клик/зацеп по рычажной ручке отсечного клапана: луч должен пройти рядом
## с рычагом (или попасть в шарнир ручки).
static func pick_shutoff(root: Node3D, origin: Vector3, dir: Vector3) -> bool:
	if root == null:
		return false
	var handle: Node3D = root.get_node_or_null("ShutoffHandle") as Node3D
	if handle == null:
		return false
	var dir_n: Vector3 = dir.normalized()
	if dir_n.length_squared() < 0.5:
		return false
	var pivot: Vector3 = handle.global_position
	var arm_len: float = float(handle.get_meta("arm_len", Parts.mm(7.0)))
	var arm_r: float = float(handle.get_meta("arm_r", Parts.mm(5.0)))
	# Рычаг — отрезок от шарнира к хвату; ищем ближайшую точку луча к рычагу.
	var basis: Basis = handle.global_transform.basis
	var best: float = 1.0e9
	for i in range(1, 9):
		var f: float = float(i) / 8.0
		var p: Vector3 = pivot + basis * Vector3(-arm_len * f, 0.0, 0.0)
		var t: float = (p - origin).dot(dir_n)
		if t < 0.0:
			continue
		var dist: float = (origin + dir_n * t).distance_to(p)
		best = minf(best, dist)
	if best <= arm_r:
		return true
	# Запасной вариант — попадание по шарниру ручки (ось вращения).
	var radius: float = float(handle.get_meta("pick_r", Parts.mm(6.0)))
	var w: Vector3 = origin - pivot
	var b: float = dir_n.dot(w)
	var c: float = w.dot(w) - radius * radius
	var disc: float = b * b - c
	if disc < 0.0:
		return false
	var t2: float = -b - sqrt(disc)
	if t2 < 0.0:
		t2 = -b + sqrt(disc)
	return t2 >= 0.0 and t2 < 2.5
