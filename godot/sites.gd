extends Node3D
# ustaxona, dastavka, boks ringi va haykallar
const P = preload("res://profile.gd")
const Chars = preload("res://chars.gd")
const NAMES := {"repair": "Avtoustaxona", "courier": "Dastavka", "ring": "Boks ringi", "somoni": "Ismoili Somoni haykali", "eiffel": "Eyfel minorasi", "liberty": "Ozodlik haykali"}
var g: Node
var spots := {}
var column: VBoxContainer
var info: Label
var shown := ""
var guide := ""
var order := {}
var beacon: MeshInstance3D
var fight := {}

func plan(game: Node) -> void:
	g = game
	set_process(false)
	var taken: Array = [g.law.jail_at, g.law.station_at]
	taken.append_array(g.rooms.spots.values())
	taken.append_array(g.zones_ref.spots)
	for it in [["repair", 30.0], ["courier", 50.0], ["ring", 65.0], ["somoni", 75.0], ["liberty", 120.0], ["eiffel", 170.0]]:
		spots[it[0]] = g.law.find_spot(g.meet, it[1], taken)
		taken.append(spots[it[0]])

func covers(p: Vector3) -> bool:
	return spots.values().any(func(s): return Vector2(p.x - s.x, p.z - s.z).length() < 13)

