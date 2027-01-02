extends RefCounted
# tanlanadigan qahramonlar: [id, nom, noyoblik, narx]
const LIST := [
	["Male_Adult_01", "Rustam", "Oddiy", 0],
	["Female_Adult_01", "Madina", "Oddiy", 0],
	["Male_Adult_05", "Farrux", "Noyob", 800],
	["Female_Adult_04", "Nigora", "Noyob", 800],
	["Business_Male_01", "Ishbilarmon", "Epik", 1800],
	["Business_Female_01", "Direktor", "Epik", 1800],
	["blocky_01_hero", "Qahramon", "Noyob", 1000],
	["blocky_03_knight", "Ritsar", "Epik", 2000],
	["blocky_05_wizard", "Sehrgar", "Epik", 2000],
	["blocky_06_pirate", "Qaroqchi", "Epik", 2200],
	["blocky_07_astronaut", "Fazogir", "Afsonaviy", 3500],
	["blocky_08_robot", "Robot", "Afsonaviy", 4000],
	["blocky_09_zombie", "Zombi", "Noyob", 1200],
	["blocky_19_princess", "Malika", "Afsonaviy", 3500],
]
const COLORS := {"Oddiy": Color("94a3b8"), "Noyob": Color("38bdf8"), "Epik": Color("c084fc"), "Afsonaviy": Color("fbbf24")}

static func blocky(id: String) -> bool:
	return id.begins_with("blocky")

static func find(id: String) -> Array:
	for c in LIST:
		if c[0] == id: return c
	return LIST[0]

# game — human() funksiyasi bor main.gd tuguni (realistik modellar uchun)
static func make(game: Node, id: String) -> Dictionary:
	var h: Dictionary
	if blocky(id):
		var root := Node3D.new()
		game.add_child(root)
		var m: Node3D = load("res://hero/%s.glb" % id).instantiate()
		m.scale = Vector3.ONE * 0.9
		m.position.y = 0.15
		root.add_child(m)
		h = {"node": root, "ph": 0.0}
	else:
		h = game.human(id)
	h.id = id
	h.clip = ""
	return h

static func play(h: Dictionary, clip: String) -> void:
	if h.clip == clip: return
	var first: bool = h.clip == ""
	h.clip = clip
	var node: Node3D = h.node
	if blocky(h.id):
		var p: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
		var use := clip
		if not p.has_animation(use): use = {"cwalk": "walk", "crouch": "idle", "jump": "run", "die": "idle"}.get(clip, "idle")
		p.get_animation(use).loop_mode = Animation.LOOP_LINEAR
		p.play(use, 0.2)
	else:
		# silliq o'tish; birinchi marta tasodifiy fazadan boshlanadi
		preload("res://npc.gd").animate(h, "kin_" + clip, -1.0 if first and clip == "idle" else 0.18)

static func make_gun(parent: Node) -> Node3D:
	var gun := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("1b1e24")
	mat.metallic = 0.6
	mat.roughness = 0.35
	for it in [[Vector3(0.07, 0.11, 0.42), Vector3(0, 0, 0.1)], [Vector3(0.035, 0.035, 0.32), Vector3(0, 0.025, 0.46)],
			[Vector3(0.05, 0.18, 0.08), Vector3(0, -0.12, 0.08)], [Vector3(0.06, 0.09, 0.2), Vector3(0, -0.02, -0.2)]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = it[0]
		b.material = mat
		m.mesh = b
		m.position = it[1]
		gun.add_child(m)
	parent.add_child(gun)
	return gun

# qo'llarni nishonga cho'zadi va qurolni o'ng qo'lga qo'yadi (animatsiyadan keyin chaqiriladi)
static func aim(h: Dictionary, fwd: Vector3, gun: Node3D) -> void:
	var node: Node3D = h.node
	var side := Vector3(fwd.z, 0, -fwd.x)
	var hand := node.position + Vector3.UP * 1.25 + fwd * 0.4
	if not blocky(h.id):
		var sk: Skeleton3D = h.sk
		var inv := sk.global_transform.basis.orthonormalized().inverse()
		for it in [["R", fwd - side * 0.12 - Vector3.UP * 0.22, fwd + side * 0.12], ["L", fwd - side * 0.5 - Vector3.UP * 0.3, fwd - side * 0.55 + Vector3.UP * 0.12]]:
			point(sk, "Bip01 %s UpperArm" % it[0], "Bip01 %s Forearm" % it[0], inv * it[1].normalized())
			point(sk, "Bip01 %s Forearm" % it[0], "Bip01 %s Hand" % it[0], inv * it[2].normalized())
		hand = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 R Hand")).origin
	gun.position = hand
	gun.rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)

static func point(sk: Skeleton3D, bone: String, child: String, dir: Vector3) -> void:
	var i := sk.find_bone(bone)
	var pose := sk.get_bone_global_pose(i)
	var now := (sk.get_bone_global_pose(sk.find_bone(child)).origin - pose.origin).normalized()
	var turned := Basis(Quaternion(now, dir)) * pose.basis
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis
	sk.set_bone_pose_rotation(i, (parent.inverse() * turned).orthonormalized().get_rotation_quaternion())
