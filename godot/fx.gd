extends Node
var g
var walls := {}
var fixed: Array = []
var crowns: Array[Mesh] = []
var leaves := CPUParticles3D.new()
var cool := 0.0

func setup(game) -> void:
	g = game
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for i in 420:
		var p := Vector2(64, 64) + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 58
		var c := Color.from_hsv(0.27, 0.0, randf_range(0.55, 1.0))
		for x in range(-6, 7):
			for y in range(-3, 4):
				if x * x / 36.0 + y * y / 9.0 <= 1: img.set_pixel(clampi(int(p.x) + x, 0, 127), clampi(int(p.y) + y, 0, 127), c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	# 4 xil daraxt: chinor, terak, keng soyali, kuzgi
	for k in [[Vector3(2.0, 1.8, 2.0), "4c8a2e"], [Vector3(0.9, 3.2, 0.9), "3d7a35"], [Vector3(2.8, 1.3, 2.8), "6a9a32"], [Vector3(1.8, 1.6, 1.8), "d08a22"]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 16:
			var q := QuadMesh.new()
			q.size = Vector2(2.4, 2.4)
			var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
			st.append_from(q, 0, Transform3D(Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))), dir * k[0] * 0.65))
		var m: ArrayMesh = st.commit()
		var mt: StandardMaterial3D = g.mat(Color(k[1]), tex)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		mt.emission_enabled = true
		mt.emission = Color(k[1]) * 0.22
		m.surface_set_material(0, mt)
		crowns.append(m)
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.14, 0.09)
	var lm: StandardMaterial3D = g.mat(Color.WHITE)
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.vertex_color_use_as_albedo = true
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leaf.material = lm
	leaves.mesh = leaf
	leaves.amount = 90
	leaves.lifetime = 5.0
	leaves.preprocess = 4.0
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(16, 1.5, 16)
	leaves.direction = Vector3(1, -0.3, 0)
	leaves.gravity = Vector3(0.3, -0.7, 0.2)
	leaves.initial_velocity_min = 0.3
	leaves.initial_velocity_max = 1.2
	leaves.angular_velocity_min = -220
	leaves.angular_velocity_max = 220
	leaves.particle_flag_rotate_y = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("e0a020"), Color("c2561b")])
	leaves.color_initial_ramp = ramp
	g.add_child(leaves)

func plant(root: Node3D, trees: Array) -> void:
	var groups := [[], [], [], []]
	var stems := []
	for t in trees:
		var k := absi(int(t.x * 7 + t.z * 3)) % 4
		var s := randf_range(0.8, 1.25)
		groups[k].append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s), t + Vector3(0, [4.4, 5.6, 4.0, 4.2][k] * s, 0)))
		stems.append(Transform3D(Basis().scaled(Vector3(s, s, s)), t + Vector3(0, 1.6 * s, 0)))
	for i in 5:
		var list: Array = stems if i == 4 else groups[i]
		if list.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g.trunk if i == 4 else crowns[i]
		mm.instance_count = list.size()
		for j in list.size(): mm.set_instance_transform(j, list[j])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		if i == 4: n.material_override = g.mat(Color("5b4030"))
		root.add_child(n)

# binolar: tekshiruv 2D shakllar bo'yicha, ichidan o'tib bo'lmaydi
func solid(p: Vector3) -> bool:
	for poly in fixed:
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly): return true
	var c: Vector2i = g.cell(p.x, p.z)
	var q := Vector2(p.x, p.z)
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for w in walls.get(c + Vector2i(x, y), []):
				if w[0].has_point(q) and Geometry2D.is_point_in_polygon(q, w[1]): return true
	return false

func add_wall(c: Vector2i, pts: PackedVector2Array) -> void:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts: r = r.expand(p)
	if not walls.has(c): walls[c] = []
	walls[c].append([r, pts])

# mashina atrofidagi binolarni bir marta yig'ib olamiz
func around(pos: Vector3, r: float) -> Array:
	var c: Vector2i = g.cell(pos.x, pos.z)
	var area := Rect2(pos.x - r, pos.z - r, r * 2, r * 2)
	var out := []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for w in walls.get(c + Vector2i(x, y), []):
				if w[0].intersects(area): out.append(w[1])
	out.append_array(fixed)
	return out

# kuzov to'rtburchagi bino shakli bilan kesishsa, tegish nuqtasini qaytaradi
func touching(pos: Vector3, yaw: float, near: Array) -> Variant:
	var b := Basis(Vector3.UP, yaw)
	var body := PackedVector2Array()
	for o in [Vector3(0.95, 0, 2.4), Vector3(-0.95, 0, 2.4), Vector3(-0.95, 0, -2.4), Vector3(0.95, 0, -2.4)]:
		var p: Vector3 = pos + b * o
		body.append(Vector2(p.x, p.z))
	for poly in near:
		var cross := Geometry2D.intersect_polygons(body, poly)
		if cross.size():
			var q: Vector2 = cross[0][0]
			return Vector3(q.x, 0, q.y)
	return null

