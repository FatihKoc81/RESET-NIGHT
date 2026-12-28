extends TextureRect

func _ready() -> void:
    Engine.set_meta("rn_anons_heard", false)
    await get_tree().create_timer(1.25).timeout
    get_tree().change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
