extends RefCounted
## Mobilde disk açma işini arka planda yapar. Ana iş parçacığı yalnız hazır PackedScene'i alır.
static var game_hold: PackedScene
static var map_hold: PackedScene

static func scene(tree: SceneTree, path: String) -> PackedScene:
	if ResourceLoader.has_cached(path):
		return load(path) as PackedScene
	var error := ResourceLoader.load_threaded_request(path, "PackedScene", false)
	if error != OK:
		return null
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	return ResourceLoader.load_threaded_get(path) as PackedScene