# cheklangan qidiruv: hech qachon o'yinni qotirmaydi
func unstick(pos: Vector3, yaw: float) -> Vector3:
	var near := around(pos, 30)
	for r in [1.0, 2.0, 3.5, 5.0, 8.0, 12.0, 18.0]:
		for a in 8:
			var p: Vector3 = pos + Vector3(cos(a * TAU / 8), 0, sin(a * TAU / 8)) * r
			if touching(p, yaw, near) == null: return p
	var best := pos
	var dist := INF
	for s in g.nearby(pos, 1):
		var d: float = pos.distance_squared_to(s[0])
		if d < dist:
			dist = d
			best = s[0]
	return best

func drive(dt: float) -> void:
	var car: Node3D = g.car
	var near := around(car.position, 6 + absf(g.v) * dt)
	if touching(car.position, car.rotation.y, near) != null:
		car.position = unstick(car.position, car.rotation.y)
		near = around(car.position, 6 + absf(g.v) * dt)
	var steps := maxi(1, ceili(absf(g.v) * dt / 0.4))
	for i in steps:
		var next: Vector3 = car.position + Vector3(sin(g.yaw), 0, cos(g.yaw)) * g.v * dt / steps
		var hit: Variant = touching(next, g.yaw, near)
		if hit == null:
			car.position = next
			car.rotation.y = g.yaw
		elif touching(next, car.rotation.y, near) == null:
			car.position = next
			g.yaw = car.rotation.y
		else:
			if absf(g.v) > 3: dent(g.vehicle, hit, absf(g.v))
			if absf(g.v) > 12: g.police.wanted("Binoga urildingiz.")
			g.v = -g.v * 0.25
			g.yaw = car.rotation.y
			break

# pachaqlanish: zarba joyiga yaqin nuqtalar ichkariga bosiladi
func dent(node: Node3D, at: Vector3, speed: float) -> void:
	if cool > 0: return
	cool = 0.4
	at.y = 0.7
	if g.more: g.more.hit(at)
	var depth := clampf(speed / 45.0, 0.1, 0.45)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var src: Mesh = mi.mesh
		var local: Vector3 = mi.global_transform.affine_inverse() * at
		var inward: Vector3 = (mi.global_transform.affine_inverse() * (node.global_position + Vector3(0, 0.7, 0)) - local).normalized()
		var out := ArrayMesh.new()
		var changed := false
		for s in src.get_surface_count():
			var a := src.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				var d := v[i].distance_to(local)
				if d < 1.3:
					var crumple := 0.7 + 0.6 * absf(sin(v[i].x * 23 + v[i].y * 31 + v[i].z * 17))
					v[i] += inward * depth * (1 - d / 1.3) * crumple
					changed = true
			a[Mesh.ARRAY_VERTEX] = v
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(s, src.surface_get_material(s))
		if changed:
			if not mi.has_meta("orig"): mi.set_meta("orig", src)
			mi.mesh = out

func repair() -> void:
	for mi in g.vehicle.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("orig"): mi.mesh = mi.get_meta("orig")

# odam o'z ko'chasining trotuarida yuradi, oxirida orqaga qaytadi
func walk(p: Dictionary, dt: float) -> void:
	p.d += p.v * p.dir * dt
	var s: Array = p.s
	if p.d > s[2] or p.d < 0:
		var nb: Variant = s[5] if p.d > s[2] else s[6]
		if nb != null:
			p.s = nb
			p.d = 0.0 if p.dir > 0 else nb[2]
		else:
			p.dir = -p.dir
			p.d = clampf(p.d, 0, s[2])
		s = p.s
	var d: Vector3 = s[1]
	var goal: Vector3 = s[0] + d * p.d + Vector3(d.z, 0, -d.x) * p.side * (s[3] / 2 + 1.6)
	var node: Node3D = p.node
	node.position = goal if node.position.distance_to(goal) > 25 else node.position.move_toward(goal, p.v * dt * 2.0)
	node.rotation.y = lerp_angle(node.rotation.y, atan2(d.x * p.dir, d.z * p.dir), minf(1, dt * 6))

func camera(at: Vector3, want: Vector3) -> Vector3:
	var best := at + Vector3(0, 4.0, 0)
	for i in range(1, 9):
		var p := at.lerp(want, i / 8.0)
		if solid(p): return best + Vector3(0, 1.5, 0)
		best = p
	return want

func _process(dt: float) -> void:
	cool -= dt
	leaves.position = g.cam.position - g.cam.global_basis.z * 9 + Vector3(0, 3, 0)
