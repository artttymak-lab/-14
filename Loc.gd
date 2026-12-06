extends RefCounted
class_name Loc

const TEXTS := {
	"snowballs": {"ru": "Снежки", "en": "Snowballs", "kk": "Қар шарлары"},
	"score": {"ru": "Очки", "en": "Score", "kk": "Ұпай"},
	"best": {"ru": "Рекорд", "en": "Best", "kk": "Рекорд"},
	"boss_name": {"ru": "Мышиный король", "en": "Mouse King", "kk": "Тышқан патша"},
	"boss_awakens": {
		"ru": "Мышиный король пробуждается!",
		"en": "The Mouse King awakens!",
		"kk": "Тышқан патша оянды!"
	},
	"keys_done": {
		"ru": "Все ключи собраны! Вернись в центральную комнату.",
		"en": "All keys collected! Return to the central room.",
		"kk": "Барлық кілттер жиналды! Орталық бөлмеге оралыңыз."
	},
	"phase2": {
		"ru": "Король зовёт на помощь!",
		"en": "The King calls for help!",
		"kk": "Патша көмекке шақырды!"
	},
	"phase3": {
		"ru": "Король в ярости!",
		"en": "The King is enraged!",
		"kk": "Патша қатты ашуланды!"
	},
	"victory": {"ru": "Победа!", "en": "Victory!", "kk": "Жеңіс!"},
	"victory_sub": {
		"ru": "Мышиный король повержен",
		"en": "The Mouse King is defeated",
		"kk": "Тышқан патша жеңілді"
	},
	"restart": {"ru": "Играть снова", "en": "Play again", "kk": "Қайта ойнау"},
	"to_menu": {"ru": "В меню", "en": "Main menu", "kk": "Мәзірге"},
	"touch_ui": {
		"ru": "Экранное управление",
		"en": "On-screen controls",
		"kk": "Экрандағы басқару"
	},
	"touch_auto": {"ru": "Авто", "en": "Auto", "kk": "Авто"},
	"touch_on": {"ru": "Вкл", "en": "On", "kk": "Қосулы"},
	"touch_off": {"ru": "Выкл", "en": "Off", "kk": "Өшірулі"},
}


static func lang() -> String:
	var code := TranslationServer.get_locale().substr(0, 2).to_lower()
	return code if code in ["ru", "en", "kk"] else "en"


static func t(key: String) -> String:
	var entry: Dictionary = TEXTS.get(key, {})
	if entry.is_empty():
		return key
	return str(entry.get(lang(), entry.get("en", key)))
