extends CanvasLayer
var g
var cop: Node3D
var lamps: Array[MeshInstance3D] = []
var siren := AudioStreamPlayer.new()
var info := Label.new()
var path := PackedVector3Array()
var speed := 0.0
var t := 0.0
var repath := 0.0
var held := 0.0
var lost := 0.0
var immune := 5.0
var note := 0.0
var last_light := Vector2i.MAX
var stars := 0

# jinoyat: yulduz qo'shiladi va militsiya quvadi
func crime(n: int) -> void:
	stars = mini(3, stars + n)
	if not cop:
		immune = 0.0
		wanted("Qidiruvdasiz!")

func clear() -> void:
	stars = 0
	if cop: finish("")

func setup(game) -> void:
	g = game
	var x: float = g.get_viewport().get_visible_rect().size.x
	info.position = Vector2(x / 2 - 300, 66)
	info.size = Vector2(600, 40)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 26)
	info.add_theme_constant_override("outline_size", 8)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(info)
	var w := AudioStreamWAV.new()
	var data := PackedByteArray()
	var phase := 0.0
	for i in 22050:
		phase += (650.0 if i < 11025 else 900.0) / 22050.0
		data.append(int(sin(phase * TAU) * 60) & 255)
	w.data = data
	w.mix_rate = 22050
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = 22050
	siren.stream = w
	siren.volume_db = -14
	add_child(siren)

func say(text: String) -> void:
	info.text = text
	note = 3.0

func wanted(reason: String) -> void:
	if cop or immune > 0: return
	stars = maxi(stars, 1)
	var back := Vector3(sin(g.yaw), 0, cos(g.yaw))
	cop = g.make_car("sedan76", false)
	cop.position = g.car.position - back * 45
	cop.rotation.y = g.yaw
	lamps.clear()
	for side in [-0.35, 0.35]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.6, 0.2, 0.35)
		mi.mesh = b
		var m: StandardMaterial3D = g.mat(Color.RED if side < 0 else Color.BLUE)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.position = Vector3(side, 1.75, 0)
		cop.add_child(mi)
		lamps.append(mi)
	var sign := Label3D.new()
	sign.text = "МИЛИТСИЯ"
	sign.font_size = 64
	sign.pixel_size = 0.004
	sign.outline_size = 16
	sign.position = Vector3(0, 1.1, -2.65)
	sign.rotation.y = PI
	cop.add_child(sign)
	speed = 8.0
	lost = 0.0
	held = 0.0
	repath = 0.0
	siren.play()
	say(reason + " To‘xtang!")

func finish(text: String) -> void:
	cop.queue_free()
	cop = null
	siren.stop()
	immune = 8.0
	say(text)

func _process(dt: float) -> void:
	if get_tree().paused:
		siren.stream_paused = true
		return
	siren.stream_paused = false
	t += dt
	immune -= dt
	note -= dt
	var p: Vector3 = g.car.position
	var light := ""
	var f := Vector3(sin(g.yaw), 0, cos(g.yaw))
	for s in g.roads.get(g.cell(p.x, p.z), []):
		var end: Vector3 = s[0] + s[1] * s[2]
		var d := end.distance_to(p)
		if d > 35 or s[3] <= 8 or f.dot(s[1]) < 0.8 or not g.extras.lights.has(g.key_of(end)): continue
		var red := int(g.extras.t / 9) % 2 == int(absf(s[1].x) > absf(s[1].z))
		light = "SVETOFOR: QIZIL" if red else "SVETOFOR: YASHIL"
		if red and d < 5 and g.v > 5 and not g.foot and last_light != g.key_of(end):
			last_light = g.key_of(end)
			wanted("Qizil chiroqdan o‘tdingiz.")
		break
	if note <= 0: info.text = "Militsiya quvyapti " + "★".repeat(stars) if cop else light
	info.modulate = Color("ff5555") if cop or "QIZIL" in info.text else (Color("55ff88") if "YASHIL" in info.text else Color.WHITE)
	if not cop: return
	var flash := int(t * 6) % 2
	for i in 2: lamps[i].visible = i == flash
	var target: Vector3 = g.hero.node.position if g.foot else p
	var dist := cop.position.distance_to(target)
	repath -= dt
	if repath <= 0:
		repath = 2.0
		var a: AStar3D = g.extras.astar
		path = a.get_point_path(a.get_closest_point(cop.position), a.get_closest_point(target))
		if path.size() > 1: path.remove_at(0)
	while path.size() and cop.position.distance_to(path[0]) < 5: path.remove_at(0)
	var aim: Vector3 = target if dist < 25 or path.is_empty() else path[0]
	speed = move_toward(speed, 0.0 if dist < 8 else 22.0 + stars * 4.0, 9.0 * dt)
	var step := cop.position.move_toward(aim, speed * dt)
	if not g.fx.solid(step) and step.distance_to(target) > 6.0: cop.position = step
	var to := aim - cop.position
	if to.length() > 1: cop.rotation.y = lerp_angle(cop.rotation.y, atan2(to.x, to.z), minf(1, dt * 5))
	held = held + dt if dist < 11 and (g.foot or absf(g.v) < 2) else 0.0
	lost = lost + dt if dist > 140 else 0.0
	if held > 1.5:
		var fine := mini(100 * maxi(1, stars), g.money)
		g.money -= fine
		var level := stars
		stars = 0
		finish("Ushlandingiz. Qamoqxonaga olib ketildingiz. Jarima: %d сомонӣ" % fine)
		g.law.jail(level)
	elif lost > 7:
		stars = 0
		g.Profile.add("escapes")
		finish("Militsiyadan qutuldingiz")
