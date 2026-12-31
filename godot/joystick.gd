extends Control
# piyoda yurish uchun joystik
var g: Node
var value := Vector2.ZERO
var finger := -1
const R := 110.0

func center() -> Vector2:
	return Vector2(190, get_viewport_rect().size.y - 180)

func _process(_dt: float) -> void:
	visible = g.foot
	if not visible: value = Vector2.ZERO; finger = -1
	for b in get_parent().get_children():
		if b is TouchScreenButton and b.action in ["left", "right", "gas", "brake", "horn", "gear", "door_hidden"]: b.visible = not g.foot
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventScreenTouch:
		if e.pressed and finger < 0 and e.position.distance_to(center()) < R * 1.6: finger = e.index; move(e.position)
		elif not e.pressed and e.index == finger: finger = -1; value = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == finger: move(e.position)

func move(p: Vector2) -> void:
	value = ((p - center()) / R).limit_length(1.0)

func _draw() -> void:
	draw_texture_rect(preload("res://ui/stick_base.png"), Rect2(center() - Vector2.ONE * R * 1.15, Vector2.ONE * R * 2.3), false)
	var k := center() + value * R * 0.65
	draw_texture_rect(preload("res://ui/stick_knob.png"), Rect2(k - Vector2.ONE * R * 0.48, Vector2.ONE * R * 0.96), false)
