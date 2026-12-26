extends Node3D
# W124 uslubidagi sedan: barcha geometriya shu yerda yaratiladi
var parts := {}
var lamps := {}
var wheels := []
var fronts := []
var batches := {}

func m(c: String, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var x := StandardMaterial3D.new()
	x.albedo_color = Color(c)
	x.roughness = rough
	x.metallic = metal
	x.cull_mode = BaseMaterial3D.CULL_DISABLED
	return x

var paint := m("8d99a6", 0.25, 0.7)
var glass := m("24384c", 0.05, 0.6)
var rubber := m("111113", 0.9)
var chrome := m("d8dde2", 0.2, 0.9)
var plastic := m("26282c", 0.7)
var leather := m("5a3a28", 0.55)

func pivot(n: String, pos: Vector3, parent: Node3D = self) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	if n != "": parts[n] = p
	return p

func add(node: Node3D, mesh: Mesh, mt: Material, xf: Transform3D) -> void:
	var key := [node, mt]
	if not batches.has(key):
		batches[key] = SurfaceTool.new()
	batches[key].append_from(mesh, 0, xf)

func box(node: Node3D, size: Vector3, pos: Vector3, mt: Material, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	add(node, b, mt, Transform3D(Basis.from_euler(rot), pos - node.position))

func cyl(node: Node3D, r: float, h: float, pos: Vector3, mt: Material, rot := Vector3(0, 0, PI / 2), seg := 20) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 0
	add(node, c, mt, Transform3D(Basis.from_euler(rot), pos - node.position))

# yon tomondan (z, y) shakl, x0 dan x1 gacha qalinlikda
func prism(node: Node3D, pts: Array, x0: float, x1: float, mt: Material) -> void:
	var poly := PackedVector2Array(pts)
	var idx := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := func(i: int, x: float) -> Vector3: return Vector3(x, poly[i].y, poly[i].x)
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n := (c - a).cross(b - a).normalized()
		for p in [a, b, c]:
			st.set_normal(n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p)
	for x in [x0, x1]:
		for i in range(0, idx.size(), 3):
			tri.call(v.call(idx[i], x), v.call(idx[i + 1], x), v.call(idx[i + 2], x))
	for i in poly.size():
		var j := (i + 1) % poly.size()
		tri.call(v.call(i, x0), v.call(j, x0), v.call(j, x1))
		tri.call(v.call(i, x0), v.call(j, x1), v.call(i, x1))
	st.index()
	add(node, st.commit(), mt, Transform3D(Basis(), -node.position))

func arch(z0: float, z1: float, wz: float, top0: float, top1: float) -> Array:
	var a := [Vector2(z0, 0.32)]
	for i in 9: a.append(Vector2(wz - cos(i * PI / 8) * 0.41, 0.32 + sin(i * PI / 8) * 0.41))
	a.append_array([Vector2(z1, 0.32), Vector2(z1, top1), Vector2(z0, top0)])
	return a

func _init() -> void:
	var s := self as Node3D
	prism(s, arch(1.02, 2.3, 1.45, 0.98, 0.86), 0.74, 0.88, paint)
	prism(s, arch(1.02, 2.3, 1.45, 0.98, 0.86), -0.88, -0.74, paint)
	prism(s, arch(-2.3, -0.98, -1.4, 1.02, 1.0), 0.74, 0.88, paint)
	prism(s, arch(-2.3, -0.98, -1.4, 1.02, 1.0), -0.88, -0.74, paint)
	box(s, Vector3(1.7, 0.08, 4.4), Vector3(0, 0.34, 0), plastic)
	# tom va ustunlar
	prism(s, [Vector2(-0.9, 1.5), Vector2(0.38, 1.5), Vector2(0.25, 1.57), Vector2(-0.75, 1.58)], -0.72, 0.72, paint)
	for x in [-0.76, 0.76]:
		prism(s, [Vector2(0.95, 0.98), Vector2(1.04, 0.98), Vector2(0.4, 1.52), Vector2(0.3, 1.52)], x - 0.04, x + 0.04, paint)
		prism(s, [Vector2(-1.5, 1.0), Vector2(-1.18, 1.0), Vector2(-0.8, 1.52), Vector2(-0.95, 1.52)], x - 0.04, x + 0.04, paint)
	var clear := glass.duplicate() as StandardMaterial3D
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color.a = 0.4
	prism(s, [Vector2(1.0, 0.99), Vector2(1.02, 1.0), Vector2(0.37, 1.51), Vector2(0.35, 1.5)], -0.72, 0.72, clear)
	prism(s, [Vector2(-1.45, 1.01), Vector2(-1.43, 1.0), Vector2(-0.9, 1.5), Vector2(-0.92, 1.51)], -0.72, 0.72, clear)
	# eshiklar
	for side in [1.0, -1.0]:
		var sn := "R" if side > 0 else "L"
		for d in [["f", 1.02, 0.02, [Vector2(0.92, 1.0), Vector2(0.05, 1.0), Vector2(0.05, 1.48), Vector2(0.34, 1.48)]], ["r", 0.0, -0.96, [Vector2(-0.03, 1.0), Vector2(-1.12, 1.0), Vector2(-0.82, 1.48), Vector2(-0.03, 1.48)]]]:
			var p := pivot("door_" + d[0] + sn, Vector3(0.86 * side, 0.7, d[1]))
			prism(p, [Vector2(d[2], 0.36), Vector2(d[1], 0.36), Vector2(d[1], 0.99), Vector2(d[2], 1.0)], 0.82 * side, 0.89 * side, paint)
			prism(p, d[3], 0.77 * side, 0.79 * side, clear)
			box(p, Vector3(0.03, 0.05, 0.18), Vector3(0.905 * side, 0.87, d[2] + 0.18), chrome)
			box(p, Vector3(0.02, 0.09, absf(d[1] - d[2]) - 0.05), Vector3(0.9 * side, 0.58, (d[1] + d[2]) / 2), plastic)
		box(s, Vector3(0.2, 0.12, 0.1), Vector3(0.98 * side, 1.08, 0.95), paint)
		box(s, Vector3(0.16, 0.09, 0.01), Vector3(0.98 * side, 1.08, 0.894), chrome)
	# kapot, yukxona, dvigatel
	var hood := pivot("hood", Vector3(0, 0.99, 1.02))
	prism(hood, [Vector2(1.02, 0.97), Vector2(2.3, 0.85), Vector2(2.3, 0.89), Vector2(1.02, 1.01)], -0.86, 0.86, paint)
	var trunk := pivot("trunk", Vector3(0, 1.04, -1.48))
	prism(trunk, [Vector2(-2.3, 1.0), Vector2(-1.48, 1.02), Vector2(-1.48, 1.06), Vector2(-2.3, 1.04)], -0.86, 0.86, paint)
	box(s, Vector3(0.6, 0.3, 0.7), Vector3(0, 0.62, 1.6), plastic)
	cyl(s, 0.16, 0.5, Vector3(0, 0.8, 1.6), chrome, Vector3(PI / 2, 0, 0))
	# old va orqa qism
	box(s, Vector3(1.76, 0.42, 0.06), Vector3(0, 0.62, 2.28), paint)
	box(s, Vector3(1.76, 0.54, 0.06), Vector3(0, 0.72, -2.28), paint)
	for z in [2.36, -2.36]:
		box(s, Vector3(1.82, 0.2, 0.16), Vector3(0, 0.46, z), plastic)
		box(s, Vector3(1.84, 0.03, 0.17), Vector3(0, 0.55, z), chrome)
	box(s, Vector3(0.66, 0.23, 0.04), Vector3(0, 0.73, 2.32), chrome)
	for i in 5: box(s, Vector3(0.6, 0.018, 0.02), Vector3(0, 0.65 + i * 0.04, 2.345), plastic)
	lamps = {"head": m("f4f6ee", 0.1), "tail": m("8a0d0d", 0.2), "indL": m("c97a10", 0.2), "indR": m("c97a10", 0.2)}
	for side in [1.0, -1.0]:
		box(s, Vector3(0.38, 0.2, 0.05), Vector3(0.56 * side, 0.73, 2.32), lamps.head)
		box(s, Vector3(0.1, 0.2, 0.06), Vector3(0.81 * side, 0.73, 2.31), lamps["indR" if side < 0 else "indL"])
		box(s, Vector3(0.42, 0.24, 0.05), Vector3(0.6 * side, 0.82, -2.32), lamps.tail)
		for i in 3: box(s, Vector3(0.43, 0.015, 0.06), Vector3(0.6 * side, 0.76 + i * 0.06, -2.325), plastic)
		box(s, Vector3(0.1, 0.24, 0.06), Vector3(0.85 * side, 0.82, -2.31), lamps["indR" if side < 0 else "indL"])
	# salon
	for x in [-0.4, 0.4]:
		box(s, Vector3(0.52, 0.12, 0.5), Vector3(x, 0.6, -0.05), leather)
		box(s, Vector3(0.52, 0.6, 0.12), Vector3(x, 0.93, -0.32), leather, Vector3(-0.15, 0, 0))
		box(s, Vector3(0.24, 0.16, 0.1), Vector3(x, 1.32, -0.39), leather)
	box(s, Vector3(1.5, 0.12, 0.5), Vector3(0, 0.6, -0.85), leather)
	box(s, Vector3(1.5, 0.55, 0.12), Vector3(0, 0.9, -1.13), leather, Vector3(-0.2, 0, 0))
	box(s, Vector3(1.55, 0.2, 0.28), Vector3(0, 0.93, 0.82), plastic)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.15
	wheel.outer_radius = 0.19
	add(s, wheel, plastic, Transform3D(Basis.from_euler(Vector3(1.2, 0, 0)), Vector3(0.4, 0.98, 0.58)))
	box(s, Vector3(0.05, 0.22, 0.05), Vector3(0, 0.72, 0.4), chrome)
	for x in [0.3, 0.45]: box(s, Vector3(0.08, 0.12, 0.03), Vector3(x, 0.46, 0.85), chrome)
	# g'ildiraklar
	for z in [1.45, -1.4]:
		for x in [-0.8, 0.8]:
			var st := pivot("", Vector3(x, 0.34, z))
			var w := pivot("", Vector3.ZERO, st)
			w.rotation.y = PI
			var o := -signf(x)
			var t := func(r: float, h: float, off: float, mt: Material):
				var c := CylinderMesh.new()
				c.top_radius = r
				c.bottom_radius = r
				c.height = h
				c.radial_segments = 20
				add(w, c, mt, Transform3D(Basis.from_euler(Vector3(0, 0, PI / 2)), Vector3(off * o, 0, 0)))
			t.call(0.34, 0.24, 0.0, rubber)
			t.call(0.23, 0.25, 0.0, chrome)
			t.call(0.19, 0.255, 0.0, plastic)
			t.call(0.06, 0.28, 0.0, chrome)
			for i in 8:
				var b := BoxMesh.new()
				b.size = Vector3(0.02, 0.4, 0.045)
				add(w, b, chrome, Transform3D(Basis(Vector3.RIGHT, i * PI / 8), Vector3(0.128 * o, 0, 0)))
			wheels.append(w)
			if z > 0: fronts.append(st)
	for z in [2.45, -2.45]:
		var plate := Label3D.new()
		plate.text = " 01 TJ · 1240 AB "
		plate.font_size = 40
		plate.pixel_size = 0.0022
		plate.modulate = Color.BLACK
		plate.outline_size = 24
		plate.outline_modulate = Color.WHITE
		plate.position = Vector3(0, 0.46, z)
		plate.rotation.y = 0.0 if z > 0 else PI
		add_child(plate)
	for key in batches:
		var mi := MeshInstance3D.new()
		mi.mesh = batches[key].commit()
		mi.material_override = key[1]
		key[0].add_child(mi)
	set_meta("name", "W124")

func swing(names: Array, open: bool) -> void:
	for n in names:
		var p: Node3D = parts[n]
		var to := Vector3.ZERO
		if open:
			if n == "hood": to.x = -0.8
			elif n == "trunk": to.x = 0.95
			else: to.y = 1.05 * (-1.0 if n.ends_with("R") else 1.0)
		create_tween().tween_property(p, "rotation", to, 0.5).set_trans(Tween.TRANS_SINE)

func glow(n: String, on: bool) -> void:
	var x: StandardMaterial3D = lamps[n]
	x.emission_enabled = on
	x.emission = x.albedo_color
	x.emission_energy_multiplier = 2.0
