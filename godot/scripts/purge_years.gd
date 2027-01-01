extends RefCounted
## RESET NIGHT yılları. Arınma her yıl tek gece yapılır: 20 Temmuz. Bir bölüm = bir yılın o gecesi.
## İlk bölümün yılı YALNIZ burada durur; menü, görev, kayıt ve ekip oyunu hep buradan okur.
const FIRST_YEAR := 2025
const NIGHT := "20 TEMMUZ"
## Bu bölümden sonra sayılar artık büyümez; yalnız koşullar değişerek döner. Gece hep kazanılabilir kalır.
const HARDEST := 20
## Independent bonus mission; never consumes an annual record or unlock.
const SHIP_CHAPTER := 9001

## Elle kurulan yıllar. Her dizinin elemanı bir dalgadır (Liman'da bir pano saldırısı).
## tasks: hangi dalgadan önce hangi görev yapılır.
const BUILT := [
	{
		"name": "KARAKOL OPERASYONU", "tag": "İLK GECE",
		"news": "Üç dalga, tek lider. Arınmayı öğrendiğin yıl.",
		"waves": [5, 6, 8], "gunners": [0, 1, 2], "rush": [5],
		"boss": "KASAP", "boss_hp": 0.8, "aim": -0.06, "windup": 0.42, "shells": [5, 7], "drops": 1.2,
	},
	{
		"name": "SON FERİBOT", "tag": "RIHTIM",
		"news": "İki pano, silahlı çete ve kalkması gereken bir feribot.",
		"waves": [7, 9], "gunners": [2, 3], "rush": [8],
		"boss": "KAPTAN KARA", "boss_hp": 0.95,
	},
	{
		"name": "KARARTMA", "tag": "ELEKTRİK YOK",
		"news": "Şehir karanlık. Jeneratörü çalıştır. Kalkanlılara yandan vur ya da sopayla kır.",
		"blackout": true, "tasks": {1: "generator"},
		"waves": [6, 8, 10], "gunners": [2, 3, 4], "shields": [1, 1, 2], "rush": [8],
		"boss": "KARA MASKE",
	},
	{
		"name": "FIRTINA", "tag": "SAĞANAK",
		"news": "Üç pano ve gök gürültüsü. Molotofçular seni siperden çıkarır.",
		"weather": "storm",
		"waves": [7, 9, 10], "gunners": [2, 2, 3], "throwers": [0, 1, 1], "rush": [8],
		"boss": "YILDIRIM",
	},
	{
		"name": "KUŞATMA", "tag": "DÖRT DALGA",
		"news": "Dördüncü dalga geldi, aynı anda üç kişi vuruyor. Yaralı nöbetçiyi kurtar.",
		"tasks": {3: "wounded"}, "slots": 3,
		"waves": [8, 9, 11, 12], "gunners": [3, 4, 4, 5], "shields": [1, 2, 2, 2], "throwers": [1, 1, 1, 2], "rush": [11],
		"boss": "BALYOZ",
	},
	{
		"name": "KIZIL LAZER", "tag": "NİŞANCILAR",
		"news": "Keskin nişancılar rıhtımda. Kızıl ışık seni bulunca hemen sipere geç.",
		"waves": [9, 10, 12], "gunners": [2, 2, 3], "throwers": [1, 1, 1], "snipers": [1, 1, 2], "rush": [12], "slots": 3,
		"boss": "TETİK", "boss_gun": true,
	},
	{
		"name": "SİS", "tag": "GÖRÜŞ YOK",
		"news": "Sisin içinden koşarak geliyorlar. Dalga arası kısaldı.",
		"weather": "fog", "runners": 0.35, "tasks": {2: "wounded"}, "slots": 3,
		"waves": [10, 12, 13, 14], "gunners": [3, 4, 5, 5], "shields": [1, 2, 3, 3], "throwers": [1, 1, 2, 2], "rush": [13],
		"boss": "HAYALET",
	},
	{
		"name": "SON MERMİ", "tag": "KITLIK",
		"news": "Sandıklar yarı boş. Fişeğini say, sopanı kullan.",
		"weather": "rain", "shells": [3, 4], "drops": 0.8, "resupply": 0.7, "slots": 3,
		"waves": [10, 11, 13], "gunners": [2, 3, 3], "shields": [1, 2, 3], "throwers": [1, 1, 1], "snipers": [1, 1, 1], "rush": [9, 7],
		"boss": "AÇ KURT",
	},
	{
		"name": "İKİ LİDER", "tag": "ÇİFTE TEHDİT",
		"news": "Elektrik yine yok ve son dalgada iki lider birden geliyor.",
		"blackout": true, "tasks": {1: "generator", 3: "wounded"}, "bosses": 2, "slots": 3,
		"waves": [11, 12, 13, 14], "gunners": [4, 4, 5, 5], "shields": [2, 2, 3, 3], "throwers": [1, 2, 2, 2], "snipers": [1, 1, 1, 1], "rush": [9, 8],
		"boss": "KASAP", "boss2": "KARA MASKE",
	},
	{
		"name": "EN KARA GECE", "tag": "HEPSİ BİRDEN",
		"news": "Fırtına, karanlık, nişancılar ve iki lider. Feribot iki saldırı sonra kalkıyor.",
		"weather": "storm", "blackout": true, "bosses": 2, "slots": 4,
		"waves": [11, 12, 13], "gunners": [2, 3, 4], "shields": [2, 3, 3], "throwers": [2, 2, 2], "snipers": [1, 1, 2], "rush": [9, 8],
		"boss": "TETİK", "boss2": "BALYOZ", "boss_gun": true,
	},
]

