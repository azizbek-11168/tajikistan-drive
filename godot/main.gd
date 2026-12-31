extends Node3D
var car: CharacterBody3D
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky := ProceduralSkyMaterial.new()
var hud := Label.new()
var wheels := []
var extras
var fx
var police
var more
var drive_car
var fronts := []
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
var bank: Node3D
var banks: Array = []
var places: Node3D
var npcs: Node3D
var combat_scale := 1.0
var combat: Control
var stick: Control
var lift_btn: Button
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

static func mat(c: Color, tex: Texture2D = null, rough := 0.85) -> StandardMaterial3D:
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

const CH := 250.0
const CARS := ["compact84", "saloon68", "sedan76", "suv90", "wagon79", "hatch79", "cargovan75", "coupe72"]
var roads := {}
var blocks := {}
var loaded := {}
var mats := {}
var crown := SphereMesh.new()
var trunk := CylinderMesh.new()

func cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CH), floori(z / CH))

func build_world() -> void:
	var data = JSON.parse_string(preload("res://geo.gd").map_text())
	place = data.get("place", "Душанбе")
	lat0 = data.get("lat", lat0)
	lon0 = data.get("lon", lon0)
	var way := 0
	for r in data.r:
		var p: Array = r[2]
		var pts: Array[Vector3] = []
		for i in range(0, p.size() - 1, 2):
			var q := Vector3(p[i], 0, p[i + 1])
			if pts.is_empty() or q.distance_to(pts[-1]) >= 1: pts.append(q)
		way += 1
		var prev: Variant = null
		var run := 0.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var d := (b - a).normalized()
			var n := Vector3(d.z, 0, -d.x)
			var miter := func(other: Vector3) -> Vector3:
				var m := (n + Vector3(other.z, 0, -other.x)).normalized()
				return m / maxf(0.5, m.dot(n))
			var na: Vector3 = miter.call((a - pts[i - 1]).normalized()) if i > 0 else n
			var nb: Vector3 = miter.call((pts[i + 2] - b).normalized()) if i < pts.size() - 2 else n
			var sg := [a, d, a.distance_to(b), float(r[0]), str(r[1]), null, prev, na, nb, run, way]
			run += sg[2]
			if prev != null: prev[5] = sg
			prev = sg
			segs.append(sg)
			var k := cell(a.x, a.z)
			if not roads.has(k): roads[k] = []
			roads[k].append(sg)
			if not links.has(key_of(a)): links[key_of(a)] = []
			links[key_of(a)].append(sg)
	for bl in data.b:
		if bl[1].size() < 6: continue
		var k := cell(bl[1][0], bl[1][1])
		if not blocks.has(k): blocks[k] = []
		blocks[k].append(bl)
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
	mats = {"road": mat(Color.WHITE, asphalt.call(true)), "lane": mat(Color.WHITE, asphalt.call(false)), "side": mat(Color("bdb6a8")), "roof": mat(Color("9a4a38"))}
	style = "london" if absf(lon0) < 2 and lat0 > 50 else ("newyork" if lon0 < -60 else ("tokyo" if lon0 > 130 else "asia"))
	var colors: Array = {"asia": ["e6d3b0", "d9a98c", "ece5d6", "d3bd8f"], "london": ["8e4a36", "a15b40", "d6ccbc", "7a4332"], "newyork": ["6e4334", "7d8791", "3f5f78", "b09a7e"], "tokyo": ["e4e4e0", "bfc3c4", "d8d2c4", "9fa6ad"]}[style]
	for i in 4:
		mats["wall%d" % i] = wall_mat(Color(colors[i]))
	mats["base"] = mat(Color.WHITE, paint(256, 64, func(img: Image):
		img.fill(Color(colors[1]).darkened(0.35))
		for x in 4:
			img.fill_rect(Rect2i(x * 64 + 5, 4, 54, 10), Color(["9b1c1c", "1d4e89", "0b6b3a", "8a4b12"][x]))
			img.fill_rect(Rect2i(x * 64 + 6, 18, 52, 40), Color("cfd6da"))
			img.fill_rect(Rect2i(x * 64 + 8, 20, 30, 36), Color("33495c"))
			img.fill_rect(Rect2i(x * 64 + 41, 20, 15, 44), Color("3a2a20"))))
	mats["trim"] = mat(Color(colors[2]).lightened(0.15))
	mats["roof"] = mat(Color({"asia": "4f7a68", "london": "454a52", "newyork": "55504b", "tokyo": "6b7278"}[style]), null, 0.6)
	crown.radius = 2.0
	crown.height = 3.6
	crown.radial_segments = 8
	crown.rings = 4
	trunk.top_radius = 0.15
	trunk.bottom_radius = 0.25
	trunk.height = 3.0
	trunk.radial_segments = 6

