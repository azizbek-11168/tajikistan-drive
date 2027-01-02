extends Control
# piyoda tugmalari, bank xizmatlari va bank o'g'irligi
var g: Node
var jump := 0.0
var vy := 0.0
var crouch := false
var hp := 100.0
var alarm := false
var loot := false
var guards := []
var people := []
var world: Node3D
var atm := Vector3.ZERO
var note := ""
var note_t := 0.0
var cool := 0.0
# [sig'im, qayta o'qlash s, otish oralig'i s, masofa m, avtomat, tovush]
const ARMS := {"Pistolet": [12, 1.1, .42, 45.0, false, 1.4], "MP5": [30, 1.6, .11, 40.0, true, 1.7],
	"Ov miltig'i": [6, 2.2, .95, 25.0, false, 0.7], "AK-74": [30, 2.0, .18, 70.0, true, 1.0],
	"Pulemyot": [80, 3.8, .12, 80.0, true, 0.85], "SVD": [10, 2.4, 1.25, 160.0, false, 0.6]}
var ammo := {}
var reloading := 0.0
var nades := 2
var meds := 1
var held := -1
var shake := 0.0
var hit_t := 0.0
var gun_node: Node3D
var aiming := 0.0
var calm := 0.0
var sound := AudioStreamPlayer.new()

func arm() -> Array:
	return ARMS.get(gun(), ARMS.Pistolet)

func clip() -> int:
	return ammo.get(gun(), arm()[0])

func reload() -> void:
	if reloading <= 0 and gun() != "" and clip() < arm()[0]: reloading = arm()[1]

func damage(n: float) -> void:
	hp -= n
	calm = 6.0

func targets() -> Array:
	return guards + (g.arenas.bots if g.arenas else [])

func heal(n: int) -> void:
	hp = minf(100, hp + n)
	if g.net:
		g.net.hp = mini(100, g.net.hp + n)
		g.net.send({"heal": n})
	say("Sog‘liq tiklandi")

func use_med() -> void:
	if meds <= 0: say("Aptechka yo‘q: omborlardan toping")
	elif hp >= 100 and (not g.net or g.net.hp >= 100): say("Sog‘liq to‘liq")
	else:
		meds -= 1
		heal(40)

func throw_nade() -> void:
	if nades <= 0 or g.law.time_left() > 0:
		say("Granata yo‘q: omborlardan toping")
		return
	nades -= 1
	g.police.crime(2)
	var from: Vector3 = g.hero.node.position + Vector3.UP * 1.4
	var to: Vector3 = g.hero.node.position + Vector3(sin(g.hero_yaw), 0, cos(g.hero_yaw)) * 18.0
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.3
	ball.mesh = sphere
	g.add_child(ball)
	var t := ball.create_tween()
	t.tween_method(func(k: float): ball.position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 4.0, 0.0, 1.0, 0.9)
	t.tween_callback(func():
		ball.queue_free()
		explode(to))

func explode(at: Vector3) -> void:
	var boom := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.55, 0.1, 0.85)
	sphere.material = mat
	boom.mesh = sphere
	boom.position = at + Vector3.UP
	g.add_child(boom)
	var t := boom.create_tween().set_parallel()
	t.tween_property(boom, "scale", Vector3.ONE * 9.0, 0.35)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	t.chain().tween_callback(boom.queue_free)
	play(0.35)
	shake = 0.5
	for q in targets():
		if q.hp > 0 and q.node.position.distance_to(at) < 7: drop_guard(q, 100)
	if g.net:
		var ll: Vector2 = g.net.lat_lon(at)
		g.net.send({"nade": [ll.x, ll.y]})

func drop_guard(q: Dictionary, damage: float) -> void:
	q.hp -= damage
	popup(q.node.position, str(int(damage)))
	hit_t = 0.15
	if q.hp <= 0:
		if q.has("h"):
			preload("res://chars.gd").play(q.h, "die")
			q.back = 25.0
			g.money += 40
			g.Profile.add("bots")
			say("Raqib yiqitildi! +40 сомонӣ")
		else:
			if q.anim: q.anim.stop()
			q.node.rotation.x = -PI / 2
			q.node.position.y += 0.2

# zarar raqami
func popup(at: Vector3, t: String) -> void:
	var l := Label3D.new()
	l.text = t
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.012
	l.outline_size = 14
	l.modulate = Color("ffd34d")
	l.position = at + Vector3.UP * 2.2
	g.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.2, 0.6)
	tw.tween_callback(l.queue_free)

