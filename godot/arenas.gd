extends Node3D
# PUBG uslubidagi jang maydonlari: panalar va o'q uzadigan botlar
const Chars = preload("res://chars.gd")
const MODELS := ["Male_Adult_05", "Male_Adult_01", "Business_Male_01"]
var g: Node
var spots: Array[Vector3] = []
var bots := []
var zones := []

func plan(game: Node) -> void:
	g = game
	set_process(false)
	var taken: Array = [g.law.jail_at, g.law.station_at]
	taken.append_array(g.rooms.spots.values())
	for start in [55.0, 95.0, 140.0, 190.0]:
		var at: Vector3 = g.law.find_spot(g.meet, start, taken)
		spots.append(at)
		taken.append(at)

func covers(p: Vector3) -> bool:
	return spots.any(func(s): return Vector2(p.x - s.x, p.z - s.z).length() < 14)

func setup() -> void:
	for i in spots.size():
		var at := spots[i]
		var zone := Node3D.new()
		zone.position = at
		add_child(zone)
		zones.append(zone)
		var floor_mesh := CylinderMesh.new()
		floor_mesh.top_radius = 12.0
		floor_mesh.bottom_radius = 12.0
		floor_mesh.height = 0.04
		block(zone, floor_mesh, Color("6b5f52"), Vector3(0, 0.05, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = 11.7
		ring.outer_radius = 12.0
		block(zone, ring, Color("ef233c"), Vector3(0, 0.1, 0), true)
		# panalar: konteyner, qutilar, devor
		for it in [[Vector3(-5, 1.2, -2), Vector3(4.5, 2.4, 2), Color("1e5f8a")], [Vector3(5, 0.7, 3), Vector3(1.4, 1.4, 1.4), Color("8a6236")],
				[Vector3(6.4, 0.7, 3), Vector3(1.4, 1.4, 1.4), Color("7a5530")], [Vector3(1, 0.75, -5), Vector3(5, 1.5, 0.5), Color("8d939c")],
				[Vector3(-3, 0.6, 5), Vector3(2.5, 1.2, 0.9), Color("4d6b2f")]]:
			var b := BoxMesh.new()
			b.size = it[1]
			block(zone, b, it[2], it[0])
			var a := Vector2(at.x + it[0].x - it[1].x / 2, at.z + it[0].z - it[1].z / 2)
			g.fx.fixed.append(PackedVector2Array([a, a + Vector2(it[1].x, 0), a + Vector2(it[1].x, it[1].z), a + Vector2(0, it[1].z)]))
		var label := Label3D.new()
		label.text = "JANG MAYDONI %d" % (i + 1)
		label.font_size = 72
		label.pixel_size = 0.012
		label.outline_size = 20
		label.modulate = Color("ff5555")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = 7.0
		zone.add_child(label)
		for k in 4:
			var h: Dictionary = g.human(MODELS[(i + k) % MODELS.size()])
			h.id = MODELS[(i + k) % MODELS.size()]
			h.clip = ""
			var home: Vector3 = at + [Vector3(-7, 0, 5), Vector3(7, 0, -5), Vector3(-2, 0, -8), Vector3(8, 0, 6)][k]
			h.node.position = home
			Chars.play(h, "idle")
			bots.append({"node": h.node, "h": h, "home": home, "hp": 100.0, "anim": null, "t": randf() * 2, "back": 0.0, "gun": Chars.make_gun(self)})

func block(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, glow := false) -> void:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	if glow: mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)

func _process(dt: float) -> void:
	var p: Vector3 = g.hero.node.position if g.foot else g.car.position
	# uzoqdagi maydonlar chizilmaydi va hisoblanmaydi
	for i in zones.size(): zones[i].visible = spots[i].distance_to(p) < 150
	for q in bots:
		var near: bool = q.node.position.distance_to(p) < 90
		q.node.visible = near
		q.gun.visible = near and q.hp > 0
		if q.hp <= 0:
			q.back -= dt
			if q.back <= 0:
				q.hp = 100.0
				q.node.position = q.home
				q.node.rotation = Vector3.ZERO
				Chars.play(q.h, "idle")
			continue
		if not near: continue
		var d: Vector3 = p - q.node.position
		d.y = 0
		var fight: bool = g.foot and d.length() < 26 and g.law.time_left() == 0
		if not fight:
			Chars.play(q.h, "idle")
			q.gun.visible = false
			continue
		q.node.rotation.y = lerp_angle(q.node.rotation.y, atan2(d.x, d.z), minf(1, dt * 6))
		var moving := false
		if d.length() > 10:
			var step: Vector3 = q.node.position + d.normalized() * 2.0 * dt
			if not g.fx.solid(step):
				q.node.position = step
				moving = true
		Chars.play(q.h, "walk" if moving else "idle")
		Chars.aim(q.h, d.normalized(), q.gun)
		q.t -= dt
		if q.t <= 0:
			q.t = 0.9 + randf()
			if g.combat.clear_line(q.node.position, p):
				g.combat.tracer(q.node.position + Vector3.UP * 1.4, p + Vector3.UP * (0.8 + randf() * 0.5), Color("ff5533"))
				if randf() < (0.2 if g.combat.crouch or g.combat.jump > 0 else 0.45): g.combat.damage(7)
