extends CanvasLayer
var g  # asosiy o'yin
var meshes := {}
var lights := {}
var t := 0.0
var fuel := 100.0
var damage := 0.0
var owned := ["W124"]
var weather := 0
var quality := 1
var fuel_pts: Array[Vector3] = []
var repair_pts: Array[Vector3] = []
var astar := AStar3D.new()
var ids := {}
var route := PackedVector3Array()
var panel: Control
var big: Control
var bar := Label.new()
var rain := CPUParticles3D.new()
var save_t := 0.0
var old_v := 0.0
const PRICE := {"W124": 0, "hatch79": 300, "compact84": 500, "coupe72": 900, "sedan76": 1200, "saloon68": 1800, "wagon79": 2200, "suv90": 3000, "cargovan75": 1500}

func mesh_of(n: String) -> Mesh:
	if not meshes.has(n):
		var s: Node = load("res://city/%s.gltf" % n).instantiate()
		var list := s.find_children("*", "MeshInstance3D", true, false)
		meshes[n] = (s if s is MeshInstance3D else list[0]).mesh
		s.free()
	return meshes[n]

func multi(root: Node3D, n: String, xf: Array) -> void:
	if xf.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_of(n)
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	root.add_child(node)

var faces := {}
var boards := {}

# devor sirtini nur bilan topamiz (kesh bilan)
func front_of(kind: String) -> Vector3:
	if not faces.has(kind):
		var mesh := mesh_of(kind)
		var bb := mesh.get_aabb()
		var tris := mesh.get_faces()
		var from := Vector3(bb.get_center().x, 0.66, bb.end.z + 1.0)
		var best := -INF
		for i in range(0, tris.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.FORWARD, tris[i], tris[i + 1], tris[i + 2])
			if hit != null: best = maxf(best, hit.z)
		faces[kind] = Vector3(from.x, from.y, best if best > -INF else bb.end.z)
	return faces[kind]

func add_sign(root: Node3D, p: Vector3, yw: float) -> void:
	var names := ["НОНВОЙХОНА", "ДОРУХОНА", "ЧОЙХОНА", "МАҒОЗА", "САРТАРОШХОНА", "ОШХОНА"]
	var n := randi() % names.size()
	var basis := Basis(Vector3.UP, yw)
	var at: Vector3 = p + basis * Vector3(0, 3.2, 4.55)
	if not boards.has(n):
		var bm := BoxMesh.new()
		bm.size = Vector3(6.4, 0.8, 0.08)
		bm.material = g.mat(Color(["8a4b12", "0b6b3a", "9b1c1c", "1d4e89", "3b2f63", "7a2e0e"][n]))
		boards[n] = bm
	var board := MeshInstance3D.new()
	board.mesh = boards[n]
	board.position = at + basis * Vector3(0, 0, 0.04)
	board.rotation.y = yw
	board.visibility_range_end = 140
	root.add_child(board)
	var sign := Label3D.new()
	sign.text = names[n]
	sign.font_size = 72
	sign.pixel_size = 0.0085
	sign.outline_size = 0
	sign.double_sided = false
	sign.position = at + basis * Vector3(0, 0, 0.095)
	sign.rotation.y = yw
	sign.visibility_range_end = 100
	root.add_child(sign)

