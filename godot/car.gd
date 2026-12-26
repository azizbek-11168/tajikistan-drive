extends CanvasLayer
var g
# [tezlanish, maks. tezlik m/s, tormoz, burilish bazasi m, motor tovushi Gts]
const SPEC := {"W124": [8.5, 55.0, 17.0, 2.8, 62.0], "compact84": [6.0, 42.0, 14.0, 2.45, 95.0], "saloon68": [7.5, 50.0, 13.0, 2.9, 52.0], "sedan76": [6.8, 46.0, 14.0, 2.75, 70.0], "suv90": [5.8, 44.0, 13.0, 3.0, 46.0], "wagon79": [5.5, 43.0, 13.0, 2.95, 66.0], "hatch79": [7.0, 40.0, 15.0, 2.35, 108.0], "cargovan75": [3.6, 32.0, 11.0, 3.2, 40.0], "coupe72": [11.0, 62.0, 16.0, 2.6, 55.0]}
var mode := 0
var cockpit := Node3D.new()
var wheel := Node3D.new()
var paint: StandardMaterial3D
var dial := Control.new()
var current := ""
var gear_n := 1
var rpm := 0.2

func spec() -> Array:
	return SPEC.get(g.vehicle.get_meta("name", "W124"), SPEC.W124)

func part(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO, parent: Node3D = cockpit) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# haydovchi ko'rinishi uchun salon (chap rul: +X)
func build_cockpit() -> void:
	var black: StandardMaterial3D = g.mat(Color("17181b"), null, 0.7)
	var trim: StandardMaterial3D = g.mat(Color("6b4226"), null, 0.35)
	var seat: StandardMaterial3D = g.mat(Color("4a3428"), null, 0.8)
	var chrome: StandardMaterial3D = g.mat(Color("cfd4da"), null, 0.2)
	paint = g.mat(Color("8d99a6"), null, 0.25)
	part(Vector3(1.7, 0.07, 1.3), Vector3(0, 0.92, 1.55), paint, Vector3(0.05, 0, 0))
	part(Vector3(1.7, 0.2, 0.34), Vector3(0, 0.9, 0.72), black)
	part(Vector3(1.7, 0.035, 0.04), Vector3(0, 0.94, 0.54), trim)
	part(Vector3(0.42, 0.13, 0.12), Vector3(0.4, 1.02, 0.66), black)
	part(Vector3(0.3, 0.2, 0.06), Vector3(0, 0.88, 0.53), chrome)
	part(Vector3(0.26, 0.16, 0.02), Vector3(0, 0.88, 0.495), g.mat(Color("1b6ca8")))
	part(Vector3(0.24, 0.3, 0.9), Vector3(0, 0.6, 0.15), black)
	part(Vector3(0.06, 0.2, 0.06), Vector3(0, 0.82, 0.2), chrome)
	for x in [-0.82, 0.82]:
		part(Vector3(0.07, 0.95, 0.07), Vector3(x, 1.3, 0.62), black, Vector3(-0.72, 0, 0))
		part(Vector3(0.08, 0.5, 1.5), Vector3(x * 1.02, 0.7, 0.0), black)
		part(Vector3(0.03, 0.05, 0.9), Vector3(x * 0.96, 0.9, 0.05), trim)
	part(Vector3(1.75, 0.07, 0.3), Vector3(0, 1.66, 0.22), black)
	part(Vector3(0.18, 0.06, 0.03), Vector3(0, 1.57, 0.4), black)
	for x in [-0.4, 0.4]: part(Vector3(0.5, 0.7, 0.14), Vector3(x, 0.9, -0.6), seat)
	var t := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.165
	torus.outer_radius = 0.2
	t.mesh = torus
	t.material_override = black
	t.rotation.x = PI / 2
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(t)
	part(Vector3(0.34, 0.035, 0.02), Vector3.ZERO, black, Vector3.ZERO, wheel)
	part(Vector3(0.035, 0.18, 0.02), Vector3(0, -0.09, 0), black, Vector3.ZERO, wheel)
	part(Vector3(0.09, 0.07, 0.03), Vector3.ZERO, chrome, Vector3.ZERO, wheel)
	wheel.position = Vector3(0.4, 0.92, 0.42)
	cockpit.add_child(wheel)
	cockpit.visible = false
	g.car.add_child(cockpit)

