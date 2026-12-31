extends CanvasLayer
var g
var smoke := CPUParticles3D.new()
var spark := CPUParticles3D.new()
var marks: Array[MeshInstance3D] = []
var next_mark := 0
var mark_t := 0.0
var last_v := 0.0
var info := Label.new()
var gate := MeshInstance3D.new()
var points: Array[Vector3] = []
var mode := ""
var clock := 0.0
var limit := 0.0
var coins: Array[MeshInstance3D] = []

func drop_coin(c: MeshInstance3D) -> void:
	var s: Array = g.random_near(40, 300)
	c.position = s[0] + s[1] * randf() * s[2] + Vector3(0, 1.0, 0)

func make_coins() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.6
	disc.bottom_radius = 0.6
	disc.height = 0.12
	disc.radial_segments = 20
	var gold: StandardMaterial3D = g.mat(Color("ffc81e"), null, 0.2)
	gold.metallic = 0.8
	gold.emission_enabled = true
	gold.emission = Color("7a5200")
	for i in 25:
		var c := MeshInstance3D.new()
		c.mesh = disc
		c.material_override = gold
		c.rotation.x = PI / 2
		c.visibility_range_end = 160
		g.add_child(c)
		coins.append(c)
		drop_coin(c)

func coin_tick(dt: float) -> void:
	for c in coins:
		c.rotate_y(dt * 3)
		var d := Vector2(c.position.x - g.car.position.x, c.position.z - g.car.position.z).length()
		if d < 2.6 and not g.foot:
			g.Profile.add("coins")
			g.money += 20
			info.text = "+20 сомонӣ"
			drop_coin(c)
		elif d > 450:
			drop_coin(c)

func particles(p: CPUParticles3D, color: Color, size: float, amount: int, life: float, grav: float, power: float) -> void:
	var b := BoxMesh.new()
	b.size = Vector3.ONE * size
	var m: StandardMaterial3D = g.mat(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.material = m
	p.mesh = b
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 60
	p.gravity = Vector3(0, grav, 0)
	p.initial_velocity_min = power * 0.4
	p.initial_velocity_max = power
	p.emitting = false
	g.add_child(p)

func setup(game) -> void:
	g = game
	particles(smoke, Color(0.8, 0.8, 0.8, 0.18), 0.22, 30, 1.0, 0.6, 1.2)
	particles(spark, Color("ffc43d"), 0.07, 40, 0.5, -14.0, 7.0)
	spark.one_shot = true
	spark.explosiveness = 0.95
	var q := PlaneMesh.new()
	q.size = Vector2(0.28, 0.9)
	var dark: StandardMaterial3D = g.mat(Color(0.02, 0.02, 0.02, 0.6))
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 80:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = dark
		mi.visible = false
		g.add_child(mi)
		marks.append(mi)
	var ring := TorusMesh.new()
	ring.inner_radius = 4.0
	ring.outer_radius = 4.6
	gate.mesh = ring
	var gold: StandardMaterial3D = g.mat(Color("ffcc00"))
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gate.material_override = gold
	gate.visible = false
	g.add_child(gate)
	info.position = Vector2(g.get_viewport().get_visible_rect().size.x / 2 - 300, 104)
	info.size = Vector2(600, 40)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 26)
	info.add_theme_constant_override("outline_size", 8)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.modulate = Color("ffd633")
	add_child(info)
	make_coins()

func hit(at: Vector3) -> void:
	spark.position = at + Vector3(0, 0.3, 0)
	spark.restart()

# poyga: 6 nazorat nuqtasi; yetkazish: olish va topshirish
func begin(kind: String) -> void:
	var a: AStar3D = g.extras.astar
	var from := a.get_closest_point(g.car.position)
	var path := PackedVector3Array()
	for i in 80:
		var s: Array = g.random_near(500, 900)
		path = a.get_point_path(from, a.get_closest_point(s[0]))
		if path.size() > 8: break
	if path.size() <= 8: return
	var length := 0.0
	for i in range(1, path.size()): length += path[i].distance_to(path[i - 1])
	points.clear()
	var n := 6 if kind == "race" else 2
	for i in range(1, n + 1): points.append(path[(path.size() - 1) * i / n])
	mode = kind
	clock = 0.0
	limit = length / 11.0 + 20.0
	g.extras.route = path
	gate.visible = true

func end(text: String) -> void:
	mode = ""
	gate.visible = false
	g.extras.route = PackedVector3Array()
	info.text = text
	get_tree().create_timer(4.0).timeout.connect(func():
		if mode == "": info.text = "")

func _process(dt: float) -> void:
	if get_tree().paused: return
	var fwd := Vector3(sin(g.yaw), 0, cos(g.yaw))
	var side := Vector3(cos(g.yaw), 0, -sin(g.yaw))
	var braking: bool = Input.is_action_pressed("brake") and absf(g.v) > 8
	var drift: bool = not g.foot and (braking or absf(g.steer * g.v) > 4.5)
	smoke.emitting = drift
	smoke.position = g.car.position - fwd * 1.8 + Vector3(0, 0.3, 0)
	mark_t -= dt
	if drift and mark_t <= 0:
		mark_t = 0.04
		for k in [-0.75, 0.75]:
			var m := marks[next_mark]
			next_mark = (next_mark + 1) % marks.size()
			m.position = g.car.position - fwd * 1.4 + side * k + Vector3(0, 0.17, 0)
			m.rotation.y = g.yaw
			m.visible = true
	# kuzov og'ishi va cho'kishi
	var acc: float = clampf((g.v - last_v) / maxf(dt, 0.001), -18, 18)
	last_v = g.v
	var body: Node3D = g.vehicle
	body.rotation.z = lerpf(body.rotation.z, g.steer * g.v * 0.006, minf(1, dt * 6))
	body.rotation.x = lerpf(body.rotation.x, -acc * 0.003, minf(1, dt * 5))
	coin_tick(dt)
	if mode == "": return
	clock += dt
	gate.position = points[0] + Vector3(0, 0.6, 0)
	gate.rotate_y(dt * 2)
	info.text = "%s  %d / %d s" % ["POYGA, qoldi: %d" % points.size() if mode == "race" else ("Yukni oling" if points.size() == 2 else "Yukni topshiring"), int(clock), int(limit)]
	if not g.foot and g.car.position.distance_to(points[0]) < 9:
		points.remove_at(0)
		if points.is_empty():
			var stars := 3 if clock < limit * 0.6 else (2 if clock < limit * 0.8 else 1)
			var prize := stars * (150 if mode == "race" else 100)
			g.money += prize
			g.Profile.add("races" if mode == "race" else "deliveries")
			end("G‘alaba! Yulduz: %d, mukofot: %d сомонӣ" % [stars, prize])
			return
	if clock > limit: end("Vaqt tugadi")