# har bir bo'lakka uylar, chiroqlar, skameykalar, svetoforlar
func decorate(root: Node3D, c: Vector2i, slow: bool) -> void:
	var sets := {}
	var put := func(n: String, p: Vector3, yaw: float, s: float):
		if not sets.has(n): sets[n] = []
		sets[n].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p))
	var real: Array[Rect2] = []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for bl in g.blocks.get(c + Vector2i(x, y), []):
				var r := Rect2(bl[1][0], bl[1][1], 0, 0)
				for i in range(2, bl[1].size() - 1, 2): r = r.expand(Vector2(bl[1][i], bl[1][i + 1]))
				real.append(r)
	var count := 0
	g.tools = {}
	for sg in g.roads.get(c, []):
		var a: Vector3 = sg[0]
		var d: Vector3 = sg[1]
		var side := Vector3(d.z, 0, -d.x)
		var w: float = sg[3]
		# bitta ko'chada bir xil balandlik va uslub
		var line := absi(int(d.x * 10) * 31 + int(d.z * 10) * 17 + int(a.x * d.z - a.z * d.x) / 20)
		for j in range(12, int(sg[2]) - 8, 22):
			for k in [-1, 1]:
				var p: Vector3 = a + d * j + side * k * (w / 2 + 12)
				var yw := atan2(-side.x * k, -side.z * k)
				var fp := PackedVector2Array()
				for corner in [Vector2(-9, -4.5), Vector2(9, -4.5), Vector2(9, 4.5), Vector2(-9, 4.5)]:
					var cp: Vector3 = p + Basis(Vector3.UP, yw) * Vector3(corner.x, 0, corner.y)
					fp.append(Vector2(cp.x, cp.z))
				var area := Rect2(fp[0], Vector2.ZERO)
				for v in fp: area = area.expand(v)
				var free := w >= 7 and not real.any(func(r): return r.grow(3).intersects(area.grow(-0.5)))
				if free:
					for v in Array(fp) + [Vector2(p.x, p.z)]:
						var at := Vector3(v.x, 0, v.y)
						if on_road(at, c, 2.0) or g.covered(at): free = false
				if free:
					real.append(area)
					count += 1
					await g.pause_if(slow)
					g.house(fp, [13.0, 16.4, 16.4, 26.0][line % 4], [0, 1, 3, 2][line % 4])
					g.fx.add_wall(c, fp)
					if line % 4 != 3 and j % 44 == 12: add_sign(root, p, yw)
				var e: Vector3 = a + d * j + side * k * (w / 2 + 1.6)
				if on_road(e, c, 1.0): continue
				if w > 8 and j % 36 == 12: put.call("streetlight", e, atan2(side.x * k, side.z * k), 4.0)
				elif j % 54 == 30: put.call(["bench", "bush", "bush", "firehydrant"][randi() % 4], e, atan2(-side.x * k, -side.z * k), 4.0)
		var end: Vector3 = a + d * sg[2]
		if lights.has(g.key_of(end)) and w > 8: put.call("trafficlight_A", end - d * 6 - side * (w / 2 + 1), atan2(-d.x, -d.z), 4.0)
	# bo'sh yashil joylar to'ldiriladi
	if true:
		var size_c: float = g.CH
		var origin := Vector2(c) * size_c
		var step := 20.0
		for ix in int(size_c / step):
			for iz in int(size_c / step):
				var o := origin + Vector2(ix, iz) * step
				var tile := Rect2(o, Vector2(step, step)).grow(-1.5)
				var mid := Vector3(o.x + step / 2, 0, o.y + step / 2)
				if real.any(func(r): return r.intersects(tile)) or on_road(mid, c, 13.0) or g.covered(mid): continue
				var kind := absi(ix * 7 + iz * 13 + int(o.x / step) * 3) % 5
				# haykallar atrofi to'liq bog'
				if g.sites_ref and ["somoni", "liberty", "eiffel"].any(func(n): return g.sites_ref.spots[n].distance_to(mid) < 75): kind = 1
				var key: String = ["pave", "park", "lot", "pave", "park"][kind]
				var y := 0.03
				var q := [Vector3(tile.position.x, y, tile.position.y), Vector3(tile.end.x, y, tile.position.y), Vector3(tile.end.x, y, tile.end.y), Vector3(tile.position.x, y, tile.end.y)]
				g.tri(key, q[0], q[1], q[2], Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
				g.tri(key, q[0], q[2], q[3], Vector3.UP, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))
				if kind == 1 or kind == 4:
					for d in [Vector3(-5, 0, -5), Vector3(5, 0, -4), Vector3(-4, 0, 5), Vector3(6, 0, 6)]: put.call("bush", mid + d, float(ix + iz), 6.0)
					put.call("bench", mid + Vector3(0, 0, 1), 0.0, 4.0)
				elif kind != 2:
					put.call("bush", mid + Vector3(-7, 0, -7), 0.0, 4.0)
					put.call("streetlight", mid + Vector3(7, 0, 7), PI, 4.0)
	if not is_instance_valid(root): return
	for key in g.tools:
		var mi := MeshInstance3D.new()
		if key.begins_with("wall"): g.tools[key].generate_tangents()
		mi.mesh = g.tools[key].commit()
		mi.material_override = g.mats[key]
		root.add_child(mi)
		await g.pause_if(slow)
		if not is_instance_valid(root): return
	for n in sets:
		multi(root, n, sets[n])
		await g.pause_if(slow)

