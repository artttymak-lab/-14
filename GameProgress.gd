extends Node

signal score_changed(score: int, best_score: int)
signal touch_mode_changed(mode: int)
signal room_flavor_changed(text: String)

enum TouchMode { AUTO, ON, OFF }

const SAVE_PATH := "user://score.cfg"
const RAMP_ROOMS := 12

var score: int = 0
var best_score: int = 0
var best_at_run_start: int = 0
var rooms_cleared_count: int = 0
var mice_defeated: int = 0
var keys_collected: int = 0
var touch_mode: int = TouchMode.AUTO
var current_lang: String = "ru"

var _record_announced: bool = false

const LANG_INDEX := {"ru": 0, "en": 1, "kk": 2}
const START_NAME := ["Караганда", "Karaganda", "Қарағанды"]

const ROOM_NAMES := [
	["Каркаралинск", "Karkaralinsk", "Қарқаралы"],
	["Темиртау", "Temirtau", "Теміртау"],
	["Балхаш", "Balkhash", "Балқаш"],
	["Саран", "Saran", "Саран"],
	["Шахтинск", "Shakhtinsk", "Шахтинск"],
	["Абай", "Abay", "Абай"],
	["Каражал", "Karazhal", "Қаражал"],
	["Улытау", "Ulytau", "Ұлытау"],
	["Жезказган", "Zhezkazgan", "Жезқазған"],
	["Сарыарка", "Saryarka", "Сарыарқа"],
	["Бурабай", "Burabay", "Бурабай"],
	["Кокшетау", "Kokshetau", "Көкшетау"],
	["Чарын", "Charyn", "Шарын"],
	["Байконур", "Baikonur", "Байқоңыр"],
	["Байтерек", "Baiterek", "Бәйтерек"],
	["Коргальджин", "Korgalzhyn", "Қорғалжын"],
]

const KEY_NAMES := [
	["Сарыарка", "Байтерек", "Байконур", "Чарын", "Алатау", "Алтай", "Каркаралы"],
	["Saryarka", "Baiterek", "Baikonur", "Charyn", "Alatau", "Altai", "Karkaraly"],
	["Сарыарқа", "Бәйтерек", "Байқоңыр", "Шарын", "Алатау", "Алтай", "Қарқаралы"],
]

var easter_eggs: Dictionary = {
	"ru": [
		"Караганда на связи: здесь даже мыши греются у шахтёрских печей.",
		"Степной ветер дует крепче — впереди испытание для настоящих игроков.",
		"От Сарыарки до зимних коридоров: собери все ключи и выбей рекорд!",
		"Почти как в центре Караганды в мороз — держи снежки наготове."
	],
	"en": [
		"Karaganda check: even the mice warm up like it's a brisk steppe winter.",
		"Steppe wind picks up — keep your snowballs ready for tougher rooms.",
		"From Kazakhstan's frosty steppes to this maze: grab every key and beat the record!",
		"Crisp winter air like central Karaganda — stay sharp and keep moving."
	],
	"kk": [
		"Қарағанды толқынында: аязды далада қар кесектерін дайын ұста!",
		"Сарыарқаның желі күшейді — келесі бөлмелерде сақ бол.",
		"Қазақстанның қысқы кештеріндей: барлық кілтті жинап, рекорд жаңарт!",
		"Қарағандының аязында да берілме — әр бөлме сайын қарқын артады."
	]
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_lang = TranslationServer.get_locale().left(2).to_lower()
	if not easter_eggs.has(current_lang):
		current_lang = "ru"
	_load()


func set_language(code: String) -> void:
	var c := code.left(2).to_lower()
	current_lang = c if easter_eggs.has(c) else "ru"


func reset_run() -> void:
	_save()
	score = 0
	rooms_cleared_count = 0
	mice_defeated = 0
	keys_collected = 0
	best_at_run_start = best_score
	_record_announced = false
	score_changed.emit(score, best_score)


func add_points(points: int) -> bool:
	if points <= 0:
		return false
	score += points
	var newly_beaten := false
	if score > best_score:
		best_score = score
		if best_at_run_start > 0 and not _record_announced:
			_record_announced = true
			newly_beaten = true
	score_changed.emit(score, best_score)
	return newly_beaten


func add_score(points: int) -> bool:
	return add_points(points)


func commit_run() -> void:
	_save()


func set_touch_mode(mode: int) -> void:
	touch_mode = clampi(mode, TouchMode.AUTO, TouchMode.OFF)
	_save()
	touch_mode_changed.emit(touch_mode)


func register_room_cleared(coords: Vector2i) -> String:
	rooms_cleared_count += 1
	add_points(50)
	var list: Array = easter_eggs.get(current_lang, easter_eggs["ru"])
	if list.is_empty():
		return ""
	var idx := absi(coords.x * 7 + coords.y * 13 + rooms_cleared_count) % list.size()
	var line := str(list[idx])
	room_flavor_changed.emit(line)
	return line


func get_difficulty_scale() -> float:
	return minf(1.6, 1.0 + rooms_cleared_count * 0.08)


func difficulty_t() -> float:
	return clampf(float(rooms_cleared_count) / float(RAMP_ROOMS), 0.0, 1.0)


func frost_celsius() -> int:
	return -roundi(lerpf(10.0, 35.0, difficulty_t()))


func room_title(idx: int) -> String:
	var li: int = LANG_INDEX.get(current_lang, 0)
	if idx < 0:
		return str(START_NAME[li])
	var row: Array = ROOM_NAMES[idx % ROOM_NAMES.size()]
	return str(row[li])


func key_name(idx: int) -> String:
	if idx < 0:
		return ""
	var li: int = LANG_INDEX.get(current_lang, 0)
	var names: Array = KEY_NAMES[li]
	return str(names[idx % names.size()])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_score = int(cfg.get_value("records", "best_score", 0))
	touch_mode = clampi(int(cfg.get_value("settings", "touch_mode", TouchMode.AUTO)), TouchMode.AUTO, TouchMode.OFF)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("records", "best_score", best_score)
	cfg.set_value("settings", "touch_mode", touch_mode)
	cfg.save(SAVE_PATH)
