class_name LocaleSettingsData
extends RefCounted

const SCHEMA_VERSION: int = 1
const DEFAULT_LOCALE: String = "en"
const SUPPORTED_LOCALES: Array[String] = ["en", "es"]

var schema_version: int = SCHEMA_VERSION
var locale: String = DEFAULT_LOCALE


func to_dict() -> Dictionary:
	var safe_locale: String = locale if SUPPORTED_LOCALES.has(locale) else DEFAULT_LOCALE
	return {
		"schema_version": schema_version,
		"locale": safe_locale,
	}


func from_dict(data: Dictionary) -> LocaleSettingsData:
	var version_value: Variant = data.get("schema_version", SCHEMA_VERSION)
	schema_version = (
		int(version_value) if version_value is int or version_value is float else SCHEMA_VERSION
	)
	var locale_value: Variant = data.get("locale", DEFAULT_LOCALE)
	if locale_value is String and SUPPORTED_LOCALES.has(locale_value):
		locale = locale_value
	else:
		locale = DEFAULT_LOCALE
	return self
