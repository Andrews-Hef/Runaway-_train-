class_name BugReport
extends RefCounted
## Le rapport « Signaler un problème » : tout ce qu'il faut pour comprendre un bug sans
## avoir le téléphone en main. Il est copié dans le presse-papiers (menu pause) : le
## testeur le colle dans un message et ajoute ce qu'il faisait.


static func build() -> String:
	var lines: PackedStringArray = []
	lines.append("Runaway Train %s : rapport de problème" % MenuKit.version_text())
	lines.append("Ce que je faisais : (à compléter)")
	lines.append("")
	lines.append("Appareil : %s %s · %s · écran %s · fenêtre %s · %s" % [OS.get_name(), OS.get_version(),
		OS.get_model_name(), _size(DisplayServer.screen_get_size()), _size(DisplayServer.window_get_size()),
		RenderingServer.get_video_adapter_name()])
	lines.append("Commandes : %s" % ["clavier", "manette", "tactile"][InputMode.current])
	var scene: Node = Engine.get_main_loop().current_scene if Engine.get_main_loop() is SceneTree else null
	lines.append("Écran : %s" % (scene.name if scene else "?"))
	lines.append("Partie : jour %d · arrêt n°%d (%s) · %s · infection %d %% · stock %d/%d · équipage %d · graine %d" % [
		DayClock.day(GameState.clock_minutes), GameState.stop_number, _stop_name(), GameState.grade().display_name,
		roundi(GameState.infection * 100.0), GameState.storage_total(), GameState.storage_capacity(),
		GameState.crew.size(), GameState.current_seed])
	var errors: PackedStringArray = ErrorLog.recent()
	lines.append("Dernières erreurs : %s" % ("aucune" if errors.is_empty() else str(errors.size())))
	for entry: String in errors:
		lines.append("- " + entry)
	return "\n".join(lines)


## Copie le rapport et le garde aussi dans un fichier (PC : on peut le joindre).
static func copy_to_clipboard() -> String:
	var report: String = build()
	DisplayServer.clipboard_set(report)
	var file := FileAccess.open("user://rapport.txt", FileAccess.WRITE)
	if file:
		file.store_string(report)
	return report


static func _stop_name() -> String:
	if GameState.current_zone == null and GameState.current_refuge == null:
		return "?"
	return GameState.stop_name()


static func _size(value: Vector2i) -> String:
	return "%dx%d" % [value.x, value.y]
