class_name LocaleManager
extends RefCounted

## Static coordinator for Godot TranslationServer localization.
## Avoids autoload singletons so standalone scenes and tools can call it
## safely while keeping src/sim/ and src/data/ completely translation free.

const SUPPORTED_LOCALES: Array[String] = ["en", "es"]
const DEFAULT_LOCALE: String = "en"
const NATIVE_NAMES: Dictionary = {
	"en": "English",
	"es": "Español",
}

static var _warned_missing_keys: Dictionary = {}


static func get_supported_locales() -> Array[String]:
	var copy: Array[String] = []
	for code: String in SUPPORTED_LOCALES:
		copy.append(code)
	return copy


static func get_native_name(locale: String) -> String:
	return str(NATIVE_NAMES.get(locale, locale))


static func normalize_locale(raw_code: String) -> String:
	var cleaned: String = raw_code.strip_edges().to_lower().replace("-", "_")
	var base: String = cleaned.get_slice("_", 0)
	return base if SUPPORTED_LOCALES.has(base) else ""


static func detect_os_locale(raw_override: String = "") -> String:
	var source: String = raw_override if not raw_override.is_empty() else OS.get_locale()
	var normalized: String = normalize_locale(source)
	return normalized if not normalized.is_empty() else DEFAULT_LOCALE


static func bootstrap_locale(repo: SaveRepository, raw_os_override: String = "") -> String:
	var chosen: String = DEFAULT_LOCALE
	if repo != null and repo.has_locale_settings():
		var loaded: LocaleSettingsData = repo.load_locale_settings()
		if loaded != null and SUPPORTED_LOCALES.has(loaded.locale):
			chosen = loaded.locale
		else:
			chosen = DEFAULT_LOCALE
	else:
		chosen = detect_os_locale(raw_os_override)
	TranslationServer.set_locale(chosen)
	return chosen


static func apply_locale(locale: String, repo: SaveRepository = null) -> bool:
	var normalized: String = normalize_locale(locale)
	if normalized.is_empty():
		push_warning("LocaleManager rejected unsupported locale: %s" % locale)
		return false
	TranslationServer.set_locale(normalized)
	if repo != null:
		var settings: LocaleSettingsData = LocaleSettingsData.new()
		settings.locale = normalized
		var save_result: SaveResultData = repo.save_locale_settings(settings)
		if not save_result.ok:
			push_warning(
				(
					"LocaleManager failed to persist locale '%s': %s"
					% [normalized, "; ".join(save_result.errors)]
				)
			)
	return true


static func translate(key: String, params: Dictionary = {}) -> String:
	var resolved: String = _lookup_key(key)
	if params.is_empty():
		return resolved
	return _format_params(resolved, params)


static func clear_missing_key_warnings() -> void:
	_warned_missing_keys.clear()


static func populate_language_picker(picker: OptionButton) -> void:
	if picker == null:
		return
	picker.clear()
	picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for i: int in range(SUPPORTED_LOCALES.size()):
		var code: String = SUPPORTED_LOCALES[i]
		picker.add_item(get_native_name(code), i)
		picker.set_item_metadata(i, code)


static func sync_language_picker(picker: OptionButton, active_locale: String = "") -> void:
	if picker == null:
		return
	var target: String = active_locale
	if target.is_empty():
		target = normalize_locale(TranslationServer.get_locale())
	if target.is_empty():
		target = DEFAULT_LOCALE
	for i: int in range(picker.item_count):
		var meta: String = str(picker.get_item_metadata(i))
		if meta == target:
			picker.select(i)
			return
	if picker.item_count > 0:
		picker.select(0)


static func _lookup_key(key: String) -> String:
	var active_locale: String = normalize_locale(TranslationServer.get_locale())
	if not active_locale.is_empty():
		var active_text: String = _message_from_locale(active_locale, key)
		if not active_text.is_empty():
			return active_text
	if active_locale != DEFAULT_LOCALE:
		var fallback_text: String = _message_from_locale(DEFAULT_LOCALE, key)
		if not fallback_text.is_empty():
			return fallback_text
	if not _warned_missing_keys.has(key):
		_warned_missing_keys[key] = true
		push_warning("LocaleManager missing translation key: %s" % key)
	return key


static func _message_from_locale(locale: String, key: String) -> String:
	var tr_obj: Translation = TranslationServer.get_translation_object(locale)
	if tr_obj == null:
		return ""
	var message: String = str(tr_obj.get_message(StringName(key)))
	return message


static func _format_params(template: String, params: Dictionary) -> String:
	var out: String = ""
	var length: int = template.length()
	var i: int = 0
	while i < length:
		var ch: String = template[i]
		if ch == "{":
			var close_idx: int = template.find("}", i + 1)
			if close_idx > i + 1:
				var token: String = template.substr(i + 1, close_idx - i - 1)
				if params.has(token):
					out += str(params[token])
					i = close_idx + 1
					continue
		out += ch
		i += 1
	return out
