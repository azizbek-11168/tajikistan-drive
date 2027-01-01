extends Node
# GTA uslubidagi hikoya: topshiriqlar ketma-ket beriladi
const P = preload("res://profile.gd")
# [matn, turi, masofa yoki soni, mukofot]
const STEPS := [
	["Mashinadan tushing va belgigacha piyoda boring", "walk", 60.0, 150],
	["Ko‘chadan boshqa mashinani olib keting", "jacked", 1.0, 250],
	["Yukni belgilangan joyga mashinada yetkazing", "drive", 350.0, 400],
	["Politsiyadan qutuling", "escapes", 1.0, 500],
	["Boss buyurtmasi: 90 soniyada manzilga yeting", "timed", 500.0, 900],
]
var g: Node
var label: Label
var flash: Label
var mark: MeshInstance3D
var step := 0
var base := 0.0
var goal := Vector3.ZERO
var left := 0.0
var shown := 0.0

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	flash = Label.new()
	for l in [label, flash]:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(l)
	label.position = Vector2(24, 160)
	label.add_theme_font_size_override("font_size", 19)
	flash.position = Vector2(300, 150)
	flash.add_theme_font_size_override("font_size", 30)
	var m := CylinderMesh.new()
	m.top_radius = 2.0
	m.bottom_radius = 2.0
	m.height = 30.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0.76, 0.1, 0.4)
	m.material = mat
	mark = MeshInstance3D.new()
	mark.mesh = m
	g.add_child(mark)
	step = P.data().get_value("p", "story", 0) % STEPS.size()
	begin.call_deferred()

func banner(t: String) -> void:
	flash.text = t
	shown = 3.5

func begin() -> void:
	var s: Array = STEPS[step]
	base = P.stat(s[1])
	left = 90.0
	mark.visible = s[1] in ["walk", "drive", "timed"]
	if mark.visible:
		# belgi har doim ko'cha ustida bo'ladi
		var from: Vector3 = g.car.position
		var best := from + Vector3(s[2], 0, 0)
		var err := 1e9
		for seg in g.segs:
			var e: float = absf(from.distance_to(seg[0]) - s[2])
			if e < err:
				err = e
				best = seg[0]
		goal = best
		mark.position = goal + Vector3.UP * 15
	if s[1] == "escapes": left = 3.0
	banner(s[0])

func _process(dt: float) -> void:
	shown -= dt
	flash.visible = shown > 0
	var s: Array = STEPS[step]
	var p: Vector3 = g.hero.node.position if g.foot else g.car.position
	var done := false
	var info := ""
	if mark.visible:
		var d := Vector2(p.x - goal.x, p.z - goal.z).length()
		info = " · %d m" % int(d)
		done = d < 6.0 and g.foot == (s[1] == "walk")
		if s[1] == "timed":
			left -= dt
			info += " · %d s" % int(left)
			if left <= 0:
				banner("Ulgurmadingiz. Qayta urinib ko‘ring")
				begin()
				return
	else:
		done = P.stat(s[1]) > base
		# hibsga olinsa, yarim daqiqadan keyin qayta quvishadi
		if s[1] == "escapes" and g.police.stars == 0 and not done:
			left -= dt
			if left <= 0:
				left = 30.0
				g.police.crime(2)
	label.text = "HIKOYA %d/%d: %s%s" % [step + 1, STEPS.size(), s[0], info]
	if done:
		g.money += s[3]
		P.data().set_value("p", "xp", P.xp() + s[3] / 2)
		step = (step + 1) % STEPS.size()
		P.data().set_value("p", "story", step)
		P.write()
		begin()
		banner("Bajarildi! +%d somoni" % s[3])
