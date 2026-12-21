extends Node

func _ready() -> void:
    capture.call_deferred()

func capture() -> void:
    if not OS.has_feature("play_store"):
        push_error("The store capture requires the Android Play feature flag.")
        get_tree().quit(1)
        return
    var output := OS.get_environment("STORE_CAPTURE_OUTPUT")
    if output.is_empty():
        get_tree().quit(2)
        return
    var menu = load("res://scenes/ui/MainMenu3D.tscn").instantiate()
    add_child(menu)
    for entry in [["_show_settings", "01-ayarlar.png"], ["_show_rewards", "02-gunluk-odul.png"]]:
        menu.call(entry[0])
        await get_tree().create_timer(0.8).timeout
        await RenderingServer.frame_post_draw
        var frame := get_viewport().get_texture().get_image()
        if frame == null or frame.get_size() != Vector2i(1280, 720) or frame.save_png(output.path_join(entry[1])) != OK:
            push_error("Could not write a full 1280 × 720 runtime frame.")
            get_tree().quit(3)
            return
    get_tree().quit()
