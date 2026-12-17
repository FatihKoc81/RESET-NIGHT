@tool
extends Node
## Shared RESET NIGHT UI theme.

func setup_theme() -> Theme:
    var result := Theme.new()
    # Sinema afişi gibi: koyu, yarı saydam, köşeleri az yuvarlak, ince kırmızı çerçeve.
    var normal := _style(Color(0.05, 0.055, 0.07, 0.82), Color(0.55, 0.1, 0.1, 0.9), 1)
    var hover := _style(Color(0.16, 0.04, 0.05, 0.9), Color("#e53935"), 2)
    var pressed := _style(Color(0.3, 0.04, 0.05, 0.95), Color("#ff5252"), 2)
    # Disabled buttons keep the same frame and footprint; only the fill/text dim.
    var disabled := _style(Color(0.05, 0.055, 0.07, 0.6), Color(0.3, 0.1, 0.12, 0.8), 1)
    result.set_stylebox("normal", "Button", normal)
    result.set_stylebox("hover", "Button", hover)
    result.set_stylebox("pressed", "Button", pressed)
    result.set_stylebox("focus", "Button", hover)
    result.set_stylebox("disabled", "Button", disabled)
    result.set_color("font_color", "Button", Color("#f2eee8"))
    result.set_color("font_hover_color", "Button", Color.WHITE)
    result.set_color("font_pressed_color", "Button", Color.WHITE)
    result.set_color("font_disabled_color", "Button", Color("#77777d"))
    result.set_font_size("font_size", "Button", 22)
    result.set_stylebox("panel", "PanelContainer", _panel())
    return result

func _style(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = fill
    s.border_color = edge
    s.set_border_width_all(width)
    s.corner_radius_top_left = 4
    s.corner_radius_top_right = 4
    s.corner_radius_bottom_left = 4
    s.corner_radius_bottom_right = 4
    s.content_margin_left = 18
    s.content_margin_right = 18
    s.content_margin_top = 15
    s.content_margin_bottom = 15
    return s

func _panel() -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = Color("#11151b")
    s.border_color = Color("#6f2929")
    s.set_border_width_all(2)
    s.corner_radius_top_left = 16
    s.corner_radius_top_right = 16
    s.corner_radius_bottom_left = 16
    s.corner_radius_bottom_right = 16
    return s
