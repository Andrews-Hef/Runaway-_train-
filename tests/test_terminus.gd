extends TestCase
## Un but : le terminus. À l'arrêt GameState.TERMINUS_STOP, la dernière gare de la ligne ;
## l'atteindre gagne la partie (écran de victoire, bilan, records).

const VICTORY: PackedScene = preload("res://levels/victory/victory.tscn")
const JOURNEY: PackedScene = preload("res://levels/journey/journey.tscn")
const TRAIN: PackedScene = preload("res://levels/train_interior/train_interior.tscn")

var _nodes: Array[Node] = []


func before_each() -> void:
	GameState.new_run(13)
	GameState.pending_intro = false
	if FileAccess.file_exists(Records.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Records.path))


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	GameState.new_run()


func _go_to_stop(number: int) -> void:
	while GameState.stop_number < number:
		GameState.prepare_next_stop()


func _add(node: Node) -> Node:
	tree.root.add_child(node)
	_nodes.append(node)
	return node


func test_le_terminus_est_au_bout_de_la_ligne() -> void:
	_go_to_stop(GameState.TERMINUS_STOP - 5)
	assert_true(GameState.is_refuge_stop() and not GameState.is_terminus_stop(), "avant : une gare refuge ordinaire")
	_go_to_stop(GameState.TERMINUS_STOP - 3)
	assert_true(GameState.next_refuge() == GameState.TERMINUS, "la prochaine gare est le terminus")
	assert_true(RouteProgress.text_for(true).begins_with("Terminus de Port-Clair"), RouteProgress.text_for(true))
	_go_to_stop(GameState.TERMINUS_STOP)
	assert_true(GameState.is_terminus_stop(), "arrêt %d : le terminus" % GameState.TERMINUS_STOP)
	assert_true(GameState.stop_name() == "Terminus de Port-Clair", GameState.stop_name())


func test_en_route_vers_le_terminus() -> void:
	_go_to_stop(GameState.TERMINUS_STOP)
	var journey: Node = _add(JOURNEY.instantiate())
	assert_true((journey.get(&"_title") as Label).text == "Le terminus en vue !", "le trajet l'annonce")
	var train: Node = _add(TRAIN.instantiate())
	assert_true(train.call(&"next_scene") == "res://levels/victory/victory.tscn", "le levier mène à la victoire")
	var lever: Interactable = train.get_node("Train/World/Station_lever")
	assert_true(lever.prompt == "Descendre au terminus", lever.prompt)


func test_les_statistiques_de_la_partie() -> void:
	var result := ExpeditionResult.new()
	result.boarded = true
	result.add_loot(&"scrap", 3)
	result.add_loot(&"herb", 2)
	result.record_kill(EnemyCatalog.get_enemy(&"infected"))
	result.record_kill(EnemyCatalog.get_enemy(&"raider"))
	result.horde_repelled = true
	GameState.record_expedition(result)
	assert_true(GameState.stats.get(&"searched") == 1, "un arrêt fouillé")
	assert_true(GameState.stats.get(&"kills") == 2, "deux ennemis abattus")
	assert_true(GameState.stats.get(&"harvested") == 5, "cinq ressources rapportées")
	assert_true(GameState.stats.get(&"hordes") == 1, "une horde repoussée")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save()))
	GameState.new_run(2)
	assert_true(GameState.load_save(saved) and GameState.stats.get(&"kills") == 2, "gardées dans la sauvegarde")


func test_une_sauvegarde_au_terminus_se_recharge() -> void:
	_go_to_stop(GameState.TERMINUS_STOP)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save()))
	GameState.new_run(2)
	assert_true(GameState.load_save(saved), "reprise en route vers le terminus")
	assert_true(GameState.is_terminus_stop(), "toujours le terminus")


func test_les_records() -> void:
	assert_true(Records.summary().is_empty(), "rien au début")
	Records.note_stop(12)
	Records.note_stop(7)
	assert_true(Records.best_stop() == 12, "le plus loin")
	assert_true(Records.note_victory(14, 30), "premier terminus : record")
	assert_false(Records.note_victory(16, 30), "plus long : pas un record")
	assert_true(Records.note_victory(11, 30), "plus court : record")
	assert_true(Records.victories() == 3 and Records.fastest_days() == 11 and Records.best_stop() == 30, Records.summary())
	assert_true("terminus atteint 3 fois" in Records.summary(), Records.summary())


func test_l_ecran_de_victoire() -> void:
	_go_to_stop(GameState.TERMINUS_STOP)
	GameState.count(&"kills", 42)
	SaveStore.write(SaveStore.RESUME, GameState.to_save())
	SaveStore.write(SaveStore.CHECKPOINT, GameState.to_save())
	var victory: Node = _add(VICTORY.instantiate())
	var facts: HFlowContainer = victory.find_child("Facts", true, false)
	assert_true(facts != null and facts.get_child_count() == 7, "le bilan du voyage")
	var texts: Array = facts.get_children().map(func(chip: Node) -> String:
		return " ".join(chip.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)))
	assert_true(texts.any(func(text: String) -> bool: return "42 abattus" in text), "les ennemis abattus : %s" % [texts])
	assert_true(victory.get(&"new_record"), "premier terminus : record")
	assert_true(Records.victories() == 1, "noté dans les records")
	assert_false(SaveStore.exists(SaveStore.RESUME) or SaveStore.exists(SaveStore.CHECKPOINT), "la partie finie n'est plus à reprendre")
	assert_true(victory.find_child("NewGame", true, false) != null and victory.find_child("Title", true, false) != null, "rejouer ou revenir au titre")
