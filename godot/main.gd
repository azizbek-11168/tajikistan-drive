extends Node3D
var car: CharacterBody3D
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky := ProceduralSkyMaterial.new()
var hud := Label.new()
var wheels := []
var segs := []
var traffic := []
var tools := {}
var v := 0.0
var steer := 0.0
var yaw := 0.0
var gear := 1
var night := false
var frames := 0

func mat(c: Color, tex: Texture2D = null, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = tex
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func paint(w: int, h: int, f: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	f.call(img)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func tri(key: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	if (c - a).cross(b - a).dot(out) < 0:
		var t := b; b = c; c = t
		var u := ub; ub = uc; uc = u
	if not tools.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = s
	var st: SurfaceTool = tools[key]
	var n := (c - a).cross(b - a).normalized()
	for p in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(p[1])
		st.add_vertex(p[0])

func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, u: float, w: float) -> void:
	tri(key, a, b, c, out, Vector2(0, w), Vector2(u, w), Vector2(u, 0))
	tri(key, a, c, d, out, Vector2(0, w), Vector2(u, 0), Vector2(0, 0))

func build_world() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://map.json"))
	var trees: Array[Vector3] = []
	for r in data.r:
		var w: float = r[0]
		var p: Array = r[2]
		for i in range(0, p.size() - 3, 2):
			var a := Vector3(p[i], 0, p[i + 1])
			var b := Vector3(p[i + 2], 0, p[i + 3])
			var l := a.distance_to(b)
			if l < 1: continue
			var d := (b - a) / l
			var s := Vector3(d.z, 0, -d.x)
			var k := "_%d_%d" % [floori(a.x / 200), floori(a.z / 200)]
			for layer in [["side", w / 2 + 3, 0.02 + w * 0.0004], ["road" if w > 8 else "lane", w / 2, 0.08 + w * 0.003]]:
				var h: Vector3 = s * layer[1]
				var y := Vector3(0, layer[2], 0)
				var e: Vector3 = d * (w / 2)
				quad(layer[0] + k, a - e - h + y, a - e + h + y, b + e + h + y, b + e - h + y, Vector3.UP, 1, (l + w) / 12)
			segs.append([a, d, l, w, str(r[1])])
			if w > 8:
				for j in range(10, int(l), 22):
					for side in [-1, 1]:
						trees.append(a + d * j + s * side * (w / 2 + 2.5))
	for bl in data.b:
		var h: float = bl[0]
		var p: Array = bl[1]
		var pts := PackedVector2Array()
		for i in range(0, p.size(), 2): pts.append(Vector2(p[i], p[i + 1]))
		if pts.size() < 3: continue
		var k := "_%d_%d" % [floori(pts[0].x / 200), floori(pts[0].y / 200)]
		var key := "wall%d%s" % [absi(int(pts[0].x)) % 4, k]
		var cw := Geometry2D.is_polygon_clockwise(pts)
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var e := (b - a).normalized()
			var n := Vector3(e.y, 0, -e.x) * (-1.0 if cw else 1.0)
			quad(key, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), n, maxf(1, roundf(a.distance_to(b) / 12)), h / 12.8)
		var idx := Geometry2D.triangulate_polygon(pts)
		for i in range(0, idx.size(), 3):
			var q := []
			for j in 3: q.append(Vector3(pts[idx[i + j]].x, h, pts[idx[i + j]].y))
			tri("roof" + k, q[0], q[1], q[2], Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	var asphalt := func(lines: bool):
		return paint(128, 128, func(img: Image):
			img.fill(Color("47484c"))
			for i in 1500: img.set_pixel(randi() % 128, randi() % 128, Color("3a3b3f") if i % 2 else Color("55565a"))
			if lines:
				img.fill_rect(Rect2i(4, 0, 3, 128), Color.WHITE)
				img.fill_rect(Rect2i(121, 0, 3, 128), Color.WHITE)
				img.fill_rect(Rect2i(62, 0, 4, 128), Color("f2c230"))
				img.fill_rect(Rect2i(33, 0, 2, 64), Color.WHITE)
				img.fill_rect(Rect2i(93, 0, 2, 64), Color.WHITE))
	var mats := {"road": mat(Color.WHITE, asphalt.call(true)), "lane": mat(Color.WHITE, asphalt.call(false)), "side": mat(Color("bdb6a8")), "roof": mat(Color("9a4a38"))}
	var colors := ["e8dcc0", "d59c74", "f0eee8", "b9ccd4"]
	for i in 4:
		mats["wall%d" % i] = mat(Color.WHITE, paint(128, 128, func(img: Image):
			img.fill(Color(colors[i]))
			for y in 4:
				img.fill_rect(Rect2i(0, y * 32 + 29, 128, 2), Color("b5482f"))
				for x in 4:
					img.fill_rect(Rect2i(x * 32 + 7, y * 32 + 5, 18, 22), Color.WHITE)
					img.fill_rect(Rect2i(x * 32 + 9, y * 32 + 7, 14, 18), Color("2d4a66"))
					img.fill_rect(Rect2i(x * 32 + 15, y * 32 + 7, 2, 18), Color.WHITE)))
	for key in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = tools[key].commit()
		mi.material_override = mats[key.get_slice("_", 0)]
		mi.visibility_range_end = 700
		add_child(mi)
		if key.begins_with("wall"): mi.create_trimesh_collision()
	var crown := SphereMesh.new()
	crown.radius = 2.0
	crown.height = 3.6
	crown.radial_segments = 8
	crown.rings = 4
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.15
	trunk.bottom_radius = 0.25
	trunk.height = 3.0
	trunk.radial_segments = 6
	var chunks := {}
	for t in trees:
		var k := Vector2i(floori(t.x / 200), floori(t.z / 200))
		if not chunks.has(k): chunks[k] = []
		chunks[k].append(t)
	for k in chunks:
		for part in [[crown, 4.2, Color("3f7a2c")], [trunk, 1.5, Color("5b3f28")]]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = chunks[k].size()
			var origin := Vector3(k.x * 200 + 100, 0, k.y * 200 + 100)
			for i in chunks[k].size():
				mm.set_instance_transform(i, Transform3D(Basis(), chunks[k][i] - origin + Vector3(0, part[1], 0)))
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = mat(part[2])
			node.position = origin
			node.visibility_range_end = 450
			add_child(node)

func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

func tajik_car(kind: int) -> Node3D:
	# Jiguli, Nexia, Camry, Damas
	var spec: Array = [["e8e4da", 4.1, 0.6, 0.6], ["b9bec4", 4.4, 0.55, 0.55], ["15171a", 4.8, 0.6, 0.55], ["f4f4f4", 3.5, 0.75, 0.9]][kind]
	var n := Node3D.new()
	var body := mat(Color(spec[0]), null, 0.3)
	box(n, Vector3(1.8, spec[2], spec[1]), Vector3(0, 0.75, 0), body)
	var cab: float = spec[1] * (0.9 if kind == 3 else 0.5)
	box(n, Vector3(1.6, spec[3], cab), Vector3(0, 0.75 + (spec[2] + spec[3]) / 2, -0.2), mat(Color("1a2a3a"), null, 0.1))
	box(n, Vector3(1.65, 0.1, cab * 0.9), Vector3(0, 0.8 + spec[2] / 2 + spec[3], -0.2), body)
	for x in [-0.9, 0.9]:
		for z in [-0.32, 0.32]:
			box(n, Vector3(0.3, 0.7, 0.7), Vector3(x, 0.38, z * spec[1]), mat(Color("151515")))
	for x in [-0.6, 0.6]:
		box(n, Vector3(0.35, 0.18, 0.06), Vector3(x, 0.8, spec[1] / 2), mat(Color("ffffcc")))
		box(n, Vector3(0.35, 0.18, 0.06), Vector3(x, 0.8, -spec[1] / 2), mat(Color("aa0000")))
	add_child(n)
	return n

func button(text: String, action: String, pos: Vector2, r: float, layer: CanvasLayer) -> TouchScreenButton:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var b := TouchScreenButton.new()
	var shape := CircleShape2D.new()
	shape.radius = r
	b.shape = shape
	b.action = action
	b.passby_press = true
	b.position = pos
	var bg := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 32: pts.append(Vector2.from_angle(i * TAU / 32) * r)
	bg.polygon = pts
	bg.color = Color(0.04, 0.1, 0.16, 0.65)
	b.add_child(bg)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.size = Vector2(r, r) * 2
	l.position = -Vector2(r, r)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	layer.add_child(b)
	return b

func _ready() -> void:
	build_world()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8000, 8000)
	ground.mesh = plane
	ground.material_override = mat(Color("6f7d4a"))
	add_child(ground)
	sky.sky_top_color = Color("2f6fc4")
	sky.sky_horizon_color = Color("cfe4f7")
	sky.ground_horizon_color = Color("cfe4f7")
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color("cfe4f7")
	env.fog_density = 0.0025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var start: Array = []
	for s in segs:
		if s[3] > 10 and s[2] > 20 and (start.is_empty() or s[0].length() < start[0].length()): start = s
	car = CharacterBody3D.new()
	car.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 1.0, 4.4)
	cs.shape = bs
	cs.position.y = 0.8
	car.add_child(cs)
	var model: Node3D = load("res://car.glb").instantiate()
	model.rotation.y = PI
	car.add_child(model)
	var body = model.find_child("body", true, false)
	if body:
		var red := mat(Color("c4101c"), null, 0.25)
		red.metallic = 0.6
		body.material_override = red
	for n in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
		var w = model.find_child(n, true, false)
		if w: wheels.append(w)
	add_child(car)
	var d: Vector3 = start[1]
	car.position = start[0] + Vector3(d.z, 0, -d.x) * 3
	yaw = atan2(d.x, d.z)
	for i in 14:
		var t := {"node": tajik_car(i % 4), "s": segs[randi() % segs.size()], "d": 0.0, "v": randf_range(7, 12)}
		if i < 4: t.s = start
		t.d = randf() * t.s[2]
		traffic.append(t)
	cam.far = 800
	cam.fov = 65
	add_child(cam)
	cam.position = car.position - d * 8 + Vector3(0, 3.5, 0)
	var layer := CanvasLayer.new()
	add_child(layer)
	var size := get_viewport().get_visible_rect().size
	button("◀", "left", Vector2(90, size.y - 90), 62, layer)
	button("▶", "right", Vector2(230, size.y - 90), 62, layer)
	button("GAZ", "gas", Vector2(size.x - 90, size.y - 100), 70, layer)
	button("TOR", "brake", Vector2(size.x - 240, size.y - 80), 60, layer)
	var gb := button("D/R", "gear", Vector2(size.x - 70, size.y - 240), 44, layer)
	gb.pressed.connect(func():
		if absf(v) < 1: gear = -gear)
	button("TUN", "night", Vector2(size.x - 180, size.y - 240), 44, layer).pressed.connect(toggle_night)
	hud.position = Vector2(24, 18)
	hud.add_theme_font_size_override("font_size", 30)
	hud.add_theme_constant_override("outline_size", 8)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(hud)

