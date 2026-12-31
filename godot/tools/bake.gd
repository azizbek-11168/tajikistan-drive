# KinemIQ (CC0) animatsiyalarini Bip01 skeletiga o'tkazadi: godot --headless -s tools/bake.gd
extends SceneTree
const MAP := {"Pelvis":"pelvis","Spine":"spine_01","Spine1":"spine_02","Spine2":"spine_03","Neck":"neck_01","Head":"Head",
	"L Clavicle":"clavicle_l","L UpperArm":"upperarm_l","L Forearm":"lowerarm_l","L Hand":"hand_l",
	"R Clavicle":"clavicle_r","R UpperArm":"upperarm_r","R Forearm":"lowerarm_r","R Hand":"hand_r",
	"L Thigh":"thigh_l","L Calf":"calf_l","L Foot":"foot_l","R Thigh":"thigh_r","R Calf":"calf_r","R Foot":"foot_r"}
const CHILD := {"L UpperArm":"L Forearm","L Forearm":"L Hand","R UpperArm":"R Forearm","R Forearm":"R Hand",
	"L Thigh":"L Calf","L Calf":"L Foot","R Thigh":"R Calf","R Calf":"R Foot"}

func scene(path: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(path), st)
	return doc.generate_scene(st)

# skeletning sahnadagi burilishi
func world(sk: Node) -> Quaternion:
	var b := Basis.IDENTITY
	var n := sk
	while n is Node3D:
		b = n.transform.basis * b
		n = n.get_parent()
	return b.orthonormalized().get_rotation_quaternion()

func rest(sk: Skeleton3D, i: int) -> Quaternion:
	return sk.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()

func _init() -> void:
	var t: Node = load("res://people/Male_Adult_01.glb").instantiate()
	var ts: Skeleton3D = t.find_children("*", "Skeleton3D", true, false)[0]
	var wt := world(ts)
	for clip in ["kin_idle", "kin_walk", "kin_run", "kin_dance"]:
		var s := scene("res://tools/man.glb")
		var ss: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		var cl := scene("res://tools/%s.glb" % clip)
		var ap: AnimationPlayer = cl.find_children("*", "AnimationPlayer", true, false)[0]
		var src := ap.get_animation(ap.get_animation_list()[0])
		var ws := world(ss)
		var out := Animation.new()
		out.length = src.length
		out.loop_mode = Animation.LOOP_LINEAR
		var tracks := {}
		var align := {}
		for b in MAP:
			var ti := ts.find_bone("Bip01 " + b)
			var tr := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tr, NodePath("Skeleton3D:Bip01 " + b))
			tracks[ti] = tr
			align[ti] = Quaternion.IDENTITY
			if CHILD.has(b):
				var a: Vector3 = wt * (ts.get_bone_global_rest(ts.find_bone("Bip01 " + CHILD[b])).origin - ts.get_bone_global_rest(ti).origin)
				var c: Vector3 = ws * (ss.get_bone_global_rest(ss.find_bone(MAP[CHILD[b]])).origin - ss.get_bone_global_rest(ss.find_bone(MAP[b])).origin)
				align[ti] = Quaternion(a.normalized(), c.normalized())
		var frames := int(src.length * 30) + 1
		for f in frames:
			var at := minf(f / 30.0, src.length)
			# manba pozasini treklardan hisoblaymiz
			var pose := []
			for i in ss.get_bone_count(): pose.append(ss.get_bone_rest(i).basis.get_rotation_quaternion())
			for k in src.get_track_count():
				if src.track_get_type(k) != Animation.TYPE_ROTATION_3D: continue
				var path := src.track_get_path(k)
				var i := ss.find_bone(str(path.get_subname(0)) if path.get_subname_count() > 0 else str(path.get_name(path.get_name_count() - 1)))
				if i >= 0: pose[i] = src.rotation_track_interpolate(k, at)
			var sg := []
			for i in ss.get_bone_count():
				var p := ss.get_bone_parent(i)
				sg.append(pose[i] if p < 0 else sg[p] * pose[i])
			var tg := []
			for i in ts.get_bone_count():
				var p := ts.get_bone_parent(i)
				var parent: Quaternion = Quaternion.IDENTITY if p < 0 else tg[p]
				var g: Quaternion = parent * ts.get_bone_rest(i).basis.get_rotation_quaternion()
				if tracks.has(i):
					var si := ss.find_bone(MAP[ts.get_bone_name(i).trim_prefix("Bip01 ")])
					var delta: Quaternion = (ws * sg[si]) * (ws * rest(ss, si)).inverse()
					g = wt.inverse() * delta * align[i] * wt * rest(ts, i)
					out.rotation_track_insert_key(tracks[i], at, (parent.inverse() * g).normalized())
				tg.append(g.normalized())
		ResourceSaver.save(out, "res://anim/%s.res" % clip)
		print(clip, " ", out.length)
		print("tracks ", src.get_track_count(), " ", src.track_get_path(1))
		s.free()
		cl.free()
	quit()
