extends CanvasLayer
# Ro'yxatdan o'tish va kirish oynasi
const Api = preload("res://api.gd")

func _ready() -> void:
	layer = 20
	var back := ColorRect.new()
	back.color = Color("0b1220")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-200, 40)
	box.custom_minimum_size = Vector2(400, 0)
	back.add_child(box)
	var title := Label.new()
	title.text = "TAJIKISTAN DRIVE 3D"
	box.add_child(title)
	var user := LineEdit.new()
	user.placeholder_text = "Login"
	var pw := LineEdit.new()
	pw.placeholder_text = "Parol (boshqa joyda ishlatmagan parol)"
	pw.secret = true
	var info := Label.new()
	var busy := [false]
	for e in [user, pw]:
		e.custom_minimum_size.y = 56
		box.add_child(e)
	for kind in [["KIRISH", "login"], ["RO‘YXATDAN O‘TISH", "register"]]:
		var b := Button.new()
		b.text = kind[0]
		b.custom_minimum_size.y = 60
		box.add_child(b)
		b.pressed.connect(func():
			if busy[0]: return
			busy[0] = true
			info.text = "Kuting…"
			var cfg := ConfigFile.new()
			cfg.load("user://save.cfg")
			var r: Dictionary = await Api.ask(get_tree(), Api.url(cfg), {"auth": kind[1], "user": user.text, "pass": pw.text})
			busy[0] = false
			if r.get("ok", false):
				Api.store(cfg, r)
				get_tree().reload_current_scene()
			else:
				info.text = r.get("error", "Server javob bermadi"))
	box.add_child(info)
