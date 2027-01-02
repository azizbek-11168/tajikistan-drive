# yuklanish rasmi: xvfb-run godot -s tools/poster.gd
extends SceneTree
func _init(): run()
func run() -> void:
	await process_frame
	var main = load("res://main.gd")
	var Chars = load("res://chars.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("6b73a8")
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 40, 0)
	sun.light_color = Color("ffd0a0")
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.25, 8.0), Vector3(0, 1.15, 0))
	var view := 2.0 * 60.0 * tan(deg_to_rad(17.0))
	var back := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1792.0 / 768.0, 1.0) * view * 1.06
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load("res://ui/bg.jpg")
	back.mesh = quad
	back.material_override = m
	back.position = Vector3(0, 0.02 * view, -52)
	cam.add_child(back)
	# [model, joy, qaragan tomoni, o'tirganmi]
	var who := [["Male_Adult_01", Vector3(-3.4, 0, 1.2), Vector3(1, 0, 0.15), false], ["Female_Adult_01", Vector3(-1.7, 0, -1.0), Vector3(1, 0, 0.3), true],
		["Male_Adult_05", Vector3(0.1, 0, 2.2), Vector3(0.5, 0, 0.85), true], ["Business_Male_01", Vector3(2.0, 0, -0.6), Vector3(-1, 0, 0.3), false],
		["Female_Adult_04", Vector3(3.5, 0, 1.4), Vector3(-1, 0, 0.1), true]]
	var made := []
	for w in who:
		var h: Dictionary = main.new_human(w[0])
		vp.add_child(h.node)
		main.fit_human(h)
		h.id = w[0]
		h.clip = ""
		h.node.position = w[1]
		h.node.rotation.y = atan2(w[2].x, w[2].z)
		Chars.play(h, "crouch" if w[3] else "walk")
		made.append([h, w[2].normalized(), Chars.make_gun(vp)])
	for i in 20: await process_frame
	for it in made:
		it[0].node.get_node("Player").pause()
		Chars.aim(it[0], it[1], it[2])
		var flash := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.05
		s.height = 0.1
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color("ffe08a")
		flash.mesh = s
		flash.material_override = fm
		flash.scale = Vector3(1, 1, 1)
		flash.position = it[2].position + it[1] * 0.75
		vp.add_child(flash)
		var light := OmniLight3D.new()
		light.light_color = Color("ff9a30")
		light.light_energy = 2.5
		light.position = flash.position
		vp.add_child(light)
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.015, 0.015, 2.2)
		line.mesh = box
		line.material_override = fm
		vp.add_child(line)
		line.look_at_from_position(flash.position + it[1] * 1.6, flash.position + it[1] * 3.0)
	for i in 6: await process_frame
	vp.get_texture().get_image().save_jpg("res://ui/loading.jpg", 0.9)
	quit()