func play(pitch: float) -> void:
	sound.pitch_scale = pitch
	sound.play()

# o'q ovozi: so'nib boruvchi shovqin
func gun_sound() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	var data := PackedByteArray()
	var last := 0.0
	for i in 4400:
		last = lerpf(last, randf_range(-1, 1), 0.55)
		data.append(int(last * exp(-i / 700.0) * 120) & 255)
	w.data = data
	w.mix_rate = 22050
	return w
var keys := []
var guard_scale := 1.0

func at(x: float, z: float, y := 0.45) -> Vector3:
	return g.bank.transform * Vector3(x, y, z)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sound.stream = gun_sound()
	sound.max_polyphony = 6
	sound.volume_db = -6
	add_child(sound)
	build()

# eng yaqin bank atrofidagi qo'riqchi, mijoz va bankomat
func build() -> void:
	if world: world.queue_free()
	guards = []
	people = []
	world = Node3D.new()
	g.add_child(world)
	atm = at(9, 11.4)
	build_atm()
	for p in [Vector2(-2.6, 8), Vector2(2.6, 8), Vector2(-13, -3), Vector2(8, -6)]:
		var n: Node3D = load("res://guard.glb").instantiate()
		var root := Node3D.new()
		world.add_child(root)
		root.add_child(n)
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var top := -1e9
		var low := 1e9
		for i in sk.get_bone_count():
			var y: float = (sk.global_transform * sk.get_bone_global_pose(i).origin).y - root.global_position.y
			top = maxf(top, y)
			low = minf(low, y)
		var k := 1.75 / maxf(0.01, top - low)
		n.scale *= k
		guard_scale = k
		n.position.y = -low * k
		var anim: AnimationPlayer = null
		var list := n.find_children("*", "AnimationPlayer", true, false)
		if not list.is_empty(): anim = list[0]
		root.position = at(p.x, p.y)
		root.rotation.y = g.bank.rotation.y
		guards.append({"node": root, "home": root.position, "hp": 100.0, "t": randf() * 2, "anim": anim})
	var names := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_05", "Female_Adult_04"]
	for i in 6:
		var h: Dictionary = g.human(names[i % 4])
		h.node.position = at(-6 + i * 2.4, 3.5 + (i % 3) * 1.4)
		h.node.rotation.y = g.bank.rotation.y + PI + randf() - 0.5
		h.home = h.node.position
		preload("res://npc.gd").animate(h, "idle" if i % 2 == 0 else "idle2")
		people.append(h)

func part(size: Vector3, pos: Vector3, color: Color, glow := false) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.35
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	b.material = mat
	m.mesh = b
	m.transform = g.bank.transform * Transform3D(Basis(), Vector3(9, 0.45, 11.4) + pos)
	world.add_child(m)

func build_atm() -> void:
	part(Vector3(1.0, 1.9, 0.6), Vector3(0, 0.95, 0), Color("0b3d91"))
	part(Vector3(1.04, 0.28, 0.66), Vector3(0, 1.98, 0), Color("f5b301"), true)
	part(Vector3(0.74, 0.5, 0.04), Vector3(0, 1.42, 0.31), Color("101418"))
	part(Vector3(0.66, 0.42, 0.02), Vector3(0, 1.42, 0.335), Color("2a9df4"), true)
	part(Vector3(0.62, 0.06, 0.24), Vector3(0, 1.02, 0.37), Color("c9ced6"))
	for x in 3:
		for y in 3: part(Vector3(0.07, 0.025, 0.05), Vector3(-0.1 + x * 0.1, 1.06, 0.33 + y * 0.065), Color("2b2f36"))
	part(Vector3(0.42, 0.05, 0.04), Vector3(0, 0.78, 0.31), Color("20e070"), true)
	var l := Label3D.new()
	l.text = "BANKOMAT 24/7"
	l.font_size = 48
	l.pixel_size = 0.0028
	l.transform = g.bank.transform * Transform3D(Basis(), Vector3(9, 2.43, 11.74))
	world.add_child(l)

func say(t: String) -> void:
	note = t
	note_t = 3.0

