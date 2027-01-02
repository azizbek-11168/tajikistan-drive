extends Node3D
# ichiga kirsa bo'ladigan binolar: uy, kasalxona, kafe, qurol omborlari, militsiya
const P = preload("res://profile.gd")
const W := 12.0
const D := 10.0
var g: Node
var spots := {}
var loot := []
var button: Button

func plan(game: Node) -> void:
	g = game
	set_process(false)
	var taken: Array = [g.law.jail_at, g.law.station_at]
	for it in [["home", 40.0], ["hospital", 45.0], ["cafe", 35.0], ["depot1", 60.0], ["depot2", 110.0], ["depot3", 160.0]]:
		spots[it[0]] = g.law.find_spot(g.meet, it[1], taken)
		taken.append(spots[it[0]])
	spots.station = g.law.station_at

func setup(_game: Node) -> void:
	set_process(true)
	room(spots.station, Color("e8ebf0"), Color("1d4ed8"), "МИЛИТСИЯ")
	furniture(spots.station, [[Vector3(0, 0.5, -2.5), Vector3(4, 1, 1), Color("5b3b22")], [Vector3(-4.5, 1, -4), Vector3(2, 2, 0.8), Color("475569")]])
	room(spots.home, Color("f1e2c6"), Color("b45309"), "УЙ")
	furniture(spots.home, [[Vector3(-3.5, 0.35, -3), Vector3(3, 0.7, 2.2), Color("2563eb")], [Vector3(3, 0.4, -3), Vector3(2.4, 0.8, 1), Color("6b4f3a")], [Vector3(3, 1.6, -4.7), Vector3(2.4, 1.3, 0.12), Color("111827")]])
	room(spots.hospital, Color("f8fafc"), Color("dc2626"), "КАСАЛХОНА")
	for x in [-4.0, 0.0, 4.0]: furniture(spots.hospital, [[Vector3(x, 0.4, -3.3), Vector3(1.4, 0.8, 2.6), Color("bae6fd")], [Vector3(x, 0.95, -4.3), Vector3(1.2, 0.3, 0.5), Color.WHITE]])
	room(spots.cafe, Color("fde7c3"), Color("15803d"), "ЧОЙХОНА")
	furniture(spots.cafe, [[Vector3(0, 0.55, -3.8), Vector3(7, 1.1, 0.8), Color("7c2d12")]])
	for x in [-3.5, 0.0, 3.5]: furniture(spots.cafe, [[Vector3(x, 0.45, 0), Vector3(1.3, 0.9, 1.3), Color("a16207")]])
	for n in ["depot1", "depot2", "depot3"]:
		room(spots[n], Color("8d939c"), Color("3f4652"), "ОМБОР")
		for at in [Vector3(-4, 0.6, -3.5), Vector3(-4, 1.8, -3.5), Vector3(4.2, 0.6, -2), Vector3(4.2, 0.6, -3.4)]:
			furniture(spots[n], [[at, Vector3(1.2, 1.2, 1.2), Color("8a6236")]])
		for k in 3: pickup(spots[n] + Vector3((k - 1) * 2.4, 0.5, -1.0), ["nade", "med", "cash"][k])
	var layer := CanvasLayer.new()
	add_child(layer)
	var size := get_viewport().get_visible_rect().size
	button = Button.new()
	button.position = Vector2(size.x / 2 - 190, size.y - 210)
	button.size = Vector2(380, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("15803d")
	st.set_corner_radius_all(12)
	for s in ["normal", "hover", "pressed"]: button.add_theme_stylebox_override(s, st)
	button.pressed.connect(press)
	layer.add_child(button)

func block(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	b.material = mat
	m.mesh = b
	m.position = at
	add_child(m)
	return m

func solid(at: Vector3, size: Vector3) -> void:
	var a := Vector2(at.x - size.x / 2, at.z - size.z / 2)
	var b := Vector2(at.x + size.x / 2, at.z + size.z / 2)
	g.fx.fixed.append(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]))

