class_name ErrorLog
extends Logger
## Garde les dernières erreurs et alertes du moteur et des scripts, pour le rapport
## « Signaler un problème » (BugReport). Sur téléphone, on n'a pas de console : sans
## ça, un testeur ne peut que dire « ça a planté ».
##
## Installé une fois au démarrage (GameState). Le moteur peut l'appeler depuis
## n'importe quel fil (chargements en arrière-plan) : tout passe par un verrou.

const MAX_ENTRIES: int = 20

static var _instance: ErrorLog

var _entries: PackedStringArray = []
var _mutex := Mutex.new()


static func install() -> void:
	if _instance == null:
		_instance = ErrorLog.new()
		OS.add_logger(_instance)


## Les dernières erreurs, de la plus ancienne à la plus récente.
static func recent() -> PackedStringArray:
	if _instance == null:
		return PackedStringArray()
	_instance._mutex.lock()
	var copy: PackedStringArray = _instance._entries.duplicate()
	_instance._mutex.unlock()
	return copy


static func clear() -> void:
	if _instance:
		_instance._mutex.lock()
		_instance._entries.clear()
		_instance._mutex.unlock()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var kind: String = "ALERTE" if error_type == ERROR_TYPE_WARNING else "ERREUR"
	var text: String = rationale if not rationale.is_empty() else code
	_add("%s %s (%s:%d, %s)" % [kind, text, file.get_file(), line, function])


func _log_message(message: String, error: bool) -> void:
	if error:
		_add("ERREUR " + message.strip_edges())


func _add(entry: String) -> void:
	_mutex.lock()
	# Une même erreur répétée à chaque image ne doit pas chasser les autres.
	if _entries.is_empty() or _entries[_entries.size() - 1] != entry:
		_entries.append(entry)
		if _entries.size() > MAX_ENTRIES:
			_entries.remove_at(0)
	_mutex.unlock()