var busy := false
var place := ""
var lat0 := 38.5765
var lon0 := 68.7866
var net
var slice := 0
var building := Vector2i.MAX

func pause_if(slow: bool) -> void:
	if slow and Time.get_ticks_usec() - slice > 6000:
		var mine := tools
		await get_tree().process_frame
		tools = mine
		slice = Time.get_ticks_usec()

var style := "asia"

func wall_mat(base: Color) -> StandardMaterial3D:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	facade(img, base)
	var rough := Image.create(256, 256, false, Image.FORMAT_L8)
	var height := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var c := img.get_pixel(x, y)
			var glass := c.b > c.r + 0.08
			rough.set_pixel(x, y, Color(0.45, 0.45, 0.45) if glass else Color(0.9, 0.9, 0.9))
			var h := 0.15 if glass else c.get_luminance()
			height.set_pixel(x, y, Color(h, h, h))
			if not glass:
				img.set_pixel(x, y, c * (0.94 + randf() * 0.1))
	height.bump_map_to_normal_map(4.0)
	for t in [img, rough, height]: t.generate_mipmaps()
	var m := mat(Color.WHITE, ImageTexture.create_from_image(img), 1.0)
	m.roughness_texture = ImageTexture.create_from_image(rough)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(height)
	return m

# bitta qavat 3.2 m, rasmda 4 qavat x 4 deraza
func facade(img: Image, base: Color) -> void:
	img.fill(base)
	if style == "london" or (style == "newyork" and base.r > base.b):
		for y in range(0, 256, 5):
			img.fill_rect(Rect2i(0, y, 256, 1), base.lightened(0.18))
	for y in 4:
		img.fill_rect(Rect2i(0, y * 64 + 59, 256, 5), base.lightened(0.3))
		img.fill_rect(Rect2i(0, y * 64 + 63, 256, 1), base.darkened(0.4))
		for x in 4:
			var o := Vector2i(x * 64, y * 64)
			var wide := 44 if style == "tokyo" else 30
			var left := (64 - wide) / 2
			img.fill_rect(Rect2i(o + Vector2i(left - 3, 9), Vector2i(wide + 6, 46)), base.lightened(0.45))
			if style == "asia":
				img.fill_rect(Rect2i(o + Vector2i(left - 6, 5), Vector2i(wide + 12, 4)), base.darkened(0.2))
			for r in 40:
				img.fill_rect(Rect2i(o + Vector2i(left, 12 + r), Vector2i(wide, 1)), Color("7d9db8").lerp(Color("1c2b3a"), r / 40.0))
			if (x * 3 + y * 5) % 7 < 2:
				img.fill_rect(Rect2i(o + Vector2i(left, 12), Vector2i(wide / 2, 40)), Color("c9b89a"))
			img.fill_rect(Rect2i(o + Vector2i(31, 12), Vector2i(2, 40)), Color("e8e8e4"))
			img.fill_rect(Rect2i(o + Vector2i(left, 25), Vector2i(wide, 2)), Color("e8e8e4"))
			img.fill_rect(Rect2i(o + Vector2i(left - 5, 54), Vector2i(wide + 10, 3)), base.darkened(0.3))

