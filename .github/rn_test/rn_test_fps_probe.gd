extends Node
## Yalnız RESET NIGHT Test derlemesi: sanal cihaz denemesinde FPS, oyuncu yeri ve bakış yönünü yazar.
var t := 0.0
func _process(d: float) -> void:
	t += d
	if t < 2.0:
		return
	t = 0.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var sc := get_tree().current_scene
	var pos := pl.global_position if pl else Vector3.ZERO
	var yaw := pl.rotation.y if pl else 0.0
	var dr := get_tree().get_first_node_in_group("director")
	var map := str(dr.plan.name) if dr else "-"
	print("RN_TEST_FPS fps=%d scene=%s map=%s pos=%.2f,%.2f,%.2f yaw=%.3f" % [Engine.get_frames_per_second(), sc.name if sc else "-", map, pos.x, pos.y, pos.z, yaw])
