# kartochka rasmlari: xvfb-run godot -s tools/thumbs.gd
extends SceneTree
func _init(): run()
func run() -> void:
	await process_frame
	var C = load("res://chars.gd")
	var main = load("res://main.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(192, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("aab4cc")
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	var cars: Array = load("res://garage.gd").CARS
	for id in C.LIST.map(func(c): return c[0]) + cars:
		var node: Node3D
		if id in cars:
			node = load("res://w124.gd").new() if id == "W124" else load("res://cars/%s.glb" % id).instantiate()
			node.rotation.y = 0.6 if id == "W124" else 0.6 + PI
			vp.add_child(node)
			vp.size = Vector2i(256, 192)
			cam.look_at_from_position(Vector3(0, 2.0, 6.6), Vector3(0, 0.65, 0))
		else:
			var h: Dictionary
			if C.blocky(id):
				node = load("res://hero/%s.glb" % id).instantiate()
				vp.add_child(node)
			else:
				h = main.new_human(id)
				node = h.node
				vp.add_child(node)
				main.fit_human(h)
			vp.size = Vector2i(192, 256)
			cam.look_at_from_position(Vector3(0, 1.3, 3.3), Vector3(0, 1.05, 0))
		for i in 8: await process_frame
		vp.get_texture().get_image().save_png("res://ui/th_%s.png" % id)
		node.free()
	quit()