func toggle_night() -> void:
	night = not night
	sun.light_energy = 0.1 if night else 1.0
	env.background_energy_multiplier = 0.08 if night else 1.0
	env.fog_light_color = Color("0a1026") if night else Color("cfe4f7")

func _physics_process(dt: float) -> void:
	if Input.is_action_pressed("gas"): v += gear * (10.0 * (1 - absf(v) / 50) if gear > 0 else 4.0 * (1 - absf(v) / 9)) * dt
	v = move_toward(v, 0.0, (16.0 if Input.is_action_pressed("brake") else 0.8) * dt)
	var want := Input.get_axis("right", "left") * 0.55 / (1 + absf(v) * 0.06)
	steer = lerpf(steer, want, minf(1, dt * 6))
	var rate := v * tan(steer) / 2.7
	var limit := 9.0 / maxf(1, absf(v))
	yaw += clampf(rate, -limit, limit) * dt
	car.rotation.y = yaw
	car.velocity = Vector3(sin(yaw), 0, cos(yaw)) * v
	if car.move_and_slide(): v *= 0.9
	car.position.y = 0
	for w in wheels: w.rotate_object_local(Vector3.RIGHT, -v * dt / 0.36)

func _process(dt: float) -> void:
	for t in traffic:
		t.d += t.v * dt
		var s: Array = t.s
		if t.d > s[2]:
			var end: Vector3 = s[0] + s[1] * s[2]
			var next := segs.filter(func(q): return q != s and q[0].distance_to(end) < 1)
			t.s = next.pick_random() if next else segs[randi() % segs.size()]
			t.d = 0.0
			s = t.s
		var d: Vector3 = s[1]
		var pos: Vector3 = s[0] + d * t.d - Vector3(d.z, 0, -d.x) * minf(3.0, s[3] / 4)
		if pos.distance_to(car.position) < 3.5:
			t.d -= t.v * dt
			v *= 0.5
		t.node.position = pos
		t.node.rotation.y = atan2(d.x, d.z)
	var f := Vector3(sin(yaw), 0, cos(yaw))
	cam.position = cam.position.lerp(car.position - f * 8 + Vector3(0, 3.5, 0), 1 - pow(0.004, dt))
	cam.look_at(car.position + f * 6 + Vector3(0, 1, 0))
	hud.text = "%d km/h  %s\n%d FPS" % [int(absf(v) * 3.6), "D" if gear > 0 else "R", Engine.get_frames_per_second()]
	frames += 1
	if OS.has_environment("SHOT") and frames == 30:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
		get_tree().quit()
