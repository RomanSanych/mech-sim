extends Node
## Одноразово: собрать test/demo_pneumo_all.mechsim.json со всеми пневмоэлементами.

const CircuitScript = preload("res://scripts/domain/circuit.gd")
const TubeFit = preload("res://scripts/domain/tube_fitting_catalog.gd")
const Geom = preload("res://scripts/domain/symbol_geom.gd")

const OUT_PATH := "res://test/demo_pneumo_all.mechsim.json"
const OD := 6.0


func _ready() -> void:
	var err: String = _build_and_save()
	if err != "":
		push_error(err)
		print("[demo_pneumo_all] FAIL: ", err)
	else:
		print("[demo_pneumo_all] OK -> ", OUT_PATH)
	await get_tree().process_frame
	get_tree().quit()


func _build_and_save() -> String:
	var c = CircuitScript.new()
	var ids: Dictionary = {}

	# ——— Ряд 1: подготовка воздуха ———
	# УГО БПВ в естественных размерах ISO (tips ±100, рамка ±87,4 px по Y, подпись уставки до +110):
	# соседи справа сдвинуты на +60, ряд 2 опущен на 160 (под рамкой и подписью БПВ).
	ids["km1"] = _add(c, "source", Vector2(40, 100), Vector3(0.0, 1.35, 0.55))
	c.get_element(ids["km1"]).pressure_bar = 8.0
	ids["frl"] = _add(c, "accessory@frl", Vector2(190, 100), Vector3(0.32, 1.35, 0.55))
	c.get_element(ids["frl"]).set_pressure_bar = 6.0
	ids["tee1"] = _add(c, "junction@tee", Vector2(340, 100), Vector3(0.55, 1.35, 0.55))
	ids["kr"] = _add(c, "accessory@regulator", Vector2(460, 100), Vector3(0.82, 1.35, 0.55))
	c.get_element(ids["kr"]).set_pressure_bar = 4.0
	ids["tee2"] = _add(c, "junction@tee", Vector2(580, 100), Vector3(1.08, 1.35, 0.55))

	# ——— Ряд 2: расход / обратные / ресивер / фитинги ———
	ids["check"] = _add(c, "accessory@check", Vector2(700, 100), Vector3(1.35, 1.35, 0.55))
	ids["thr"] = _add(c, "accessory@throttle", Vector2(820, 100), Vector3(1.62, 1.35, 0.55))
	c.get_element(ids["thr"]).opening = 0.55
	# Ряд 2 разведён по фактическим габаритам УГО: ресивер ±110, ДР3 с обратным клапаном до +72 по Y.
	# У4 (Y-узел) поднят на 20 px и повёрнут портом 1 вверх — трасса от У2 приходит сверху, без «змейки».
	ids["thr_fix"] = _add(c, "accessory@throttle_fixed", Vector2(650, 300), Vector3(1.08, 1.35, 0.28))
	c.get_element(ids["thr_fix"]).opening = 0.4
	ids["thr_ck"] = _add(c, "accessory@throttle_check", Vector2(480, 300), Vector3(0.82, 1.35, 0.28))
	c.get_element(ids["thr_ck"]).opening = 0.5
	ids["res"] = _add(c, "accessory@reservoir", Vector2(300, 300), Vector3(0.55, 1.35, 0.28))
	ids["wye"] = _add(c, "junction@wye", Vector2(140, 280), Vector3(0.28, 1.35, 0.28))

	# ——— Ряд 3: Ц двусторонний + 5/2 кнопка ———
	# Ряд 3 на Y = 470: УГО Ц1 (до Y = 392) не задевает ДР3 (до Y = 372) — зазор 20 px.
	ids["km2"] = _add(c, "source", Vector2(40, 470), Vector3(0.0, 1.35, -0.05))
	c.get_element(ids["km2"]).pressure_bar = 6.0
	ids["v52"] = _add(c, "valve@5_2_button_spring", Vector2(200, 470), Vector3(0.45, 1.35, -0.05))
	ids["cyl_da"] = _add(c, "cylinder@da_basic", Vector2(420, 470), Vector3(0.95, 1.35, -0.05))

	# ——— Ряд 4: Ц односторонний + 3/2 кнопка ———
	# Ряд 4 на Y = 660, Ц2 сдвинут вправо на 30: между УГО Р2 (до X = 299) и Ц2 (от X = 336)
	# появляется коридор 37 px под трассу — раньше она шла по пружине клапана.
	ids["km3"] = _add(c, "source", Vector2(40, 660), Vector3(0.0, 1.35, -0.45))
	c.get_element(ids["km3"]).pressure_bar = 6.0
	ids["v32"] = _add(c, "valve@3_2_nc_button_spring", Vector2(200, 660), Vector3(0.45, 1.35, -0.45))
	ids["cyl_sa"] = _add(c, "cylinder@sa_return", Vector2(430, 660), Vector3(0.9, 1.35, -0.45))

	# ——— Галерея остальных распределителей: 4 колонки × 4 ряда ———
	# Шаг колонок и рядов — по фактическим габаритам УГО (5/3 — 238 px, остальные — 198 px),
	# зазор 20 px. 3D-сетка (world_pos) остаётся прежней: col = i % 7, row = i / 7.
	# Питаемый 5/2 ЭМ уезжает в правый нижний слот (15), слоты 12–14 свободны под КМ4 и коллектор.
	var valve_gallery: PackedStringArray = PackedStringArray([
		"2_2_nc_sol_spring", "2_2_no_sol_spring",
		"3_2_nc_sol_spring", "3_2_no_sol_spring",
		"3_2_nc_roller_spring", "3_2_nc_pilot_spring",
		"4_2_sol_spring", "5_2_sol_spring", "5_2_dual_sol",
		"5_3_closed_dual_sol", "5_3_exhausted_dual_sol",
		"5_3_pressurized_dual_sol", "5_3_floating_dual_sol",
	])
	var valve_slots: Array = []
	for i in valve_gallery.size():
		var rid: String = valve_gallery[i]
		var col: int = i % 7
		var row: int = i / 7
		var vid: int = _add(
			c,
			"valve@%s" % rid,
			Vector2.ZERO,
			Vector3(float(col) * 0.38, 1.35, -0.85 - float(row) * 0.32)
		)
		ids["vg_%s" % rid] = vid
		valve_slots.append({"id": vid, "slot": _gallery_slot(i, 7)})
	var row4_bottom: float = 0.0
	for key in ["km3", "v32", "cyl_sa"]:
		row4_bottom = maxf(row4_bottom, Geom.world_bounds(c.get_element(ids[key])).end.y)
	var valve_box: Dictionary = _layout_grid(c, valve_slots, 4, 20.0, row4_bottom + 20.0, 20.0)
	var valve_col_x: Array = valve_box["col_x"]
	var grid: float = Geom.SCH_GRID
	var feed_y: float = ceilf((float((valve_box["rect"] as Rect2).end.y) + 36.0) / grid) * grid

	# ——— Коллектор: свободный слот нижнего ряда, под питаемым 5/2 ЭМ ———
	# Ниже галереи: вход в порт 1 клапана — снизу, по нормали порта.
	ids["manif"] = _add(c, "junction@manifold", Vector2(valve_col_x[2], feed_y), Vector3(0.0, 1.35, 0.28))

	# ——— Галерея остальных цилиндров: 4 колонки × 3 ряда ———
	var cyl_gallery: PackedStringArray = PackedStringArray([
		"da_magnetic", "da_ppv", "da_pps", "sa_extend",
		"thr_basic", "thr_magnetic",
		"rodless_slot", "rodless_magnetic", "rodless_ysr",
		"brake_nc", "brake_end",
	])
	var cyl_slots: Array = []
	for j in cyl_gallery.size():
		var crid: String = cyl_gallery[j]
		var ccol: int = j % 6
		var crow: int = j / 6
		var cid: int = _add(
			c,
			"cylinder@%s" % crid,
			Vector2.ZERO,
			Vector3(1.6 + float(ccol) * 0.42, 1.35, 0.4 - float(crow) * 0.35)
		)
		ids["cg_%s" % crid] = cid
		cyl_slots.append({"id": cid, "slot": j})
	_layout_grid(c, cyl_slots, 4, 20.0, feed_y + 26.0 + 20.0, 20.0)

	ids["rail"] = _add(c, "rail@pneumatic", Vector2(700, 460), Vector3(1.5, 1.35, -0.2))

	# Единый Ø6 на всех рабочих элементах — иначе add_wire откажет.
	for el in c.elements:
		_force_od6(el)

	# КМ4 — слева от коллектора, выход вправо: прямая трасса в порт 1 коллектора.
	ids["km4"] = _add(c, "source", Vector2(valve_col_x[1], feed_y), Vector3(1.35, 1.35, -0.05))
	c.get_element(ids["km4"]).pressure_bar = 6.0
	_force_od6(c.get_element(ids["km4"]))
	_force_od6(c.get_element(ids["vg_5_2_sol_spring"]))
	_force_od6(c.get_element(ids["manif"]))

	# Поворот узлов: у тройника порт 3 — локально вверх, поэтому «ветвь вниз» = 2 квадранта
	# (порты 1/2 при этом меняются местами: 2 слева, 1 справа — в связях ниже так и подключено).
	# У Y-узла на 2 квадранта: порт 1 вверх (к У2), порт 2 вниз-вправо (к ресиверу), порт 3 вниз-влево (к ДР3).
	c.get_element(ids["tee1"]).rotation_quad = 2
	c.get_element(ids["tee2"]).rotation_quad = 2
	c.get_element(ids["wye"]).rotation_quad = 2

	# Точки трасс питания считаем по фактическим портам: колонки галереи плавающие.
	var v52s_p1: Vector2 = _port_world(c.get_element(ids["vg_5_2_sol_spring"]), "1")
	var manif_p1: Vector2 = _port_world(c.get_element(ids["manif"]), "1")
	var km4_out: Vector2 = _port_world(c.get_element(ids["km4"]), "out")

	# Пятый элемент — ручные точки трассы (без автороута): обход рамки БПВ и вход в порты по нормали.
	var links: Array = [
		[ids["km1"], "out", ids["frl"], "1"],
		[ids["frl"], "2", ids["tee1"], "2"],
		[ids["tee1"], "1", ids["kr"], "1"],
		# У2 → У4: вниз от тройника, под подписью БПВ (Y = 240), вход в порт 1 У4 сверху.
		[ids["tee1"], "3", ids["wye"], "1", [Vector2(340, 240), Vector2(140, 240)]],
		[ids["kr"], "2", ids["tee2"], "2"],
		[ids["tee2"], "1", ids["check"], "1"],
		[ids["check"], "2", ids["thr"], "1"],
		# У3 → ДР2: Г-образная трасса, вход в порт 1 ДР2 слева.
		[ids["tee2"], "3", ids["thr_fix"], "1", [Vector2(580, 300)]],
		# У4 → РС1: прямая — порты на одной высоте.
		[ids["wye"], "2", ids["res"], "1", [Vector2(180, 300)]],
		# У4 → ДР3: П-образная трасса под ресивером (Y = 360), вход в порт 1 ДР3 слева.
		[ids["wye"], "3", ids["thr_ck"], "1", [Vector2(120, 360), Vector2(420, 360), Vector2(420, 300)]],
		# КМ2 → 5/2: под клапаном (Y = 560), вход в порт 1 снизу между выхлопными маркерами.
		[ids["km2"], "out", ids["v52"], "1", [Vector2(60, 470), Vector2(60, 560), Vector2(220, 560)]],
		# 5/2: выход 4 → поршневая (через просвет между Р1 и Ц1), выход 2 → штоковая (над Ц1 и справа).
		# Спуск к штоковому порту идёт за концом штока Ц1 (конец на X = 568, трасса на X = 580).
		# При подключении «2 → поршневая, 4 → штоковая» две трассы обязательно пересекаются: оба выхода
		# клапана сверху, оба входа цилиндра снизу, порядок портов на них противоположный.
		[ids["v52"], "4", ids["cyl_da"], "cap", [Vector2(230, 420), Vector2(310, 420), Vector2(310, 550), Vector2(350, 550)]],
		[ids["v52"], "2", ids["cyl_da"], "rod", [Vector2(210, 410), Vector2(580, 410), Vector2(580, 560), Vector2(490, 560)]],
		# КМ3 → 3/2: под клапаном (Y = 740), вход в порт 1 снизу.
		[ids["km3"], "out", ids["v32"], "1", [Vector2(60, 660), Vector2(60, 740), Vector2(210, 740)]],
		# 3/2: выход 2 → поршневая Ц2 через коридор между Р2 и Ц2, вход в порт снизу.
		[ids["v32"], "2", ids["cyl_sa"], "cap", [Vector2(210, 610), Vector2(320, 610), Vector2(320, 740), Vector2(360, 740)]],
		# КМ4 → коллектор: выход КМ4 вправо, порт 1 коллектора слева — прямая.
		[ids["km4"], "out", ids["manif"], "1", [Vector2(roundf((km4_out.x + manif_p1.x) * 0.5 / grid) * grid, feed_y)]],
		# Коллектор → 5/2 ЭМ: порт 2 коллектора справа, вход в порт 1 клапана снизу — Г-образная трасса.
		[ids["manif"], "2", ids["vg_5_2_sol_spring"], "1", [Vector2(v52s_p1.x, feed_y)]],
	]
	for link in links:
		var a_id: int = int(link[0])
		var a_port: String = str(link[1])
		var b_id: int = int(link[2])
		var b_port: String = str(link[3])
		var joints: Array = link[4] if link.size() > 4 else []
		var made: bool = (
			c.add_wire_with_joints(a_id, a_port, b_id, b_port, joints)
			if not joints.is_empty()
			else c.add_wire(a_id, a_port, b_id, b_port)
		)
		if not made:
			var ae = c.get_element(a_id)
			var be = c.get_element(b_id)
			return "Провод %s(%s).%s → %s(%s).%s не создан (OD a=%.1f b=%.1f)" % [
				str(ae.tag) if ae else "?", str(a_id), a_port,
				str(be.tag) if be else "?", str(b_id), b_port,
				float(ae.tube_od_mm) if ae else -1.0,
				float(be.tube_od_mm) if be else -1.0,
			]

	var data: Dictionary = c.to_scene_dict({
		"title": "Демо: все пневмоэлементы",
		"note": "Галерея + рабочие контуры (трубки Ø6).\n• КМ1(8бар)→FRL→T→КР(4бар)→T→КО→ДР; Y→ресивер и ДР с ОК; свободные порты = атм.\n• КМ2→5/2 кнопка→Ц двусторонний; КМ3→3/2 кнопка→Ц односторонний.\n• КМ4→коллектор→5/2 ЭМ (галерея).\n• Ниже — остальные распреды и цилиндры. Пуск · Рентген · Давление.",
		"cabinet_door_open": true,
		"schematic": {"zoom": 0.47, "pan": [40, 10]},
	})
	var text: String = JSON.stringify(data, "\t")
	var f := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if f == null:
		return "Не удалось записать %s" % OUT_PATH
	f.store_string(text)
	f.close()
	return ""


