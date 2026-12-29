extends RefCounted
## İlk altı anahtarın sırası ağ paketleri için sabit. Dürbünlü tüfek tek tek atar. İkinci silah
## pompalı ya da tabancadır. Görünüş, tutuş noktaları ve sesler de buradadır.

const GUNS := {
	"tufek": {"name": "HÜCUM TÜFEĞİ", "short": "TÜFEK", "auto": true, "pellets": 1, "damage": 13.0, "interval": 0.1, "spread": 0.011, "bloom": 0.0036, "range": 70.0, "mag": 30, "reserve": 120, "reload": 2.1, "kick": 0.3, "sound": "tufek", "model": "tufek"},
	"makineli": {"name": "MAKİNELİ TABANCA", "short": "MAKİNELİ", "auto": true, "pellets": 1, "damage": 9.5, "interval": 0.072, "spread": 0.019, "bloom": 0.0028, "range": 45.0, "mag": 30, "reserve": 150, "reload": 1.8, "kick": 0.2, "sound": "makineli", "model": "makineli"},
	"kalas": {"name": "AĞIR TÜFEK", "short": "AĞIR", "auto": true, "pellets": 1, "damage": 18.5, "interval": 0.125, "spread": 0.014, "bloom": 0.006, "range": 70.0, "mag": 30, "reserve": 90, "reload": 2.4, "kick": 0.46, "sound": "kalas", "model": "kalas"},
	"standard": {"name": "POMPALI", "short": "POMPALI", "auto": false, "pellets": 6, "damage": 14.0, "interval": 0.8, "spread": 0.07, "bloom": 0.0, "range": 32.0, "mag": 4, "reserve": 24, "reload": 0.44, "kick": 1.0, "sound": "shotgun", "model": "shotgun"},
	"breach": {"name": "TAARRUZ POMPALISI", "short": "POMPALI", "auto": false, "pellets": 8, "damage": 14.0, "interval": 0.8, "spread": 0.043, "bloom": 0.0, "range": 32.0, "mag": 4, "reserve": 24, "reload": 0.44, "kick": 1.0, "sound": "shotgun", "model": "shotgun"},
	"pistol": {"name": "HİZMET TABANCASI", "short": "TABANCA", "auto": false, "pellets": 1, "damage": 46.0, "interval": 0.32, "spread": 0.008, "bloom": 0.0, "range": 40.0, "mag": 4, "reserve": 24, "reload": 0.44, "kick": 0.55, "sound": "pistol", "model": "pistol"},
	"durbunlu": {"name": "GÖZCÜ", "short": "GÖZCÜ", "auto": false, "pellets": 1, "damage": 74.0, "interval": 0.82, "spread": 0.024, "bloom": 0.007, "range": 90.0, "mag": 6, "reserve": 30, "reload": 2.65, "kick": 0.96, "sound": "sniper", "model": "durbunlu"}
}
const PRIMARY := ["tufek", "makineli", "kalas", "durbunlu"]

## Modelin üstündeki noktalar (kabza başlangıçta, namlu -Z): sol elin tuttuğu yer ve namlu ucu.
const HOLD := {
	"tufek": {"left": Vector3(0, 0.016, -0.338), "muzzle": Vector3(0, 0.05, -0.553), "shell": Vector3(0.03, 0.06, -0.05)},
	"makineli": {"left": Vector3(-0.003, 0.0604, -0.283), "muzzle": Vector3(0, 0.0555, -0.393), "shell": Vector3(0.03, 0.06, -0.08)},
	"kalas": {"left": Vector3(0, 0.0614, -0.392), "muzzle": Vector3(0, 0.05, -0.702), "shell": Vector3(0.03, 0.06, -0.1)},
	"durbunlu": {"left": Vector3(0, 0.0534, -0.392), "muzzle": Vector3(0, 0.056, -0.872), "shell": Vector3(0.03, 0.06, -0.08)},
	"shotgun": {"left": Vector3(0.003, 0.033, -0.385), "muzzle": Vector3(0.003, 0.081, -0.72), "shell": Vector3(0.03, 0.06, -0.1)},
	"pistol": {"muzzle": Vector3(0, 0.0127, -0.183), "shell": Vector3(0.02, 0.09, -0.03)}
}

static func gun(id: String) -> Dictionary:
	return GUNS.get(id, GUNS["standard"])

static func is_primary(id: String) -> bool:
	return id in PRIMARY

## İki elle tutulan ateşli silah mı?
static func two_handed(model: String) -> bool:
	return HOLD.has(model) and (HOLD[model] as Dictionary).has("left")

static func is_firearm(model: String) -> bool:
	return HOLD.has(model)
