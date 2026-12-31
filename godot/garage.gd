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
var spin := 0.0
var menu: Control
var hero: Dictionary = {}
var page := "home"
var ring_node: MeshInstance3D
const P = preload("res://profile.gd")
const C = preload("res://chars.gd")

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
	var saved := ConfigFile.new()
	saved.load("user://save.cfg")
	if saved.get_value("s", "token", "") == "" and not OS.has_environment("SHOT"):
		add_child.call_deferred(preload("res://auth.gd").new())
	cfg.load("user://save.cfg")
	var e := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("1c2a6b")
	sky.sky_horizon_color = Color("e99a8b")
	sky.ground_horizon_color = Color("2a2f55")
	sky.ground_bottom_color = Color("0a0f1f")
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sky
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("3b3a6e")
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 130.0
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
	scenery()
	add_child(stage)
	add_child(cam)
	cam.fov = 40
	add_child(ui)
	P.apply()
	show_car(maxi(0, CARS.find(cfg.get_value("s", "car", "W124"))))
	menu = preload("res://menu.gd").new()
	menu.s = self
	ui.add_child(menu)

# Chars.make() realistik modelni shu orqali yasaydi
func human(n: String) -> Dictionary:
	var h: Dictionary = preload("res://main.gd").new_human(n)
	add_child(h.node)
	preload("res://main.gd").fit_human(h)
	return h

func show_hero(id: String) -> void:
	if not hero.is_empty():
		if hero.id == id:
			hero.node.visible = true
			return
		hero.node.queue_free()
	hero = C.make(self, id)
	C.play(hero, "idle")

func page_changed(p: String) -> void:
	page = p
	if model == null: return
	var at_hero := p in ["home", "chars"]
	ring_node.position = Vector3(-0.2 if p == "home" else -1.35, -0.08, 2.6) if at_hero else Vector3(0, -0.08, 0)
	ring_node.scale = Vector3.ONE * (0.24 if at_hero else 1.0)
	var showroom := p == "cars"
	if p in ["home", "cars"]: show_car(maxi(0, CARS.find(cfg.get_value("s", "car", "W124")))) if not showroom else show_car(index)
	model.visible = p != "chars"
	if p == "home" or p == "chars":
		show_hero(cfg.get_value("s", "char", "Male_Adult_01"))
		hero.node.position = Vector3(-0.2, -0.1, 2.6) if p == "home" else Vector3(-1.35, -0.1, 2.6)
		hero.node.rotation.y = 0.0
		model.position = Vector3(0.8, 0, -1.4)
		cam.look_at_from_position(Vector3(0, 1.7, 7.4), Vector3(0, 0.95, 0))
	else:
		if not hero.is_empty(): hero.node.visible = false
		model.position = Vector3.ZERO
		cam.look_at_from_position(Vector3(0, 2.4, 8.6), Vector3(0, 0.55, 0))

func car_controls(m: Control) -> void:
	var size := get_viewport().get_visible_rect().size
	var i: String = CARS[index]
	m.panel(m, Rect2(size.x / 2 - 260, 80, 520, 86))
	for it in [[i.to_upper(), 84, 32, Color.WHITE], ["Maks. %d km/h  ·  Tezlanish %.1f  ·  Tormoz %d" % [int(spec[i][1] * 3.6), spec[i][0], int(spec[i][2])], 128, 17, m.MUTED]]:
		var l: Label = m.text(m, it[0], Vector2(size.x / 2 - 260, it[1]), it[2], it[3])
		l.size.x = 520
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.button(m, "‹", Rect2(30, size.y / 2 - 70, 72, 92), m.GLASS, func(): step_car(-1), 40)
	m.button(m, "›", Rect2(size.x - 102, size.y / 2 - 70, 72, 92), m.GLASS, func(): step_car(1), 40)
	var x := size.x / 2 - (CARS.size() * 104) / 2.0
	for k in CARS.size():
		m.card(m, "th_" + CARS[k], CARS[k].to_upper(), "Sizniki" if CARS[k] in owned() else str(price[CARS[k]]), m.CYAN if CARS[k] in owned() else m.GOLD, k == index, func(): step_car(k - index), Vector2(98, 106)).position = Vector2(x + k * 104, size.y - 116)
	var mine: bool = i in owned()
	var label: String = ("✓  Tanlangan" if cfg.get_value("s", "car", "W124") == i else "Tanlash") if mine else "Sotib olish · %d сомонӣ" % price[i]
	m.button(m, label, Rect2(size.x / 2 - 160, size.y - 184, 320, 56), m.BLUE if mine else m.GOLD, press_car, 21)
	if i == "W124" and mine: m.button(m, "Rang", Rect2(size.x - 150, 82, 124, 46), m.GLASS, paint)