## Слот галереи: питаемый элемент (feed_index) уезжает в правый нижний угол (слот 15),
## остальные после него сдвигаются на слот влево — под ним освобождается место под питание.
func _gallery_slot(i: int, feed_index: int) -> int:
	if i == feed_index:
		return 15
	if i > feed_index:
		return i - 1
	return i


## Раскладка по сетке: шаг колонок и рядов — по фактическим габаритам УГО (world_bounds),
## зазор gap, центры на сетке SCH_GRID. Возвращает {"rect": Rect2, "col_x": Array, "row_y": Array}.
func _layout_grid(c, items: Array, cols: int, x_left: float, y_top: float, gap: float) -> Dictionary:
	var big: float = 1.0e9
	var col_l: Array = []
	var col_r: Array = []
	var row_t: Array = []
	var row_b: Array = []
	for item in items:
		var el = c.get_element(int(item["id"]))
		var b: Rect2 = Geom.world_bounds(el)
		var col: int = int(item["slot"]) % cols
		var row: int = int(item["slot"]) / cols
		while col_l.size() <= col:
			col_l.append(big)
			col_r.append(-big)
		while row_t.size() <= row:
			row_t.append(big)
			row_b.append(-big)
		col_l[col] = minf(float(col_l[col]), b.position.x)
		col_r[col] = maxf(float(col_r[col]), b.end.x)
		row_t[row] = minf(float(row_t[row]), b.position.y)
		row_b[row] = maxf(float(row_b[row]), b.end.y)
	var grid: float = Geom.SCH_GRID
	var col_x: Array = []
	var x: float = x_left
	for col in col_l.size():
		var cx: float = ceilf((x - float(col_l[col])) / grid) * grid
		col_x.append(cx)
		x = cx + float(col_r[col]) + gap
	var row_y: Array = []
	var y: float = y_top
	for row in row_t.size():
		var cy: float = ceilf((y - float(row_t[row])) / grid) * grid
		row_y.append(cy)
		y = cy + float(row_b[row]) + gap
	var rect := Rect2()
	var first := true
	for item in items:
		var slot: int = int(item["slot"])
		var el = c.get_element(int(item["id"]))
		el.position = Vector2(col_x[slot % cols], row_y[slot / cols])
		var b: Rect2 = Geom.world_bounds(el)
		rect = b if first else rect.merge(b)
		first = false
	return {"rect": rect, "col_x": col_x, "row_y": row_y}


