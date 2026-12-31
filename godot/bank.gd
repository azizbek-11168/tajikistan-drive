extends Node3D
# shahardagi bank: xodimlar, qo'riqchilar, ichiga piyoda kiriladi
var floor_no := 0
var inside := false
var g: Node

func setup(game: Node) -> void:
	g = game
	var segs: Array = g.segs.filter(func(s): return s[2] > 60)
	segs.sort_custom(func(a, b): return a[0].length() < b[0].length())
	var found := false
	for s in segs:
		for side in [1.0, -1.0]:
			var n: Vector3 = Vector3(s[1].z, 0, -s[1].x) * side
			var at: Vector3 = s[0] + s[1] * s[2] * 0.5 + n * (s[3] / 2.0 + 17.0)
			transform = Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), at)
			if g.banks.any(func(b): return b.position.distance_to(at) < 150.0): continue
			if clear_of_roads(): found = true; break
		if found: break
	add_child(load("res://bank.glb").instantiate())
	for c in g.blocks:
		g.blocks[c] = g.blocks[c].filter(func(bl):
			for i in range(0, bl[1].size(), 2):
				if covers(Vector3(bl[1][i], 0, bl[1][i + 1]), 6.0): return false
			return true)
	for r in [Rect2(-15.2, -10.2, 30.4, 0.4), Rect2(-15.2, -10, 0.4, 20), Rect2(14.8, -10, 0.4, 20), Rect2(-15, 9.8, 13.4, 0.4), Rect2(1.6, 9.8, 13.4, 0.4), Rect2(-11, -0.5, 6, 1)]:
		var poly := PackedVector2Array()
		for p in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var w := transform * Vector3(p.x, 0, p.y)
			poly.append(Vector2(w.x, w.z))
		g.fx.fixed.append(poly)

func covers(p: Vector3, extra := 0.0) -> bool:
	var l := transform.affine_inverse() * p
	return absf(l.x) < 17 + extra and l.z > -12 - extra and l.z < 15 + extra

func clear_of_roads() -> bool:
	for s in g.segs:
		for i in int(s[2] / 4) + 1:
			var l: Vector3 = transform.affine_inverse() * (s[0] + s[1] * i * 4.0)
			if absf(l.x) < 17 + s[3] / 2.0 and l.z > -12 - s[3] / 2.0 and l.z < 13: return false
	return true

func height(k: int) -> float:
	return -4.0 if k < 0 else (5.5 + (k - 1) * 3.6 + 0.21 if k > 0 else 0.45)

# odamning balandligi: bank ichida qavat poli
func ground(p: Vector3) -> float:
	var l := transform.affine_inverse() * p
	inside = absf(l.x) < 15 and absf(l.z) < 10
	if not inside: floor_no = 0
	return height(floor_no) if inside else (0.45 if absf(l.x) < 15 and l.z >= 10 and l.z < 13 else 0.0)

func lift() -> void:
	floor_no = -1 if floor_no == 3 else floor_no + 1