func buttons() -> Array:
	var s := get_viewport_rect().size
	var list := [["OT", "O‘Q", Vector2(s.x - 120, s.y - 225), 74.0], ["JUMP", "SAKRA", Vector2(s.x - 100, s.y - 78), 54.0], ["SIT", "O‘TIR", Vector2(s.x - 232, s.y - 78), 54.0]]
	var p: Vector3 = g.hero.node.position
	if p.distance_to(atm) < 3.0 or p.distance_to(at(-8, 1.4)) < 3.5: list.append(["BANK", "BANK", Vector2(s.x / 2 - 90, s.y - 90), 62.0])
	if not loot and not alarm and p.distance_to(at(-8, 1.4)) < 3.5: list.append(["ROB", "O‘MARISH", Vector2(s.x / 2 + 70, s.y - 90), 66.0])
	if g.extras.guns.size() > 1: list.append(["GUN", gun(), Vector2(s.x - 250, s.y - 320), 40.0])
	if gun() != "": list.append(["RELOAD", "..." if reloading > 0 else "%d/%d" % [clip(), arm()[0]], Vector2(s.x - 262, s.y - 200), 46.0])
	list.append(["NADE", "BOMBA %d" % nades, Vector2(s.x - 366, s.y - 160), 42.0])
	list.append(["MED", "DORI %d" % meds, Vector2(s.x - 360, s.y - 66), 42.0])
	if g.net and g.net.armor < 100: list.append(["ARMOR", "BRON", Vector2(s.x - 462, s.y - 62), 42.0])
	if g.places.near_shop(p): list.append(["SHOP", "DO‘KON", Vector2(s.x / 2 - 90, s.y - 90), 62.0])
	return list

func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch): return
	if not e.pressed:
		if e.index == held: held = -1
		return
	if not visible: return
	for b in keys:
		if e.position.distance_to(b[2]) <= b[3]:
			match b[0]:
				"OT":
					held = e.index
					shoot()
				"RELOAD": reload()
				"NADE": throw_nade()
				"MED": use_med()
				"GUN": gun_i += 1
				"ARMOR":
					if g.money >= 300 and g.net.send({"armor": 1}): say("Bronejilet so‘raldi")
					else: say("Pul yoki aloqa yetarli emas")
				"JUMP": if jump <= 0.0: vy = 4.2
				"SIT": crouch = not crouch
				"BANK": bank_menu()
				"ROB": rob()
				"SHOP": g.extras.gun_shop()

var gun_i := 0

func gun() -> String:
	var guns: Array = g.extras.guns
	return "" if guns.is_empty() else guns[gun_i % guns.size()]

# devor ortidagi nishonga o'q tegmaydi
func clear_line(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 1.2)
	for i in range(1, n):
		if g.fx.solid(a.lerp(b, float(i) / n)): return false
	return true

func shoot() -> void:
	if g.sites_ref and not g.sites_ref.fight.is_empty():
		g.sites_ref.punch()
		return
	if g.law.time_left() > 0: return
	if cool > 0: return
	if g.extras.guns.is_empty():
		say("Qurol yo‘q: MENYU → QUROL DO‘KONI")
		return
	if reloading > 0: return
	if clip() <= 0:
		reload()
		return
	ammo[gun()] = clip() - 1
	cool = arm()[2]
	play(arm()[5])
	shake = maxf(shake, 0.06 if arm()[4] else 0.14)
	var flash := OmniLight3D.new()
	flash.light_color = Color("ffb347")
	flash.light_energy = 3.0
	flash.position = g.hero.node.position + Vector3(sin(g.hero_yaw), 1.4, cos(g.hero_yaw)) * Vector3(0.8, 1, 0.8)
	g.add_child(flash)
	get_tree().create_timer(0.06).timeout.connect(flash.queue_free)
	aiming = 1.2
	var arena: bool = g.arenas != null and g.arenas.covers(g.hero.node.position)
	if not arena: g.police.crime(1)
	var p: Vector3 = g.hero.node.position
	var fwd := Vector3(sin(g.hero_yaw), 0, cos(g.hero_yaw))
	var best = null
	for q in targets():
		if q.hp <= 0: continue
		var d: Vector3 = q.node.position - p
		if d.length() < mini(45, int(arm()[3])) and fwd.dot(d.normalized()) > 0.85 and clear_line(p, q.node.position) and (best == null or d.length() < best.node.position.distance_to(p)): best = q
	var end: Vector3 = p + fwd * 25 + Vector3.UP * 1.2
	# haqiqiy o'yinchini nishonga olamiz; zararni server hisoblaydi
	var target := -1
	var reach: float = arm()[3]
	if g.net:
		for id in g.net.others:
			var o: Dictionary = g.net.others[id]
			var d: Vector3 = o.node.position - p
			if o.foot and d.length() < reach and fwd.dot(d.normalized()) > 0.9 and clear_line(p, o.node.position):
				reach = d.length()
				target = id
		if target >= 0:
			end = g.net.others[target].node.position + Vector3.UP * 1.2
			best = null
			hit_t = 0.15
		g.net.send({"shot": target, "gun": gun()})
	if best != null:
		end = best.node.position + Vector3.UP * 1.2
		drop_guard(best, {"Pistolet": 34, "MP5": 22, "AK-74": 34, "Pulemyot": 30, "Ov miltig'i": 80, "SVD": 100}.get(gun(), 34))
	tracer(p + Vector3.UP * 1.3, end, Color("ffd34d"))
	if p.distance_to(g.bank.position) < 45: start_alarm()

