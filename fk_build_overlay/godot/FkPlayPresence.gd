extends RefCounted
static func available() -> bool:
	return OS.has_feature("android") and Engine.has_singleton("FkPlayPresence") and bool(Engine.get_singleton("FkPlayPresence").available())
static func show_consent() -> void:
	if available():
		Engine.get_singleton("FkPlayPresence").showConsent()
