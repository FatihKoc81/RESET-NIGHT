extends Node
## Oyuncu profili: ad, seviye, XP, kredi, elmas, satın alınan geliştirmeler, istatistikler,
## günlük ödül, görevler, başarımlar ve oyun içi mesajlar. Hepsi user://profile.cfg dosyasında durur.
## Kredi ve elmas yalnızca oynayarak kazanılır; gerçek parayla satın alma yoktur.

signal changed

const PATH := "user://profile.cfg"
const START_CREDITS := 12500
const START_DIAMONDS := 350

## Market ve Silahlar sayfasındaki geliştirmeler: oyuna gerçekten etki eder (player.gd okur).
const UPGRADES := {
    "armor": {"name": "Zırhlı Yelek", "desc": "Her seviye +20 can", "page": "equipment", "icon": "medkit", "max": 3, "cost": [1500, 3000, 5000]},
    "medkit": {"name": "Ek İlk Yardım", "desc": "Her seviye göreve +1 ilk yardım kiti", "page": "equipment", "icon": "medkit", "max": 2, "cost": [800, 1600]},
    "molotov": {"name": "Ek Molotof", "desc": "Her seviye göreve +1 molotof", "page": "equipment", "icon": "molotov", "max": 2, "cost": [900, 1800]},
    "ammo": {"name": "Fişek Kutusu", "desc": "Pompalı yedek fişek, her seviye +8", "page": "weapons", "icon": "ammo", "max": 3, "cost": [700, 1400, 2400]},
    "bat": {"name": "Çivili Sopa Takviyesi", "desc": "Sopa hasarı, her seviye +%15", "page": "weapons", "icon": "bat", "max": 3, "cost": [1000, 2200, 3600]},
}

## Günlük görevler: hepsi gerçek oyun istatistiklerinden ilerler, gün değişince sıfırlanır.
const DAILY := [
    {"id": "kills", "text": "15 düşman etkisiz hâle getir", "goal": 15, "credits": 600, "xp": 120},
    {"id": "crates", "text": "3 sandık aç", "goal": 3, "credits": 500, "xp": 100},
    {"id": "waves", "text": "3 dalga atlat", "goal": 3, "credits": 700, "xp": 150},
]

## Başarımlar: toplam istatistiklere göre açılır; ödül elmastır.
const ACHIEVEMENTS := [
    {"id": "first_blood", "text": "İlk Temas", "desc": "İlk düşmanı etkisiz hâle getir", "stat": "kills", "goal": 1, "diamonds": 10},
    {"id": "hundred", "text": "Karakol Bekçisi", "desc": "Toplam 100 düşman", "stat": "kills", "goal": 100, "diamonds": 40},
    {"id": "looter", "text": "Erzakçı", "desc": "Toplam 15 sandık aç", "stat": "crates", "goal": 15, "diamonds": 25},
    {"id": "dawn", "text": "Şafak Söktü", "desc": "Bir Arınma gecesini atlat", "stat": "wins", "goal": 1, "diamonds": 50},
    {"id": "both_sides", "text": "İki Cephe", "desc": "Hem SAVUNMA hem TAARRUZ ile bir gece kazan", "stat": "both_sides", "goal": 1, "diamonds": 80},
    {"id": "veteran", "text": "Gazi", "desc": "10 görev oyna", "stat": "games", "goal": 10, "diamonds": 30},
]

## Günlük giriş ödülü: 7 günlük seri.
const DAILY_REWARD := [300, 400, 500, 650, 800, 1000, 1500]

var player_name := "Misafir Oyuncu"
var level := 1
var xp := 0
var credits := START_CREDITS
var diamonds := START_DIAMONDS
var upgrades := {}
var stats := {}
var daily_day := ""
var daily_progress := {}
var daily_claimed := {}
var reward_day := ""
var reward_streak := 0
var achievements_claimed := {}
var messages := []
var last_rewards := {}
var _config := ConfigFile.new()

