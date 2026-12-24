extends Node3D

const BARRICADE := preload("res://scenes/Barricade.tscn")

func _ready() -> void:
    var positions := [Vector3(5, 0, -7), Vector3(-6, 0, -9), Vector3(9, 0, 6), Vector3(-10, 0, 5)]
    if preload("res://scripts/purge_years.gd").is_harbor(NetworkManager.chapter):
        positions = [Vector3(-5,0,-15),Vector3(16,0,14),Vector3(-20,0,10),Vector3(6,0,-5)]
    for item in positions:
        var barrier := BARRICADE.instantiate()
        add_child(barrier)
        barrier.position = item
        barrier.rotation.y = sin(item.x) * 0.25