func house(pts: PackedVector2Array, h: float) -> void:
	var key := "wall%d" % (absi(int(pts[0].x + pts[0].y)) % 4)
	var cw := Geometry2D.is_polygon_clockwise(pts)
	var at := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
	var mid := Vector2.ZERO
	for p in pts: mid += p / pts.size()
	var hip := (style == "asia" or style == "london") and h <= 14 and pts.size() <= 6
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var e := (b - a).normalized()
		var n2 := Vector2(e.y, -e.x) * (-1.0 if cw else 1.0)
		var n := Vector3(n2.x, 0, n2.y)
		var len := a.distance_to(b)
		var tiles := maxf(1, roundf(len / 12))
		var low := minf(3.6, h)
		quad("base", at.call(a, 0), at.call(b, 0), at.call(b, low), at.call(a, low), n, tiles, 1.0)
		if h > low:
			quad(key, at.call(a, low), at.call(b, low), at.call(b, h), at.call(a, h), n, tiles, (h - low) / 12.8)
		var a2 := a + n2 * 0.3
		var b2 := b + n2 * 0.3
		quad("trim", at.call(a2, h - 0.4), at.call(b2, h - 0.4), at.call(b2, h + 0.1), at.call(a2, h + 0.1), n, 1, 1)
		quad("trim", at.call(a, h + 0.1), at.call(b, h + 0.1), at.call(b2, h + 0.1), at.call(a2, h + 0.1), Vector3.UP, 1, 1)
		if style == "asia" and len > 9:
			var bay := len / (tiles * 4)
			for t in int(tiles):
				var p0 := a + e * bay * (t * 4 + 1)
				var p1 := p0 + e * bay
				var o0 := p0 + n2 * 0.9
				var o1 := p1 + n2 * 0.9
				var y := h - 3.05
				while y > 3.6:
					quad("trim", at.call(o0, y), at.call(o1, y), at.call(o1, y + 1.0), at.call(o0, y + 1.0), n, 1, 1)
					quad("trim", at.call(p0, y), at.call(o0, y), at.call(o0, y + 1.0), at.call(p0, y + 1.0), Vector3(-e.x, 0, -e.y), 1, 1)
					quad("trim", at.call(o1, y), at.call(p1, y), at.call(p1, y + 1.0), at.call(o1, y + 1.0), Vector3(e.x, 0, e.y), 1, 1)
					quad("trim", at.call(p0, y), at.call(p1, y), at.call(o1, y), at.call(o0, y), Vector3.UP, 1, 1)
					y -= 3.2
		if hip:
			tri("roof", at.call(a2, h + 0.12), at.call(b2, h + 0.12), at.call(mid, h + 2.4), n + Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	if not hip:
		var idx := Geometry2D.triangulate_polygon(pts)
		for i in range(0, idx.size(), 3):
			tri("roof", at.call(pts[idx[i]], h), at.call(pts[idx[i + 1]], h), at.call(pts[idx[i + 2]], h), Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

func load_chunk(c: Vector2i, slow := false) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	loaded[c] = root
	busy = true
	building = c
	slice = Time.get_ticks_usec()
	fx.walls[c] = []
	for bl in blocks.get(c, []):
		var poly := PackedVector2Array()
		for i in range(0, bl[1].size(), 2): poly.append(Vector2(bl[1][i], bl[1][i + 1]))
		fx.add_wall(c, poly)
	tools = {}
	var trees: Array[Vector3] = []
	var done := 0
	for sg in roads.get(c, []):
		var a: Vector3 = sg[0]
		var d: Vector3 = sg[1]
		var l: float = sg[2]
		var w: float = sg[3]
		var b := a + d * l
		var side := Vector3(d.z, 0, -d.x)
		for layer in [["side", w / 2 + 2.6, 0.02 + w * 0.0008], ["road" if w > 8 else "lane", w / 2, 0.07 + w * 0.004]]:
			var y := Vector3(0, layer[2] + (sg[10] % 11) * 0.0015, 0)
			var a0: Vector3 = a - (d * w / 2 if sg[6] == null else Vector3.ZERO)
			var b0: Vector3 = b + (d * w / 2 if sg[5] == null else Vector3.ZERO)
			var h: float = layer[1]
			var v0: float = sg[9] / 12.0
			var v1: float = (sg[9] + l) / 12.0
			var p0: Vector3 = a0 - sg[7] * h + y
			var p1: Vector3 = a0 + sg[7] * h + y
			var p2: Vector3 = b0 + sg[8] * h + y
			var p3: Vector3 = b0 - sg[8] * h + y
			tri(layer[0], p0, p1, p2, Vector3.UP, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1))
			tri(layer[0], p0, p2, p3, Vector3.UP, Vector2(0, v0), Vector2(1, v1), Vector2(0, v1))
		for j in range(10, int(l), 22 if w > 8 else 34):
			for k in [-1, 1]:
				var tp: Vector3 = a + d * j + side * k * (w / 2 + 2.0)
				if not extras.on_road(tp, c, 1.2) and not fx.solid(tp) and not covered(tp): trees.append(tp)
		done += 1
		if done % 6 == 0: await pause_if(slow)
	for bl in blocks.get(c, []):
		var h: float = bl[0]
		var p: Array = bl[1]
		var pts := PackedVector2Array()
		for i in range(0, p.size(), 2): pts.append(Vector2(p[i], p[i + 1]))
		house(pts, maxf(h, 5.0))
		done += 1
		if done % 20 == 0: await pause_if(slow)
	for key in tools:
		var mi := MeshInstance3D.new()
		if key.begins_with("wall"): tools[key].generate_tangents()
		mi.mesh = tools[key].commit()
		mi.material_override = mats[key]
		root.add_child(mi)
		await pause_if(slow)
	fx.plant(root, trees)
	await pause_if(slow)
	await extras.decorate(root, c, slow)
	busy = false
	building = Vector2i.MAX
	return root

# har kadrda ko'pi bilan bitta bo'lak: qotib qolmaydi
func stream(at: Vector3, all := false) -> void:
	var c := cell(at.x, at.z)
	if all:
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				if not loaded.has(c + Vector2i(x, y)): load_chunk(c + Vector2i(x, y))
		return
	var ahead := cell(at.x + sin(yaw) * v * 4.0, at.z + cos(yaw) * v * 4.0)
	var removed := 0
	for k in loaded.keys():
		if k != building and far_from(k, c) > 2 and far_from(k, ahead) > 1:
			loaded[k].queue_free()
			loaded.erase(k)
			fx.walls.erase(k)
			removed += 1
			if removed >= 2: break
	if busy: return
	for center in [c, ahead]:
		for r in 3:
			if center == ahead and r == 2: break
			for x in range(-r, r + 1):
				for y in range(-r, r + 1):
					var k: Vector2i = center + Vector2i(x, y)
					if not loaded.has(k):
						load_chunk(k, true)
						return

func far_from(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

func nearby(at: Vector3, r: int) -> Array:
	var out := []
	var c := cell(at.x, at.z)
	for x in range(-r, r + 1):
		for y in range(-r, r + 1): out.append_array(roads.get(c + Vector2i(x, y), []))
	return out

# tayyor 3D mashinalar (mcfletch/blender-vehicles, CC0)
func make_car(n: String, hi: bool) -> Node3D:
	var holder := Node3D.new()
	var m: Node3D = load("res://cars/%s%s.glb" % [n, "" if hi else "_lo"]).instantiate()
	m.rotation.y = PI
	holder.add_child(m)
	holder.set_meta("name", n)
	holder.set_meta("hi", hi)
	add_child(holder)
	return holder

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

static func new_human(n: String) -> Dictionary:
	var root := Node3D.new()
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
	return {"node": root, "model": model, "sk": sk}

static func fit_human(h: Dictionary) -> void:
	var model: Node3D = h.model
	var sk: Skeleton3D = h.sk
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
	h.j = joints
	h.ph = randf() * 6

func human(n: String) -> Dictionary:
	var h := new_human(n)
	add_child(h.node)
	fit_human(h)
	return h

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
	var pool := nearby(car.position, int(maximum / CH) + 1)
	if pool.is_empty(): pool = segs
	for i in 60:
		var s: Array = pool.pick_random()
		var d: float = s[0].distance_to(car.position)
		if d > minimum and d < maximum: return s
	return pool.pick_random()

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
		# eski mashinalar to'planib xotirani to'ldirmasin
		while parked.size() > 4:
			var gone: Node3D = parked[1] if parked[0] == w124 else parked[0]
			parked.erase(gone)
			gone.queue_free()
		if found >= 0:
			traffic.remove_at(found)
			spawn_car(randi(), 200, 350)
		else:
			parked.erase(best)
		car.global_position = best.global_position
		yaw = best.rotation.y
		if best.has_meta("hi") and not best.get_meta("hi"):
			var full := make_car(best.get_meta("name"), true)
			best.queue_free()
			best = full
		car.rotation.y = yaw
		remove_child(best)
		car.add_child(best)
		best.transform = Transform3D()
		vehicle = best
		set_wheels()
	foot = false
	hero.node.visible = false

# yo'llar bilan darhol boshlaymiz, binolar orqa fonda keladi
func load_buildings() -> void:
	if not FileAccess.file_exists("user://active.json"): return
	var geo: Node = preload("res://geo.gd").new()
	add_child(geo)
	var data: Dictionary = await geo.fetch(lat0, lon0, "buildings")
	if data.is_empty(): return
	for bl in data.b:
		if bl[1].size() < 6: continue
		var k := cell(bl[1][0], bl[1][1])
		if not blocks.has(k): blocks[k] = []
		blocks[k].append(bl)
	while busy: await get_tree().process_frame
	for k in loaded.keys():
		loaded[k].queue_free()
		loaded.erase(k)

func select_car(n: String) -> void:
	var nu: Node3D = w124 if n == "W124" else make_car(n, true)
	if nu == vehicle: return
	if nu.get_parent(): nu.get_parent().remove_child(nu)
	if vehicle == w124:
		car.remove_child(w124)
		parked.erase(w124)
	else:
		vehicle.queue_free()
	parked.erase(nu)
	car.add_child(nu)
	nu.transform = Transform3D()
	vehicle = nu
	set_wheels()

# W124 daraxtdan tashqarida qolsa, sahna bilan o'chmaydi: xotira oqardi
func _exit_tree() -> void:
	Profile.write()
	# ko'cha bo'laklari bir-biriga bog'langan: uzilmasa xotiradan o'chmaydi
	for s in segs:
		s[5] = null
		s[6] = null
	if is_instance_valid(w124) and w124.get_parent() == null:
		w124.free()

func more_fuel() -> float: return extras.fuel
func more_damage() -> float: return extras.damage
func wallet(r: Dictionary) -> void: extras.wallet(r)

# joystik tugmalar turgan qatlamga qo'yiladi
func stick_ui() -> void:
	for layer in find_children("*", "CanvasLayer", true, false):
		if layer.get_children().any(func(n): return n is TouchScreenButton and n.action == "gas"):
			layer.add_child(stick)
			combat = preload("res://combat.gd").new()
			combat.g = self
			layer.add_child(combat)
			combat_scale = combat.guard_scale
			npcs = preload("res://npc.gd").new()
			add_child(npcs)
			npcs.setup(self)
			return

func covered(p: Vector3) -> bool:
	return places.covers(p, 1.0) or banks.any(func(b): return b.covers(p))

func set_wheels() -> void:
	if vehicle == w124:
		wheels = w124.wheels
		fronts = w124.fronts
		return
	wheels = []
	fronts = []
	for n in vehicle.find_children("*wheel*", "Node3D", true, false):
		if n.name.ends_with("steer"): 
			if "front" in n.name: fronts.append(n)
		else: wheels.append(n)

func spawn_car(kind: int, a: float, b: float) -> void:
	var s := random_near(a, b)
	traffic.append({"node": make_car(CARS[kind % CARS.size()], false), "s": s, "d": randf() * s[2], "v": randf_range(7, 12)})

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
	for s in nearby(at, 1):
		if absf(s[0].x - at.x) < 130 and absf(s[0].z - at.z) < 130:
			var a: Vector2 = turn.call(s[0])
			var b: Vector2 = turn.call(s[0] + s[1] * s[2])
			if a.length() < 74 and b.length() < 74:
				lines.append(c + a)
				lines.append(c + b)
	if lines.size(): map.draw_multiline(lines, Color("cfd8e0"), 3.0)
	for i in range(1, extras.route.size()):
		var ra: Vector2 = turn.call(extras.route[i - 1])
		var rb: Vector2 = turn.call(extras.route[i])
		if ra.length() < 74 and rb.length() < 74: map.draw_line(c + ra, c + rb, Color("35ff9a"), 4.0)
	map.draw_circle(c + turn.call(ring.position).limit_length(68), 6, Color("35ff9a"))
	map.draw_circle(c, 5, Color.RED)
	if police and police.cop: map.draw_circle(c + turn.call(police.cop.position).limit_length(68), 6, Color("3b82f6"))

func button(text: String, action: String, pos: Vector2, r: float, layer: CanvasLayer) -> TouchScreenButton:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var b := TouchScreenButton.new()
	var shape := CircleShape2D.new()
	shape.radius = r
	b.shape = shape
	b.action = action
	b.passby_press = true
	b.position = pos
	var pic := "res://ui/%s.png" % action
	if ResourceLoader.exists(pic):
		var sp := Sprite2D.new()
		sp.texture = load(pic)
		sp.scale = Vector2.ONE * (2.1 * r / sp.texture.get_height())
		if action in ["left", "right"]: sp.scale = Vector2.ONE * (2.1 * r / sp.texture.get_width())
		b.add_child(sp)
	else:
		var ring_color := Color({"gas": "22c55e", "brake": "ef4444"}.get(action, "14c8ff"))
		for d in [[1.0, ring_color], [0.91, Color(0.03, 0.07, 0.15, 0.92)]]:
			var bg := Polygon2D.new()
			var pts := PackedVector2Array()
			for i in 48: pts.append(Vector2.from_angle(i * TAU / 48) * r * d[0])
			bg.polygon = pts
			bg.color = d[1]
			b.add_child(bg)
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", int(r * 0.42))
		l.size = Vector2(r, r) * 2
		l.position = -Vector2(r, r)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	b.pressed.connect(func(): b.modulate = Color(1.4, 1.4, 1.4))
	b.released.connect(func(): b.modulate = Color.WHITE)
	layer.add_child(b)
	return b

const Chars = preload("res://chars.gd")
const Profile = preload("res://profile.gd")
var play_t := 0.0

func saved_char() -> String:
	var f := ConfigFile.new()
	f.load("user://save.cfg")
	return f.get_value("s", "char", "Male_Adult_01")

func _ready() -> void:
	Profile.apply()
	Profile.roll()
	build_world()
	fx = preload("res://fx.gd").new()
	add_child(fx)
	fx.setup(self)
	extras = preload("res://extras.gd").new()
	add_child(extras)
	extras.prepare(self)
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
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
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
	for s in nearby(Vector3.ZERO, 2):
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
	if start.is_empty():
		for s in segs:
			if start.is_empty() or s[0].length() < start[0].length(): start = s
	var d: Vector3 = start[1]
	# hamma bir nuqtada paydo bo'lmasin: markazdagi tasodifiy ko'cha
	var spots := nearby(Vector3.ZERO, 2).filter(func(s): return s[3] > 10 and s[2] > 20)
	if not spots.is_empty():
		start = spots.pick_random()
		d = start[1]
	car.position = start[0] + Vector3(d.z, 0, -d.x) * 3
	yaw = atan2(d.x, d.z)
	vehicle = model
	fronts = w124.fronts
	for i in 2:
		var one: Node3D = preload("res://bank.gd").new()
		add_child(one)
		one.setup(self)
		banks.append(one)
	bank = banks[0]
	places = preload("res://places.gd").new()
	add_child(places)
	places.setup(self)
	var ui := CanvasLayer.new()
	add_child(ui)
	stick = preload("res://joystick.gd").new()
	stick.g = self
	lift_btn = Button.new()
	lift_btn.position = Vector2(850, 10)
	lift_btn.size = Vector2(170, 56)
	lift_btn.focus_mode = Control.FOCUS_NONE
	lift_btn.pressed.connect(bank.lift)
	ui.add_child(lift_btn)
	stick_ui.call_deferred()
	stream(car.position, true)
	for i in 7: spawn_car(i, 20, 250)
	var names := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_05", "Female_Adult_04"]
	for i in 8:
		var p := human(names[i % 4])
		var sg := random_near(5, 80)
		p.merge({"dir": [-1, 1].pick_random(), "side": [-1, 1].pick_random(), "s": sg, "d": randf() * sg[2], "v": randf_range(1.0, 1.5), "run": 0.0})
		people.append(p)
	hero = Chars.make(self, saved_char())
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
	cam.near = 0.4
	cam.fov = 65
	add_child(cam)
	cam.position = car.position - d * 8 + Vector3(0, 3.5, 0)
	var layer := CanvasLayer.new()
	add_child(layer)
	var size := get_viewport().get_visible_rect().size
	var W := size.x
	var H := size.y
	button("◀", "left", Vector2(95, H - 90), 66, layer)
	button("▶", "right", Vector2(245, H - 90), 66, layer)
	button("GAZ", "gas", Vector2(W - 95, H - 100), 74, layer)
	button("TOR", "brake", Vector2(W - 260, H - 80), 62, layer)
	var gb := button("D/R", "gear", Vector2(W - 75, H - 235), 42, layer)
	gb.pressed.connect(func():
		if absf(v) < 1: gear = -gear)
	button("ESHIK", "door", Vector2(W - 180, H - 205), 42, layer).pressed.connect(use_door)
	button("BIIP", "horn", Vector2(95, H - 215), 38, layer).pressed.connect(horn)
	button("FARA", "lamp", Vector2(W - 60, 210), 34, layer).pressed.connect(func(): lights = not lights)
	button("TUN", "night", Vector2(W - 140, 210), 34, layer).pressed.connect(toggle_night)
	map.position = Vector2(size.x - 170, 16)
	map.draw.connect(draw_map)
	layer.add_child(map)
	extras.start()
	police = preload("res://police.gd").new()
	add_child(police)
	police.setup(self)
	more = preload("res://more.gd").new()
	add_child(more)
	more.setup(self)
	drive_car = preload("res://car.gd").new()
	add_child(drive_car)
	drive_car.setup(self)
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	select_car(cfg.get_value("s", "car", "W124"))
	if cfg.has_section_key("s", "color"): w124.paint.albedo_color = cfg.get_value("s", "color")
	net = preload("res://net.gd").new()
	net.g = self
	var srv: String = cfg.get_value("s", "server", "")
	net.url = "" if srv == "-" else (srv if srv != "" else "wss://xuss.net:20127")
	if OS.has_environment("SHOT"): net.url = ""
	net.user = cfg.get_value("s", "name", "Haydovchi")
	add_child(net)
	load_buildings()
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
	extras.apply()

func _physics_process(dt: float) -> void:
	if foot:
		var j: Vector2 = stick.value
		hero_yaw += (Input.get_axis("right", "left") - j.x) * 2.4 * Profile.setting("sens", 1.0) * dt
		var go := Input.get_action_strength("gas") * 3.0 - Input.get_action_strength("brake") * 1.4
		if j.y != 0: go = -j.y * (3.4 if j.y < 0 else 1.6)
		if combat and combat.crouch: go *= 0.45
		var step: Vector3 = hero.node.position + Vector3(sin(hero_yaw), 0, cos(hero_yaw)) * go * dt
		if not fx.solid(step): hero.node.position = step
		hero.node.position.y = bank.ground(hero.node.position) + (combat.jump if combat else 0.0)
		hero.node.rotation.y = hero_yaw
		Chars.play(hero, "idle" if go == 0 else ("run" if absf(go) > 2.6 else "walk"))
		return
	var sp: Array = drive_car.spec()
	if Input.is_action_pressed("gas"): v += gear * (sp[0] * (1 - pow(absf(v) / sp[1], 2)) if gear > 0 else 4.0 * (1 - absf(v) / 9)) * dt
	v = move_toward(v, 0.0, (sp[2] if Input.is_action_pressed("brake") else 0.5 + v * v * 0.0006) * dt)
	var want: float = Input.get_axis("right", "left") * 0.55 * Profile.setting("sens", 1.0) / (1 + absf(v) * 0.06)
	steer = lerpf(steer, want, minf(1, dt * 6))
	Profile.add("km", absf(v) * dt / 1000.0)
	var rate := v * tan(steer) / float(drive_car.spec()[3])
	var limit := 9.0 / maxf(1, absf(v))
	yaw += clampf(rate, -limit, limit) * dt
	car.rotation.y = yaw
	fx.drive(dt)
	for w in wheels: w.rotate_object_local(Vector3.RIGHT, -v * dt / 0.36)

func _process(dt: float) -> void:
	lift_btn.visible = foot and bank.inside
	lift_btn.text = "LIFT · %s" % ("Seyf" if bank.floor_no < 0 else "%d-qavat" % (bank.floor_no + 1))
	stream(hero.node.position if foot else car.position)
	var at: Vector3 = hero.node.position if foot else car.position
	for t in traffic:
		var old_d: float = t.d
		var old_s: Array = t.s
		var pos := advance(t, dt)
		var gap: float = pos.distance_to(at)
		if gap < (9.0 if foot else 3.5) or extras.must_stop(t):
			t.d = old_d
			t.s = old_s
			if not foot and gap < 3.5 and absf(v) > 3:
				var mid: Vector3 = (car.position + t.node.position) / 2
				fx.cool = 0.0
				fx.dent(t.node, mid, absf(v))
				fx.cool = 0.0
				fx.dent(vehicle, mid, absf(v))
				v = -v * 0.3
				police.wanted("Avariya qildingiz.")
			continue
		t.node.position = pos
		if pos.distance_to(at) > 420:
			t.s = random_near(340, 400)
			t.d = 0.0
	for p in people:
		p.run = maxf(0, p.run - dt)
		var k := 3.0 if p.run > 0 else 1.0
		fx.walk(p, dt * k)
		var far: float = p.node.position.distance_to(at)
		p.node.visible = far < 130
		if far < 60:
			p.ph += dt * k * p.v * 4.6
			walk_pose(p, true)
		if far > 180:
			p.s = random_near(130, 170)
			p.node.position = p.s[0] + Vector3(0, 0, 500)
			p.d = 0.0
	if not foot and at.distance_to(ring.position) < 7 and absf(v) < 3:
		if riding:
			money += 100
			Profile.add("passengers")
		riding = not riding
		new_job()
	engine.volume_db = -60 if foot else -18
	var h := hero_yaw if foot else yaw
	var f := Vector3(sin(h), 0, cos(h))
	var back: float = ((2.4 if bank.inside else 4.0) if foot else 8.0) * Profile.setting("cam", 1.0)
	cam.position = cam.position.lerp(fx.camera(at, at - f * back + Vector3(0, 2.5 if foot else 3.5, 0)), 1 - pow(0.001, dt))
	cam.look_at(at + f * 6 + Vector3(0, 1, 0))
	clock += dt
	play_t += dt
	if play_t >= 10.0:
		Profile.add("minutes", play_t / 60.0)
		play_t = 0.0
		Profile.write()
	var flash := fmod(clock, 0.8) < 0.4
	head.visible = lights and vehicle == w124
	w124.glow("head", lights)
	w124.glow("tail", lights or Input.is_action_pressed("brake"))
	w124.glow("indL", blink == -1 and flash)
	w124.glow("indR", blink == 1 and flash)
	for p in fronts: p.rotation.y = steer
	if absf(v) > 2 and opened.values().has(true):
		opened.clear()
		w124.swing(w124.parts.keys(), false)
	slow += dt
	if slow > 0.2:
		slow = 0.0
		hud.text = net.status() + "   " if net and net.url != "" else ""
		hud.text += "%s   %d сомонӣ\n%s · %d m" % ["Piyoda" if foot else "%d km/h %s" % [int(absf(v) * 3.6), "D" if gear > 0 else "R"], money, "Yo‘lovchini olib boring" if riding else "Yo‘lovchini oling", int(at.distance_to(ring.position))]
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
			print("entered ", not foot, " ", vehicle.get_meta("name", "?"), " wheels ", wheels.size(), " chunks ", loaded.size())
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT") + ".car.png")
			get_tree().quit()