## Мировая точка порта элемента.
func _port_world(el, port: String) -> Vector2:
	var p: Dictionary = Geom.port_by_name(el, port)
	if p.is_empty():
		return Vector2.ZERO
	return Geom.to_world(el, p["local"])


func _add(c, kind: String, sch: Vector2, world: Vector3) -> int:
	var el = c.add_element(kind, sch)
	el.world_pos = world
	el.auto_ground = false
	if el.world_pos.y < 1.0:
		el.world_pos.y = 1.35
	_force_od6(el)
	return int(el.id)


func _force_od6(el) -> void:
	if el == null:
		return
	var k: String = str(el.kind)
	if k == "rail" or k == "electro" or k == "source":
		return
	if k in ["accessory", "junction"]:
		TubeFit.apply_armature_od(el, OD)
		return
	if k == "valve":
		el.tube_od_mm = OD
		el.port_name = TubeFit.thread_for_tube_od(OD)
		el.fitting_id = ""
		return
	if k == "cylinder":
		var picked: String = ""
		for item in TubeFit.fittings_for_bore(float(el.bore_mm)):
			if absf(float(item.get("tube_od_mm", 0.0)) - OD) < 0.15:
				picked = str(item.get("id", ""))
				break
		if picked != "":
			TubeFit.apply_fitting(el, picked)
		else:
			el.tube_od_mm = OD
			el.port_name = TubeFit.thread_for_tube_od(OD)