## 11. bölümden sonrası: harita sırayla döner, koşullar bu listelerden gelir, sayılar HARDEST'e kadar artar.
const LATER := [
	{"name": "KAPILAR KIRILDI", "tag": "SAĞANAK", "weather": "rain", "runners": 0.2, "tasks": {2: "wounded"}, "boss": "BALYOZ", "boss2": "HAYALET"},
	{"name": "KARANLIK RIHTIM", "tag": "ELEKTRİK YOK", "blackout": true, "runners": 0.15, "boss": "KAPTAN KARA", "boss2": "TETİK"},
	{"name": "FIRTINADA NÖBET", "tag": "FIRTINA", "weather": "storm", "tasks": {3: "wounded"}, "boss": "YILDIRIM", "boss2": "KASAP"},
	{"name": "SİSLİ LİMAN", "tag": "GÖRÜŞ YOK", "weather": "fog", "runners": 0.25, "boss": "HAYALET", "boss2": "AÇ KURT"},
	{"name": "IŞIKSIZ KARAKOL", "tag": "ELEKTRİK YOK", "blackout": true, "tasks": {1: "generator", 3: "wounded"}, "boss": "KARA MASKE", "boss2": "BALYOZ"},
	{"name": "KANCA", "tag": "NİŞANCILAR", "boss": "TETİK", "boss2": "KAPTAN KARA"},
]

static func year_of(chapter: int) -> int:
	return 2027 if chapter == SHIP_CHAPTER else FIRST_YEAR + maxi(1, chapter) - 1

static func date_of(chapter: int) -> String:
	return "ÖZEL GÖREV" if chapter == SHIP_CHAPTER else "%s %d" % [NIGHT, year_of(chapter)]

static func is_harbor(chapter: int) -> bool:
	return chapter % 2 == 0

static func map_name(chapter: int) -> String:
	return "MAVİ UFUK" if chapter == SHIP_CHAPTER else ("LİMAN" if is_harbor(chapter) else "KARAKOL")

static func title_of(chapter: int) -> String:
	return "MAVİ UFUK • AÇIK DENİZ" if chapter == SHIP_CHAPTER else "%d. BÖLÜM   •   %s   •   %s" % [chapter, date_of(chapter), str(_raw(chapter)["name"])]

static func _raw(chapter: int) -> Dictionary:
	if chapter <= BUILT.size():
		return BUILT[maxi(1, chapter) - 1]
	return LATER[(chapter - BUILT.size() - 1) % LATER.size()]

static func _fill(source: Dictionary, key: String, size: int) -> Array:
	var given: Array = source.get(key, [])
	var out := []
	for i in range(size):
		out.append(int(given[i]) if i < given.size() else 0)
	return out

