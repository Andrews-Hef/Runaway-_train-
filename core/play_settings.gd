class_name PlaySettings
extends RefCounted
## Réglages de jeu (menu Options), gardés dans le même fichier que les volumes
## (Audio.settings_path), section « jeu » :
## - vibrations : le téléphone (ou la manette) vibre aux coups, dégâts, récoltes, hordes ;
## - appui simple : un appui sur Agir lance l'action, qui continue seule (on n'a plus à
##   maintenir) ; bouger l'annule.

const SECTION: String = "jeu"

static var vibrations: bool = true
static var tap_to_interact: bool = false


static func load_settings() -> void:
	var config := ConfigFile.new()
	var path: String = Audio.settings_path
	if not FileAccess.file_exists(path) or config.load(path) != OK:
		vibrations = true
		tap_to_interact = false
		return
	vibrations = bool(config.get_value(SECTION, "vibrations", true))
	tap_to_interact = bool(config.get_value(SECTION, "appui_simple", false))


static func save_settings() -> void:
	var config := ConfigFile.new()
	var path: String = Audio.settings_path
	if FileAccess.file_exists(path):
		config.load(path) # garde les volumes
	config.set_value(SECTION, "vibrations", vibrations)
	config.set_value(SECTION, "appui_simple", tap_to_interact)
	config.save(path)


static func set_vibrations(on: bool) -> void:
	vibrations = on
	save_settings()
	if on:
		Haptics.pulse(&"hit") # on sent tout de suite que c'est activé


static func set_tap_to_interact(on: bool) -> void:
	tap_to_interact = on
	save_settings()
