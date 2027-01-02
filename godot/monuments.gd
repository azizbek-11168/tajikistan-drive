extends RefCounted
# haykallar va ularning atrofidagi bog' maydoni
var s: Node3D  # sites.gd: part, box, cone, beam, mat shu yerda

# aylanma jism: profil [balandlik, radius]; burma matoning qatlamlarini beradi
func lathe(parent: Node3D, profile: Array, m: Material, folds := 0, depth := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 48
	var point := func(i: int, k: int) -> Vector3:
		var a := TAU * k / around
		var fade: float = 1.0 - float(i) / profile.size()
		var r: float = profile[i][1] * (1.0 + sin(a * folds + i * 0.5) * depth * fade)
		return Vector3(cos(a) * r, profile[i][0], sin(a) * r)
	for i in profile.size() - 1:
		for k in around:
			var q := [point.call(i, k), point.call(i, k + 1), point.call(i + 1, k + 1), point.call(i + 1, k)]
			for n in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[n])
	st.index()
	st.generate_normals()
	var shine: StandardMaterial3D = m.duplicate()
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.part(parent, st.commit(), shine, Vector3.ZERO)

func ball(parent: Node3D, at: Vector3, r: float, m: Material, stretch := Vector3.ONE) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = r * 2
	s.part(parent, sphere, m, at).scale = stretch

func limb(parent: Node3D, points: Array, radius: float, m: Material) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var tube := CylinderMesh.new()
		tube.bottom_radius = radius * (1.0 - i * 0.2)
		tube.top_radius = radius * (0.8 - i * 0.2)
		tube.height = a.distance_to(b)
		s.part(parent, tube, m, (a + b) / 2).quaternion = Quaternion(Vector3.UP, (b - a).normalized())
		ball(parent, b, tube.top_radius, m)

# bog' maydoni: tosh yo'laklar, gulzor, archa, chiroq va o'rindiqlar
func plaza(n: Node3D, flags: bool) -> void:
	var stone: StandardMaterial3D = s.mat(Color("b9b2a4"), 0.1, 0.5)
	s.box(n, Vector3(0, 0.06, 0), Vector3(22, 0.1, 22), stone)
	s.box(n, Vector3(0, 0.12, 0), Vector3(16, 0.05, 16), s.mat(Color("9c6b5c"), 0.15, 0.4))
	s.box(n, Vector3(0, 0.15, 0), Vector3(13, 0.05, 13), stone)
	var trunk: StandardMaterial3D = s.mat(Color("5b3b22"))
	var leaf: StandardMaterial3D = s.mat(Color("1f5c36"))
	for i in 7:
		var k := -9.6 + i * 3.2
		for at in [Vector3(-10.2, 0, k), Vector3(10.2, 0, k), Vector3(k, 0, -10.2)]:
			s.cone(n, at + Vector3(0, 0.6, 0), 0.18, 0.15, 1.2, trunk)
			for level in 3: s.cone(n, at + Vector3(0, 1.8 + level * 0.9, 0), 1.15 - level * 0.28, 0.05, 1.5, leaf)
	for x in [-7.8, 7.8]:
		s.box(n, Vector3(x, 0.3, 2), Vector3(1.6, 0.45, 8), stone)
		for i in 26:
			ball(n, Vector3(x + (i % 2) * 0.5 - 0.25, 0.65, -1.7 + i * 0.29), 0.2, s.mat([Color("dc2626"), Color("fbbf24"), Color("f8fafc")][i % 3]))
	var iron: StandardMaterial3D = s.mat(Color("1f2937"), 0.7, 0.4)
	var glow: StandardMaterial3D = s.mat(Color("fff1c2"))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for x in [-6.0, 6.0]:
		for z in [-6.0, 9.5]:
			s.cone(n, Vector3(x, 1.8, z), 0.12, 0.08, 3.6, iron)
			ball(n, Vector3(x, 3.75, z), 0.22, glow)
		s.box(n, Vector3(x, 0.55, 7.2), Vector3(2.2, 0.15, 0.6), trunk)
		s.box(n, Vector3(x, 0.95, 6.9), Vector3(2.2, 0.6, 0.12), trunk)
	if flags:
		for x in [-9.0, 9.0]:
			s.cone(n, Vector3(x, 4.5, 8.5), 0.1, 0.07, 9.0, iron)
			for i in 3: s.box(n, Vector3(x + 1.2, 8.7 - i * 0.4, 8.5), Vector3(2.3, 0.4, 0.05), s.mat([Color("cc0000"), Color("ffffff"), Color("006600")][i]))

