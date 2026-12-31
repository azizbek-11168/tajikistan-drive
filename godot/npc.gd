extends Node3D
# odamlar, sotuvchilar, askarlar va robotlar: hammasi harakatda
const STAFF := ["Business_Male_01", "Business_Female_01", "Business_Male_02", "Business_Female_03"]
const FOLK := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_05", "Female_Adult_04"]
var g: Node
var list := []
var robots := []
var clock := 0.0
static var clips := {}

static func animate(h: Dictionary, clip: String) -> void:
	var node: Node3D = h.node
	var sk: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = node.get_node_or_null("Player")
	if player == null:
		player = AnimationPlayer.new()
		player.name = "Player"
		node.add_child(player)
		player.add_animation_library("", AnimationLibrary.new())
	var lib := player.get_animation_library("")
	if not lib.has_animation(clip):
		var src: Animation = load("res://anim/%s.res" % clip)
		var a: Animation = src.duplicate(true)
		var root := str(node.get_path_to(sk))
		for i in range(a.get_track_count() - 1, -1, -1):
			var bone := str(a.track_get_path(i)).get_slice(":", 1)
			if sk.find_bone(bone) < 0: a.remove_track(i)
			else: a.track_set_path(i, NodePath(root + ":" + bone))
		lib.add_animation(clip, a)
	player.play(clip)
	player.seek(randf() * player.current_animation_length, true)

func person(model: String, at: Vector3, yaw: float, clip: String) -> Dictionary:
	var h: Dictionary = g.human(model)
	h.node.position = at
	h.node.rotation.y = yaw
	if clip != "": animate(h, clip)
	list.append(h)
	return h

func card(h: Dictionary) -> void:
	for part in [[Vector3(0.09, 0.13, 0.012), Vector3(0, 1.25, 0.15), 0.0], [Vector3(0.012, 0.2, 0.008), Vector3(-0.04, 1.39, 0.12), -0.35], [Vector3(0.012, 0.2, 0.008), Vector3(0.04, 1.39, 0.12), 0.35]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		b.material = g.mat(Color("1257d6"))
		m.mesh = b
		m.position = part[1]
		m.rotation.z = part[2]
		h.node.add_child(m)

func soldier(at: Vector3, yaw: float, walking: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	var n: Node3D = load("res://guard.glb").instantiate()
	root.add_child(n)
	n.scale *= g.combat_scale
	root.position = at
	root.rotation.y = yaw
	var anim: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	var name_of := "Walk" if walking else "Idle"
	anim.get_animation(name_of).loop_mode = Animation.LOOP_LINEAR
	anim.play(name_of)
	anim.seek(randf(), true)
	list.append({"node": root, "home": at, "patrol": walking, "ph": randf() * 6.0, "soldier": true})

func setup(game: Node) -> void:
	g = game
	var places: Node3D = g.places
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://npcs.json"))
	var i := 0
	for q in places.items:
		var xf: Transform3D = q.node.global_transform
		var yaw: float = xf.basis.get_euler().y
		var n := 0
		for p in data[q.model]:
			if p[1] > 0.6: continue
			var at: Vector3 = xf * Vector3(p[0], p[1], p[2])
			if q.model == "army_base": soldier(at, yaw + randf() - 0.5, n % 3 == 0)
			else: person(STAFF[i % 4], at, yaw, "talk" if n % 2 else "idle")
			n += 1
			i += 1
	for b in g.banks:
		for k in 3:
			var h := person(STAFF[k], b.transform * Vector3(-10 + k * 2, 0.45, -1.1), b.rotation.y, ["idle", "talk", "idle2"][k])
			card(h)
	# ko'chada yuradigan va gaplashib turadigan odamlar
	var segs: Array = g.segs.filter(func(s): return s[2] > 30)
	segs.sort_custom(func(a, b): return a[0].length_squared() < b[0].length_squared())
	for k in mini(14, segs.size()):
		var s: Array = segs[k]
		var side: Vector3 = Vector3(s[1].z, 0, -s[1].x) * (s[3] / 2.0 + 1.6)
		var a: Vector3 = s[0] + side
		var still := k % 4 == 0
		var h := person(FOLK[k % 4], a.lerp(a + s[1] * s[2], randf()), atan2(s[1].x, s[1].z), "talk" if still else "")
		if not still:
			h.a = a
			h.b = a + s[1] * s[2]
			h.to = h.b
	for q in places.items:
		for bot in q.get("bots", []):
			var sk: Skeleton3D = bot.find_children("*", "Skeleton3D", true, false)[0]
			robots.append(sk)

func turn(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0: return
	var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
	var world: Vector3 = sk.get_bone_global_rest(i).basis.get_rotation_quaternion().inverse() * axis
	sk.set_bone_pose_rotation(i, rest * Quaternion(world.normalized(), angle))

func _process(dt: float) -> void:
	clock += dt
	var eye: Vector3 = g.hero.node.position if g.foot else g.car.position
	for h in list:
		var near: bool = h.node.position.distance_to(eye) < 90.0
		h.node.visible = near
		var player: AnimationPlayer = h.node.get_node_or_null("Player")
		if player: player.active = near
		if not near: continue
		if h.has("to"):
			var d: Vector3 = h.to - h.node.position
			if d.length() < 0.6: h.to = h.a if h.to == h.b else h.b
			h.node.position += d.normalized() * 1.3 * dt
			h.node.rotation.y = atan2(d.x, d.z)
			h.ph += dt * 6.5
			g.walk_pose(h, true)
		elif h.get("patrol", false):
			var fwd: Vector3 = h.node.basis.z
			h.node.position += fwd * 0.9 * dt
			if h.node.position.distance_to(h.home) > 2.5:
				h.node.rotation.y += PI
				h.node.position += h.node.basis.z * 0.1
	for sk in robots:
		turn(sk, "Head", Vector3.UP, sin(clock * 0.8) * 0.6)
		turn(sk, "Shoulder_L", Vector3.RIGHT, sin(clock * 1.6) * 0.18)
		turn(sk, "Shoulder_R", Vector3.RIGHT, -sin(clock * 1.6) * 0.18)
		turn(sk, "Elbow_L", Vector3.RIGHT, -0.25 - sin(clock * 1.6) * 0.2)
