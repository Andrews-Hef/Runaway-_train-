extends TestCase
## Outils pour les tests : le rapport « Signaler un problème » et les sauvegardes qui
## survivent aux mises à jour du jeu.


var _scene: Node


func before_each() -> void:
	GameState.new_run(31)
	GameState.prepare_next_stop()


func after_each() -> void:
	GameMenu.close()
	if is_instance_valid(_scene):
		_scene.free()
	GameState.new_run()


func _button(root: Node, text: String) -> Button:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node
	return null


func test_les_erreurs_sont_gardees() -> void:
	ErrorLog.install()
	ErrorLog.clear()
	push_warning("rapport : erreur de test")
	var recent: PackedStringArray = ErrorLog.recent()
	assert_true(recent.size() == 1 and "erreur de test" in recent[0], "l'alerte est gardée : %s" % [recent])
	for i: int in ErrorLog.MAX_ENTRIES + 5:
		push_warning("rapport : n°%d" % i)
	assert_true(ErrorLog.recent().size() == ErrorLog.MAX_ENTRIES, "seulement les dernières")
	ErrorLog.clear()


func test_le_rapport_dit_tout_ce_qu_il_faut() -> void:
	ErrorLog.clear()
	push_warning("rapport : plantage imaginaire")
	var report: String = BugReport.build()
	for expected: String in [MenuKit.version_text(), "Appareil :", "arrêt n°%d" % GameState.stop_number,
			"graine %d" % GameState.current_seed, "plantage imaginaire", "Ce que je faisais"]:
		assert_true(expected in report, "le rapport contient « %s »" % expected)
	ErrorLog.clear()


func test_signaler_un_probleme_depuis_la_pause() -> void:
	# La pause ne s'ouvre que pendant une partie (ici : à bord).
	_scene = Node.new()
	_scene.scene_file_path = "res://levels/train_interior/train_interior.tscn"
	tree.root.add_child(_scene)
	tree.current_scene = _scene
	GameMenu.open_pause()
	var report_button := _button(GameMenu, "Signaler un problème")
	assert_true(report_button != null, "bouton dans la pause")
	report_button.pressed.emit()
	assert_true(GameMenu.view == GameMenu.View.REPORT, "écran du rapport")
	var shown: Label = GameMenu.find_child("Report", true, false)
	assert_true(shown != null and shown.text.begins_with("Runaway Train"), "le rapport est montré")
	assert_true(FileAccess.file_exists("user://rapport.txt"), "et gardé dans un fichier")
	assert_true(_button(GameMenu, "Options") == null, "on n'est plus sur la liste")


func test_une_sauvegarde_de_la_rc5_se_charge_encore() -> void:
	var old: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save()))
	old["version"] = 1
	old.erase("stats")
	var stop: int = GameState.stop_number
	GameState.new_run(99)
	assert_true(GameState.load_save(old), "la partie d'avant la mise à jour se charge")
	assert_true(GameState.stop_number == stop and GameState.stats.is_empty(), "même arrêt, statistiques à zéro")


func test_les_versions_inconnues_sont_refusees() -> void:
	var data: Dictionary = GameState.to_save()
	data["version"] = GameState.SAVE_VERSION + 1
	assert_true(GameState.migrate_save(data).is_empty(), "sauvegarde d'un jeu plus récent : refusée")
	data["version"] = 0
	assert_true(GameState.migrate_save(data).is_empty(), "illisible : refusée")
	data["version"] = 1
	var migrated: Dictionary = GameState.migrate_save(data)
	assert_true(int(migrated["version"]) == GameState.SAVE_VERSION and migrated.has("stats"), "1 → actuelle")
	assert_true(int(data["version"]) == 1, "l'original n'est pas modifié")
