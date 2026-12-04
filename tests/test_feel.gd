extends TestCase
## Sensations sur mobile : vibrations, gerbes de particules, appui simple sur Agir, et
## leurs réglages dans Options (gardés avec les volumes).

const HERB_SCENE: PackedScene = preload("res://props/plant/herb.tscn")
const TEST_SETTINGS: String = "user://test_feel_settings.cfg"

var _real_settings: String
var _nodes: Array[Node] = []


func before_each() -> void:
	_real_settings = Audio.settings_path
	Audio.settings_path = TEST_SETTINGS
	PlaySettings.vibrations = true
	PlaySettings.tap_to_interact = false
	Haptics.last = &""


func after_each() -> void:
	Input.action_release(&"interact")
	Input.action_release(&"move_right")
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	Audio.settings_path = _real_settings
	PlaySettings.load_settings()


func _herb_and_interactor() -> Array:
	var holder := Node2D.new()
	tree.root.add_child(holder)
	_nodes.append(holder)
	var interactor := Interactor.new()
	var actor := Node2D.new()
	actor.add_child(interactor)
	holder.add_child(actor)
	interactor.set_physics_process(false)
	var herb: Harvestable = HERB_SCENE.instantiate()
	holder.add_child(herb)
	interactor.add_candidate(herb)
	return [interactor, herb]


func test_les_reglages_sont_gardes() -> void:
	PlaySettings.set_vibrations(false)
	PlaySettings.set_tap_to_interact(true)
	PlaySettings.vibrations = true
	PlaySettings.tap_to_interact = false
	PlaySettings.load_settings()
	assert_false(PlaySettings.vibrations, "vibrations coupées, gardé")
	assert_true(PlaySettings.tap_to_interact, "appui simple, gardé")
	Audio.load_settings()
	assert_true(PlaySettings.tap_to_interact, "relu avec les volumes au démarrage")


func test_les_vibrations_se_coupent() -> void:
	Haptics.pulse(&"hurt")
	assert_true(Haptics.last == &"hurt", "vibration demandée")
	PlaySettings.vibrations = false
	Haptics.last = &""
	Haptics.pulse(&"horde")
	assert_true(Haptics.last == &"", "coupées dans les Options : rien")


func test_une_recolte_vibre_et_fait_une_gerbe() -> void:
	var parts: Array = _herb_and_interactor()
	var interactor: Interactor = parts[0]
	var herb: Harvestable = parts[1]
	Input.action_press(&"interact")
	for i: int in 20:
		interactor._physics_process(0.1)
	assert_true(herb.depleted, "récoltée")
	assert_true(Haptics.last == &"harvest", "ça vibre")
	var bursts: Array = herb.get_parent().get_children().filter(func(node: Node) -> bool: return node is Burst)
	assert_true(bursts.size() == 1, "une gerbe de pixels")


func test_appui_simple_un_appui_suffit() -> void:
	PlaySettings.tap_to_interact = true
	var parts: Array = _herb_and_interactor()
	var interactor: Interactor = parts[0]
	var herb: Harvestable = parts[1]
	interactor._physics_process(0.0)
	Input.action_press(&"interact")
	interactor._physics_process(0.05)
	Input.action_release(&"interact") # un simple appui
	for i: int in 30:
		interactor._physics_process(0.1)
	assert_true(herb.depleted, "l'action a continué seule jusqu'au bout")


func test_appui_simple_bouger_arrete() -> void:
	PlaySettings.tap_to_interact = true
	var parts: Array = _herb_and_interactor()
	var interactor: Interactor = parts[0]
	var herb: Harvestable = parts[1]
	interactor._physics_process(0.0)
	Input.action_press(&"interact")
	interactor._physics_process(0.05)
	Input.action_release(&"interact")
	Input.action_press(&"move_right")
	for i: int in 30:
		interactor._physics_process(0.1)
	assert_false(herb.depleted, "on a bougé : rien de récolté")
	assert_almost(herb.progress, 0.0, "la progression repart de zéro")


func test_l_invite_suit_le_reglage() -> void:
	assert_true(InputMode.interact_hint("Fouiller").begins_with("Maintenir"), "par défaut : maintenir")
	PlaySettings.tap_to_interact = true
	assert_true(InputMode.interact_hint("Fouiller").begins_with("Appuie sur"), "appui simple")


func test_les_options_ont_leurs_interrupteurs() -> void:
	var settings := SoundSettings.create()
	tree.root.add_child(settings)
	_nodes.append(settings)
	assert_true(settings.toggles.size() == 2, "vibrations et appui simple")
	settings.toggles[1].button_pressed = true
	assert_true(PlaySettings.tap_to_interact and settings.toggles[1].text == "Oui", "activé depuis Options")
	settings.toggles[0].button_pressed = false
	assert_false(PlaySettings.vibrations, "vibrations coupées depuis Options")


func test_android_peut_vibrer() -> void:
	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	assert_true("permissions/vibrate=true" in presets, "permission VIBRATE dans l'export Android")
