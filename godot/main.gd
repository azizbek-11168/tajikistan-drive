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
var links := {}
var people := []
var parked := []
var hero: Dictionary
var vehicle: Node3D
var foot := false
var hero_yaw := 0.0
var riding := false
var money := 0
var ring := MeshInstance3D.new()
var map := Control.new()
var engine: AudioStreamPlayer
var beep: AudioStreamPlayer
var slow := 0.0
var w124: Node3D
var opened := {}
var lights := false
var blink := 0
var clock := 0.0
var quality := 1
var head := SpotLight3D.new()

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
			var k := "_%d_%d" % [floori(a.x / 300), floori(a.z / 300)]
			for layer in [["side", w / 2 + 3, 0.02 + w * 0.0004], ["road" if w > 8 else "lane", w / 2, 0.08 + w * 0.003]]:
				var h: Vector3 = s * layer[1]
				var y := Vector3(0, layer[2] + (segs.size() % 9) * 0.004, 0)
				var e: Vector3 = d * (w / 2)
				quad(layer[0] + k, a - e - h + y, a - e + h + y, b + e + h + y, b + e - h + y, Vector3.UP, 1, (l + w) / 12)
			segs.append([a, d, l, w, str(r[1])])
			if not links.has(key_of(a)): links[key_of(a)] = []
			links[key_of(a)].append(segs[-1])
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
		var k := "_%d_%d" % [floori(pts[0].x / 300), floori(pts[0].y / 300)]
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
			add_child(node)

func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