# old devorida 3 m li eshik; tom yo'q, shuning uchun kamera ichkarini ko'radi
func room(at: Vector3, wall: Color, trim: Color, title: String) -> void:
	block(at + Vector3(0, 0.03, 0), Vector3(W, 0.06, D), trim.lightened(0.65))
	var side := (W - 3.0) / 2
	for it in [[Vector3(0, 1.7, -D / 2), Vector3(W, 3.4, 0.3)], [Vector3(-W / 2, 1.7, 0), Vector3(0.3, 3.4, D)],
			[Vector3(W / 2, 1.7, 0), Vector3(0.3, 3.4, D)], [Vector3(-W / 2 + side / 2, 1.7, D / 2), Vector3(side, 3.4, 0.3)],
			[Vector3(W / 2 - side / 2, 1.7, D / 2), Vector3(side, 3.4, 0.3)]]:
		block(at + it[0], it[1], wall.darkened(0.18))
		solid(at + it[0], it[1])
		block(at + it[0] + Vector3(0, 1.8, 0), it[1] * Vector3(1.03, 0, 1.03) + Vector3(0, 0.25, 0), trim)
	var l := Label3D.new()
	l.text = title
	l.font_size = 96
	l.pixel_size = 0.009
	l.outline_size = 24
	l.double_sided = false
	l.position = at + Vector3(0, 4.3, D / 2 + 0.2)
	add_child(l)
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3(0, 3.0, 0)
	lamp.omni_range = 9.0
	lamp.light_energy = 0.6
	add_child(lamp)

func furniture(at: Vector3, list: Array) -> void:
	for it in list:
		block(at + it[0], it[1], it[2])
		if it[1].y > 0.7: solid(at + it[0], it[1])

func pickup(at: Vector3, kind: String) -> void:
	var color: Color = {"nade": Color("3f6212"), "med": Color("ef4444"), "cash": Color("fbbf24")}[kind]
	var m := block(at, Vector3(0.6, 0.6, 0.6), color)
	var l := Label3D.new()
	l.text = {"nade": "GRANATA", "med": "APTECHKA", "cash": "PUL"}[kind]
	l.position.y = 0.7
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	l.outline_size = 12
	m.add_child(l)
	loot.append({"node": m, "kind": kind, "back": 0.0})

func inside(p: Vector3) -> bool:
	return spots.values().any(func(s): return absf(p.x - s.x) < W / 2 and absf(p.z - s.z) < D / 2)

func covers(p: Vector3) -> bool:
	return spots.values().any(func(s): return Vector2(p.x - s.x, p.z - s.z).length() < 11)

# yiqilgandan keyin: uyi bo'lsa uyda, bo'lmasa kasalxonada
func revive_point() -> Vector3:
	return spots["home" if P.data().get_value("p", "home", false) else "hospital"] + Vector3(0, 0, 2)

func near(name: String) -> bool:
	return g.foot and g.hero.node.position.distance_to(spots[name]) < 5.0

func action() -> Array:
	if near("home"):
		return ["home", "Uyda dam olish" if P.data().get_value("p", "home", false) else "Uyni sotib olish: 2000 сомонӣ"]
	if near("hospital"): return ["hospital", "Davolanish: 50 сомонӣ"]
	if near("cafe"): return ["cafe", "Ovqatlanish: 20 сомонӣ"]
	return []

func pay(cost: int) -> bool:
	if g.money < cost:
		g.combat.say("Pul yetarli emas")
		return false
	g.money -= cost
	return true

func press() -> void:
	var a := action()
	if a.is_empty(): return
	match a[0]:
		"home":
			if P.data().get_value("p", "home", false): g.combat.heal(100)
			elif pay(2000):
				P.data().set_value("p", "home", true)
				P.write()
				g.combat.say("Uy sizniki! Endi shu yerda qayta tug‘ilasiz")
		"hospital":
			if pay(50): g.combat.heal(100)
		"cafe":
			if pay(20): g.combat.heal(30)

func _process(dt: float) -> void:
	var a := action()
	button.visible = not a.is_empty() and g.law.time_left() == 0
	if button.visible: button.text = a[1]
	for it in loot:
		var m: MeshInstance3D = it.node
		m.rotate_y(dt * 1.5)
		it.back -= dt
		m.visible = it.back <= 0
		if m.visible and g.foot and g.hero.node.position.distance_to(m.position) < 1.4:
			it.back = 90.0
			match it.kind:
				"nade": g.combat.nades = mini(5, g.combat.nades + 2)
				"med": g.combat.meds = mini(5, g.combat.meds + 1)
				"cash": g.money += 60
			g.combat.say({"nade": "+2 granata", "med": "+1 aptechka", "cash": "+60 сомонӣ"}[it.kind])