func _ready() -> void:
    _load()
    _roll_daily()

func _load() -> void:
    var first := _config.load(PATH) != OK
    preload("res://scripts/purge_years.gd").keep_old_access(not first)
    player_name = str(_config.get_value("profile", "name", player_name))
    level = int(_config.get_value("profile", "level", 1))
    xp = int(_config.get_value("profile", "xp", 0))
    credits = int(_config.get_value("profile", "credits", START_CREDITS))
    diamonds = int(_config.get_value("profile", "diamonds", START_DIAMONDS))
    upgrades = _config.get_value("profile", "upgrades", {})
    owned.merge(_config.get_value("gear", "owned", {}))
    loadout.merge(_config.get_value("gear", "active", {}), true)
    stats = _config.get_value("profile", "stats", {})
    daily_day = str(_config.get_value("daily", "day", ""))
    daily_progress = _config.get_value("daily", "progress", {})
    daily_claimed = _config.get_value("daily", "claimed", {})
    reward_day = str(_config.get_value("reward", "day", ""))
    reward_streak = int(_config.get_value("reward", "streak", 0))
    achievements_claimed = _config.get_value("achievements", "claimed", {})
    messages = _config.get_value("inbox", "messages", [])
    if first:
        _add_message("Karakola hoş geldin", "Arınma her yıl 20 Temmuz gecesi. İlk gecen 2025; şafağı gören bir sonraki yıla geçer ve her yıl öncekinden zordur. Sağdan SAVUNMA ya da TAARRUZ seç ve başla. Kredi ve elmas oynayarak kazanılır.")
        _add_message("Başlangıç hediyesi", "Hesabına 12.500 kredi ve 350 elmas eklendi. Market'te yelek, ilk yardım ve fişek alabilirsin.")
        save()

func save() -> void:
    _config.set_value("profile", "name", player_name)
    _config.set_value("profile", "level", level)
    _config.set_value("profile", "xp", xp)
    _config.set_value("profile", "credits", credits)
    _config.set_value("profile", "diamonds", diamonds)
    _config.set_value("profile", "upgrades", upgrades)
    _config.set_value("profile", "stats", stats)
    _config.set_value("daily", "day", daily_day)
    _config.set_value("daily", "progress", daily_progress)
    _config.set_value("daily", "claimed", daily_claimed)
    _config.set_value("reward", "day", reward_day)
    _config.set_value("reward", "streak", reward_streak)
    _config.set_value("achievements", "claimed", achievements_claimed)
    _config.set_value("inbox", "messages", messages)
    _config.set_value("gear", "owned", owned)
    _config.set_value("gear", "active", loadout)
    _config.save(PATH)
    changed.emit()

func _today() -> String:
    return Time.get_date_string_from_system()

func _roll_daily() -> void:
    if daily_day != _today():
        daily_day = _today()
        daily_progress = {}
        daily_claimed = {}
        save()

# --- Seviye ---

func xp_to_next() -> int:
    return 500 + (level - 1) * 250

func xp_ratio() -> float:
    return clampf(float(xp) / float(xp_to_next()), 0.0, 1.0)

func add_xp(amount: int) -> int:
    var gained_levels := 0
    xp += maxi(amount, 0)
    while xp >= xp_to_next():
        xp -= xp_to_next()
        level += 1
        gained_levels += 1
        credits += 500
        diamonds += 5
        _add_message("Seviye %d" % level, "Tebrikler, seviye atladın. Ödül: 500 kredi ve 5 elmas.")
    return gained_levels

# --- İstatistikler, maç sonu ---

func stat(key: String) -> int:
    return int(stats.get(key, 0))

