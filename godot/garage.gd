extends Node3D
const CARS := ["W124", "hatch79", "compact84", "coupe72", "sedan76", "saloon68", "wagon79", "suv90", "cargovan75"]
var spec = preload("res://car.gd").SPEC
var price = preload("res://extras.gd").PRICE
var cfg := ConfigFile.new()
var index := 0
var model: Node3D
var stage := Node3D.new()
var cam := Camera3D.new()
var ui := CanvasLayer.new()
var title := Label.new()
var info := Label.new()
var start: Button
var panel: Control
var geo: Node
var busy := false
var spin := 0.6

func style(b: Button, color: Color, font := 22) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(18)
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 6
	for k in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(k, s)
	b.add_theme_font_size_override("font_size", font)

func button(parent: Node, text: String, rect: Rect2, color: Color, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.custom_minimum_size = rect.size
	style(b, color)
	b.pressed.connect(f)
	parent.add_child(b)
	return b

func _ready() -> void:
	cfg.load("user://save.cfg")
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0b1220")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8793a8")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	for r in [[Vector3(-45, 35, 0), 1.1, "fff2dd"], [Vector3(-20, -130, 0), 0.6, "7fb4ff"]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = r[0]
		l.light_energy = r[1]
		l.light_color = Color(r[2])
		add_child(l)
	for d in [[4.2, "1a2436", -0.16], [3.6, "2b3850", -0.1]]:
		var m := CylinderMesh.new()
		m.top_radius = d[0]
		m.bottom_radius = d[0]
		m.height = 0.1
		m.radial_segments = 64
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(d[1])
		mt.metallic = 0.7
		mt.roughness = 0.25
		m.material = mt
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position.y = d[2]
		add_child(mi)
	add_child(stage)
	add_child(cam)
	cam.fov = 40
	cam.look_at_from_position(Vector3(0, 2.4, 8.6), Vector3(0, 0.55, 0))
	add_child(ui)
	var size := get_viewport().get_visible_rect().size
	for l in [[title, 22, 40], [info, 76, 20]]:
		l[0].position = Vector2(0, l[1])
		l[0].size = Vector2(size.x, 50)
		l[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l[0].add_theme_font_size_override("font_size", l[2])
		ui.add_child(l[0])
	button(ui, "‹", Rect2(40, size.y / 2 - 40, 80, 80), Color("1e293b"), func(): show_car(index - 1))
	button(ui, "›", Rect2(size.x - 120, size.y / 2 - 40, 80, 80), Color("1e293b"), func(): show_car(index + 1))
	start = button(ui, "", Rect2(size.x / 2 - 170, size.y - 92, 340, 68), Color("15803d"), press_start)
	button(ui, "Rang", Rect2(size.x - 160, 24, 130, 48), Color("1e293b"), paint)
	show_car(CARS.find(cfg.get_value("s", "car", "W124")))

func owned() -> Array:
	return cfg.get_value("s", "owned", ["W124"])

func show_car(i: int) -> void:
	index = posmod(i, CARS.size())
	var n: String = CARS[index]
	if model: model.queue_free()
	model = preload("res://w124.gd").new() if n == "W124" else load("res://cars/%s.glb" % n).instantiate()
	if n != "W124": model.rotation.y = PI
	var holder := Node3D.new()
	holder.add_child(model)
	stage.add_child(holder)
	model = holder
	if n == "W124" and cfg.has_section_key("s", "color"): holder.get_child(0).paint.albedo_color = cfg.get_value("s", "color")
	holder.scale = Vector3.ONE * 0.85
	create_tween().tween_property(holder, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	title.text = n.to_upper()
	info.text = "Maks. %d km/h   ·   Tezlanish %.1f   ·   Tormoz %d" % [int(spec[n][1] * 3.6), spec[n][0], int(spec[n][2])]
	start.text = "BOSHLASH" if n in owned() else "SOTIB OLISH · %d сомонӣ (sizda %d)" % [price[n], cfg.get_value("s", "money", 0)]
	start.add_theme_font_size_override("font_size", 24 if n in owned() else 17)

func paint() -> void:
	if CARS[index] != "W124": return
	var c := Color.from_hsv(randf(), 0.65, 0.65)
	model.get_child(0).paint.albedo_color = c
	cfg.set_value("s", "color", c)
	cfg.save("user://save.cfg")

func _process(dt: float) -> void:
	stage.rotate_y(dt * spin)
	spin = lerpf(spin, 0.25, minf(1, dt * 2))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask & 1):
		stage.rotate_y(e.relative.x * 0.01)
		spin = 0.0

func press_start() -> void:
	var n: String = CARS[index]
	if not n in owned():
		var money: int = cfg.get_value("s", "money", 0)
		if money < price[n]: return
		cfg.set_value("s", "money", money - price[n])
		cfg.set_value("s", "owned", owned() + [n])
		cfg.save("user://save.cfg")
		show_car(index)
		return
	cfg.set_value("s", "car", n)
	cfg.save("user://save.cfg")
	destinations()

# joy tanlash: qidiruv natijalari va tayyor shaharlar
func destinations() -> void:
	var size := get_viewport().get_visible_rect().size
	panel = ColorRect.new()
	panel.color = Color("0b1220")
	panel.size = size
	ui.add_child(panel)
	geo = preload("res://geo.gd").new()
	panel.add_child(geo)
	var x := size.x / 2 - 420
	var edit := LineEdit.new()
	edit.placeholder_text = "Shahar, davlat yoki ko‘cha…"
	edit.position = Vector2(x, 70)
	edit.size = Vector2(300, 52)
	panel.add_child(edit)
	var user := LineEdit.new()
	user.placeholder_text = "Ismingiz"
	user.text = cfg.get_value("s", "name", "")
	user.position = Vector2(x, size.y - 130)
	user.size = Vector2(410, 46)
	panel.add_child(user)
	var server := LineEdit.new()
	server.placeholder_text = "Server manzili (- = oflayn)"
	var saved: String = cfg.get_value("s", "server", "")
	server.text = saved if saved != "" else "ws://xuss.net:20127"
	server.position = Vector2(x + 430, size.y - 130)
	server.size = Vector2(410, 46)
	panel.add_child(server)
	var status := Label.new()
	status.text = "Ma’lumot © OpenStreetMap"
	status.position = Vector2(x, size.y - 66)
	panel.add_child(status)
	var results := VBoxContainer.new()
	results.position = Vector2(x, 140)
	panel.add_child(results)
	var go := func(label: String, lat: float, lon: float):
		if busy: return
		cfg.set_value("s", "name", user.text.strip_edges())
		cfg.set_value("s", "server", server.text.strip_edges())
		cfg.save("user://save.cfg")
		if label != "":
			busy = true
			status.text = label + ": yo‘llar yuklanmoqda…"
			var data: Dictionary = await geo.fetch(lat, lon, "roads")
			busy = false
			if data.is_empty():
				status.text = geo.error
				return
			data["lat"] = lat
			data["lon"] = lon
			geo.activate(data, label)
		status.text = "Dunyo ochilmoqda…"
		await get_tree().process_frame
		get_tree().change_scene_to_file("res://main.tscn")
	button(panel, "QIDIRISH", Rect2(x + 310, 70, 130, 52), Color("1d4ed8"), func():
		if busy or edit.text.strip_edges() == "": return
		status.text = "Qidirilmoqda…"
		var found: Array = await geo.search(edit.text)
		status.text = geo.error if found.is_empty() else "Natijani tanlang"
		for c in results.get_children(): c.queue_free()
		for f in found:
			button(results, f[0].left(44), Rect2(0, 0, 440, 46), Color("1e293b"), func(): go.call(f[0].get_slice(",", 0), f[1], f[2])))
	var i := 0
	for c in geo.PRESETS:
		button(panel, c[0], Rect2(x + 480 + (i % 2) * 185, 70 + (i / 2) * 64, 175, 52), Color("1e293b"), func(): go.call(c[0], c[1], c[2]))
		i += 1
	button(panel, "To‘liq Dushanbe (oflayn xarita)", Rect2(x + 480, 70 + 4 * 64, 360, 52), Color("15803d"), func():
		DirAccess.remove_absolute("user://active.json")
		go.call("", 0.0, 0.0))
	button(panel, "‹ Garaj", Rect2(x, 14, 130, 44), Color("334155"), func(): panel.queue_free())