func step_car(d: int) -> void:
	show_car(index + d)
	menu.show_page("cars")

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
func paint() -> void:
	if CARS[index] != "W124": return
	var c := Color.from_hsv(randf(), 0.65, 0.65)
	model.get_child(0).paint.albedo_color = c
	cfg.set_value("s", "color", c)
	cfg.save("user://save.cfg")

func _process(dt: float) -> void:
	if page == "cars":
		stage.rotate_y(dt * spin)
		spin = lerpf(spin, 0.25, minf(1, dt * 2))
	else:
		stage.rotation.y = 0.0
		if model and page != "home": model.rotation.y += dt * 0.25

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & 1:
		if page == "cars":
			stage.rotate_y(e.relative.x * 0.01)
			spin = 0.0
		elif not hero.is_empty() and hero.node.visible:
			hero.node.rotate_y(e.relative.x * 0.01)

func press_car() -> void:
	var n: String = CARS[index]
	if not n in owned():
		var Api = preload("res://api.gd")
		var r: Dictionary = await Api.ask(get_tree(), Api.url(cfg), {"token": cfg.get_value("s", "token", ""), "buy": n})
		if r.has("money"): Api.store(cfg, r)
		if not r.get("ok", false):
			menu.note = r.get("error", "Server javob bermadi")
			if r.get("error", "") == "token": add_child(preload("res://auth.gd").new())
		menu.show_page("cars")
		return
	cfg.set_value("s", "car", n)
	cfg.save("user://save.cfg")
	menu.show_page("cars")

func press_play() -> void:
	if not cfg.get_value("s", "car", "W124") in owned():
		cfg.set_value("s", "car", "W124")
	cfg.save("user://save.cfg")
	menu.visible = false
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
	var title := Label.new()
	title.text = "TAJIKISTAN DRIVE 3D CITY\nHamma o‘yinchilar bitta shaharda"
	title.add_theme_font_size_override("font_size", 34)
	title.position = Vector2(x, 120)
	panel.add_child(title)
	button(panel, "O‘YNASH", Rect2(x, 260, 300, 72), Color("15803d"), func():
		cfg.set_value("s", "name", user.text.strip_edges())
		cfg.set_value("s", "server", server.text.strip_edges())
		cfg.save("user://save.cfg")
		DirAccess.remove_absolute("user://active.json")
		status.text = "Dunyo ochilmoqda…"
		await get_tree().process_frame
		get_tree().change_scene_to_file("res://main.tscn"))
	button(panel, "‹ Menyu", Rect2(x, 14, 130, 44), Color("334155"), func():
		panel.queue_free()
		menu.visible = true)

func solid_mat(c: String, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	return m

func mesh_at(mesh: Mesh, m: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	add_child(mi)
	return mi

func scenery() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(160, 160)
	mesh_at(floor_mesh, solid_mat("1b2138", 0.12, 0.75), Vector3(0, -0.12, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 3.62
	ring.outer_radius = 3.7
	ring.rings = 64
	var neon := solid_mat("2fb4ff")
	neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_node = mesh_at(ring, neon, Vector3(0, -0.08, 0))
	var main_script = preload("res://main.gd")
	var names: Array = main_script.TOWERS
	for i in 13:
		var h: Node3D = load("res://towers/%s.glb" % names[i % names.size()]).instantiate()
		var box: AABB = main_script.bounds(h)
		var k := (9.0 + (i * 7) % 11) / box.size.y
		var mid := box.get_center()
		h.scale *= k
		h.position = Vector3((i - 6) * 5.2, -0.2, -36 - (i % 3) * 6) - Vector3(mid.x, box.position.y, mid.z) * k
		add_child(h)
	for i in 6:
		var peak := CylinderMesh.new()
		peak.top_radius = 0.0
		peak.bottom_radius = 17.0 + (i % 3) * 4
		peak.height = 16.0 + (i % 2) * 7
		peak.radial_segments = 7
		var at := Vector3((i - 2.5) * 22, peak.height / 2 - 1, -68)
		mesh_at(peak, solid_mat("39406b"), at)
		var snow := peak.duplicate()
		snow.bottom_radius = peak.bottom_radius * 0.34
		snow.height = peak.height * 0.34
		mesh_at(snow, solid_mat("dfe6ff"), at + Vector3(0, peak.height * 0.335, 0.3))

