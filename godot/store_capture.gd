extends SceneTree

func _initialize() -> void:
    capture.call_deferred()

func capture() -> void:
    if not OS.has_feature("play_store"):
        push_error("The store capture requires the Android Play feature flag.")
        quit(1)
        return
    var output := OS.get_environment("STORE_CAPTURE_OUTPUT")
    if output.is_empty():
        quit(2)
        return
    var menu = load("res://scenes/ui/MainMenu3D.tscn").instantiate()
    root.add_child(menu)
    current_scene = menu
    for entry in [["_show_settings", "01-ayarlar.png"], ["_show_rewards", "02-gunluk-odul.png"]]:
        menu.call(entry[0])
        await create_timer(0.8).timeout
        await RenderingServer.frame_post_draw
        var frame := root.get_texture().get_image()
        if frame == null or frame.get_size() != Vector2i(1280, 720) or frame.save_png(output.path_join(entry[1])) != OK:
            push_error("Could not write a full 1280 × 720 runtime frame.")
            quit(3)
            return
    quit()