func on_road(p: Vector3, c: Vector2i, margin: float) -> bool:
	for x in [0, -1, 1]:
		for y in [0, -1, 1]:
			for s in g.roads.get(c + Vector2i(x, y), []):
				var reach: float = s[3] / 2 + margin
				var a: Vector3 = s[0]
				if absf(p.x - a.x) > s[2] + reach or absf(p.z - a.z) > s[2] + reach: continue
				var u := clampf((p - a).dot(s[1]), 0, s[2])
				if p.distance_squared_to(a + s[1] * u) < reach * reach: return true
	return false

func prepare(game) -> void:
	g = game
	var degree := {}
	for s in g.segs:
		for p in [s[0], s[0] + s[1] * s[2]]:
			var k: Vector2i = g.key_of(p)
			degree[k] = degree.get(k, 0) + 1
			if not ids.has(k):
				ids[k] = ids.size()
				astar.add_point(ids[k], Vector3(k.x, 0, k.y))
		var a: int = ids[g.key_of(s[0])]
		var b: int = ids[g.key_of(s[0] + s[1] * s[2])]
		if a != b: astar.connect_points(a, b)
		if s[3] > 10 and fuel_pts.size() < 12 and s[2] > 25 and randf() < 0.04:
			(fuel_pts if fuel_pts.size() <= repair_pts.size() else repair_pts).append(s[0])
	for k in degree:
		if degree[k] >= 3: lights[k] = true

func must_stop(tr: Dictionary) -> bool:
	var s: Array = tr.s
	var left: float = s[2] - tr.d
	if left > 6 and left < 11 and s[3] > 8 and lights.has(g.key_of(s[0] + s[1] * s[2])):
		if int(t / 9) % 2 == int(absf(s[1].x) > absf(s[1].z)): return true
	for o in g.traffic:
		if is_same(o, tr): continue
		var rel: Vector3 = o.node.position - tr.node.position
		if rel.length() < 7 and rel.dot(s[1]) > 2: return true
	return false

func say(text: String, font := 24) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func btn(box: Control, text: String, f: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(330, 46)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("0f3d2e")
	st.set_corner_radius_all(14)
	st.set_border_width_all(2)
	st.border_color = Color("e8b820")
	for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, st)
	b.pressed.connect(f)
	box.add_child(b)

func open(title: String) -> VBoxContainer:
	close()
	get_tree().paused = true
	panel = ColorRect.new()
	panel.color = Color(0.02, 0.07, 0.12, 0.93)
	panel.size = get_viewport().get_visible_rect().size
	add_child(panel)
	var sc := ScrollContainer.new()
	sc.size = Vector2(350, panel.size.y - 20)
	sc.position = Vector2((panel.size.x - 350) / 2, 10)
	panel.add_child(sc)
	var box := VBoxContainer.new()
	sc.add_child(box)
	box.add_child(say(title, 36))
	return box

func close() -> void:
	if panel: panel.queue_free()
	panel = null
	get_tree().paused = false