func lion(n: Node3D, x: float, m: Material) -> void:
	ball(n, Vector3(x, 1.75, 3.6), 0.55, m, Vector3(0.9, 0.85, 1.7))
	ball(n, Vector3(x, 2.45, 4.35), 0.55, m)
	ball(n, Vector3(x, 2.5, 4.75), 0.34, m)
	ball(n, Vector3(x, 2.38, 5.05), 0.16, m, Vector3(1.2, 0.8, 1))
	for ear in [-0.25, 0.25]: ball(n, Vector3(x + ear, 2.92, 4.55), 0.12, m)
	for leg in [-0.3, 0.3]:
		limb(n, [Vector3(x + leg, 1.8, 4.3), Vector3(x + leg, 1.15, 4.55), Vector3(x + leg, 1.1, 4.95)], 0.17, m)
		ball(n, Vector3(x + leg * 1.4, 1.35, 2.95), 0.34, m)
	limb(n, [Vector3(x, 1.9, 2.75), Vector3(x + 0.6, 1.5, 2.4), Vector3(x + 0.8, 1.2, 3.0)], 0.1, m)

func somoni(n: Node3D) -> void:
	var granite: StandardMaterial3D = s.mat(Color("7f2f28"), 0.35, 0.22)
	var gold: StandardMaterial3D = s.mat(Color("e0ac2b"), 0.9, 0.25)
	plaza(n, true)
	for i in 4: s.box(n, Vector3(0, 0.22 + i * 0.28, 0.8), Vector3(10.6 - i, 0.28, 9.0 - i), granite)
	s.box(n, Vector3(0, 2.6, 0), Vector3(3.4, 2.6, 3.0), granite)
	s.box(n, Vector3(0, 4.05, 0), Vector3(3.9, 0.3, 3.5), gold)
	for x in [-3.5, 3.5]:
		s.box(n, Vector3(x, 7.4, -2), Vector3(1.0, 12.4, 1.0), granite)
		s.box(n, Vector3(x, 13.8, -2), Vector3(1.4, 0.5, 1.4), gold)
		for i in 3: s.box(n, Vector3(x, 4.0 + i * 3.5, -2), Vector3(1.15, 0.18, 1.15), gold)
	for ring in [[3.5, 3.4, 0.6], [2.9, 2.8, 0.25]]:
		for i in 32:
			var a := PI * i / 32.0
			var b := PI * (i + 1) / 32.0
			s.beam(n, Vector3(cos(a) * ring[0], 14.0 + sin(a) * ring[1], -2), Vector3(cos(b) * ring[0], 14.0 + sin(b) * ring[1], -2), ring[2], gold)
	# ravoq ustidagi toj
	for i in 7:
		var a := deg_to_rad(-60.0 + i * 20.0)
		s.beam(n, Vector3(sin(a) * 0.9, 17.6, -2), Vector3(sin(a) * 1.5, 18.4 + cos(a) * 0.7, -2), 0.14, gold)
		ball(n, Vector3(sin(a) * 1.5, 18.5 + cos(a) * 0.7, -2), 0.18, gold)
	# shoh: uzun to'n, belbog', ko'krak, yelkalar, soqol va toj
	var body := Node3D.new()
	body.position.y = 4.2
	n.add_child(body)
	lathe(body, [[0, 1.25], [0.5, 1.1], [1.5, 0.86], [2.6, 0.66], [3.0, 0.62], [3.6, 0.74], [4.2, 0.8], [4.55, 0.5], [4.75, 0.24]], gold, 14, 0.09)
	lathe(body, [[2.75, 0.69], [3.05, 0.69]], s.mat(Color("8a5a12"), 0.8, 0.35))
	# plash
	for i in 6: s.beam(body, Vector3(-0.75 + i * 0.3, 4.4, -0.5), Vector3(-1.5 + i * 0.6, 0.15, -1.15 - (i % 2) * 0.18), 0.4, gold)
	ball(body, Vector3(0, 5.15, 0.05), 0.4, gold, Vector3(0.95, 1.12, 1))
	ball(body, Vector3(0, 4.82, 0.27), 0.27, gold, Vector3(1, 1.4, 0.7))
	lathe(body, [[5.42, 0.4], [5.6, 0.43], [5.68, 0.3]], gold)
	for i in 8: s.cone(body, Vector3(cos(TAU * i / 8) * 0.38, 5.82, sin(TAU * i / 8) * 0.38), 0.07, 0.01, 0.35, gold)
	limb(body, [Vector3(0.7, 4.2, 0), Vector3(1.55, 4.45, 0.35), Vector3(1.65, 5.6, 0.55)], 0.3, gold)
	s.beam(body, Vector3(1.65, 3.9, 0.55), Vector3(1.65, 7.4, 0.55), 0.13, gold)
	ball(body, Vector3(1.65, 7.6, 0.55), 0.24, gold)
	for i in 5:
		var a := deg_to_rad(-90.0 + i * 45.0)
		s.beam(body, Vector3(1.65, 7.6, 0.55), Vector3(1.65 + sin(a) * 0.65, 7.6 + cos(a) * 0.65, 0.55), 0.07, gold)
	limb(body, [Vector3(-0.7, 4.2, 0), Vector3(-1.15, 3.2, 0.2), Vector3(-0.75, 2.6, 0.75)], 0.3, gold)
	for x in [-3.9, 3.9]: lion(n, x, gold)

