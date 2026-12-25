extends SkeletonModifier3D
## Bacakları gidilen yöne çevirir, gövde nişan yönünde kalır (yan ve çapraz koşu).

var target := 0.0
var _angle := 0.0
var _pelvis := -1
var _spine := -1

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if _pelvis < 0:
		_pelvis = skeleton.find_bone("pelvis")
		_spine = skeleton.find_bone("spine_01")
	_angle = lerp_angle(_angle, target, 1.0 - exp(-10.0 * get_process_delta_time()))
	if absf(_angle) < 0.01:
		return
	var turn := Basis(Vector3.UP, _angle)
	var spine_pose := skeleton.get_bone_global_pose(_spine)
	var pelvis_pose := skeleton.get_bone_global_pose(_pelvis)
	skeleton.set_bone_global_pose(_pelvis, Transform3D(turn * pelvis_pose.basis, pelvis_pose.origin))
	# Omurga eski dünya yönünde kalır; %18'i kalçayla döner.
	var moved := skeleton.get_bone_global_pose(_spine)
	skeleton.set_bone_global_pose(_spine, Transform3D(Basis(Vector3.UP, _angle * 0.18) * spine_pose.basis, moved.origin))