func tracer(a: Vector3, b: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)
	mesh.surface_end()
	m.mesh = mesh
	world.add_child(m)
	get_tree().create_timer(0.09).timeout.connect(m.queue_free)

func start_alarm() -> void:
	if not alarm: say("SIGNALIZATSIYA! Qo‘riqchilar o‘q uzmoqda")
	alarm = true

func rob() -> void:
	loot = true
	start_alarm()
	say("Pul olindi! Bankdan 30 metr uzoqqa qoching")

func reset() -> void:
	alarm = false
	loot = false
	hp = 100
	for q in guards:
		q.hp = 100.0
		q.node.rotation = Vector3(0, g.bank.rotation.y, 0)
		q.node.position = q.home
	for h in people: h.node.position = h.home; h.node.scale = Vector3.ONE

func bank_menu() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	var x = g.extras
	var b = x.open("NAMUNA BANK")
	b.add_child(x.say("Naqd: %d · Omonat: %d · Qarz: %d" % [g.money, cfg.get_value("s", "dep", 0), cfg.get_value("s", "loan", 0)], 18))
	for a in [["Omonatga 500 qo‘yish (kuniga +1%)", "dep", 500], ["Omonatdan 500 olish", "wd", 500], ["1000 qarz olish (kuniga 5%)", "loan", 1000], ["5000 qarz olish (kuniga 5%)", "loan", 5000], ["Qarzni to‘lash", "pay", 100000]]:
		x.btn(b, a[0], func():
			g.net.sync("", {"bank": a[1], "n": a[2]})
			say("So‘rov yuborildi")
			x.close())
	x.btn(b, "YOPISH", x.close)

