extends Node3D
# qamoqxona, militsiya bo'limi, militsiyada ishlash va real vaqt
const P = preload("res://profile.gd")
var g: Node
var jail_at := Vector3.ZERO
var station_at := Vector3.ZERO
var duty := false
var want_night := -1
var clock := 10.0
var suspect: Node3D
var suspect_tag: Label3D
var path := PackedVector3Array()
var held := 0.0
var wait := 0.0
var button: Button
var info: Label

static func now() -> int:
	return int(Time.get_unix_time_from_system())

func time_left() -> int:
	return maxi(0, int(P.data().get_value("p", "jail", 0)) - now())

func covers(p: Vector3) -> bool:
	return Vector2(p.x - jail_at.x, p.z - jail_at.z).length() < 13 or Vector2(p.x - station_at.x, p.z - station_at.z).length() < 13

# ko'cha va binolardan xoli joy
func find_spot(from: Vector3, start: float, other: Vector3) -> Vector3:
	var rects: Array[Rect2] = []
	for key in g.blocks:
		for bl in g.blocks[key]:
			if Vector2(bl[1][0] - from.x, bl[1][1] - from.z).length() > 350: continue
			var r := Rect2(bl[1][0], bl[1][1], 0, 0)
			for i in range(2, bl[1].size() - 1, 2): r = r.expand(Vector2(bl[1][i], bl[1][i + 1]))
			rects.append(r)
	for ring in 30:
		for a in 24:
			var p := from + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 24) * (start + ring * 7.0)
			var area := Rect2(p.x - 11, p.z - 11, 22, 22)
			if p.distance_to(other) < 30 or rects.any(func(r): return r.intersects(area)): continue
			if g.segs.all(func(s): return Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(s[0].x, s[0].z), Vector2(s[0].x, s[0].z) + Vector2(s[1].x, s[1].z) * s[2]).distance_to(Vector2(p.x, p.z)) > 12.0 + s[3] / 2):
				return p
	return from + Vector3(start, 0, 0)