func liberty(n: Node3D) -> void:
	var stone: StandardMaterial3D = s.mat(Color("b8ad96"), 0.05, 0.8)
	var copper: StandardMaterial3D = s.mat(Color("68a896"), 0.4, 0.5)
	var gold: StandardMaterial3D = s.mat(Color("ffc93c"), 0.85, 0.25)
	plaza(n, false)
	s.box(n, Vector3(0, 0.9, 0), Vector3(9, 1.5, 9), stone)
	s.box(n, Vector3(0, 2.0, 0), Vector3(7, 0.8, 7), stone)
	s.box(n, Vector3(0, 5.2, 0), Vector3(4.4, 5.6, 4.4), stone)
	for x in [-1.5, 0.0, 1.5]:
		s.cone(n, Vector3(x, 5.2, 2.3), 0.28, 0.24, 4.6, stone)
		s.cone(n, Vector3(x, 5.2, -2.3), 0.28, 0.24, 4.6, stone)
	s.box(n, Vector3(0, 8.2, 0), Vector3(5.6, 0.5, 5.6), stone)
	s.box(n, Vector3(0, 8.8, 0), Vector3(3.6, 0.7, 3.6), stone)
	var body := Node3D.new()
	body.position.y = 9.1
	n.add_child(body)
	lathe(body, [[0, 1.75], [1.0, 1.45], [2.5, 1.15], [4.0, 0.95], [5.2, 0.85], [6.0, 0.98], [6.6, 0.85], [6.95, 0.36], [7.2, 0.26]], copper, 17, 0.14)
	for i in 5: s.beam(body, Vector3(-0.9 + i * 0.12, 6.6 - i * 0.1, 0.62), Vector3(0.75 + i * 0.05, 3.9 - i * 0.35, 0.95), 0.12, copper)
	ball(body, Vector3(0, 7.65, 0), 0.52, copper, Vector3(0.92, 1.1, 1))
	ball(body, Vector3(0, 7.65, 0.5), 0.09, copper, Vector3(0.8, 1.6, 1))
	ball(body, Vector3(0, 7.62, -0.25), 0.55, copper)
	lathe(body, [[7.95, 0.55], [8.15, 0.58], [8.25, 0.35]], copper)
	for i in 7:
		var a := deg_to_rad(-78.0 + i * 26.0)
		var from := Vector3(sin(a) * 0.5, 8.1 + cos(a) * 0.35, 0.05)
		limb(body, [from, from + Vector3(sin(a) * 1.0, cos(a) * 0.9, 0.05)], 0.09, copper)
	limb(body, [Vector3(0.75, 6.4, 0), Vector3(1.65, 8.2, 0.1), Vector3(1.85, 10.4, 0.1)], 0.36, copper)
	s.cone(body, Vector3(1.85, 10.7, 0.1), 0.14, 0.22, 0.7, copper)
	s.cone(body, Vector3(1.85, 11.15, 0.1), 0.3, 0.6, 0.35, copper)
	ball(body, Vector3(1.85, 11.6, 0.1), 0.32, gold, Vector3(1, 1.5, 1))
	s.cone(body, Vector3(1.85, 12.2, 0.1), 0.22, 0.01, 0.75, gold)
	limb(body, [Vector3(-0.75, 6.35, 0), Vector3(-1.15, 5.0, 0.25), Vector3(-0.85, 4.9, 0.95)], 0.34, copper)
	var tablet: MeshInstance3D = s.box(body, Vector3(-1.05, 5.25, 0.95), Vector3(0.85, 1.35, 0.22), copper)
	tablet.rotation = Vector3(-0.2, 0.15, 0.25)