## Bir bölümün bütün kuralları. Eksik alanlar bölüm numarasından hesaplanır.
static func plan(chapter: int) -> Dictionary:
	if chapter == SHIP_CHAPTER:
		var ship := plan(3)
		ship.merge({"chapter":SHIP_CHAPTER,"year":2027,"date":"ÖZEL GÖREV","name":"MAVİ UFUK","tag":"AÇIK DENİZ","news":"Üç ikmal noktasını bul, ekibini koru ve atriyuma dön.","ship":true,"harbor":false,"blackout":false,"weather":"clear","tasks":{},"waves":[5,6,8],"gunners":[0,1,2],"shields":[0,0,1],"throwers":[0,0,0],"snipers":[0,0,0],"rush":[5],"boss":"GÖLGE","bosses":1},true)
		return ship
	chapter = maxi(1, chapter)
	var raw := _raw(chapter)
	var step := mini(chapter, HARDEST) - 1
	var late := maxi(0, mini(chapter, HARDEST) - BUILT.size())
	# Onuncu geceden sonra düşmanın gücü daha yavaş artar: sonlar çok zor ama kazanılabilir.
	var hard := minf(step, 9.0) + maxf(0.0, step - 9.0) * 0.5
	var source := raw.duplicate(true)
	if late > 0:
		var waves := []
		var size := 3 if is_harbor(chapter) else 4
		for i in range(size):
			waves.append((13 if size == 4 else 12) + i + late / 3)
		source["waves"] = waves
		source["gunners"] = _ramp(size, (4 if size == 4 else 3) + late / 6, 1)
		source["shields"] = _ramp(size, 2 + late / 5, 1)
		source["throwers"] = _ramp(size, 2 + late / 6, 0)
		source["snipers"] = _ramp(size, 1 + late / 7, 0)
		source["rush"] = [9 + late / 3, 8 + late / 3]
		source["bosses"] = 2
		source["slots"] = 4
	var count: int = source["waves"].size()
	return {
		"chapter": chapter,
		"year": year_of(chapter),
		"date": date_of(chapter),
		"name": str(source["name"]),
		"tag": str(source["tag"]),
		"news": str(source.get("news", "Önceki yıldan daha kalabalık, daha sert ve daha isabetliler.")),
		"harbor": is_harbor(chapter),
		"weather": str(source.get("weather", "clear")),
		"blackout": bool(source.get("blackout", false)),
		"tasks": source.get("tasks", {}),
		"waves": _fill(source, "waves", count),
		"gunners": _fill(source, "gunners", count),
		"shields": _fill(source, "shields", count),
		"throwers": _fill(source, "throwers", count),
		"snipers": _fill(source, "snipers", count),
		"rush": source["rush"],
		"bosses": int(source.get("bosses", 1)),
		"boss": str(source["boss"]),
		"boss2": str(source.get("boss2", source["boss"])),
		"boss_gun": bool(source.get("boss_gun", false)),
		"boss_hp": float(source.get("boss_hp", 1.0 + 0.05 * hard)),
		"slots": int(source.get("slots", 2)),
		"runners": float(source.get("runners", 0.0)),
		# Düşmanın kendisi: her yıl biraz daha dayanıklı, sert, hızlı ve isabetli.
		# Tabanı 1.29.0'da yükseldi: oyuncunun artık otomatik tüfeği var, zorluk 1.28.0'daki yerinde kalsın.
		"health": 1.12 + 0.03 * hard,
		"damage": 1.2 + 0.045 * hard,
		"speed": minf(1.18, 1.0 + 0.012 * hard),
		"aim": float(source.get("aim", minf(0.16, 0.012 * hard))),
		"reaction": maxf(0.6, 0.9 - 0.022 * hard),
		"windup": float(source.get("windup", maxf(0.22, 0.36 - 0.011 * hard))),
		# Gecenin ritmi ve malzeme.
		"breather": maxf(8.0, 17.0 - 0.7 * step),
		"hold": 25.0 + minf(20.0, 1.6 * maxi(0, step - 1)),
		"trickle": maxf(2.4, 3.9 - 0.12 * step),
		"trickle_max": mini(6, 3 + step / 3),
		"alive": mini(14, 11 + step / 3),
		"shells": source.get("shells", [4, 6]),
		"drops": float(source.get("drops", 1.0)),
		# Her temizlenen dalgadan sonra gelen fişek: kalabalık arttıkça artar, gece fişeksiz kalmaz.
		"resupply": int(round((1.5 * step + 1.0) * float(source.get("resupply", 1.0)))) if step > 1 else 0,
		"build": 6 if step == 0 else mini(9, 6 + step / 3),
		"stars": threat_level(chapter),
	}