func box(at: Vector3, size: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	b.material = mat
	m.mesh = b
	m.position = at
	add_child(m)

func sign_at(at: Vector3, t: String) -> void:
	for turn in [0.0, PI]:
		var l := Label3D.new()
		l.text = t
		l.font_size = 96
		l.pixel_size = 0.01
		l.outline_size = 24
		l.double_sided = false
		l.position = at + Vector3(0, 0, 0.15 if turn == 0.0 else -0.15)
		l.rotation.y = turn
		add_child(l)

func setup(game: Node) -> void:
	g = game
	jail_at = find_spot(g.meet, 35.0, Vector3.INF)
	station_at = find_spot(g.meet, 28.0, jail_at)
	# qamoqxona: panjarali kamera (14 x 14 m)
	box(jail_at + Vector3(0, 0.03, 0), Vector3(15, 0.06, 15), Color("5b5e66"))
	for i in 21:
		var k := -7.0 + i * 0.7
		for at in [Vector3(k, 1.5, -7), Vector3(k, 1.5, 7), Vector3(-7, 1.5, k), Vector3(7, 1.5, k)]:
			box(jail_at + at, Vector3(0.09, 3.0, 0.09), Color("2b2f38"))
	for at in [Vector3(0, 3.05, -7), Vector3(0, 3.05, 7)]: box(jail_at + at, Vector3(14.2, 0.2, 0.25), Color("2b2f38"))
	for at in [Vector3(-7, 3.05, 0), Vector3(7, 3.05, 0)]: box(jail_at + at, Vector3(0.25, 0.2, 14.2), Color("2b2f38"))
	box(jail_at + Vector3(-5, 0.45, -5.8), Vector3(3, 0.35, 1.2), Color("6b4f3a"))
	sign_at(jail_at + Vector3(0, 4.0, 7), "ҚАМОҚХОНА")
	# militsiya bo'limi
	box(station_at + Vector3(0, 3, -3), Vector3(14, 6, 8), Color("e8ebf0"))
	box(station_at + Vector3(0, 6.2, -3), Vector3(14.6, 0.5, 8.6), Color("1d4ed8"))
	box(station_at + Vector3(0, 1.3, 1.03), Vector3(2.2, 2.6, 0.1), Color("10223f"))
	for x in [-4.8, -2.6, 2.6, 4.8]:
		for y in [1.8, 4.2]: box(station_at + Vector3(x, y, 1.03), Vector3(1.4, 1.5, 0.1), Color("3b82c4"))
	sign_at(station_at + Vector3(0, 7.2, 1), "МИЛИТСИЯ")
	g.fx.fixed.append(PackedVector2Array([Vector2(station_at.x - 7, station_at.z - 7), Vector2(station_at.x + 7, station_at.z - 7), Vector2(station_at.x + 7, station_at.z + 1), Vector2(station_at.x - 7, station_at.z + 1)]))
	var layer := CanvasLayer.new()
	add_child(layer)
	var size := get_viewport().get_visible_rect().size
	button = Button.new()
	button.position = Vector2(size.x / 2 - 190, size.y - 210)
	button.size = Vector2(380, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("1667ff")
	st.set_corner_radius_all(12)
	for k in ["normal", "hover", "pressed"]: button.add_theme_stylebox_override(k, st)
	button.pressed.connect(press)
	layer.add_child(button)
	info = Label.new()
	info.position = Vector2(size.x / 2 - 300, 100)
	info.size = Vector2(600, 30)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_constant_override("outline_size", 8)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(info)
	if time_left() > 0: enter_cell.call_deferred()

func enter_cell() -> void:
	g.foot = true
	g.v = 0.0
	g.hero.node.visible = true
	g.hero.node.position = jail_at
	g.hero_yaw = 0.0
	g.hero.node.rotation.y = 0.0
	g.cam.position = jail_at + Vector3(0, 2.6, -4.0)

func jail(stars: int) -> void:
	end_duty("")
	P.data().set_value("p", "jail", now() + 30 * maxi(1, stars))
	P.write()
	enter_cell()

func end_duty(text: String) -> void:
	duty = false
	if suspect:
		suspect.queue_free()
		suspect = null
	if text != "": g.combat.say(text)

# onlayn: yonidagi qidiruvdagi o'yinchi
func wanted_player() -> int:
	if not duty or not g.net: return -1
	var p: Vector3 = g.hero.node.position if g.foot else g.car.position
	for id in g.net.others:
		var o: Dictionary = g.net.others[id]
		if o.stars > 0 and o.node.position.distance_to(p) < 7: return id
	return -1

func action() -> String:
	var left := time_left()
	if left > 0: return "Garov to‘lab chiqish: %d сомонӣ" % (left * 10)
	if duty and wanted_player() >= 0: return "HIBSGA OLISH"
	var p: Vector3 = g.hero.node.position if g.foot else g.car.position
	if p.distance_to(station_at + Vector3(0, 0, 2)) < 9:
		return "Smenani tugatish" if duty else "Militsiyaga ishga kirish"
	return ""

func press() -> void:
	var left := time_left()
	if left > 0:
		if g.money < left * 10:
			g.combat.say("Garovga pul yetmaydi")
			return
		g.money -= left * 10
		P.data().set_value("p", "jail", now())
		P.write()
		release()
	elif duty and wanted_player() >= 0:
		g.net.send({"arrest": wanted_player()})
	elif duty:
		end_duty("Smena tugadi")
	elif g.police.stars > 0:
		g.combat.say("Qidiruvdagilar ishga olinmaydi")
	else:
		duty = true
		wait = 2.0
		g.combat.say("Siz endi militsiyasiz. Jinoyatchini tuting!")

func release() -> void:
	P.data().set_value("p", "jail", 0)
	P.write()
	g.hero.node.position = jail_at + Vector3(0, 0, 10)
	g.combat.say("Ozodlikka chiqdingiz")

func _process(dt: float) -> void:
	# kun va tun Dushanbe vaqtiga mos (UTC+5)
	clock += dt
	if clock > 5.0:
		clock = 0.0
		var hour := int((now() + 5 * 3600) % 86400 / 3600)
		var night := 1 if hour < 6 or hour >= 19 else 0
		if night != want_night:
			want_night = night
			if g.night != (night == 1): g.toggle_night()
	var end: int = P.data().get_value("p", "jail", 0)
	if end > 0:
		if now() >= end: release()
		else:
			if not g.foot or g.hero.node.position.distance_to(jail_at) > 11: enter_cell()
			var q: Vector3 = g.hero.node.position
			g.hero.node.position = Vector3(clampf(q.x, jail_at.x - 6.5, jail_at.x + 6.5), q.y, clampf(q.z, jail_at.z - 6.5, jail_at.z + 6.5))
			g.police.clear()
	var a := action()
	button.visible = a != ""
	button.text = a
	var p: Vector3 = g.hero.node.position if g.foot else g.car.position
	if end > now(): info.text = "Qamoqda: %d soniya qoldi" % time_left()
	elif duty: patrol(dt, p)
	else: info.text = ""

# jinoyatchi mashinasi ko'chalar bo'ylab qochadi
func patrol(dt: float, p: Vector3) -> void:
	if g.police.stars > 0:
		end_duty("Jinoyat qildingiz: ishdan bo‘shatildingiz")
		return
	var a: AStar3D = g.extras.astar
	if not suspect:
		info.text = "Militsiya smenasi: chaqiruv kutilmoqda"
		wait -= dt
		if wait > 0 or a.get_point_count() < 2: return
		var start := a.get_point_position(a.get_closest_point(p + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 80.0))
		suspect = g.make_car("compact84", false)
		suspect.position = start
		suspect_tag = Label3D.new()
		suspect_tag.position.y = 2.6
		suspect_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		suspect_tag.pixel_size = 0.012
		suspect_tag.outline_size = 16
		suspect_tag.no_depth_test = true
		suspect_tag.modulate = Color("ff5555")
		suspect.add_child(suspect_tag)
		path = PackedVector3Array()
		held = 0.0
		return
	var d := suspect.position.distance_to(p)
	if path.is_empty():
		var far := suspect.position + (suspect.position - p).normalized() * 200.0
		path = a.get_point_path(a.get_closest_point(suspect.position), a.get_closest_point(far))
		if path.size() < 2: path = a.get_point_path(a.get_closest_point(suspect.position), a.get_point_ids()[randi() % a.get_point_count()])
	if path.size():
		var speed := 4.0 if d < 12 else 11.0
		var to := path[0] - suspect.position
		if to.length() > 1: suspect.rotation.y = lerp_angle(suspect.rotation.y, atan2(to.x, to.z), minf(1, dt * 6))
		suspect.position = suspect.position.move_toward(path[0], speed * dt)
		if suspect.position.distance_to(path[0]) < 1: path.remove_at(0)
	suspect_tag.text = "JINOYATCHI · %d m" % int(d)
	held = held + dt if d < 9 else maxf(0.0, held - dt)
	info.text = "Jinoyatchini 3 soniya yaqindan ushlab turing: %d m" % int(d)
	if held >= 3.0:
		g.money += 300
		P.add("arrests")
		P.data().set_value("p", "xp", P.xp() + 100)
		P.write()
		suspect.queue_free()
		suspect = null
		wait = 6.0
		g.combat.say("Jinoyatchi ushlandi! +300 сомонӣ")
