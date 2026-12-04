extends SceneTree
## Lance tous les tests sans ouvrir l'éditeur :
##   godot --headless --path . --script res://tests/run_tests.gd
## Code de sortie 0 = tout est vert, 1 = au moins un échec.
##
## Une erreur de script pendant un test (appel invalide, null...) le fait
## échouer : elle est interceptée par un Logger (Godot 4.5+).

const SUITES: Array[String] = [
	"res://tests/test_touch_controls.gd",
	"res://tests/test_touch_action_button.gd",
	"res://tests/test_stop_session.gd",
	"res://tests/test_exposure.gd",
	"res://tests/test_harvest.gd",
	"res://tests/test_zone_generator.gd",
	"res://tests/test_game_state.gd",
	"res://tests/test_encounters.gd",
	"res://tests/test_equipment.gd",
	"res://tests/test_train_interior.gd",
	"res://tests/test_train_rules.gd",
	"res://tests/test_refuge.gd",
	"res://tests/test_save.gd",
	"res://tests/test_combat.gd",
	"res://tests/test_career.gd",
	"res://tests/test_progression.gd",
	"res://tests/test_wagon_upgrades.gd",
	"res://tests/test_menus.gd",
	"res://tests/test_biomes.gd",
	"res://tests/test_rain.gd",
	"res://tests/test_horde.gd",
	"res://tests/test_night.gd",
	"res://tests/test_crew.gd",
	"res://tests/test_ranks.gd",
	"res://tests/test_missions.gd",
	"res://tests/test_intro.gd",
	"res://tests/test_drop.gd",
	"res://tests/test_bag_slots.gd",
	"res://tests/test_inventory.gd",
	"res://tests/test_train_menu_ui.gd",
	"res://tests/test_trade_menus.gd",
	"res://tests/test_engine.gd",
	"res://tests/test_crew_identity.gd",
	"res://tests/test_companion.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_medicine.gd",
	"res://tests/test_barter.gd",
	"res://tests/test_route_progress.gd",
	"res://tests/test_bug_report.gd",
	"res://tests/test_feel.gd",
	"res://tests/test_events.gd",
	"res://tests/test_terminus.gd",
]


class ErrorCatcher extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var message: String = rationale if not rationale.is_empty() else code
		errors.append("%s (%s:%d)" % [message, file, line])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	# On attend la première frame : la fenêtre racine doit être dans l'arbre
	# pour recevoir de vrais évènements tactiles (Viewport.push_input).
	process_frame.connect(_run_all, CONNECT_ONE_SHOT)


func _run_all() -> void:
	# Les tests n'écrivent jamais dans les vraies sauvegardes du joueur.
	SaveStore.directory = "user://test_saves"
	# Ni dans ses records (chaque arrêt atteint en note un).
	Records.path = "user://test_records.cfg"
	if FileAccess.file_exists(Records.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Records.path))
	# Énergie et pannes coupées : les autres systèmes se testent trajet après trajet sans
	# arrêt forcé. Les tests de la chaudière (test_engine.gd) les rallument.
	ProjectSettings.set_setting("game/debug/engine_trouble", false)
	root.get_node("/root/GameState").set(&"engine_trouble", false)
	# Pas de son pendant les tests (les tests du son le rallument chez eux).
	root.get_node("/root/Audio").set(&"enabled", false)
	root.get_node("/root/Audio").set(&"threaded", false) # chargements sur place : résultats immédiats
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var passed: int = 0
	var failed: int = 0

	for path: String in SUITES:
		print(path)
		var script := load(path) as GDScript
		# Une erreur de syntaxe donne un script vide, pas null : sans ce test, la suite
		# passerait « 0 test, 0 échec » sans rien dire.
		if script == null or not script.can_instantiate():
			failed += 1
			print("  ÉCHEC  impossible de charger la suite")
			continue
		for method: Dictionary in script.get_script_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			catcher.errors.clear()
			var suite: TestCase = script.new()
			suite.tree = self
			suite.before_each()
			suite.call(test_name)
			suite.after_each()
			var problems: Array[String] = suite.failures + catcher.errors
			if problems.is_empty():
				passed += 1
				print("  OK     ", test_name)
			else:
				failed += 1
				print("  ÉCHEC  ", test_name)
				for problem: String in problems:
					print("         - ", problem)

	OS.remove_logger(catcher)
	print("\n%d réussi(s), %d échoué(s)" % [passed, failed])
	quit(1 if failed > 0 else 0)