func menu() -> void:
	var b := open("TAJIKISTAN DRIVE")
	b.add_child(say("Puli: %d сомонӣ" % g.money, 18))
	btn(b, "QUROL DO‘KONI", gun_shop)
	btn(b, "O‘YNASH", close)
	btn(b, "XARITA", show_map)
	btn(b, "POYGA", func():
		close()
		g.more.begin("race"))
	btn(b, "YUK YETKAZISH", func():
		close()
		g.more.begin("delivery"))
	btn(b, "BOSH MENYU", func():
		save()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://garage.tscn"))
	btn(b, "Ob-havo: " + ["ochiq", "yomg‘ir", "qor"][weather], func():
		weather = (weather + 1) % 3
		apply()
		menu())
	btn(b, "Grafika: " + ["past", "o‘rta", "yuqori", "ultra"][quality], func():
		quality = (quality + 1) % 4
		apply()
		menu())

func say_car(n: String, s: Array) -> void:
	g.more.info.text = "%s: %d km/h, kuch %d" % [n, int(s[1] * 3.6), int(s[0] * 10)]
	get_tree().create_timer(3.0).timeout.connect(func():
		if g.more.mode == "": g.more.info.text = "")

var geo: Node
var loading := false

func world() -> void:
	var b := open("DUNYO BO‘YLAB")
	var status := say("Internet kerak · Ma’lumot © OpenStreetMap", 16)
	b.add_child(status)
	var edit := LineEdit.new()
	edit.placeholder_text = "Shahar yoki ko‘cha nomi"
	edit.custom_minimum_size = Vector2(330, 46)
	b.add_child(edit)
	if not geo:
		geo = preload("res://geo.gd").new()
		add_child(geo)
	var go := func(label: String, lat: float, lon: float):
		if loading: return
		loading = true
		status.text = label + " yuklanmoqda…"
		var data: Dictionary = await geo.fetch(lat, lon)
		loading = false
		if data.is_empty():
			if is_instance_valid(status): status.text = geo.error
			return
		save()
		geo.activate(data, label)
		get_tree().paused = false
		get_tree().reload_current_scene()
	btn(b, "QIDIRISH", func():
		if loading or edit.text.strip_edges() == "": return
		status.text = "Qidirilmoqda…"
		var found: Array = await geo.search(edit.text)
		if not is_instance_valid(status): return
		if found.is_empty(): status.text = geo.error
		else: go.call(found[0], found[1], found[2]))
	for c in geo.PRESETS:
		btn(b, c[0], func(): go.call(c[0], c[1], c[2]))
	btn(b, "To‘liq Dushanbe (oflayn)", func():
		save()
		DirAccess.remove_absolute("user://active.json")
		get_tree().paused = false
		get_tree().reload_current_scene())
	btn(b, "ORQAGA", menu)

func garage() -> void:
	var b := open("GARAJ")
	for n in PRICE:
		btn(b, "%s — %s" % [n, "tanlash" if n in owned else "%d сомонӣ" % PRICE[n]], func():
			if not n in owned:
				g.net.sync(n)
				close()
				return
			g.select_car(n)
			save()
			close())
	btn(b, "W124 rangini o‘zgartirish", func():
		g.w124.paint.albedo_color = Color.from_hsv(randf(), 0.7, 0.6))
	btn(b, "ORQAGA", menu)

func show_map() -> void:
	open("")
	big = Control.new()
	big.size = panel.size
	panel.add_child(big)
	var area := Rect2(g.segs[0][0].x, g.segs[0][0].z, 0, 0)
	for s in g.segs: area = area.expand(Vector2(s[0].x, s[0].z))
	var k: float = big.size.y * 0.95 / maxf(area.size.x, area.size.y)
	var o := area.get_center()
	var mid := big.size / 2
	var at := func(p: Vector3) -> Vector2: return mid + Vector2(p.x - o.x, p.z - o.y) * k
	big.draw.connect(func():
		var pts := PackedVector2Array()
		for s in g.segs:
			pts.append(at.call(s[0]))
			pts.append(at.call(s[0] + s[1] * s[2]))
		big.draw_multiline(pts, Color("9fb4c8"), 1.0)
		if route.size() > 1: big.draw_polyline(PackedVector2Array(Array(route).map(at)), Color("35ff9a"), 3.0)
		for p in fuel_pts: big.draw_circle(at.call(p), 4, Color.ORANGE)
		for p in repair_pts: big.draw_circle(at.call(p), 4, Color.CYAN)
		big.draw_circle(at.call(g.car.position), 6, Color.RED))
	big.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			var w: Vector2 = (e.position - mid) / k
			var goal := astar.get_closest_point(Vector3(w.x + o.x, 0, w.y + o.y))
			route = astar.get_point_path(astar.get_closest_point(g.car.position), goal)
			big.queue_redraw())
	var b := VBoxContainer.new()
	panel.add_child(b)
	btn(b, "Yopish (nuqtani bosing = yo‘l)", close)

func apply() -> void:
	g.get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	g.cam.far = [170, 250, 400, 520][quality]
	g.env.fog_depth_end = g.cam.far - 10
	g.sun.shadow_enabled = quality > 1
	g.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	g.sun.directional_shadow_max_distance = 45.0 if quality == 1 else (80.0 if quality == 2 else 110.0)
	rain.emitting = weather > 0
	rain.visible = weather > 0
	(rain.mesh as BoxMesh).size = Vector3(0.02, 0.6, 0.02) if weather == 1 else Vector3(0.08, 0.08, 0.08)
	rain.gravity = Vector3(0, -30 if weather == 1 else -2, 0)
	for k in ["road", "lane"]:
		g.mats[k].roughness = 0.15 if weather == 1 else 0.85
		g.mats[k].albedo_color = Color("dfe6ee") * 1.3 if weather == 2 else Color.WHITE
	g.sun.light_energy = (0.1 if g.night else (1.0 if weather == 0 else 0.5)) * (0.6 if quality > 0 else 1.0)
	g.env.tonemap_exposure = 0.85 if quality > 0 else 0.95
	g.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if quality > 0 else Environment.AMBIENT_SOURCE_SKY
	g.env.ambient_light_color = Color("0d1322") if g.night else Color("9c968c")