# har bir mashina bitta mesh: telefonga yengil
func add_box(st: SurfaceTool, size: Vector3, pos: Vector3, c: Color) -> void:
	var b := BoxMesh.new()
	b.size = size
	var a := b.surface_get_arrays(0)
	for i in a[Mesh.ARRAY_INDEX]:
		st.set_color(c)
		st.set_normal(a[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + pos)

func tajik_car(kind: int) -> Node3D:
	var spec: Array = [["e8e4da", 4.1, 0.6, 0.6, "Жигули"], ["b9bec4", 4.4, 0.55, 0.55, "Нексия"], ["15171a", 4.8, 0.6, 0.55, "Camry"], ["f4f4f4", 3.5, 0.75, 0.9, "Дамас"]][kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint_c := Color(spec[0])
	var l: float = spec[1]
	var cab: float = l * (0.9 if kind == 3 else 0.5)
	add_box(st, Vector3(1.8, spec[2], l), Vector3(0, 0.75, 0), paint_c)
	add_box(st, Vector3(1.6, spec[3], cab), Vector3(0, 0.75 + (spec[2] + spec[3]) / 2, -0.2), Color("1a2a3a"))
	add_box(st, Vector3(1.65, 0.1, cab * 0.9), Vector3(0, 0.8 + spec[2] / 2 + spec[3], -0.2), paint_c)
	for x in [-0.9, 0.9]:
		for z in [-0.32, 0.32]:
			add_box(st, Vector3(0.3, 0.7, 0.7), Vector3(x, 0.38, z * l), Color("151515"))
	for x in [-0.6, 0.6]:
		add_box(st, Vector3(0.35, 0.18, 0.06), Vector3(x, 0.8, l / 2), Color("ffffcc"))
		add_box(st, Vector3(0.35, 0.18, 0.06), Vector3(x, 0.8, -l / 2), Color("aa0000"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := mat(Color.WHITE, null, 0.35)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	mi.material_override = m
	mi.set_meta("name", spec[4])
	add_child(mi)
	return mi

func human(n: String) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var model: Node3D = load("res://people/%s.glb" % n).instantiate()
	root.add_child(model)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var part: String = mi.mesh.surface_get_material(i).resource_name.get_slice("_", 1)
			var m := mat(Color.WHITE, load("res://people/%s_%s.%s" % [n, part, "png" if part == "opacity" else "jpg"]))
			if part == "opacity":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.set_surface_override_material(i, m)
	var world := func(b: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 " + b)).origin
	var foot: float = world.call("L Foot").y
	var k: float = 1.55 / (world.call("Head").y - foot)
	model.scale *= k
	model.position.y = 0.15 - foot * k
	var local := func(i: int, dir: Vector3) -> Vector3: return ((sk.global_basis * sk.get_bone_global_pose(i).basis).orthonormalized().inverse() * dir).normalized()
	for side in ["L", "R"]:
		var u := sk.find_bone("Bip01 %s UpperArm" % side)
		var d: Vector3 = (world.call(side + " Forearm") - world.call(side + " UpperArm")).normalized()
		var to := Vector3(signf(d.x) * 0.14, -1, 0).normalized()
		sk.set_bone_pose_rotation(u, sk.get_bone_pose_rotation(u) * Quaternion(local.call(u, d), local.call(u, to)))
	var joints := []
	for b in ["L Thigh", "R Thigh", "L Calf", "R Calf", "L UpperArm", "R UpperArm"]:
		var i := sk.find_bone("Bip01 " + b)
		joints.append([i, sk.get_bone_pose_rotation(i), local.call(i, Vector3.RIGHT)])
	return {"node": root, "sk": sk, "j": joints, "ph": randf() * 6}

func walk_pose(h: Dictionary, moving: bool) -> void:
	var w := sin(h.ph) if moving else 0.0
	var c := cos(h.ph) if moving else 0.0
	var a := [-w * 0.45, w * 0.45, maxf(0, c) * 0.8, maxf(0, -c) * 0.8, w * 0.3, -w * 0.3]
	for i in 6:
		var j: Array = h.j[i]
		h.sk.set_bone_pose_rotation(j[0], j[1] * Quaternion(j[2], a[i]))

func tone(freq: float, loop: bool) -> AudioStreamPlayer:
	var w := AudioStreamWAV.new()
	var data := PackedByteArray()
	for i in (11025 if loop else 5000):
		data.append(int(fmod(i * freq / 22050.0, 1.0) * 80 - 40) & 255)
	w.data = data
	w.mix_rate = 22050
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = 11025
	var p := AudioStreamPlayer.new()
	p.stream = w
	p.volume_db = -16
	add_child(p)
	return p

func key_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.z))

func random_near(minimum: float, maximum: float) -> Array:
	for i in 300:
		var s: Array = segs.pick_random()
		var d: float = s[0].distance_to(car.position)
		if d > minimum and d < maximum: return s
	return segs.pick_random()

func advance(t: Dictionary, dt: float) -> Vector3:
	t.d += t.v * dt
	if t.d > t.s[2]:
		var next: Array = links.get(key_of(t.s[0] + t.s[1] * t.s[2]), [])
		t.s = next.pick_random() if next else random_near(150, 300)
		t.d = 0.0
	var d: Vector3 = t.s[1]
	t.node.rotation.y = atan2(d.x, d.z)
	return t.s[0] + d * t.d - Vector3(d.z, 0, -d.x) * (t.s[3] / 2 + 1.3 if t.has("sk") else minf(3.0, t.s[3] / 4))

func toggle(key: String, names: Array) -> void:
	if vehicle != w124 or absf(v) > 1 or foot: return
	opened[key] = not opened.get(key, false)
	w124.swing(names, opened[key])

func set_quality() -> void:
	quality = (quality + 1) % 3
	cam.far = [220, 330, 500][quality]
	env.fog_depth_end = cam.far - 10
	Engine.max_fps = [30, 60, 60][quality]

func use_door() -> void:
	if vehicle == w124 and absf(v) <= 1:
		w124.swing(["door_fL"], true)
		get_tree().create_timer(0.9).timeout.connect(func(): w124.swing(["door_fL"], false))
	if not foot:
		if absf(v) > 1: return
		foot = true
		v = 0.0
		hero.node.position = car.position + Vector3(cos(yaw), 0, -sin(yaw)) * 1.9
		hero_yaw = yaw
		hero.node.visible = true
		return
	var best: Node3D = car
	var found := -1
	var dist: float = hero.node.position.distance_to(car.position)
	for i in traffic.size():
		var d: float = hero.node.position.distance_to(traffic[i].node.position)
		if d < dist:
			dist = d
			found = i
			best = traffic[i].node
	for p in parked:
		var d: float = hero.node.position.distance_to(p.position)
		if d < dist:
			dist = d
			found = -2
			best = p
	if dist > 5: return
	if best != car:
		var old := vehicle
		var where := car.global_transform
		car.remove_child(old)
		add_child(old)
		old.global_transform = where
		parked.append(old)
		if found >= 0:
			traffic.remove_at(found)
			spawn_car(randi() % 4, 200, 350)
		else:
			parked.erase(best)
		car.global_position = best.global_position
		yaw = best.rotation.y
		car.rotation.y = yaw
		remove_child(best)
		car.add_child(best)
		best.transform = Transform3D()
		vehicle = best
	foot = false
	hero.node.visible = false

func spawn_car(kind: int, a: float, b: float) -> void:
	var s := random_near(a, b)
	traffic.append({"node": tajik_car(kind), "s": s, "d": randf() * s[2], "v": randf_range(7, 12)})

func new_job() -> void:
	var s := random_near(150, 600)
	ring.position = s[0] + Vector3(0, 0.4, 0)

func horn() -> void:
	beep.play()
	for p in people:
		if p.node.position.distance_to(car.position) < 20: p.run = 3.0

func draw_map() -> void:
	var c := Vector2(75, 75)
	var at: Vector3 = hero.node.position if foot else car.position
	map.draw_circle(c, 75, Color(0.04, 0.1, 0.16, 0.8))
	var heading := hero_yaw if foot else yaw
	var turn := func(p: Vector3) -> Vector2: return Vector2(p.x - at.x, p.z - at.z).rotated(heading - PI) * 0.45
	var lines := PackedVector2Array()
	for s in segs:
		if absf(s[0].x - at.x) < 130 and absf(s[0].z - at.z) < 130:
			var a: Vector2 = turn.call(s[0])
			var b: Vector2 = turn.call(s[0] + s[1] * s[2])
			if a.length() < 74 and b.length() < 74:
				lines.append(c + a)
				lines.append(c + b)
	if lines.size(): map.draw_multiline(lines, Color("cfd8e0"), 3.0)
	map.draw_circle(c + turn.call(ring.position).limit_length(68), 6, Color("35ff9a"))
	map.draw_circle(c, 5, Color.RED)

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
	l.add_theme_font_size_override("font_size", 18 if r < 36 else 28)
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
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 70
	env.fog_depth_end = 320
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
	w124 = preload("res://w124.gd").new()
	car.add_child(w124)
	wheels = w124.wheels
	var model: Node3D = w124
	add_child(car)
	var d: Vector3 = start[1]
	car.position = start[0] + Vector3(d.z, 0, -d.x) * 3
	yaw = atan2(d.x, d.z)
	vehicle = model
	for i in 10: spawn_car(i % 4, 20, 250)
	var names := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_05", "Female_Adult_04"]
	for i in 8:
		var p := human(names[i % 4])
		var sg := random_near(5, 80)
		p.merge({"s": sg, "d": randf() * sg[2], "v": randf_range(1.0, 1.5), "run": 0.0})
		people.append(p)
	hero = human(names[0])
	hero.node.visible = false
	var torus := TorusMesh.new()
	torus.inner_radius = 3.0
	torus.outer_radius = 3.6
	ring.mesh = torus
	var green := mat(Color("35ff9a"))
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = green
	add_child(ring)
	new_job()
	engine = tone(70, true)
	engine.play()
	beep = tone(420, false)
	cam.far = 330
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
	button("ESHIK", "door", Vector2(size.x - 290, size.y - 190), 44, layer).pressed.connect(use_door)
	button("BIIP", "horn", Vector2(90, size.y - 220), 40, layer).pressed.connect(horn)
	map.position = Vector2(size.x - 170, 16)
	map.draw.connect(draw_map)
	layer.add_child(map)
	var top := [["4 ESH", func(): toggle("d", ["door_fL", "door_fR", "door_rL", "door_rR"])], ["KAPOT", func(): toggle("h", ["hood"])], ["YUK", func(): toggle("t", ["trunk"])], ["FARA", func(): lights = not lights], ["⇦", func(): blink = 0 if blink == -1 else -1], ["⇨", func(): blink = 0 if blink == 1 else 1], ["SIFAT", set_quality]]
	for i in top.size():
		button(top[i][0], "top%d" % i, Vector2(size.x / 2 - 234 + i * 78, 140), 34, layer).pressed.connect(top[i][1])
	head.position = Vector3(0, 0.8, 2.4)
	head.rotation = Vector3(-0.08, PI, 0)
	head.spot_range = 45
	head.spot_angle = 35
	head.light_energy = 4
	car.add_child(head)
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
	if foot:
		hero_yaw += Input.get_axis("right", "left") * 2.6 * dt
		var go := Input.get_action_strength("gas") * 2.4 - Input.get_action_strength("brake") * 1.2
		hero.node.position += Vector3(sin(hero_yaw), 0, cos(hero_yaw)) * go * dt
		hero.node.rotation.y = hero_yaw
		hero.ph += absf(go) * dt * 2.6
		walk_pose(hero, go != 0)
		return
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
	for w in (wheels if vehicle.is_ancestor_of(wheels[0]) else []): w.rotate_object_local(Vector3.RIGHT, -v * dt / 0.36)

func _process(dt: float) -> void:
	var at: Vector3 = hero.node.position if foot else car.position
	for t in traffic:
		var old_d: float = t.d
		var old_s: Array = t.s
		var pos := advance(t, dt)
		var gap: float = pos.distance_to(at)
		if gap < (9.0 if foot else 3.5):
			t.d = old_d
			t.s = old_s
			if not foot: v *= 0.9
			continue
		t.node.position = pos
		if pos.distance_to(at) > 420:
			t.s = random_near(340, 400)
			t.d = 0.0
	for p in people:
		p.run = maxf(0, p.run - dt)
		var k := 3.0 if p.run > 0 else 1.0
		p.node.position = advance(p, dt * k)
		var far: float = p.node.position.distance_to(at)
		p.node.visible = far < 130
		if far < 60:
			p.ph += dt * k * p.v * 4.6
			walk_pose(p, true)
		if far > 180:
			p.s = random_near(130, 170)
			p.d = 0.0
	if not foot and at.distance_to(ring.position) < 7 and absf(v) < 3:
		if riding: money += 100
		riding = not riding
		new_job()
	engine.pitch_scale = 0.7 + fmod(absf(v), 12.0) / 10.0 + absf(v) / 60.0
	engine.volume_db = -60 if foot else -18
	var h := hero_yaw if foot else yaw
	var f := Vector3(sin(h), 0, cos(h))
	var back := 4.0 if foot else 8.0
	cam.position = cam.position.lerp(at - f * back + Vector3(0, 2.5 if foot else 3.5, 0), 1 - pow(0.004, dt))
	cam.look_at(at + f * 6 + Vector3(0, 1, 0))
	clock += dt
	var flash := fmod(clock, 0.8) < 0.4
	head.visible = lights and vehicle == w124
	w124.glow("head", lights)
	w124.glow("tail", lights or Input.is_action_pressed("brake"))
	w124.glow("indL", blink == -1 and flash)
	w124.glow("indR", blink == 1 and flash)
	for p in w124.fronts: p.rotation.y = steer
	if absf(v) > 2 and opened.values().has(true):
		opened.clear()
		w124.swing(w124.parts.keys(), false)
	slow += dt
	if slow > 0.2:
		slow = 0.0
		hud.text = "%s   %d сомонӣ   %d FPS\n%s · %d m" % ["Piyoda" if foot else "%d km/h %s" % [int(absf(v) * 3.6), "D" if gear > 0 else "R"], money, Engine.get_frames_per_second(), "Yo‘lovchini olib boring" if riding else "Yo‘lovchini oling", int(at.distance_to(ring.position))]
		map.queue_redraw()
	frames += 1
	if OS.has_environment("SHOT"):
		if frames == 20: print("draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if frames == 30:
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
			use_door()
		if frames == 45:
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT") + ".foot.png")
			hero.node.position = traffic[0].node.position + Vector3(1.5, 0, 0)
			use_door()
			print("entered ", not foot, " ", vehicle.get_meta("name", "Ferrari"))
			get_tree().quit()