func mat(color: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m

func part(parent: Node3D, mesh: Mesh, m: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	node.position = at
	parent.add_child(node)
	return node

func box(parent: Node3D, at: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return part(parent, b, m, at)

func cone(parent: Node3D, at: Vector3, bottom: float, top: float, h: float, m: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	return part(parent, c, m, at)

# ikki nuqta orasiga to'sin
func beam(parent: Node3D, a: Vector3, b: Vector3, width: float, m: Material) -> void:
	var node := box(parent, (a + b) / 2, Vector3(width, a.distance_to(b), width), m)
	node.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

func solid(at: Vector3, w: float, d: float) -> void:
	g.fx.fixed.append(PackedVector2Array([Vector2(at.x - w / 2, at.z - d / 2), Vector2(at.x + w / 2, at.z - d / 2), Vector2(at.x + w / 2, at.z + d / 2), Vector2(at.x - w / 2, at.z + d / 2)]))

func title(parent: Node3D, t: String, h: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 72
	l.pixel_size = 0.012
	l.outline_size = 20
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = h
	parent.add_child(l)

func site(name: String) -> Node3D:
	var n := Node3D.new()
	n.position = spots[name]
	add_child(n)
	return n

# godot/models/<nom>.glb qo'yilsa, oddiy model o'rniga o'sha ishlatiladi
func custom(parent: Node3D, name: String, height: float) -> bool:
	var path := "res://models/%s.glb" % name
	if not ResourceLoader.exists(path): return false
	var model: Node3D = load(path).instantiate()
	var b := bounds(model, Transform3D.IDENTITY)
	var k := height / maxf(0.01, b.size.y)
	model.scale *= k
	model.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * k
	parent.add_child(model)
	return true

static func bounds(n: Node, xf: Transform3D) -> AABB:
	if n is Node3D: xf = xf * n.transform
	var total := AABB()
	if n is MeshInstance3D: total = xf * n.mesh.get_aabb()
	for c in n.get_children():
		var b := bounds(c, xf)
		if b.size != Vector3.ZERO: total = b if total.size == Vector3.ZERO else total.merge(b)
	return total

func somoni() -> void:
	var n := site("somoni")
	title(n, NAMES.somoni, 22.0)
	solid(spots.somoni, 8, 8)
	if custom(n, "somoni", 20.0): return
	var granite := mat(Color("8c3b32"), 0.2, 0.35)
	var gold := mat(Color("d8a62a"), 0.85, 0.28)
	for i in 3: box(n, Vector3(0, 0.25 + i * 0.5, 0), Vector3(10 - i * 1.6, 0.5, 8 - i * 1.4), granite)
	box(n, Vector3(0, 3.0, 0), Vector3(3.6, 3.0, 3.0), granite)
	# ortidagi tilla ravoq
	for x in [-3.4, 3.4]: box(n, Vector3(x, 7.0, -1.6), Vector3(0.9, 11.0, 0.9), granite)
	for i in 12:
		var a := PI * i / 12.0
		var b := PI * (i + 1) / 12.0
		beam(n, Vector3(cos(a) * 3.4, 12.5 + sin(a) * 3.2, -1.6), Vector3(cos(b) * 3.4, 12.5 + sin(b) * 3.2, -1.6), 0.7, gold)
	# Ismoili Somoni: rido, tana, bosh, toj, ko'tarilgan qo'l
	cone(n, Vector3(0, 6.4, 0), 1.35, 0.65, 3.8, gold)
	cone(n, Vector3(0, 8.9, 0), 0.75, 0.55, 1.4, gold)
	var head := SphereMesh.new()
	head.radius = 0.45
	head.height = 0.95
	part(n, head, gold, Vector3(0, 10.1, 0))
	cone(n, Vector3(0, 10.75, 0), 0.42, 0.52, 0.45, gold)
	beam(n, Vector3(0.6, 9.2, 0), Vector3(1.8, 10.6, 0.4), 0.32, gold)
	beam(n, Vector3(1.8, 9.4, 0.4), Vector3(1.8, 12.4, 0.4), 0.14, gold)
	beam(n, Vector3(-0.6, 9.2, 0), Vector3(-1.1, 7.6, 0.3), 0.32, gold)
	for x in [-3.6, 3.6]:
		box(n, Vector3(x, 1.5, 2.6), Vector3(0.9, 1.0, 1.9), gold)
		part(n, head, gold, Vector3(x, 2.3, 3.5))

func eiffel() -> void:
	var n := site("eiffel")
	title(n, NAMES.eiffel, 52.0)
	solid(spots.eiffel, 3, 3)
	if custom(n, "eiffel", 48.0): return
	var iron := mat(Color("6e5a48"), 0.7, 0.45)
	var levels := [[0.0, 9.0], [6.0, 6.2], [12.0, 4.2], [20.0, 2.5], [30.0, 1.3], [44.0, 0.35]]
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in levels.size() - 1:
		var lo: Array = levels[i]
		var hi: Array = levels[i + 1]
		for c in 4:
			var a: Vector2 = corners[c] * lo[1]
			var b: Vector2 = corners[(c + 1) % 4] * lo[1]
			var top: Vector2 = corners[c] * hi[1]
			var top2: Vector2 = corners[(c + 1) % 4] * hi[1]
			beam(n, Vector3(a.x, lo[0], a.y), Vector3(top.x, hi[0], top.y), 0.5 if i < 3 else 0.25, iron)
			beam(n, Vector3(a.x, lo[0], a.y), Vector3(top2.x, hi[0], top2.y), 0.16, iron)
			beam(n, Vector3(b.x, lo[0], b.y), Vector3(top.x, hi[0], top.y), 0.16, iron)
			beam(n, Vector3(top.x, hi[0], top.y), Vector3(top2.x, hi[0], top2.y), 0.3, iron)
	for h in [[6.0, 13.5], [12.0, 9.4], [30.0, 3.6]]: box(n, Vector3(0, h[0], 0), Vector3(h[1], 0.4, h[1]), iron)
	cone(n, Vector3(0, 46.5, 0), 0.18, 0.04, 5.0, iron)

func liberty() -> void:
	var n := site("liberty")
	title(n, NAMES.liberty, 24.0)
	solid(spots.liberty, 7, 7)
	if custom(n, "liberty", 21.0): return
	var stone := mat(Color("b7aa92"))
	var copper := mat(Color("5ea894"), 0.35, 0.55)
	var gold := mat(Color("ffca3a"), 0.8, 0.3)
	box(n, Vector3(0, 0.6, 0), Vector3(9, 1.2, 9), stone)
	box(n, Vector3(0, 4.2, 0), Vector3(5, 6, 5), stone)
	box(n, Vector3(0, 7.5, 0), Vector3(6, 0.6, 6), stone)
	cone(n, Vector3(0, 11.4, 0), 2.0, 0.85, 7.2, copper)
	cone(n, Vector3(0, 15.6, 0), 0.95, 0.65, 1.4, copper)
	var head := SphereMesh.new()
	head.radius = 0.7
	head.height = 1.45
	part(n, head, copper, Vector3(0, 17.0, 0))
	for i in 7:
		var a := deg_to_rad(-75.0 + i * 25.0)
		beam(n, Vector3(sin(a) * 0.6, 17.3 + cos(a) * 0.6, 0), Vector3(sin(a) * 1.5, 17.3 + cos(a) * 1.5, 0), 0.14, copper)
	beam(n, Vector3(0.7, 15.6, 0), Vector3(2.1, 19.4, 0), 0.45, copper)
	cone(n, Vector3(2.1, 19.8, 0), 0.25, 0.6, 0.7, gold)
	cone(n, Vector3(2.1, 20.6, 0), 0.4, 0.02, 1.1, gold)
	box(n, Vector3(-1.3, 14.0, 0.7), Vector3(0.9, 1.5, 0.3), copper)

func workshop() -> void:
	var n := site("repair")
	title(n, "АВТОУСТАХОНА", 5.6)
	var steel := mat(Color("475569"), 0.6, 0.4)
	box(n, Vector3(0, 0.05, 0), Vector3(11, 0.05, 11), mat(Color("2f333b")))
	for x in [-5.0, 5.0]:
		for z in [-5.0, 5.0]: box(n, Vector3(x, 2.1, z), Vector3(0.35, 4.2, 0.35), steel)
	box(n, Vector3(0, 4.35, 0), Vector3(11, 0.35, 11), mat(Color("ea580c")))
	for x in [-4.0, -2.8]: box(n, Vector3(x, 0.6, -4.6), Vector3(1.0, 1.2, 0.8), mat(Color("b91c1c"), 0.4))

func depot() -> void:
	var at: Vector3 = spots.courier
	g.rooms.room(at, Color("fde68a"), Color("c2410c"), "ДАСТАВКА")
	var n := site("courier")
	for it in [Vector3(-3.5, 0.5, -3.5), Vector3(-2.3, 0.5, -3.5), Vector3(-3.5, 1.5, -3.5), Vector3(3.5, 0.5, -3.5)]:
		box(n, it, Vector3(1, 1, 1), mat(Color("a8743c")))

func ring() -> void:
	var n := site("ring")
	title(n, "БОКС", 5.0)
	box(n, Vector3(0, 0.08, 0), Vector3(9, 0.12, 9), mat(Color("1d4ed8")))
	var post := mat(Color("e5e7eb"), 0.6, 0.3)
	var corners := [Vector3(-4.5, 0, -4.5), Vector3(4.5, 0, -4.5), Vector3(4.5, 0, 4.5), Vector3(-4.5, 0, 4.5)]
	for i in 4:
		box(n, corners[i] + Vector3(0, 0.8, 0), Vector3(0.25, 1.6, 0.25), post)
		for h in [0.6, 1.0, 1.4]: beam(n, corners[i] + Vector3(0, h, 0), corners[(i + 1) % 4] + Vector3(0, h, 0), 0.06, mat(Color("dc2626")))

func setup(_game: Node) -> void:
	set_process(true)
	workshop()
	depot()
	ring()
	somoni()
	eiffel()
	liberty()
	var m := CylinderMesh.new()
	m.top_radius = 2.0
	m.bottom_radius = 2.0
	m.height = 30.0
	var glow := mat(Color(0.2, 0.9, 0.5, 0.4))
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon = part(self, m, glow, Vector3.ZERO)
	beacon.visible = false
	var layer := CanvasLayer.new()
	add_child(layer)
	var size := get_viewport().get_visible_rect().size
	column = VBoxContainer.new()
	column.position = Vector2(size.x / 2 - 190, size.y - 150)
	layer.add_child(column)
	info = Label.new()
	info.position = Vector2(size.x / 2 - 350, 132)
	info.size = Vector2(700, 30)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 20)
	info.add_theme_constant_override("outline_size", 8)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(info)
	var places := button("JOYLAR", next_guide)
	places.position = Vector2(size.x / 2 - 220, 12)
	places.size = Vector2(130, 50)
	layer.add_child(places)

func button(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(380, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("c2410c")
	st.set_corner_radius_all(12)
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, st)
	if t == "JOYLAR": b.custom_minimum_size = Vector2(130, 50)
	b.pressed.connect(f)
	return b

# keyingi joyga yo'l ko'rsatadi
func next_guide() -> void:
	var keys: Array = [""] + NAMES.keys()
	guide = keys[(keys.find(guide) + 1) % keys.size()]

func here() -> Vector3:
	return g.hero.node.position if g.foot else g.car.position

func near(name: String, r: float) -> bool:
	var p := here()
	return Vector2(p.x - spots[name].x, p.z - spots[name].z).length() < r

func pay(cost: int) -> bool:
	if g.money < cost:
		g.combat.say("Pul yetarli emas")
		return false
	g.money -= cost
	return true

static func armor() -> float:
	return P.data().get_value("p", "car_armor", 0.0)

func actions() -> Array:
	var list := []
	if g.law.time_left() > 0: return list
	if not fight.is_empty(): return [["MUSHT URISH", punch], ["Jangdan chiqish", func(): finish(false)]]
	if near("repair", 7.0):
		var cost := int(g.extras.damage * 3 + (100 - g.extras.fuel) * 2)
		if cost > 0: list.append(["Ta’mirlash va yoqilg‘i: %d сомонӣ" % cost, fix.bind(cost)])
		if armor() < 100: list.append(["Mashinaga zirh: 800 сомонӣ", plate])
	if near("courier", 5.0) and order.is_empty(): list.append(["Dastavka buyurtmasini olish", take_order])
	if g.foot and near("ring", 5.0): list.append(["Boks: 50 tikib jang (yutuq 150)", box_start])
	return list

func fix(cost: int) -> void:
	# pul yetmasa ham mashinasiz qolib ketmaslik uchun boricha olinadi
	g.money -= mini(g.money, cost)
	g.extras.damage = 0.0
	g.extras.fuel = 100.0
	g.fx.repair()
	g.combat.say("Mashina tayyor")

func plate() -> void:
	if not pay(800): return
	P.data().set_value("p", "car_armor", 100.0)
	P.write()
	g.combat.say("Zirh o‘rnatildi: shikast 70% kamayadi")

func take_order() -> void:
	var from := here()
	var want := randf_range(200, 550)
	var best := from + Vector3(want, 0, 0)
	var err := 1e9
	for s in g.segs:
		var e: float = absf(from.distance_to(s[0]) - want) + randf() * 40.0
		if e < err:
			err = e
			best = s[0]
	var d := from.distance_to(best)
	order = {"at": best, "left": d / 4.0 + 45.0, "pay": int(100 + d * 0.5)}
	beacon.position = best + Vector3.UP * 15
	beacon.visible = true
	g.combat.say("Buyurtma olindi: %d сомонӣ" % order.pay)

func box_start() -> void:
	if not pay(50): return
	var at: Vector3 = spots.ring
	g.hero.node.position = at + Vector3(0, 0, 2.5)
	g.hero_yaw = PI
	var h: Dictionary = g.human("Male_Adult_05")
	h.id = "Male_Adult_05"
	h.clip = ""
	h.node.position = at + Vector3(0, 0, -2.5)
	Chars.play(h, "idle")
	fight = {"h": h, "hp": 100.0, "me": 100.0, "t": 1.5, "hit": 0.0, "n": 0}

func punch() -> void:
	if fight.is_empty() or fight.hit > 0: return
	fight.hit = 0.55
	fight.n += 1
	var h: Dictionary = fight.h
	if g.hero.node.position.distance_to(h.node.position) < 1.9:
		var damage := randi_range(9, 16)
		fight.hp -= damage
		g.combat.popup(h.node.position, str(damage))
		g.combat.play(0.45)

func finish(won: bool) -> void:
	if fight.is_empty(): return
	fight.h.node.queue_free()
	fight = {}
	if won:
		g.money += 150
		P.add("boxing")
		P.data().set_value("p", "xp", P.xp() + 80)
		P.write()
		g.combat.say("G‘alaba! +150 сомонӣ")
	else: g.combat.say("Yutqazdingiz")

func box_step(dt: float) -> void:
	var at: Vector3 = spots.ring
	var h: Dictionary = fight.h
	var me: Node3D = g.hero.node
	me.position.x = clampf(me.position.x, at.x - 4.0, at.x + 4.0)
	me.position.z = clampf(me.position.z, at.z - 4.0, at.z + 4.0)
	var d: Vector3 = me.position - h.node.position
	d.y = 0
	h.node.rotation.y = atan2(d.x, d.z)
	fight.t -= dt
	fight.hit -= dt
	if d.length() > 1.4:
		h.node.position += d.normalized() * 1.6 * dt
		Chars.play(h, "walk")
	elif fight.t <= 0:
		fight.t = randf_range(0.9, 1.7)
		h.clip = ""
		Chars.play(h, "jab" if randf() < 0.5 else "cross")
		fight.me -= 3 if g.combat.crouch else randi_range(8, 14)
		g.combat.shake = 0.12
	elif fight.t < 0.4: Chars.play(h, "idle")
	info.text = "Siz %d  :  %d Raqib   (O‘TIR = himoya)" % [maxi(0, int(fight.me)), maxi(0, int(fight.hp))]
	if not g.foot or fight.me <= 0: finish(false)
	elif fight.hp <= 0: finish(true)

func _process(dt: float) -> void:
	var list := actions()
	var key := str(list.map(func(a): return a[0]))
	if key != shown:
		shown = key
		for c in column.get_children():
			column.remove_child(c)
			c.queue_free()
		for a in list: column.add_child(button(a[0], a[1]))
	info.text = ""
	if guide != "":
		info.text = "%s: %d m" % [NAMES[guide], int(here().distance_to(spots[guide]))]
		if near(guide, 9.0): guide = ""
	if not order.is_empty():
		order.left -= dt
		var d := here().distance_to(order.at)
		info.text = "Dastavka: %d m · %d s" % [int(d), int(order.left)]
		if d < 7.0:
			g.money += order.pay
			P.add("deliveries")
			g.combat.say("Yetkazildi! +%d сомонӣ" % order.pay)
		elif order.left <= 0: g.combat.say("Buyurtma kechikdi")
		if d < 7.0 or order.left <= 0:
			order = {}
			beacon.visible = false
	if not fight.is_empty(): box_step(dt)
