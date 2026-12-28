extends SkeletonModifier3D
## Gövde katmanı. Bacaklar yürürken üst gövde nişan alır, şarjör değiştirir ya da vurulunca sarsılır;
## bacaklar gidilen yöne döner, gövde nişanda kalır; sol el silahın el kundağını bırakmaz.

const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "upperarm_l", "lowerarm_l",
	"hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
## Sol el: parmaklar ileri ve sağa, avuç yukarı (silah uzayında).
const HAND_Y := Vector3(0.6172, 0.0996, -0.7805)
const PALM := Vector3(0.030, 0.088, 0.004)

## Bacakların döneceği açı (yan ve çapraz koşu).
var target := 0.0
## Yukarı bakış +; yalnız üst katman açıkken gövdeye geçer.
var pitch := 0.0
var bias := 0.0
var weight := 0.0
var clip := ""
var time := 0.0
var speed := 1.0
var library: AnimationLibrary
var weapon: Node3D
var left_point := Vector3.ZERO
var grip := 0.0
var recoil := 0.0

## Mermi sarsması: vurulan yer (0 baş, 1 gövde, 2 sol omuz, 3 sağ omuz, 4 bacak) yayla geri gelir.
var _yer := -1
var _it := Vector3.ZERO      # iskelet uzayında itme ekseni * açı
var _it_hiz := Vector3.ZERO
var _angle := 0.0
var _w := 0.0
var _g := 0.0
var _pitch := 0.0
var _bones := PackedInt32Array()
var _pelvis := -1
var _root := Basis()
var _held: Array[Quaternion] = []
var _held_pelvis := Quaternion()
var _fresh := true
## klip -> kemik sırasına göre dönüş izi numaraları (son eleman kalça)
static var _tracks := {}

## yon: merminin gidiş yönü (iskelet uzayında, yatay).
func darbe(yer: int, yon: Vector3, guc: float) -> void:
	_yer = yer
	var eksen := Vector3.UP.cross(yon).normalized()
	if yer == 2 or yer == 3:
		eksen = (eksen * 0.45 + Vector3.UP * (1.0 if yer == 2 else -1.0) * signf(yon.z if absf(yon.z) > 0.2 else 1.0) * -0.9).normalized()
	_it_hiz += eksen * guc * 9.0

func _sars(skeleton: Skeleton3D, delta: float) -> void:
	_it_hiz += (-_it * 210.0 - _it_hiz * 17.0) * delta
	_it += _it_hiz * delta
	_it = _it.limit_length(0.75)
	var aci := _it.length()
	if aci < 0.004 and _it_hiz.length() < 0.03:
		_it = Vector3.ZERO
		_it_hiz = Vector3.ZERO
		_yer = -1
		return
	if aci < 0.0005:
		return
	var eksen := _it / aci
	# [kemik sırası, pay]
	var pay: Array = [[[3, 0.45], [4, 0.75], [2, 0.12]], [[0, 0.32], [1, 0.32], [2, 0.36], [4, -0.30]], [[1, 0.30], [2, 0.60], [4, -0.35]], [[1, 0.30], [2, 0.60], [4, -0.35]], [[0, -0.55], [1, -0.25]]][_yer]
	for p in pay:
		var pose := skeleton.get_bone_global_pose(_bones[p[0]])
		skeleton.set_bone_global_pose(_bones[p[0]], Transform3D(Basis(eksen, aci * float(p[1])) * pose.basis, pose.origin))
	if _yer == 4:
		var kalca := skeleton.get_bone_global_pose(_pelvis)
		skeleton.set_bone_global_pose(_pelvis, Transform3D(Basis(eksen, aci * 0.5) * kalca.basis, kalca.origin + Vector3(0, -0.16 * aci, 0)))

func _find(skeleton: Skeleton3D) -> void:
	_pelvis = skeleton.find_bone("pelvis")
	var parent := skeleton.get_bone_parent(_pelvis)
	_root = skeleton.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis()
	for bone in UPPER:
		_bones.append(skeleton.find_bone(bone))
		_held.append(Quaternion())