func _process(dt: float) -> void:
	visible = g.foot
	cool -= dt
	note_t -= dt
	shake = move_toward(shake, 0.0, dt * 0.9)
	g.cam.h_offset = randf_range(-shake, shake)
	g.cam.v_offset = randf_range(-shake, shake)
	hit_t -= dt
	if reloading > 0:
		reloading -= dt
		if reloading <= 0: ammo[gun()] = arm()[0]
	if not g.foot:
		held = -1
		if gun_node: gun_node.visible = false
		return
	# avtomat qurollar tugma bosib turilganda otadi
	if held >= 0 and gun() != "" and arm()[4]: shoot()
	if not alarm and not loot:
		var near: Node3D = g.bank
		for b in g.banks:
			if b.position.distance_to(g.hero.node.position) < near.position.distance_to(g.hero.node.position): near = b
		if near != g.bank:
			g.bank = near
			build()
	vy -= 12.0 * dt
	jump = maxf(0.0, jump + vy * dt)
	if jump == 0.0: vy = maxf(vy, 0.0)
	# realistik modellarda haqiqiy o'tirish animatsiyasi bor
	g.hero.node.scale.y = 0.68 if crouch and preload("res://chars.gd").blocky(g.hero.id) else 1.0
	calm -= dt
	if calm <= 0 and hp > 0: hp = minf(100, hp + 6 * dt)
	aiming -= dt
	if not gun_node: gun_node = preload("res://chars.gd").make_gun(g)
	gun_node.visible = g.foot and gun() != "" and aiming > 0
	if gun_node.visible:
		preload("res://chars.gd").aim(g.hero, Vector3(sin(g.hero_yaw), 0, cos(g.hero_yaw)), gun_node)
	var p: Vector3 = g.hero.node.position
	var door := at(0, 12.5)
	for q in guards:
		if q.hp <= 0: continue
		var moving := false
		if alarm and q.node.position.distance_to(p) < 28:
			var d: Vector3 = p - q.node.position
			d.y = 0
			q.node.rotation.y = atan2(d.x, d.z)
			if d.length() > 7:
				var step: Vector3 = q.node.position + d.normalized() * 2.2 * dt
				if not g.fx.solid(step):
					q.node.position = step
					moving = true
			q.t -= dt
			if q.t <= 0:
				q.t = 1.1 + randf()
				tracer(q.node.position + Vector3.UP * 1.3, p + Vector3.UP, Color("ff5533"))
				if randf() < (0.2 if crouch or jump > 0 else 0.5): damage(9)
		if q.anim:
			var want := "Run" if moving else "Idle"
			for a in q.anim.get_animation_list():
				if want.to_lower() in String(a).to_lower() and q.anim.current_animation != a: q.anim.play(a)
	for i in people.size():
		var h: Dictionary = people[i]
		var player: AnimationPlayer = h.node.get_node_or_null("Player")
		if not alarm:
			if player and not player.is_playing(): preload("res://npc.gd").animate(h, "idle")
			continue
		if player and i % 2 == 1: player.stop()
		elif player and player.current_animation != "fear": preload("res://npc.gd").animate(h, "fear")
		if i % 2 == 0:
			h.node.scale.y = 0.6
		else:
			var d: Vector3 = door + g.bank.transform.basis.x * (i - 3) * 3.0 - h.node.position
			d.y = 0
			var run := d.length() > 0.5
			if run:
				h.node.position += d.normalized() * 3.2 * dt
				h.node.rotation.y = atan2(d.x, d.z)
				h.ph += dt * 12
			g.walk_pose(h, run)
	if hp <= 0:
		g.respawn("Siz yaralandingiz")
	elif alarm and p.distance_to(g.bank.position) > 42:
		if loot:
			g.net.sync("", {"rob": 1})
			g.Profile.add("robberies")
		reset()
		say("Qochib qutuldingiz!")
	keys = buttons()
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	const PICS := {"OT": preload("res://ui/fire.png"), "JUMP": preload("res://ui/jump.png"), "SIT": preload("res://ui/crouch.png"), "SHOP": preload("res://ui/shop.png"), "BANK": preload("res://ui/use.png")}
	for b in keys:
		if PICS.has(b[0]):
			var size_b: Vector2 = Vector2.ONE * b[3] * 2.0
			if b[0] == "BANK": size_b = Vector2(b[3] * 2.6, b[3] * 1.07)
			draw_texture_rect(PICS[b[0]], Rect2(b[2] - size_b / 2, size_b), false, Color(1.4, 1.4, 1.4) if b[0] == "SIT" and crouch else Color.WHITE)
		else:
			draw_texture_rect(preload("res://ui/round.png"), Rect2(b[2] - Vector2.ONE * b[3], Vector2.ONE * b[3] * 2), false)
			draw_string(font, b[2] + Vector2(-b[3], 7), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[3] * 2, 20)
	# nishon belgisi; tekkanda qizil xoch
	if gun() != "":
		var aim: Vector3 = g.hero.node.position + Vector3(sin(g.hero_yaw), 0, cos(g.hero_yaw)) * 18.0 + Vector3.UP * 1.3
		if not g.cam.is_position_behind(aim):
			var o: Vector2 = g.cam.unproject_position(aim)
			var color := Color("ff3b3b") if hit_t > 0 else Color.WHITE
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				if hit_t > 0: d = d.rotated(PI / 4)
				draw_line(o + d * 7, o + d * 18, color, 3.0, true)
	var health: int = maxi(0, mini(int(hp), g.net.hp if g.net else 100))
	for it in [[health, Color("ef233c"), 124.0], [g.net.armor if g.net else 0, Color("1e90ff"), 142.0]]:
		draw_rect(Rect2(24, it[2], 220, 16), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(26, it[2] + 2, 216 * it[0] / 100.0, 12), it[1])
	if note_t > 0: draw_string(font, Vector2(0, 200), note, HORIZONTAL_ALIGNMENT_CENTER, get_viewport_rect().size.x, 28, Color.WHITE)