## Maç sonunda çağrılır; kazanılan kredi ve XP'yi hesaplar, kaydeder ve döndürür.
func finish_match(kills: int, crates: int, waves: int, victory: bool, side: String, year_bonus := 0) -> Dictionary:
    _roll_daily()
    var earned_credits := crates * 120 + waves * 150 + (1000 + year_bonus if victory else 0)
    var earned_xp := kills * 10 + crates * 40 + waves * 60 + (400 if victory else 0)
    credits += earned_credits
    stats["crates"] = stat("crates") + crates
    stats["waves"] = stat("waves") + waves
    stats["games"] = stat("games") + 1
    if victory:
        stats["wins"] = stat("wins") + 1
        stats["win_" + side] = 1
        if stat("win_defense") > 0 and stat("win_attack") > 0:
            stats["both_sides"] = 1
    daily_progress["crates"] = int(daily_progress.get("crates", 0)) + crates
    daily_progress["waves"] = int(daily_progress.get("waves", 0)) + waves
    var levels := add_xp(earned_xp)
    last_rewards = {"credits": earned_credits, "xp": earned_xp, "levels": levels}
    save()
    return last_rewards

# --- Market / geliştirmeler ---

func upgrade_level(id: String) -> int:
    return int(upgrades.get(id, 0))

func upgrade_cost(id: String) -> int:
    var info: Dictionary = UPGRADES[id]
    var lvl := upgrade_level(id)
    if lvl >= int(info["max"]):
        return -1
    return int(info["cost"][lvl])

func buy_upgrade(id: String) -> String:
    var cost := upgrade_cost(id)
    if cost < 0:
        return "Bu geliştirme en üst seviyede."
    if credits < cost:
        return "Yetersiz kredi: %s gerekiyor." % format_number(cost)
    credits -= cost
    upgrades[id] = upgrade_level(id) + 1
    save()
    return "%s seviye %d alındı (-%s kredi)." % [UPGRADES[id]["name"], upgrade_level(id), format_number(cost)]

## 100 elmas = 2.000 kredi takası (yalnızca oyun içi para birimleri arasında).
func exchange_diamonds() -> String:
    if diamonds < 100:
        return "Takas için 100 elmas gerekiyor."
    diamonds -= 100
    credits += 2000
    save()
    return "100 elmas 2.000 krediye çevrildi."

# --- Günlük görevler ---

func daily_value(id: String) -> int:
    _roll_daily()
    return int(daily_progress.get(id, 0))

func daily_ready_count() -> int:
    var n := 0
    for m in DAILY:
        if daily_value(m["id"]) >= int(m["goal"]) and not daily_claimed.has(m["id"]):
            n += 1
    return n

func claim_daily(id: String) -> String:
    for m in DAILY:
        if m["id"] != id:
            continue
        if daily_claimed.has(id):
            return "Bu görevin ödülü alındı."
        if daily_value(id) < int(m["goal"]):
            return "Görev henüz tamamlanmadı."
        daily_claimed[id] = true
        credits += int(m["credits"])
        add_xp(int(m["xp"]))
        save()
        return "Görev ödülü: +%s kredi, +%d XP." % [format_number(int(m["credits"])), int(m["xp"])]
    return ""

# --- Günlük giriş ödülü ---

func reward_available() -> bool:
    return reward_day != _today()

func next_reward_index() -> int:
    var yesterday := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
    if reward_day == yesterday:
        return reward_streak % DAILY_REWARD.size()
    return 0

func claim_reward() -> String:
    if not reward_available():
        return "Bugünün ödülü alındı. Yarın tekrar gel."
    var index := next_reward_index()
    reward_streak = index + 1
    reward_day = _today()
    var amount: int = DAILY_REWARD[index]
    credits += amount
    if index == DAILY_REWARD.size() - 1:
        diamonds += 25
    save()
    return "Gün %d ödülü: +%s kredi%s." % [index + 1, format_number(amount), " ve +25 elmas" if index == DAILY_REWARD.size() - 1 else ""]

# --- Başarımlar ---

func achievement_done(entry: Dictionary) -> bool:
    return stat(str(entry["stat"])) >= int(entry["goal"])

