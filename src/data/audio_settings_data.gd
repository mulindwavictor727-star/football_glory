class_name AudioSettingsData
extends RefCounted

const SCHEMA_VERSION: int = 1
const DEFAULT_VOLUME: float = 0.8

var schema_version: int = SCHEMA_VERSION
var master_volume: float = DEFAULT_VOLUME
var muted: bool = false


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"master_volume":
		clampf(master_volume, 0.0, 1.0) if is_finite(master_volume) else DEFAULT_VOLUME,
		"muted": muted,
	}


func from_dict(data: Dictionary) -> AudioSettingsData:
	var version_value: Variant = data.get("schema_version", SCHEMA_VERSION)
	schema_version = (
		int(version_value) if version_value is int or version_value is float else SCHEMA_VERSION
	)
	var volume_value: Variant = data.get("master_volume", DEFAULT_VOLUME)
	if volume_value is int or volume_value is float:
		var numeric_volume: float = float(volume_value)
		master_volume = (
			clampf(numeric_volume, 0.0, 1.0) if is_finite(numeric_volume) else DEFAULT_VOLUME
		)
	else:
		master_volume = DEFAULT_VOLUME
	var muted_value: Variant = data.get("muted", false)
	muted = muted_value if muted_value is bool else false
	return self
