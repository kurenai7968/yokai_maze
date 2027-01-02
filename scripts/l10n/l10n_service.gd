class_name L10nService
extends RefCounted

# Lightweight JSON-backed localization service (equivalent to Flutter l10n).
# Supports 5 locales: zh_TW, zh_CN, ja, ko, en with live hot-switching via locale_changed.

signal locale_changed(locale_code: String)

const SUPPORTED_LOCALES: Array[String] = ["zh_TW", "zh_CN", "ja", "ko", "en"]
const DEFAULT_FALLBACK_LOCALE: String = "zh_TW"

var current_locale: String = DEFAULT_FALLBACK_LOCALE
var _catalogs: Dictionary = {}  # locale_code -> Dictionary (String -> String)

func _init() -> void:
	_load_catalog(DEFAULT_FALLBACK_LOCALE)

static func normalize_locale(raw_locale: String) -> String:
	var s := raw_locale.strip_edges().replace("-", "_")
	if s.is_empty():
		return "en"
	var lower := s.to_lower()
	if lower.begins_with("ja"):
		return "ja"
	if lower.begins_with("ko"):
		return "ko"
	if lower.begins_with("zh"):
		if lower.contains("hant") or lower.contains("tw") or lower.contains("hk") or lower.contains("mo"):
			return "zh_TW"
		if lower.contains("hans") or lower.contains("cn") or lower.contains("sg"):
			return "zh_CN"
		return "zh_TW"
	if lower.begins_with("en"):
		return "en"
	return "en"

static func detect_system_locale() -> String:
	return normalize_locale(OS.get_locale())

static func get_locale_label(code: String) -> String:
	match code:
		"zh_TW":
			return "繁體中文"
		"zh_CN":
			return "简体中文"
		"ja":
			return "日本語"
		"ko":
			return "한국어"
		"en":
			return "English"
		_:
			return code

static func get_locale_short_label(code: String) -> String:
	match code:
		"zh_TW":
			return "繁中"
		"zh_CN":
			return "简中"
		"ja":
			return "日本語"
		"ko":
			return "한국어"
		"en":
			return "EN"
		_:
			return code

func initialize_locale(saved_locale: String = "") -> String:
	var target: String = saved_locale if SUPPORTED_LOCALES.has(saved_locale) else detect_system_locale()
	set_locale(target, false)
	return current_locale

func set_locale(code: String, emit_change: bool = true) -> bool:
	var resolved: String = code if SUPPORTED_LOCALES.has(code) else normalize_locale(code)
	if not SUPPORTED_LOCALES.has(resolved):
		resolved = DEFAULT_FALLBACK_LOCALE
	_load_catalog(resolved)
	var changed: bool = (current_locale != resolved)
	current_locale = resolved
	if emit_change and changed:
		emit_signal("locale_changed", current_locale)
	return true

func cycle_locale() -> String:
	var idx: int = SUPPORTED_LOCALES.find(current_locale)
	var next_code: String = SUPPORTED_LOCALES[(idx + 1) % SUPPORTED_LOCALES.size()]
	set_locale(next_code, true)
	return next_code

func get_catalog(code: String) -> Dictionary:
	_load_catalog(code)
	return _catalogs.get(code, {})

func has_key(key: String, code: String = "") -> bool:
	var target := current_locale if code.is_empty() else code
	_load_catalog(target)
	var cat: Dictionary = _catalogs.get(target, {})
	return cat.has(key)

func t(key: String, params: Dictionary = {}) -> String:
	var cat: Dictionary = _catalogs.get(current_locale, {})
	var text: String = ""
	if cat.has(key):
		text = str(cat[key])
	else:
		var fb: Dictionary = _catalogs.get(DEFAULT_FALLBACK_LOCALE, {})
		text = str(fb.get(key, key))
	if not params.is_empty():
		for k in params.keys():
			text = text.replace("{%s}" % str(k), str(params[k]))
	return text

func _load_catalog(code: String) -> void:
	if _catalogs.has(code):
		return
	var path: String = "%s%s.json" % [AppConfig.L10N_DIR, code]
	if not FileAccess.file_exists(path):
		_catalogs[code] = {}
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_catalogs[code] = {}
		return
	var raw := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY:
		_catalogs[code] = parsed
	else:
		push_error("L10nService: invalid JSON dictionary in %s" % path)
		_catalogs[code] = {}
