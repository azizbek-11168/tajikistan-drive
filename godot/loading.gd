extends CanvasLayer
# yuklanish oynasi: rasm va to'lib boruvchi chiziq
const TIPS := ["Jang maydonlarida botlarni yiqitib pul ishlang", "Omborlarda granata va aptechka bor", "O‘tirib otsangiz, sizga kamroq o‘q tegadi", "Militsiyaga ishga kirib, jinoyatchilarni tuting"]
var bar: ColorRect
var percent: Label
var value := 0.0
var target := 30.0
var frames := 0
var size := Vector2.ZERO

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = get_viewport().get_visible_rect().size
	var pic := TextureRect.new()
	pic.texture = preload("res://ui/loading.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.size = size
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pic)
	rect(Rect2(0, size.y - 120, size.x, 120), Color(0, 0, 0, 0.65))
	rect(Rect2(60, size.y - 56, size.x - 120, 14), Color(1, 1, 1, 0.18))
	bar = rect(Rect2(60, size.y - 56, 0, 14), Color("ffc21a"))
	text("TAJIKISTAN DRIVE", Vector2(58, size.y - 108), 34, Color.WHITE)
	text(TIPS.pick_random(), Vector2(60, size.y - 34), 17, Color("cbd5e1"))
	percent = text("0%", Vector2(size.x - 130, size.y - 96), 26, Color("ffc21a"))

func rect(r: Rect2, color: Color) -> ColorRect:
	var c := ColorRect.new()
	c.position = r.position
	c.size = r.size
	c.color = color
	add_child(c)
	return c

func text(t: String, at: Vector2, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.position = at
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l

func _process(dt: float) -> void:
	frames += 1
	if frames == 4: get_tree().change_scene_to_file("res://main.tscn")
	var scene := get_tree().current_scene
	if frames > 5 and scene and scene.get("arenas") != null: target = 100.0
	elif frames > 5: target = minf(90.0, target + dt * 20.0)
	value = move_toward(value, target, dt * 90.0)
	bar.size.x = (size.x - 120) * value / 100.0
	percent.text = "%d%%" % int(value)
	if value >= 100.0: queue_free()