func achievements_ready() -> int:
    var n := 0
    for a in ACHIEVEMENTS:
        if achievement_done(a) and not achievements_claimed.has(a["id"]):
            n += 1
    return n

func claim_achievement(id: String) -> String:
    for a in ACHIEVEMENTS:
        if a["id"] != id:
            continue
        if achievements_claimed.has(id):
            return "Bu başarımın ödülü alındı."
        if not achievement_done(a):
            return "Başarım henüz açılmadı."
        achievements_claimed[id] = true
        diamonds += int(a["diamonds"])
        save()
        return "%s: +%d elmas." % [a["text"], int(a["diamonds"])]
    return ""

# --- Mesajlar ---

func _add_message(title: String, body: String) -> void:
    messages.push_front({"title": title, "body": body, "date": _today(), "read": false})
    while messages.size() > 20:
        messages.pop_back()

func unread_count() -> int:
    var n := 0
    for m in messages:
        if not bool(m.get("read", false)):
            n += 1
    return n

func mark_all_read() -> void:
    for m in messages:
        m["read"] = true
    save()

func rename(value: String) -> void:
    var clean := value.strip_edges().substr(0, 18)
    if clean.is_empty():
        return
    player_name = clean
    save()

static func format_number(value: int) -> String:
    var text := str(absi(value))
    var out := ""
    while text.length() > 3:
        out = "." + text.substr(text.length() - 3) + out
        text = text.substr(0, text.length() - 3)
    return ("-" if value < 0 else "") + text + out

## [bölüm, ad, açıklama, kredi, ek kredi yüzdesi]
const GEAR := {
    "tufek": ["primary", "Hücum tüfeği", "Dengeli • 30 mermi", 0, 0],
    "makineli": ["primary", "Makineli tabanca", "Çok hızlı • yakın mesafe", 2500, 0],
    "kalas": ["primary", "Ağır tüfek", "Sert vuruş • çok teper", 4500, 0],
    "durbunlu": ["primary", "Gözcü", "3× dürbün • tek atış", 0, 0],
    "mt76": ["primary", "MT-76 Mehmetçik", "Özgün oyun modeli • dengeli", 0, 0],
    "standard": ["weapon", "Pompalı", "6 saçma • yakın mesafe", 0, 0],
    "pistol": ["weapon", "Hizmet tabancası", "Hızlı atış • 46 hasar", 1500, 0],
    "kartal50": ["weapon", "Kartal 50", "Özgün oyun modeli • ağır", 0, 0],
    "breach": ["weapon", "Taarruz pompalısı", "8 saçma • dar dağılım", 3500, 0],
    "plain": ["outfit", "Standart kıyafet", "Temel imha ödülü", 0, 0],
    "forest": ["outfit", "Orman devriyesi", "+%20 imha skoru ve kredi", 2000, 20],
    "night": ["outfit", "Gece timi", "+%40 imha skoru ve kredi", 5000, 40],
}
var loadout := {"primary": "tufek", "weapon": "standard", "outfit": "plain"}
var owned := {"tufek": true, "durbunlu": true, "standard": true, "plain": true}

func equip_item(id: String) -> bool:
    if not GEAR.has(id):
        return false
    var item: Array = GEAR[id]
    if not owned.has(id):
        var cost := int(item[3])
        if credits < cost:
            return false
        credits -= cost
        owned[id] = true
    loadout[item[0]] = id
    save()
    return true

func reward_kill(points: int) -> Vector2i:
    _roll_daily()
    stats["kills"] = stat("kills") + 1
    daily_progress["kills"] = int(daily_progress.get("kills", 0)) + 1
    var factor := 1.0 + float(GEAR[loadout.outfit][4]) / 100.0
    var cash := roundi(50 * factor) + (150 if stat("kills") % 5 == 0 else 0)
    credits += cash
    save()
    return Vector2i(roundi(points * factor), cash)