func _clip_tracks(animation: Animation) -> PackedInt32Array:
	if _tracks.has(clip):
		return _tracks[clip]
	var found := {}
	for i in range(animation.get_track_count()):
		if animation.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			found[String(animation.track_get_path(i).get_concatenated_subnames())] = i
	var list := PackedInt32Array()
	for bone in UPPER + ["pelvis"]:
		list.append(int(found.get(bone, -1)))
	_tracks[clip] = list
	return list

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if _pelvis < 0:
		_find(skeleton)
	var delta := minf(get_process_delta_time(), 0.05)
	_angle = lerp_angle(_angle, target, 1.0 - exp(-10.0 * delta))
	_w = move_toward(_w, weight, delta * (7.5 if weight > _w else 4.5))
	_g = move_toward(_g, grip, delta * 6.0)
	_pitch = lerpf(_pitch, pitch, 1.0 - exp(-20.0 * delta))
	if _yer >= 0:
		_sars(skeleton, delta)
	if absf(_angle) < 0.01 and _w < 0.01 and _g < 0.01:
		_fresh = true
		return
	var spine := _bones[0]
	var chest := skeleton.get_bone_global_pose(spine).basis.orthonormalized()
	if absf(_angle) >= 0.01:
		var pose := skeleton.get_bone_global_pose(_pelvis)
		skeleton.set_bone_global_pose(_pelvis, Transform3D(Basis(Vector3.UP, _angle) * pose.basis, pose.origin))
		# Omurga eski yönünde kalır; %18'i kalçayla döner.
		chest = Basis(Vector3.UP, _angle * 0.18) * chest
	var ease_w := _w * _w * (3.0 - 2.0 * _w)
	if _w >= 0.01 and library != null and library.has_animation(clip):
		chest = chest.slerp(_sample(skeleton, delta, ease_w), ease_w).orthonormalized()
	else:
		_fresh = true
	var bend := (_pitch + bias) * ease_w / 3.0 + recoil * 0.022
	var tilt := Basis(Vector3.RIGHT, -bend)
	skeleton.set_bone_global_pose(spine, Transform3D(tilt * chest, skeleton.get_bone_global_pose(spine).origin))
	if absf(bend) > 0.002:
		for i in [1, 2]:
			var part := skeleton.get_bone_global_pose(_bones[i])
			skeleton.set_bone_global_pose(_bones[i], Transform3D(tilt * part.basis, part.origin))
	if _g >= 0.01 and is_instance_valid(weapon):
		_left_hand(skeleton, _g)

## Üst katmanın klibini örnekler, kemiklere karıştırır; göğsün iskelet uzayındaki yönünü döndürür.
func _sample(skeleton: Skeleton3D, delta: float, amount: float) -> Basis:
	var animation := library.get_animation(clip)
	var ids := _clip_tracks(animation)
	time += delta * speed
	var t := fposmod(time, animation.length) if animation.loop_mode == Animation.LOOP_LINEAR else clampf(time, 0.0, animation.length)
	var follow := 1.0 if _fresh else 1.0 - exp(-24.0 * delta)
	_fresh = false
	for i in range(_bones.size()):
		if ids[i] < 0:
			continue
		_held[i] = _held[i].slerp(animation.rotation_track_interpolate(ids[i], t), follow).normalized()
		if i > 0:
			var bone := _bones[i]
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(_held[i], amount))
	var hips := ids[ids.size() - 1]
	if hips >= 0:
		_held_pelvis = _held_pelvis.slerp(animation.rotation_track_interpolate(hips, t), follow).normalized()
	return _root * Basis(_held_pelvis * _held[0])

func _turn_bone(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, amount: float) -> void:
	if from.length() < 0.001 or to.length() < 0.001:
		return
	var turn := Quaternion.IDENTITY.slerp(Quaternion(from.normalized(), to.normalized()), amount)
	var pose := skeleton.get_bone_global_pose(bone)
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(turn) * pose.basis, pose.origin))

## İki kemikli çözüm: omuz ve dirsek döner, avuç el kundağına oturur.
func _left_hand(skeleton: Skeleton3D, amount: float) -> void:
	var gun := skeleton.get_bone_global_pose(_bones[12]) * weapon.transform
	var frame := gun.basis.orthonormalized()
	var x := Vector3(-0.25, 0.97, 0.0)
	x = (x - HAND_Y * x.dot(HAND_Y)).normalized()
	var want := (frame * Basis(x, HAND_Y, x.cross(HAND_Y))).orthonormalized()
	var shoulder := skeleton.get_bone_global_pose(_bones[6]).origin
	var elbow := skeleton.get_bone_global_pose(_bones[7]).origin
	var wrist := skeleton.get_bone_global_pose(_bones[8]).origin
	var upper := shoulder.distance_to(elbow)
	var lower := elbow.distance_to(wrist)
	var goal := gun * left_point - want * PALM
	var reach := (upper + lower) * 0.955
	var far := goal.distance_to(shoulder)
	if far > reach:
		# Kol yetmezse el kundağın gerisini tutar.
		goal += frame.z * minf(0.16, (far - reach) * 1.35)
	var line := goal - shoulder
	var dist := clampf(line.length(), 0.08, (upper + lower) * 0.995)
	var along := line.normalized()
	var pole := (elbow - shoulder) + Vector3(0.10, -0.25, 0.0)
	pole = (pole - along * pole.dot(along)).normalized()
	var c := clampf((upper * upper + dist * dist - lower * lower) / (2.0 * upper * dist), -1.0, 1.0)
	var bent := shoulder + upper * (along * c + pole * sqrt(1.0 - c * c))
	_turn_bone(skeleton, _bones[6], elbow - shoulder, bent - shoulder, amount)
	var mid := skeleton.get_bone_global_pose(_bones[7]).origin
	var end := skeleton.get_bone_global_pose(_bones[8]).origin
	_turn_bone(skeleton, _bones[7], end - mid, shoulder + along * dist - mid, amount)
	var hand := skeleton.get_bone_global_pose(_bones[8])
	skeleton.set_bone_global_pose(_bones[8], Transform3D(hand.basis.orthonormalized().slerp(want, amount), hand.origin))