var guns: Array = []
const GUNS := {"Pistolet": 500, "Ov miltig‘i": 1500, "AK-74": 2500, "SVD": 4000, "MP5": 1800, "Pulemyot": 6000}

func wallet(r: Dictionary) -> void:
	owned = r.owned
	guns = r.guns
	var f := ConfigFile.new()
	f.load("user://save.cfg")
	preload("res://api.gd").store(f, r)

func gun_shop() -> void:
	var b := open("QUROL DO‘KONI")
	b.add_child(say("Balans: %d сомонӣ" % g.money, 18))
	for n in GUNS:
		var key: String = n.replace("‘", "'")
		btn(b, "%s — %s" % [n, "sizda bor" if key in guns else "%d сомонӣ" % GUNS[n]], func():
			if key in guns or g.money < GUNS[n]: return
			g.net.sync(key)
			close())
	btn(b, "ORQAGA", menu)

func save() -> void:
	var f := ConfigFile.new()
	f.load("user://save.cfg")
	var p: Vector3 = g.car.position
	for kv in [["money", g.money], ["fuel", fuel], ["damage", damage], ["owned", owned], ["x", p.x], ["z", p.z], ["yaw", g.yaw], ["q", quality], ["place", g.place], ["car", g.vehicle.get_meta("name", "W124")]]:
		f.set_value("s", kv[0], kv[1])
	f.save("user://save.cfg")

func start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	var f := ConfigFile.new()
	if f.load("user://save.cfg") == OK:
		g.money = f.get_value("s", "money", 0)
		fuel = f.get_value("s", "fuel", 100.0)
		damage = f.get_value("s", "damage", 0.0)
		owned = f.get_value("s", "owned", ["W124"])
		quality = f.get_value("s", "q", 1)
		if f.get_value("s", "place", "Душанбе") == g.place:
			g.car.position = g.home_spawn
		g.stream(g.car.position, true)
	var drop := BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("dde8ff")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = m
	rain.mesh = drop
	rain.amount = 350
	rain.lifetime = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 1, 18)
	g.add_child(rain)
	bar.position = Vector2(24, 100)
	bar.add_theme_constant_override("outline_size", 7)
	bar.add_theme_color_override("font_outline_color", Color.BLACK)
	bar.add_theme_font_size_override("font_size", 20)
	add_child(bar)
	var top := VBoxContainer.new()
	top.position = Vector2(get_viewport().get_visible_rect().size.x / 2 - 60, 8)
	add_child(top)
	var mb := TextureButton.new()
	mb.texture_normal = preload("res://ui/menu.png")
	mb.ignore_texture_size = true
	mb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	mb.custom_minimum_size = Vector2(120, 62)
	mb.pressed.connect(menu)
	top.add_child(mb)
	apply()

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	var p: Vector3 = g.car.position
	rain.position = g.cam.position + Vector3(0, 8, 0)
	if absf(old_v) - absf(g.v) > 3.0:
		var hit := absf(old_v) - absf(g.v)
		var plate: float = g.Profile.data().get_value("p", "car_armor", 0.0)
		if plate > 0:
			g.Profile.data().set_value("p", "car_armor", maxf(0.0, plate - hit))
			hit *= 0.3
		damage = minf(100, damage + hit)
	old_v = g.v
	if not g.foot:
		fuel = maxf(0, fuel - absf(g.v) * dt * 0.012)
		if absf(g.v) < 1:
			if fuel < 99 and g.money > 0 and fuel_pts.any(func(q): return q.distance_to(p) < 14):
				fuel = minf(100, fuel + 25 * dt)
				g.money = maxi(0, g.money - int(ceil(5 * dt)))
			if damage > 0 and repair_pts.any(func(q): return q.distance_to(p) < 14): damage = maxf(0, damage - 30 * dt)
			if damage == 0: g.fx.repair()
	bar.text = "Yoqilg‘i %d%%   Shikast %d%%" % [int(fuel), int(damage)]
	save_t += dt
	if save_t > 5:
		save_t = 0
		save()
