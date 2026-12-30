extends RefCounted
## No config = no setting and never any connection. No network in GDScript.
static func available() -> bool:
	return OS.has_feature("android") and Engine.has_singleton("FkPresence") and bool(Engine.get_singleton("FkPresence").available())

static func show_consent() -> void:
	if available():
		Engine.get_singleton("FkPresence").showConsent()