# spidometr va taxometr
func draw_dial() -> void:
	var c := Vector2(90, 90)
	dial.draw_circle(c, 86, Color(0.03, 0.05, 0.09, 0.78))
	dial.draw_arc(c, 84, 0, TAU, 64, Color("e8b820"), 3.0)
	dial.draw_arc(c, 72, PI * 0.75, PI * 2.25, 48, Color(1, 1, 1, 0.15), 8.0)
	dial.draw_arc(c, 72, PI * 0.75, PI * (0.75 + 1.5 * rpm), 48, Color("ef4444") if rpm > 0.82 else Color("22d3ee"), 8.0)
	var a: float = PI * (0.75 + 1.5 * clampf(absf(g.v) * 3.6 / 240.0, 0, 1))
	dial.draw_line(c, c + Vector2.from_angle(a) * 62, Color("ff5533"), 4.0)
	dial.draw_circle(c, 7, Color.WHITE)
	var font := ThemeDB.fallback_font
	dial.draw_string(font, c + Vector2(-60, 40), str(int(absf(g.v) * 3.6)), HORIZONTAL_ALIGNMENT_CENTER, 120, 30)
	dial.draw_string(font, c + Vector2(-60, 62), "km/h  " + ("R" if g.gear < 0 else str(gear_n)), HORIZONTAL_ALIGNMENT_CENTER, 120, 16)

func setup(game) -> void:
	g = game
	build_cockpit()
	var size: Vector2 = g.get_viewport().get_visible_rect().size
	g.button("KAMERA", "camera", Vector2(size.x - 220, 210), 34, self).pressed.connect(func(): mode = (mode + 1) % 3)
	dial.position = Vector2(330, size.y - 190)
	dial.draw.connect(draw_dial)
	add_child(dial)

func _process(dt: float) -> void:
	if get_tree().paused: return
	var s := spec()
	var name_now: String = g.vehicle.get_meta("name", "W124")
	if name_now != current:
		current = name_now
		g.engine.stream = g.tone(s[4], true).stream
		g.engine.play()
		g.extras.say_car(name_now, s)
	var per: float = s[1] / 5.0
	gear_n = clampi(int(absf(g.v) / per) + 1, 1, 5)
	rpm = lerpf(rpm, 0.2 + 0.75 * fmod(absf(g.v), per) / per if absf(g.v) > 0.5 else (0.45 if Input.is_action_pressed("gas") else 0.18), minf(1, dt * 8))
	g.engine.pitch_scale = 0.6 + rpm * 1.3
	dial.visible = not g.foot
	dial.queue_redraw()
	var inside: bool = mode == 2 and not g.foot
	cockpit.visible = inside
	g.vehicle.visible = not inside
	g.cam.near = 0.12 if inside else 0.4
	if inside:
		var b := Basis(Vector3.UP, g.yaw)
		g.cam.position = g.car.position + b * Vector3(0.38, 1.33, -0.22)
		g.cam.look_at(g.car.position + b * Vector3(0.25, 1.05, 8))
		wheel.rotation.z = -g.steer * 3.0
		paint.albedo_color = g.w124.paint.albedo_color if name_now == "W124" else Color("394b66")
	elif mode == 1 and not g.foot:
		var f := Vector3(sin(g.yaw), 0, cos(g.yaw))
		g.cam.position = g.cam.position.lerp(g.car.position - f * 13 + Vector3(0, 7, 0), minf(1, dt * 5))
