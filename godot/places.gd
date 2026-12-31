extends Node3D
# do'konlar, harbiy baza va robotlar: bo'sh joyga qo'yiladi
const LIST := [["shop_cheap", "ARZON QUROL DO‘KONI"], ["shop_boutique", "SHERDIL BUTIGI"], ["shop_cheap", "ARZON QUROL DO‘KONI"], ["shop_boutique", "SHERDIL BUTIGI"], ["army_base", "HARBIY BAZA"]]
var g: Node
var items := []
var cells := {}

static func bounds(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = m.transform
		var up: Node = m.get_parent()
		while up != n:
			t = up.transform * t
			up = up.get_parent()
		var b: AABB = t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func setup(game: Node) -> void:
	g = game
	for e in LIST:
		var node: Node3D = load("res://%s.glb" % e[0]).instantiate()
		add_child(node)
		var box := bounds(node)
		var half := Vector2(box.size.x, box.size.z) / 2.0
		var t := find_spot(half)
		var mid := box.get_center()
		var turn := Basis(Vector3.UP, 0.0)
		var shift := turn * Vector3(mid.x, 0, mid.z)
		node.transform = t * Transform3D(turn, Vector3(-shift.x, 0.03, -shift.z))
		items.append({"t": t, "half": half, "name": e[1], "model": e[0], "node": node, "bots": []})
		collide(node)
		var sign := Label3D.new()
		sign.text = e[1]
		sign.font_size = 96
		sign.outline_size = 24
		sign.pixel_size = 0.012
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = t.origin + Vector3(0, box.end.y + 2.0, 0)
		add_child(sign)
		if e[0] == "army_base":
			for x in [-3.0, 3.0]:
				var bot: Node3D = load("res://leonex.glb").instantiate()
				add_child(bot)
				items[-1].bots.append(bot)
				var bb := bounds(bot)
				var k := 2.1 / maxf(0.01, bb.size.y)
				bot.transform = t * Transform3D(Basis().scaled(Vector3.ONE * k), Vector3(x, -bb.position.y * k, half.y + 1.5))
	for c in g.blocks:
		g.blocks[c] = g.blocks[c].filter(func(bl):
			for i in range(0, bl[1].size(), 2):
				if covers(Vector3(bl[1][i], 0, bl[1][i + 1]), 4.0): return false
			return true)

func find_spot(half: Vector2) -> Transform3D:
	var segs: Array = g.segs.filter(func(s): return s[2] > 25)
	segs.sort_custom(func(a, b): return a[0].length_squared() < b[0].length_squared())
	var taken := []
	for q in items: taken.append([q.t.origin, q.half.length()])
	for b in g.banks: taken.append([b.position, 22.0])
	for s in segs:
		for side in [1.0, -1.0]:
			var n: Vector3 = Vector3(s[1].z, 0, -s[1].x) * side
			var at: Vector3 = s[0] + s[1] * s[2] * 0.5 + n * (s[3] / 2.0 + half.y + 5.0)
			if taken.any(func(q): return q[0].distance_to(at) < q[1] + half.length() + 25.0): continue
			var t := Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), at)
			if free_of_roads(t, half): return t
	return Transform3D(Basis(), Vector3(700.0 + items.size() * 90.0, 0, 0))

func free_of_roads(t: Transform3D, half: Vector2) -> bool:
	var inv := t.affine_inverse()
	for s in g.segs:
		if s[0].distance_to(t.origin) > s[2] + half.length() + 20.0: continue
		for i in int(s[2] / 4) + 1:
			var l: Vector3 = inv * (s[0] + s[1] * i * 4.0)
			if absf(l.x) < half.x + s[3] / 2.0 and absf(l.z) < half.y + s[3] / 2.0: return false
	return true

# devorlar: odam bo'yi balandligidagi tik yuzalar o'tkazmaydi
func collide(node: Node3D) -> void:
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = m.global_transform
		var f: PackedVector3Array = m.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := xf * f[i]
			var b := xf * f[i + 1]
			var c := xf * f[i + 2]
			if minf(a.y, minf(b.y, c.y)) > 1.2 or maxf(a.y, maxf(b.y, c.y)) < 0.8: continue
			var normal := (b - a).cross(c - a)
			if normal.length() < 0.001 or absf(normal.normalized().y) > 0.4: continue
			for e in [[a, b], [b, c], [c, a]]:
				var steps := int(e[0].distance_to(e[1]) / 0.2) + 1
				for k in steps + 1:
					var p: Vector3 = e[0].lerp(e[1], float(k) / steps)
					cells[Vector2i(floori(p.x / 0.3), floori(p.z / 0.3))] = true

func blocked(p: Vector3) -> bool:
	return cells.has(Vector2i(floori(p.x / 0.3), floori(p.z / 0.3)))

func covers(p: Vector3, extra := 0.0) -> bool:
	for q in items:
		var l: Vector3 = q.t.affine_inverse() * p
		if absf(l.x) < q.half.x + extra and absf(l.z) < q.half.y + extra: return true
	return false

func near_shop(p: Vector3) -> bool:
	for q in items:
		if q.name != "HARBIY BAZA" and p.distance_to(q.t.origin) < maxf(q.half.x, q.half.y): return true
	return false
