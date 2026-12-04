class_name Records
extends RefCounted
## Les records, d'une partie à l'autre (écran titre) : le plus loin qu'on soit allé, combien
## de fois on a atteint le terminus, et le voyage le plus court. Fichier à part des
## sauvegardes : une nouvelle partie ne les efface pas.

static var path: String = "user://records.cfg"


static func best_stop() -> int:
	return int(_read("best_stop", 0))


static func victories() -> int:
	return int(_read("victories", 0))


## Le terminus atteint le plus vite, en jours (0 : jamais atteint).
static func fastest_days() -> int:
	return int(_read("fastest_days", 0))


## Un nouvel arrêt atteint : record si c'est le plus loin.
static func note_stop(stop: int) -> void:
	if stop > best_stop():
		_write({"best_stop": stop})


## Le terminus atteint. Renvoie true si c'est le voyage le plus court.
static func note_victory(days: int, stop: int) -> bool:
	var best: int = fastest_days()
	var record: bool = best == 0 or days < best
	var values: Dictionary = {"victories": victories() + 1, "best_stop": maxi(best_stop(), stop)}
	if record:
		values["fastest_days"] = days
	_write(values)
	return record


## « Record : arrêt n°17 · terminus atteint 2 fois (11 jours) », vide sans record.
static func summary() -> String:
	if best_stop() <= 0:
		return ""
	var text: String = "Record : arrêt n°%d" % best_stop()
	if victories() > 0:
		text += " · terminus atteint %d fois (le plus vite : %d jours)" % [victories(), fastest_days()]
	return text


static func _read(key: String, default: Variant) -> Variant:
	var config := ConfigFile.new()
	if not FileAccess.file_exists(path) or config.load(path) != OK:
		return default
	return config.get_value("records", key, default)


static func _write(values: Dictionary) -> void:
	var config := ConfigFile.new()
	if FileAccess.file_exists(path):
		config.load(path)
	for key: String in values:
		config.set_value("records", key, values[key])
	config.save(path)