static func _ramp(size: int, base: int, grow: int) -> Array:
	var out := []
	for i in range(size):
		out.append(base + (grow * i) / 2)
	return out

## Menüdeki tehlike çubuğu: 1..10.
static func threat_level(chapter: int) -> int:
	return clampi(chapter, 1, 10)

## Gecenin toplam yükü. Denetim, her yılın bir öncekinden ağır olduğunu bununla sınar.
static func load_of(chapter: int) -> float:
	var p := plan(chapter)
	var bodies := 0.0
	for i in range(p.waves.size()):
		bodies += p.waves[i] + p.gunners[i] * 0.6 + p.shields[i] * 0.5 + p.throwers[i] * 0.8 + p.snipers[i] * 1.6
	for n in p.rush:
		bodies += n
	bodies += 9.0 * p.boss_hp * p.bosses
	# Rıhtım açık alandır: benzetimde aynı kalabalık orada daha çok can yakıyor.
	if p.harbor:
		bodies *= 1.25
	return bodies * p.health * p.damage * (1.0 + p.aim) * (0.9 + 0.05 * p.slots) / p.reaction

# ------------------------------------------------------------------ ilerleme

const RECORDS := "user://records.cfg"

static func star_target(plan_data: Dictionary) -> int:
	var total := int(plan_data.bosses)
	for count in plan_data.waves + plan_data.rush:
		total += int(count)
	return roundi(total * 0.9)

static func _records() -> ConfigFile:
	var file := ConfigFile.new()
	file.load(RECORDS)
	return file

static func score_key(chapter: int) -> String:
	# İlk iki anahtar eski sürümlerdendir; rekorlar kaybolmasın diye aynen kalır.
	if chapter == SHIP_CHAPTER:
		return "ship_score"
	return "best_score" if chapter == 1 else ("harbor_score" if chapter == 2 else "chapter%d_score" % chapter)

static func is_done(chapter: int, file: ConfigFile = null) -> bool:
	if file == null:
		file = _records()
	return bool(file.get_value("records", "ship_done" if chapter == SHIP_CHAPTER else "chapter%d_done" % chapter, false))

static func best_of(chapter: int, file: ConfigFile = null) -> int:
	if file == null:
		file = _records()
	return int(file.get_value("records", score_key(chapter), 0))

static func stars_of(chapter: int, file: ConfigFile = null) -> int:
	if file == null:
		file = _records()
	return int(file.get_value("records", "ship_stars" if chapter == SHIP_CHAPTER else "chapter%d_stars" % chapter, 1 if is_done(chapter, file) else 0))

## Açık olan en ileri bölüm: kazanılan son gecenin bir sonrası.
static func open_until(file: ConfigFile = null) -> int:
	if file == null:
		file = _records()
	var top := int(file.get_value("years", "open", 1))
	if file.has_section("records"):
		for key in file.get_section_keys("records"):
			if key.begins_with("chapter") and key.ends_with("_done") and bool(file.get_value("records", key, false)):
				top = maxi(top, int(key.trim_prefix("chapter").trim_suffix("_done")) + 1)
	return maxi(1, top)

static func is_open(chapter: int, file: ConfigFile = null) -> bool:
	return chapter == SHIP_CHAPTER or chapter <= open_until(file)

## Yıl sisteminden önce Liman kilitsizdi. O sürümde oynamış birinin Liman'ı açık kalır.
static func keep_old_access(played_before: bool) -> void:
	var file := _records()
	if file.has_section_key("years", "open"):
		return
	file.set_value("years", "open", 2 if played_before else 1)
	file.save(RECORDS)

static func open_all() -> void:
	var file := _records()
	file.set_value("years", "open", HARDEST)
	file.save(RECORDS)
