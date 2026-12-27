extends SceneTree
func _initialize() -> void:
	var geo = load("res://geo.gd").new()
	root.add_child(geo)
	await process_frame
	var out := ""
	for c in geo.PRESETS.slice(0, 3):
		var d: Dictionary = await geo.fetch(c[1], c[2], "roads")
		out += "%s: yo'l %d, bino %d %s\n" % [c[0], d.get("r", []).size(), d.get("b", []).size(), geo.error]
		await create_timer(8.0).timeout
	var found: Array = await geo.search("Samarkand")
	out += "qidiruv: %s %s\n" % [found.slice(0, 1), geo.error]
	FileAccess.open("res://geotest.txt", FileAccess.WRITE).store_string(out)
	quit()
