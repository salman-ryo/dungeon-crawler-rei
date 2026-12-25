extends Node
## Global WeatherManager autoload tracking town weather and its gameplay modifiers.
## Inspired by Terraria/Stardew Valley: rain & storms speed up bites, raise rare catch rates,
## and can boost or gate weather-preferring species in surface/town waters.

enum WeatherType {
	CLEAR,
	OVERCAST,
	RAIN,
	STORM,
	MIST,
}

signal weather_changed(new_weather: WeatherType, weather_id: String)

const WEATHER_DATA: Dictionary = {
	WeatherType.CLEAR: {
		"id": "clear",
		"name": "Clear",
		"bite_speed_mult": 1.0,
		"rarity_boost": 0.0,
		"size_mult": 1.0,
	},
	WeatherType.OVERCAST: {
		"id": "overcast",
		"name": "Overcast",
		"bite_speed_mult": 1.08,
		"rarity_boost": 0.08,
		"size_mult": 1.04,
	},
	WeatherType.RAIN: {
		"id": "rain",
		"name": "Rain",
		"bite_speed_mult": 1.25,
		"rarity_boost": 0.25,
		"size_mult": 1.08,
	},
	WeatherType.STORM: {
		"id": "storm",
		"name": "Storm",
		"bite_speed_mult": 1.35,
		"rarity_boost": 0.42,
		"size_mult": 1.15,
	},
	WeatherType.MIST: {
		"id": "mist",
		"name": "Mystic Mist",
		"bite_speed_mult": 1.15,
		"rarity_boost": 0.30,
		"size_mult": 1.10,
	},
}

@export var current_weather: WeatherType = WeatherType.CLEAR


func set_weather(new_weather: WeatherType) -> void:
	if current_weather == new_weather:
		return
	current_weather = new_weather
	weather_changed.emit(current_weather, get_weather_id())


func cycle_weather() -> WeatherType:
	var next_idx: int = (int(current_weather) + 1) % WeatherType.size()
	set_weather(next_idx as WeatherType)
	return current_weather


func get_weather_id() -> String:
	var info: Dictionary = WEATHER_DATA.get(current_weather, WEATHER_DATA[WeatherType.CLEAR]) as Dictionary
	return String(info.get("id", "clear"))


func get_weather_display_name() -> String:
	var info: Dictionary = WEATHER_DATA.get(current_weather, WEATHER_DATA[WeatherType.CLEAR]) as Dictionary
	return String(info.get("name", "Clear"))


func get_fishing_modifiers(in_dungeon: bool = false) -> Dictionary:
	if in_dungeon:
		return {
			"weather_id": "underground",
			"weather_name": "Underground",
			"bite_speed_mult": 1.0,
			"rarity_boost": 0.0,
			"size_mult": 1.0,
		}
	var info: Dictionary = WEATHER_DATA.get(current_weather, WEATHER_DATA[WeatherType.CLEAR]) as Dictionary
	return {
		"weather_id": String(info.get("id", "clear")),
		"weather_name": String(info.get("name", "Clear")),
		"bite_speed_mult": float(info.get("bite_speed_mult", 1.0)),
		"rarity_boost": float(info.get("rarity_boost", 0.0)),
		"size_mult": float(info.get("size_mult", 1.0)),
	}
