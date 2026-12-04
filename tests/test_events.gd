extends TestCase
## Les nouveaux événements d'arrêt (brume de spores, convoi abandonné, raid de pillards) :
## chacun est d'une sorte connue, se joue dans la zone, et ne change pas les anciennes
## parties (mêmes graines, mêmes zones et mêmes événements tirés).

const STOP_ZONE: PackedScene = preload("res://levels/stop_zone/stop_zone.tscn")
const MIST: EventData = preload("res://data/events/spore_mist.tres")
const CONVOY: EventData = preload("res://data/events/abandoned_convoy.tres")
const RAID: EventData = preload("res://data/events/raider_raid.tres")
const RAIN: EventData = preload("res://data/events/infected_rain.tres")
const HORDE: EventData = preload("res://data/events/horde.tres")
const VILLAGE: ZoneProfile = preload("res://data/zones/stilt_village.tres")

var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	GameState.new_run()


func _zone(event: EventData, surprise: EventData = null) -> Node:
	GameState.new_run(5)
	GameState.stop_number = 8
	var zone := STOP_ZONE.instantiate()
	zone.set(&"zone_override", VILLAGE)
	zone.set(&"seed_override", 17)
	zone.set(&"event_override", event)
	if surprise:
		zone.set(&"surprise_override", surprise)
	tree.root.add_child(zone)
	_nodes.append(zone)
	return zone


func _count(zone: Node, scene_name: String) -> int:
	return zone.get_node("World").get_children().filter(
		func(child: Node) -> bool: return child.scene_file_path.ends_with(scene_name)).size()


func test_chaque_evenement_est_d_une_sorte_connue() -> void:
	var biomes: Array[StringName] = [&"countryside", &"marsh", &"city", &"industrial", &"tundra"]
	for event: EventData in GameState.EVENTS:
		var kinds: int = int(event.is_hazard()) + int(event.is_attack()) + int(event.extra_caches != Vector2i.ZERO)
		assert_true(kinds == 1, "%s : danger, attaque ou aubaine (une seule sorte)" % event.id)
		assert_true(event.announced != event.is_attack(), "%s : les attaques sont des surprises, le reste est annoncé" % event.id)
		if event.announced:
			assert_false(event.forecast_text.is_empty(), "%s : annoncé sur la carte de l'aiguillage" % event.id)
		for biome: StringName in event.chances:
			assert_true(biome in biomes, "%s : biome %s connu" % [event.id, biome])
		for id: StringName in event.horde_mix:
			assert_true(EnemyCatalog.get_enemy(id) != null, "%s : ennemi %s connu" % [event.id, id])


func test_les_anciens_evenements_sont_tires_comme_avant() -> void:
	# Les nouveaux sont ajoutés à la fin de la liste : la pluie et la horde d'une graine
	# donnée ne changent pas.
	assert_true(GameState.EVENTS[0] == RAIN and GameState.EVENTS[1] == HORDE, "pluie et horde en tête")


func test_la_brume_se_joue_comme_une_pluie_plus_douce() -> void:
	var zone := _zone(MIST)
	var mist: InfectedRain = zone.get(&"rain")
	assert_true(mist != null and mist.event == MIST, "danger prévu")
	assert_true(MIST.exposure_rate < RAIN.exposure_rate and MIST.duration.x > RAIN.duration.y, "plus douce, plus longue")
	var weather: Weather = zone.get(&"_rain_weather")
	assert_true(weather.kind == &"spore_mist" and weather.sky != null, "brume à l'écran, arrêtée au départ")
	while mist.phase != InfectedRain.Phase.WARNING:
		mist.tick(0.5, true)
	var hud: Node = zone.get_node("Hud")
	assert_true((hud.get(&"_weather_label") as Label).text.begins_with("Brume dans"), "le HUD dit « Brume »")


func test_le_convoi_ajoute_des_caisses_sans_changer_la_zone() -> void:
	var plain := ZoneGenerator.generate(VILLAGE, 17, [], 8)
	var extra: Dictionary[StringName, int] = {&"cache": 3}
	var with_convoy := ZoneGenerator.generate(VILLAGE, 17, [], 8, extra)
	assert_true(with_convoy.spawns.size() >= plain.spawns.size() + 2, "des caisses en plus")
	for i: int in plain.spawns.size():
		var a: ZoneGenerator.Spawn = plain.spawns[i]
		var b: ZoneGenerator.Spawn = with_convoy.spawns[i]
		assert_true(a.kind == b.kind and a.position == b.position, "le reste de la zone est identique (%d)" % i)
		if a.kind != b.kind or a.position != b.position:
			return
	var zone_with := _zone(CONVOY)
	var caches_with: int = _count(zone_with, "cache.tscn")
	var zone_without := _zone(null)
	assert_true(caches_with > _count(zone_without, "cache.tscn"), "dans la zone : plus de caisses avec le convoi")


func test_le_capitaine_ne_fuit_pas_un_convoi() -> void:
	var options: Array = []
	for event: EventData in [CONVOY, RAIN]:
		var option := GameState.StopOption.new(VILLAGE, 3, null, event)
		options.append(option)
	assert_true(CaptainDecisions.pick_route(options, 8) == 0, "même zone : il prend le convoi plutôt que la pluie")


func test_le_raid_n_envoie_que_des_pillards() -> void:
	var horde := Horde.new()
	_nodes.append(horde)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	horde.setup(RAID, 10, rng)
	assert_true(horde.members.size() >= RAID.horde_size.x, "un groupe")
	for enemy: EnemyData in horde.members:
		assert_true(enemy.faction == EnemyData.Faction.RAIDER, "%s : un pillard" % enemy.id)
	var zone := _zone(null, RAID)
	assert_true(zone.get(&"horde") != null, "le raid attaque le train comme une horde")


func test_douze_rencontres() -> void:
	var count: int = EncounterLibrary.BY_ID.size()
	assert_true(count == 12, "12 rencontres (%d)" % count)
	for pool: StringName in EncounterLibrary.POOLS:
		assert_true(EncounterLibrary.POOLS[pool].size() >= 1, "%s a des rencontres" % pool)
