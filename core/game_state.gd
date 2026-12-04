extends Node
## Autoload « GameState » : la partie en cours, d'un arrêt à l'autre.
##
## Il connaît le prochain arrêt (type de zone + graine) et le stock du train,
## qui grossit à chaque sortie réussie. Il ne connaît aucune scène : les scènes
## le lisent et lui rapportent les résultats.
##
## Graine fixe pour déboguer : Paramètres du projet > game/debug/fixed_seed (0 = aléatoire).

signal storage_changed
signal crew_changed
signal equipment_changed
signal train_changed
## Mérite, grade, talents ou ordre du capitaine ont changé.
signal career_changed
## L'infection du joueur a changé (sortie, médicament).
signal infection_changed
## Un plan a été trouvé ou étudié.
signal plans_changed
## L'état du train a changé (horde, réparation).
signal condition_changed
## La réserve de la chaudière a changé, ou une panne arrête le train.
signal energy_changed

## Plan qui relie les postes du train (voir stations_linked()).
const INTERCOM_PLAN: StringName = &"intercom"
const FIXED_SEED_SETTING: String = "game/debug/fixed_seed"
## Débogage (et tests des autres systèmes) : false = ni consommation d'énergie ni panne.
const ENGINE_TROUBLE_SETTING: String = "game/debug/engine_trouble"
## Le premier arrêt est toujours celui-ci : une zone simple pour commencer.
const FIRST_ZONE: ZoneProfile = preload("res://data/zones/plains.tres")
## Tous les types d'arrêt. Chacun appartient à un biome (sa région).
const ZONES: Array[ZoneProfile] = [
	preload("res://data/zones/plains.tres"),
	preload("res://data/zones/dead_forest.tres"),
	preload("res://data/zones/scrapyard.tres"),
	preload("res://data/zones/blight.tres"),
	preload("res://data/zones/bog.tres"),
	preload("res://data/zones/stilt_village.tres"),
	preload("res://data/zones/reed_beds.tres"),
	preload("res://data/zones/boulevard.tres"),
	preload("res://data/zones/residential.tres"),
	preload("res://data/zones/hospital.tres"),
	preload("res://data/zones/chemical_plant.tres"),
	preload("res://data/zones/warehouses.tres"),
	preload("res://data/zones/rail_yard.tres"),
	preload("res://data/zones/frozen_plain.tres"),
	preload("res://data/zones/pine_forest.tres"),
	preload("res://data/zones/military_camp.tres"),
]
## Les régions de la ligne, dans l'ordre : on change de région à chaque gare refuge
## (arrêts 1 à 5 : campagne, 6 à 10 : marais...). Après la toundra, la ligne repart.
const REGIONS: Array[BiomeData] = [
	preload("res://data/biomes/countryside.tres"),
	preload("res://data/biomes/marsh.tres"),
	preload("res://data/biomes/city.tres"),
	preload("res://data/biomes/industrial.tres"),
	preload("res://data/biomes/tundra.tres"),
]
## Nombre de voies proposées à chaque aiguillage.
const ROUTE_CHOICES: int = 2
## Événements d'arrêt possibles. Les annoncés (pluie, brume, convoi) sont tirés pour chaque
## voie de l'aiguillage ; les surprises (horde, raid) sont tirées à l'arrivée, sans prévenir.
## Ajouter à la FIN : chaque événement est tiré dans l'ordre, l'ordre des anciens ne doit pas
## changer (mêmes graines, mêmes parties).
const EVENTS: Array[EventData] = [
	preload("res://data/events/infected_rain.tres"),
	preload("res://data/events/horde.tres"),
	preload("res://data/events/spore_mist.tres"),
	preload("res://data/events/abandoned_convoy.tres"),
	preload("res://data/events/raider_raid.tres"),
]
## État du train : en dessous, il est abîmé (les machines s'arrêtent)...
const TRAIN_DAMAGED: float = 0.6
## ... puis critique (il repart plus tôt : arrêts écourtés).
const TRAIN_CRITICAL: float = 0.25
## Arrêts écourtés quand le train est critique (part de la durée normale).
const CRITICAL_STOP_TIME: float = 0.8
## Réparation à la cabine : gain et coût.
const REPAIR_STEP: float = 0.25
const REPAIR_COST: Dictionary[StringName, int] = {&"scrap": 3, &"wood": 2}
## Réparation complète au dépôt d'une gare refuge.
const DEPOT_REPAIR_COST: Dictionary[StringName, int] = {&"scrap": 5}
## Réparation par mécanicien de l'équipage, à chaque trajet (voir CrewLife).
const MECHANIC_REPAIR: float = CrewLife.MECHANIC_REPAIR
const MAX_MECHANICS: int = CrewLife.MAX_MECHANICS
## Soins de l'équipage par le capitaine : panser (1 tissu) et confiance gagnée.
const BANDAGE_COST: Dictionary[StringName, int] = {&"cloth": 1}
const BANDAGE_HEAL: int = 30
const BANDAGE_TRUST: int = 5
const MEDICINE_TRUST: int = 10
## Places de quarantaine à l'infirmerie.
const QUARANTINE_BEDS: int = 2
## Confiance de départ : recrue de gare (sortie de quarantaine) ou trouvée en route.
const REFUGE_RECRUIT_TRUST: int = 60
const FIELD_RECRUIT_TRUST: int = 40
## Mérite pour une horde repoussée (tous ses membres éliminés).
const HORDE_MERIT: int = 15
## La nuit, les hordes sont plus fréquentes (multiplie leur chance).
const NIGHT_HORDE_FACTOR: float = 1.5

## Points de vie du joueur sans talent.
const BASE_HEALTH: int = 10
## Une gare refuge tous les N arrêts (arrêts n°5, 10, 15...).
const REFUGE_EVERY: int = 5
## Gares refuges de la ligne, dans l'ordre où le train les rencontre (puis on recommence).
const REFUGES: Array[RefugeData] = [
	preload("res://data/refuges/fort_cendre.tres"),
	preload("res://data/refuges/vireux.tres"),
]
## Le bout de la ligne : à cet arrêt, à la place d'une gare refuge, le terminus. L'atteindre
## gagne la partie (écran de victoire, bilan, records).
const TERMINUS_STOP: int = 30
const TERMINUS: RefugeData = preload("res://data/refuges/terminus.tres")

## Catalogue des ressources, dans l'ordre d'affichage (HUD, bilan, trajet).
const LOOT_TYPES: Array[LootData] = [
	preload("res://data/loot/scrap.tres"),
	preload("res://data/loot/wood.tres"),
	preload("res://data/loot/coal.tres"),
	preload("res://data/loot/herb.tres"),
	preload("res://data/loot/infected_herb.tres"),
	preload("res://data/loot/cloth.tres"),
	preload("res://data/loot/parts.tres"),
	preload("res://data/loot/metal_plate.tres"),
	preload("res://data/loot/chemicals.tres"),
	preload("res://data/loot/antiseptic.tres"),
	preload("res://data/loot/antibiotics.tres"),
	preload("res://data/loot/serum.tres"),
	preload("res://data/loot/vaccine.tres"),
]

## Le train du départ, de la queue à la tête (la cabine est toujours en tête).
const START_TRAIN: Array[WagonData] = [
	preload("res://data/wagons/dormitory.tres"),
	preload("res://data/wagons/workshop.tres"),
	preload("res://data/wagons/stock.tres"),
	preload("res://data/wagons/cabin.tres"),
]
## Tous les types de voitures (pour relire une sauvegarde).
const WAGON_TYPES: Array[WagonData] = [
	preload("res://data/wagons/cabin.tres"),
	preload("res://data/wagons/workshop.tres"),
	preload("res://data/wagons/stock.tres"),
	preload("res://data/wagons/dormitory.tres"),
	preload("res://data/wagons/infirmary.tres"),
	preload("res://data/wagons/greenhouse.tres"),
	preload("res://data/wagons/laboratory.tres"),
]
## Version du format de sauvegarde. Si le format change : l'augmenter ET ajouter l'étape
## qui met à jour l'ancienne version dans migrate_save(), sinon une mise à jour du jeu
## effacerait la partie en cours des joueurs.
## 1 : rc1 à rc5. 2 : rc6, statistiques de la partie (bilan au terminus).
const SAVE_VERSION: int = 2
## Voitures qu'on peut construire, dans l'ordre d'affichage.
const BUILDABLE_WAGONS: Array[WagonData] = [
	preload("res://data/wagons/dormitory.tres"),
	preload("res://data/wagons/stock.tres"),
	preload("res://data/wagons/infirmary.tres"),
	preload("res://data/wagons/greenhouse.tres"),
	preload("res://data/wagons/laboratory.tres"),
]


## Une voie de l'aiguillage : un type d'arrêt, sa graine et l'ordre du capitaine.
class StopOption:
	var zone: ZoneProfile
	var seed: int
	var order: CaptainOrders.Order
	## Événement prévu à cet arrêt (pluie infectée...), null s'il n'y en a pas.
	var event: EventData
	## Un éclaireur a guetté la voie : on sait si une horde y attend (horde_spotted).
	var scouted: bool = false
	var horde_spotted: bool = false

	func _init(option_zone: ZoneProfile, option_seed: int, option_order: CaptainOrders.Order, option_event: EventData = null) -> void:
		zone = option_zone
		seed = option_seed
		order = option_order
		event = option_event

## Numéro de l'arrêt en cours ou à venir (1 = premier arrêt).
var stop_number: int = 0
## Type de zone de l'arrêt (le dernier tiré, si l'arrêt est une gare refuge).
var current_zone: ZoneProfile
## Voies proposées à l'aiguillage pour le prochain arrêt (vide pour une gare refuge).
## current_zone, current_seed et current_order valent la voie choisie (la 1re par défaut).
var route_options: Array[StopOption] = []
## Événement de l'arrêt à venir (celui de la voie choisie), null s'il n'y en a pas.
var current_event: EventData
## Gare refuge de l'arrêt, ou null si c'est une zone à fouiller.
var current_refuge: RefugeData
var current_seed: int = 0
## Ressources rapportées dans le train : id de LootData -> quantité.
var storage: Dictionary[StringName, int] = {}
## Équipage recruté pendant les sorties.
var crew: Array[CrewMember] = []
## Équipements possédés (rangés dans le train ou portés).
var owned_items: Array[ItemData] = []
## Ce que le joueur porte.
var loadout: Loadout = Loadout.new()
## Composition du train, de la queue à la tête. Les règles sont dans TrainRules.
var train: Array[WagonData] = []
var locomotive_level: int = 1
## Niveau d'agrandissement par type de voiture (id -> niveau ; absent = niveau 1).
var wagon_levels: Dictionary[StringName, int] = {}
## Carrière : mérite cumulé, talents choisis, grades obtenus dont le talent reste à choisir.
var merit: int = 0
var perks: Array[PerkData] = []
var pending_promotions: Array[GradeData] = []
## Ordre du capitaine pour l'arrêt à venir (null en gare refuge).
var current_order: CaptainOrders.Order
## Infection du joueur (0 à 1) : elle ne baisse qu'avec des médicaments. Voir Infection.
var infection: float = 0.0
## Heure du jeu, en minutes depuis le jour 1 à 0h (voir DayClock). Dans le train et
## au trajet : l'heure d'arrivée au prochain arrêt.
var clock_minutes: int = DayClock.START_MINUTES
## État du train (0 à 1) : la horde l'abîme, on le répare. Il reste d'un arrêt à l'autre.
var train_condition: float = 1.0
## Réparé par les mécaniciens pendant le dernier trajet.
var last_repair: float = 0.0
## Équipier de sortie : il descend avec le joueur à chaque arrêt, hors de vue, et le
## rejoint au train avec sa part du butin (MissionSim.run_companion). null : seul.
var companion: CrewMember
## Réserve d'énergie de la chaudière (voir EngineRules) : chaque trajet en brûle.
var energy: int = EngineRules.START_ENERGY
## Énergie et pannes actives (voir ENGINE_TROUBLE_SETTING).
var engine_trouble: bool = true
## Arrêt forcé en cours ou à venir : &"" (aucun), EngineRules.DRY ou EngineRules.BREAKDOWN.
var incident: StringName = &""
## Panne sèche : énergie à avoir dans la chaudière pour repartir. Panne moteur : pièces
## mécaniques qu'il reste à rapporter à la locomotive.
var incident_need: int = 0
## Énergie qu'il restera à brûler pour finir le trajet interrompu.
var incident_rest: int = 0
## Récit du dernier trajet pour l'équipage (travail, maladie, demandes, pertes).
var last_crew_events: Array[String] = []
## Décisions du capitaine pendant le dernier trajet (voie, équipage, construction).
var captain_notes: Array[String] = []
## La voie de l'aiguillage a été choisie par le capitaine (le joueur n'est pas Caporal).
var route_by_captain: bool = false
## Nouvelle partie : l'intro est à montrer au premier trajet (non sauvegardé : une
## partie reprise ne la rejoue pas).
var pending_intro: bool = false
## Récit de la dernière mission d'équipage (affiché au trajet suivant).
var last_mission_lines: Array[String] = []
## Dégâts de la horde depuis le dernier trajet : l'équipage à bord est blessé.
var _horde_damage: float = 0.0
## Plans trouvés (pas encore étudiés) et plans étudiés (ids de BlueprintData).
var found_plans: Array[StringName] = []
var researched_plans: Array[StringName] = []
## Ce que les machines du train ont produit pendant le dernier trajet (pour l'afficher).
var last_production: Dictionary[StringName, int] = {}
## Ce qu'elles ont consommé pendant ce trajet, et pourquoi certaines n'ont pas tourné.
var last_consumed: Dictionary[StringName, int] = {}
var machine_notes: PackedStringArray = []
## Les derniers trajets des machines, le plus récent d'abord (onglet Machines) :
## {"stop": arrêt atteint, "produced": {...}, "consumed": {...}, "note": "..."}.
var production_log: Array[Dictionary] = []
## Statistiques de la partie (bilan au terminus, record) : ennemis abattus, ressources
## rapportées, objets fabriqués… Voir count().
var stats: Dictionary[StringName, int] = {}
const PRODUCTION_LOG_SIZE: int = 5

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## On repart d'un arrêt forcé : la moitié du trajet est déjà faite.
var _resumed: bool = false


func _ready() -> void:
	# Garde les dernières erreurs pour « Signaler un problème » (menu pause).
	ErrorLog.install()
	new_run()


## Nouvelle partie. run_seed = 0 : aléatoire (ou graine fixe des paramètres du projet).
func new_run(run_seed: int = 0) -> void:
	var fixed_seed: int = ProjectSettings.get_setting(FIXED_SEED_SETTING, 0)
	if run_seed != 0:
		_rng.seed = run_seed
	elif fixed_seed != 0:
		_rng.seed = fixed_seed
	else:
		_rng.randomize()
	stop_number = 0
	current_zone = null
	current_refuge = null
	storage.clear()
	crew.clear()
	companion = null
	owned_items = ItemCatalog.starters()
	loadout = Loadout.new()
	for item: ItemData in owned_items:
		loadout.equip(item)
	train = START_TRAIN.duplicate()
	locomotive_level = 1
	wagon_levels.clear()
	merit = 0
	perks.clear()
	pending_promotions.clear()
	infection = 0.0
	train_condition = 1.0
	last_repair = 0.0
	engine_trouble = ProjectSettings.get_setting(ENGINE_TROUBLE_SETTING, true)
	energy = EngineRules.START_ENERGY
	incident = &""
	incident_need = 0
	incident_rest = 0
	last_crew_events.clear()
	last_mission_lines.clear()
	pending_intro = false
	_horde_damage = 0.0
	clock_minutes = DayClock.START_MINUTES
	stats.clear()
	found_plans.clear()
	researched_plans.clear()
	last_production.clear()
	last_consumed.clear()
	machine_notes.clear()
	production_log.clear()
	storage_changed.emit()
	crew_changed.emit()
	equipment_changed.emit()
	train_changed.emit()
	energy_changed.emit()
	prepare_next_stop()
	career_changed.emit()
	infection_changed.emit()
	plans_changed.emit()


## Prépare le prochain arrêt : gare refuge (tous les REFUGE_EVERY arrêts), ou deux voies
## à l'aiguillage, tirées parmi les types d'arrêt de la région en cours.
##
## Le trajet brûle l'énergie de la chaudière. Panne sèche ou panne moteur : le prochain
## arrêt est un arrêt forcé en pleine voie (le numéro d'arrêt ne change pas) ; en
## repartir finit le trajet interrompu, sans refaire travailler machines et équipage.
func prepare_next_stop() -> void:
	route_by_captain = false
	var scouted: bool = false
	# Le récit du trajet précédent a été montré : on repart d'une page blanche.
	last_production.clear()
	last_repair = 0.0
	last_crew_events.clear()
	captain_notes.clear()
	if incident != &"":
		_finish_incident()
	else:
		# On quitte un arrêt : les machines travaillent et les mécaniciens réparent pendant le trajet.
		if stop_number >= 1:
			last_production = run_machines()
			_log_production(stop_number + 1)
			# Sans le grade, c'est le capitaine qui dirige l'équipage et fait construire.
			if not can(&"crew"):
				captain_notes.append_array(CaptainDecisions.manage_crew(crew, has_wagon(&"infirmary"), QUARANTINE_BEDS))
			scouted = _crew_trajet((stop_number + 1) % REFUGE_EVERY == 0)
			if not can(&"build"):
				var built: String = CaptainDecisions.build(self)
				if not built.is_empty():
					captain_notes.append(built)
			if _burn_trip_energy():
				_prepare_incident_stop()
				career_changed.emit()
				return
	# Le temps passe : une heure en gare refuge si on en repart, puis le trajet (sa
	# deuxième moitié seulement après un arrêt forcé : la première est déjà comptée).
	if current_refuge != null and stop_number >= 1:
		clock_minutes += DayClock.REFUGE_MINUTES
	clock_minutes += DayClock.TRAVEL_MINUTES if not _resumed else DayClock.TRAVEL_MINUTES / 2
	_resumed = false
	stop_number += 1
	route_options.clear()
	Records.note_stop(stop_number)
	if stop_number % REFUGE_EVERY == 0:
		current_refuge = TERMINUS if stop_number >= TERMINUS_STOP else REFUGES[(stop_number / REFUGE_EVERY - 1) % REFUGES.size()]
		current_seed = _rng.randi()
		current_order = null
		current_event = null
	else:
		current_refuge = null
		var zones: Array[ZoneProfile] = [FIRST_ZONE]
		if stop_number > 1:
			zones = _pick_zones(region(), current_zone, ROUTE_CHOICES)
		for zone: ZoneProfile in zones:
			route_options.append(_make_option(zone, _rng.randi()))
		# Un éclaireur a guetté : on sait quelles voies cachent une horde.
		if scouted:
			for option: StopOption in route_options:
				option.scouted = true
				option.horde_spotted = roll_surprise(option.zone.biome, stop_number, option.seed,
					DayClock.is_night(clock_minutes)) != null
		_apply_option(route_options[0])
		# Pas encore Caporal : le capitaine choisit la voie (la plus sûre).
		if route_options.size() > 1 and not can(&"route"):
			var index: int = CaptainDecisions.pick_route(route_options, stop_number)
			_apply_option(route_options[index])
			route_by_captain = true
			captain_notes.append("Le capitaine a choisi la voie : %s (la plus sûre)." % current_zone.display_name)
	career_changed.emit()


# --- Énergie de la chaudière et pannes ----------------------------------------------

func energy_capacity() -> int:
	return TrainRules.tender(locomotive_level)


## Énergie que brûle un trajet avec le train actuel.
func trip_energy() -> int:
	return EngineRules.trip_cost(train.size())


## Trajets complets possibles avec la réserve actuelle.
func trips_left() -> int:
	return energy / maxi(trip_energy(), 1)


## Les ressources qui brûlent dans la chaudière (bois, charbon).
func fuel_types() -> Array[LootData]:
	var fuels: Array[LootData] = []
	for loot: LootData in LOOT_TYPES:
		if loot.fuel > 0:
			fuels.append(loot)
	return fuels


## Combien d'unités de ce combustible du stock tiennent dans la chaudière.
func loadable_fuel(loot: LootData) -> int:
	return EngineRules.loadable(loot.fuel, energy_capacity() - energy, storage_amount(loot.id))


## Charge la chaudière avec du combustible du stock. Renvoie la quantité chargée.
func load_fuel(loot: LootData, amount: int) -> int:
	var count: int = mini(amount, loadable_fuel(loot))
	if count <= 0:
		return 0
	storage[loot.id] -= count
	if storage[loot.id] <= 0:
		storage.erase(loot.id)
	energy += count * loot.fuel
	storage_changed.emit()
	energy_changed.emit()
	return count


## Mécaniciens au travail (ni au repos ni isolés) : ils évitent les pannes, réparent vite.
func working_mechanics() -> int:
	var count: int = 0
	for member: CrewMember in crew:
		if member.role == &"mechanic" and CrewLife.can_work(member):
			count += 1
	return mini(count, MAX_MECHANICS)


## Chance qu'une panne moteur arrête le prochain trajet.
func breakdown_chance() -> float:
	return EngineRules.breakdown_chance(train_condition, working_mechanics())


## Le trajet brûle son énergie. Renvoie true s'il s'arrête en pleine voie (panne).
func _burn_trip_energy() -> bool:
	if not engine_trouble:
		return false
	var cost: int = trip_energy()
	if energy < cost:
		# Panne sèche : la chaudière s'éteint à mi-chemin.
		incident = EngineRules.DRY
		incident_rest = EngineRules.rest_of_trip(cost)
		incident_need = incident_rest
		energy = 0
	elif stop_number + 1 >= EngineRules.BREAKDOWN_FROM_STOP and _engine_roll() < breakdown_chance():
		incident = EngineRules.BREAKDOWN
		incident_rest = EngineRules.rest_of_trip(cost)
		incident_need = EngineRules.parts_needed(condition() == Condition.CRITICAL)
		energy -= cost - incident_rest
	else:
		energy -= cost
	energy_changed.emit()
	return incident != &""


## Hasard de la panne moteur : tiré de la partie et du trajet, sans toucher au hasard
## des voies (une panne ne change pas les arrêts qui suivent).
func _engine_roll() -> float:
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([_rng.seed, stop_number, "moteur"])
	return roll.randf()


## L'arrêt forcé : une zone de la région où va le train, sans ordre ni gare.
func _prepare_incident_stop() -> void:
	clock_minutes += DayClock.TRAVEL_MINUTES / 2
	current_refuge = null
	current_order = null
	current_event = null
	route_options.clear()
	var zones: Array[ZoneProfile] = _pick_zones(region_for(stop_number + 1), current_zone, 1)
	current_zone = zones[0]
	current_seed = _rng.randi()
	route_options.append(StopOption.new(current_zone, current_seed, null, null))
	captain_notes.append(incident_text())


## Le train repart de l'arrêt forcé : il brûle la fin du trajet.
func _finish_incident() -> void:
	energy = maxi(energy - incident_rest, 0)
	incident = &""
	incident_need = 0
	incident_rest = 0
	_resumed = true
	energy_changed.emit()


func is_incident_stop() -> bool:
	return incident != &""


## Temps de réparation (panne moteur) ou de montée en pression (panne sèche).
func incident_repair_seconds() -> float:
	return EngineRules.repair_seconds(incident, working_mechanics())


## Ce qui manque encore à la locomotive (0 : on peut réparer ou faire monter la pression).
func incident_left() -> int:
	if incident == EngineRules.DRY:
		return maxi(incident_need - energy, 0)
	return incident_need if incident == EngineRules.BREAKDOWN else 0


## Rapporte à la locomotive ce qui manque : d'abord ce qu'il y a dans le sac, puis le
## stock du train. Renvoie ce qui a été utilisé, par source : {"bag": {...}, "stock": {...}}.
func feed_incident(bag: ExpeditionResult) -> Dictionary:
	var used: Dictionary = {"bag": {} as Dictionary[StringName, int], "stock": {} as Dictionary[StringName, int]}
	if incident == &"":
		return used
	for source: String in ["bag", "stock"]:
		var left: int = incident_left()
		if left <= 0:
			break
		if source == "bag" and bag == null:
			continue
		var have: Dictionary[StringName, int] = bag.loot if source == "bag" else storage
		var take: Dictionary[StringName, int] = {}
		if incident == EngineRules.DRY:
			take = EngineRules.fuel_for(left, have, fuel_types())
			# La chaudière ne déborde pas : l'énergie en trop est perdue au-delà de la réserve.
			energy = mini(energy + EngineRules.energy_of(take, fuel_types()), energy_capacity())
		else:
			var parts: int = mini(have.get(&"parts", 0), left)
			if parts > 0:
				take[&"parts"] = parts
				incident_need -= parts
		for id: StringName in take:
			if source == "bag":
				bag.remove_loot(id, take[id])
			else:
				storage[id] -= take[id]
				if storage[id] <= 0:
					storage.erase(id)
		(used[source] as Dictionary).merge(take)
	if not (used["stock"] as Dictionary).is_empty():
		storage_changed.emit()
	energy_changed.emit()
	return used


## Ce que dit le capitaine (trajet, HUD) d'un arrêt forcé.
func incident_text() -> String:
	if incident == EngineRules.DRY:
		return "Panne sèche ! La chaudière est vide : le train s'arrête en pleine voie. Rapporte du bois ou du charbon à la locomotive."
	if incident == EngineRules.BREAKDOWN:
		return "Panne moteur ! Le train s'arrête en pleine voie. Rapporte %d pièces mécaniques à la locomotive." % incident_need
	return ""


## Une voie : l'ordre et l'événement ont leur propre hasard, tiré de la graine de l'arrêt.
func _make_option(zone: ZoneProfile, option_seed: int) -> StopOption:
	var order_rng := RandomNumberGenerator.new()
	order_rng.seed = option_seed + 7
	var order: CaptainOrders.Order = CaptainOrders.pick(zone, stop_number, order_rng, BagSlots.max_items(bag_capacity()))
	return StopOption.new(zone, option_seed, order, roll_event(zone.biome, stop_number, option_seed))


## Événement d'un arrêt, tiré de sa graine (null : rien de prévu).
static func roll_event(biome: BiomeData, stop: int, option_seed: int) -> EventData:
	var event_rng := RandomNumberGenerator.new()
	event_rng.seed = option_seed + 13
	for event: EventData in EVENTS:
		if event.announced and event_rng.randf() < event.chance_for(biome, stop):
			return event
	return null


## Surprise d'un arrêt (horde), tirée de sa graine à l'arrivée : jamais annoncée.
## La nuit, les hordes sont plus fréquentes.
static func roll_surprise(biome: BiomeData, stop: int, stop_seed: int, night: bool = false) -> EventData:
	var surprise_rng := RandomNumberGenerator.new()
	surprise_rng.seed = stop_seed + 29
	for event: EventData in EVENTS:
		var chance: float = event.chance_for(biome, stop) * (NIGHT_HORDE_FACTOR if night else 1.0)
		if not event.announced and surprise_rng.randf() < chance:
			return event
	return null


func _apply_option(option: StopOption) -> void:
	current_zone = option.zone
	current_seed = option.seed
	current_order = option.order
	current_event = option.event


## Faut-il choisir sa voie à l'aiguillage avant de descendre ? (Non si le capitaine l'a fait.)
func has_route_choice() -> bool:
	return route_options.size() > 1 and not route_by_captain


## Prend la voie n° index de l'aiguillage. Renvoie false si elle n'existe pas.
func choose_route(index: int) -> bool:
	if index < 0 or index >= route_options.size():
		return false
	_apply_option(route_options[index])
	career_changed.emit()
	return true


## Région (biome) d'un numéro d'arrêt : elle change après chaque gare refuge.
func region_for(stop: int) -> BiomeData:
	var index: int = maxi(stop - 1, 0) / REFUGE_EVERY
	return REGIONS[index % REGIONS.size()]


## Région de l'arrêt à venir.
func region() -> BiomeData:
	return region_for(stop_number)


## Arrêts de la région en cours : du premier à la gare refuge qui la termine.
func region_stops() -> Vector2i:
	var first: int = maxi(stop_number - 1, 0) / REFUGE_EVERY * REFUGE_EVERY + 1
	return Vector2i(first, first + REFUGE_EVERY - 1)


func is_refuge_stop() -> bool:
	return current_refuge != null


## Le terminus : la dernière gare de la ligne, où la partie est gagnée.
func is_terminus_stop() -> bool:
	return current_refuge == TERMINUS


## Ajoute à une statistique de la partie (bilan au terminus).
func count(stat: StringName, amount: int = 1) -> void:
	if amount > 0:
		stats[stat] = stats.get(stat, 0) + amount


## Numéro de la prochaine gare refuge (l'arrêt en cours s'il en est une).
func next_refuge_stop() -> int:
	var rest: int = stop_number % REFUGE_EVERY
	return stop_number if rest == 0 else stop_number + REFUGE_EVERY - rest


## La prochaine gare refuge (celle de l'arrêt en cours s'il en est une), ou le terminus.
func next_refuge() -> RefugeData:
	if next_refuge_stop() >= TERMINUS_STOP:
		return TERMINUS
	return REFUGES[(next_refuge_stop() / REFUGE_EVERY - 1) % REFUGES.size()]


## Arrêts à faire avant la prochaine gare. `heading` : on roule vers l'arrêt n°stop_number
## (trajet, intérieur du train), il compte ; sinon on y est déjà (zone), il ne compte plus.
func stops_before_refuge(heading: bool) -> int:
	return maxi(next_refuge_stop() - stop_number - (0 if heading else 1), 0)


## Nom de l'arrêt à venir, gare refuge ou zone.
func stop_name() -> String:
	return current_refuge.display_name if current_refuge else current_zone.display_name


func stop_description() -> String:
	return current_refuge.description if current_refuge else current_zone.description


## Range le butin d'une sortie réussie dans le train et accueille les recrues.
## Ce qui ne rentre pas dans le stock reste sur le quai (result.left_behind).
## Compte aussi le mérite : ennemis éliminés et ordre du capitaine (rempli dans result).
func record_expedition(result: ExpeditionResult) -> void:
	if not result.boarded:
		return
	count(&"searched")
	var killed: int = 0
	for amount: int in result.kills.values():
		killed += amount
	count(&"kills", killed)
	count(&"harvested", result.total_items())
	count(&"recruited", result.recruits.size())
	if result.horde_repelled:
		count(&"hordes")
	result.order_completed = current_order != null and current_order.is_completed(result)
	result.merit_gained = result.kill_merit() + (current_order.data.merit if result.order_completed else 0) \
		+ (HORDE_MERIT if result.horde_repelled else 0)
	result.promotions = add_merit(result.merit_gained)
	for member: CrewMember in crew:
		if CrewRequests.met_by(member, result):
			result.crew_thanks.append(CrewRequests.complete(member))
	if not result.crew_thanks.is_empty():
		crew_changed.emit()
	infection = clampf(result.exposure, 0.0, 1.0)
	infection_changed.emit()
	for plan_id: StringName in result.plans:
		if not plan_id in found_plans and not plan_id in researched_plans:
			found_plans.append(plan_id)
	if not result.plans.is_empty():
		plans_changed.emit()
	var free: int = storage_free()
	result.left_behind.clear()
	for id: StringName in result.loot:
		var kept: int = mini(result.loot[id], free)
		if kept > 0:
			storage[id] = storage.get(id, 0) + kept
			free -= kept
		if kept < result.loot[id]:
			result.left_behind[id] = result.loot[id] - kept
	storage_changed.emit()
	if not result.recruits.is_empty():
		crew.append_array(result.recruits)
		crew_changed.emit()
	for item: ItemData in result.items:
		if not item in owned_items:
			owned_items.append(item)
	if not result.items.is_empty():
		equipment_changed.emit()
	_bring_back_companion(result)


# --- Équipier de sortie ---------------------------------------------------------------

## L'emmener en sortie (à partir de Caporal) ; null : sortir seul.
func set_companion(member: CrewMember) -> void:
	if member != null and (not member in crew or not can(&"companion")):
		return
	companion = member
	crew_changed.emit()


## Pourquoi l'équipier choisi ne sort pas cette fois (vide : il sort).
func companion_problem() -> String:
	if companion == null or not companion in crew:
		return "personne"
	if not can(&"companion"):
		return locked_text(&"companion")
	if not CrewLife.can_work(companion):
		var tags: PackedStringArray = CrewLife.status(companion)
		return "%s reste à bord (%s)" % [companion.display_name, ", ".join(tags) if not tags.is_empty() else "pas en état"]
	return ""


## L'équipier qui descend avec le joueur à cet arrêt (null : seul).
func companion_for_stop() -> CrewMember:
	return companion if companion_problem().is_empty() else null


## L'équipier de sortie rejoint le train avec sa part : le stock la range après celle du
## joueur (ce qui ne rentre pas reste sur le quai).
func _bring_back_companion(result: ExpeditionResult) -> void:
	var member: CrewMember = result.companion
	if member == null or not member in crew:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = current_seed + 71
	var sim: MissionSim.Result = MissionSim.run_companion(member, current_zone, stop_number, rng, result.time_share)
	result.companion_lines = sim.lines
	result.companion_died = sim.died
	var free: int = storage_free()
	var left: int = 0
	for id: StringName in sim.loot:
		var kept: int = mini(sim.loot[id], free)
		if kept > 0:
			storage[id] = storage.get(id, 0) + kept
			result.companion_loot[id] = kept
			free -= kept
		left += sim.loot[id] - kept
	if left > 0:
		result.companion_lines.append("Stock plein : %d objet(s) de %s laissé(s) sur le quai." % [left, member.display_name])
	if sim.died:
		crew.erase(member)
		companion = null
		for other: CrewMember in crew:
			other.trust = clampi(other.trust + CrewLife.TRUST_LOSS, 0, 100)
	storage_changed.emit()
	crew_changed.emit()


## Fabrique un équipement à l'atelier avec les matériaux du stock (son plan doit être étudié).
func craft(item: ItemData) -> bool:
	if not is_known(item.plan) or not Crafting.craft(item, storage, owned_items):
		return false
	count(&"crafted")
	storage_changed.emit()
	equipment_changed.emit()
	return true


## Porte un équipement possédé (remplace celui du même emplacement).
func equip(item: ItemData) -> void:
	if not item in owned_items:
		return
	loadout.equip(item)
	equipment_changed.emit()


func owned_for_slot(slot: ItemData.Slot) -> Array[ItemData]:
	var list: Array[ItemData] = []
	for item: ItemData in owned_items:
		if item.slot == slot:
			list.append(item)
	return list


## Prénoms déjà pris dans l'équipage (pour ne pas recruter deux « Léa »).
## Apparences déjà portées dans l'équipage (une recrue en prend une autre).
func crew_looks() -> Array[int]:
	var looks: Array[int] = []
	for member: CrewMember in crew:
		looks.append(member.look)
	return looks


func crew_names() -> Array[String]:
	var names: Array[String] = []
	for member: CrewMember in crew:
		names.append(member.display_name)
	return names


# --- Infection et médicaments -----------------------------------------------------

## Prend un médicament du stock : l'infection baisse. Renvoie false si impossible.
func take_medicine(medicine: LootData) -> bool:
	if not medicine.is_medicine() or storage_amount(medicine.id) <= 0 or infection <= 0.0:
		return false
	TrainRules.pay({medicine.id: 1} as Dictionary[StringName, int], storage)
	infection = maxf(infection - medicine_cure(medicine), 0.0)
	storage_changed.emit()
	infection_changed.emit()
	return true


## Effet d'un médicament pris à bord : le sien, plus le bonus de l'infirmerie agrandie.
func medicine_cure(medicine: LootData) -> float:
	var bonus: float = 0.0
	for wagon: WagonData in train:
		bonus = maxf(bonus, wagon.cure_bonus_at(wagon_level(wagon.id)))
	return medicine.cure + bonus


func has_wagon(id: StringName) -> bool:
	for wagon: WagonData in train:
		if wagon.id == id:
			return true
	return false


# --- Plans, recherche, recettes ----------------------------------------------------

## Plan déjà trouvé ou étudié (on ne le rachète pas).
func knows_plan(plan_id: StringName) -> bool:
	return plan_id != &"" and (plan_id in found_plans or plan_id in researched_plans)


## Une recette, un équipement ou une voiture avec ce plan est-il connu ?
func is_known(plan_id: StringName) -> bool:
	return plan_id == &"" or plan_id in researched_plans


## Postes du train reliés (plan Interphone étudié) : chaque meuble ouvre tous les
## menus. Sinon, chaque poste n'ouvre que le sien (l'établi, l'atelier...).
func stations_linked() -> bool:
	return INTERCOM_PLAN in researched_plans


## Plans qu'on peut encore trouver par hasard à cet arrêt.
func unfound_plans() -> Array[StringName]:
	var list: Array[StringName] = []
	for plan: BlueprintData in BlueprintCatalog.ALL:
		if stop_number >= plan.min_stop and not plan.id in found_plans and not plan.id in researched_plans:
			list.append(plan.id)
	return list


## Ajoute un plan trouvé (gare, marchand...). Renvoie false s'il était déjà connu.
func add_plan(plan_id: StringName) -> bool:
	if plan_id == &"" or plan_id in found_plans or plan_id in researched_plans:
		return false
	found_plans.append(plan_id)
	plans_changed.emit()
	return true


## Étudie un plan trouvé à l'atelier : paie son coût, débloque ce qu'il contient.
func research(plan: BlueprintData) -> bool:
	if not BlueprintCatalog.research_problem(plan, found_plans, researched_plans, storage).is_empty():
		return false
	TrainRules.pay(plan.research_cost, storage)
	found_plans.erase(plan.id)
	researched_plans.append(plan.id)
	storage_changed.emit()
	plans_changed.emit()
	return true


## Pourquoi on ne peut pas préparer cette recette (vide = c'est possible).
func recipe_problem(recipe: RecipeData) -> String:
	if not is_known(recipe.plan):
		return "Plan à étudier."
	if recipe.station == RecipeData.Station.INFIRMARY and not has_wagon(&"infirmary"):
		return "Il faut une infirmerie (à construire dans la cabine)."
	if not TrainRules.missing(recipe.cost, storage).is_empty():
		return "Il manque des matériaux dans le stock."
	var gained: int = 0
	for amount: int in recipe.output.values():
		gained += amount
	for amount: int in recipe.cost.values():
		gained -= amount
	if gained > storage_free():
		return "Pas assez de place dans le stock."
	return ""


func make_recipe(recipe: RecipeData) -> bool:
	if not recipe_problem(recipe).is_empty():
		return false
	TrainRules.pay(recipe.cost, storage)
	for id: StringName in recipe.output:
		storage[id] = storage.get(id, 0) + recipe.output[id]
	storage_changed.emit()
	return true


## Les machines du train (serre, laboratoire) produisent : renvoie ce qui a été produit.
## Ce qu'elles consomment va dans `last_consumed`, leurs pannes dans `machine_notes`.
func run_machines() -> Dictionary[StringName, int]:
	var produced: Dictionary[StringName, int] = {}
	last_consumed.clear()
	machine_notes.clear()
	if train_condition < TRAIN_DAMAGED:
		if not machine_wagons().is_empty():
			machine_notes.append("Train abîmé : machines à l'arrêt")
		return produced
	for wagon: WagonData in train:
		if wagon.production_at(wagon_level(wagon.id)).is_empty():
			continue
		var problem: String = machine_problem(wagon)
		if problem.is_empty():
			var production: Dictionary[StringName, int] = wagon.production_at(wagon_level(wagon.id))
			var gained: int = 0
			for amount: int in production.values():
				gained += amount
			for amount: int in wagon.production_cost.values():
				gained -= amount
			if gained > storage_free():
				problem = "stock plein"
			else:
				TrainRules.pay(wagon.production_cost, storage)
				for id: StringName in wagon.production_cost:
					last_consumed[id] = last_consumed.get(id, 0) + wagon.production_cost[id]
				for id: StringName in production:
					storage[id] = storage.get(id, 0) + production[id]
					produced[id] = produced.get(id, 0) + production[id]
		if not problem.is_empty():
			var note: String = "%s : %s" % [wagon.display_name, problem]
			if not note in machine_notes:
				machine_notes.append(note)
	if not produced.is_empty():
		storage_changed.emit()
	return produced


## Pourquoi cette machine ne tournera pas au prochain trajet (vide : elle tournera).
## Le stock plein ne se sait qu'au moment de produire.
func machine_problem(wagon: WagonData) -> String:
	# Train abîmé : plus de courant pour la serre ni le labo.
	if train_condition < TRAIN_DAMAGED:
		return "train abîmé, à l'arrêt"
	var lacking: Dictionary[StringName, int] = TrainRules.missing(wagon.production_cost, storage)
	if not lacking.is_empty():
		return "il manque " + MenuKit.describe_amounts(lacking)
	return ""


## Combien de trajets la machine peut encore faire avec le stock (-1 : elle ne consomme rien).
func machine_runs_left(wagon: WagonData) -> int:
	if wagon.production_cost.is_empty():
		return -1
	var runs: int = 1 << 30
	for id: StringName in wagon.production_cost:
		runs = mini(runs, storage_amount(id) / maxi(wagon.production_cost[id], 1))
	return runs


## Les voitures qui produisent (une par type), dans l'ordre du train.
func machine_wagons() -> Array[WagonData]:
	var machines: Array[WagonData] = []
	for wagon: WagonData in train:
		if not wagon in machines and not wagon.production_at(wagon_level(wagon.id)).is_empty():
			machines.append(wagon)
	return machines


func _log_production(stop: int) -> void:
	if machine_wagons().is_empty():
		return
	production_log.push_front({"stop": stop, "produced": last_production.duplicate(),
		"consumed": last_consumed.duplicate(), "note": " · ".join(machine_notes)})
	if production_log.size() > PRODUCTION_LOG_SIZE:
		production_log.resize(PRODUCTION_LOG_SIZE)


# --- État du train -----------------------------------------------------------------

enum Condition { GOOD, DAMAGED, CRITICAL }


func condition() -> Condition:
	if train_condition < TRAIN_CRITICAL:
		return Condition.CRITICAL
	return Condition.DAMAGED if train_condition < TRAIN_DAMAGED else Condition.GOOD


## « 84 % · bon », « 40 % · abîmé : les machines sont à l'arrêt »...
func describe_condition() -> String:
	var percent: int = roundi(train_condition * 100.0)
	match condition():
		Condition.CRITICAL:
			return "%d %% · critique : machines à l'arrêt, arrêts écourtés" % percent
		Condition.DAMAGED:
			return "%d %% · abîmé : machines à l'arrêt" % percent
	return "%d %% · bon état" % percent


## Coups de la horde. Renvoie l'état restant.
func damage_train(amount: float) -> float:
	if amount <= 0.0 or train_condition <= 0.0:
		return train_condition
	_horde_damage += minf(amount, train_condition)
	train_condition = maxf(train_condition - amount, 0.0)
	condition_changed.emit()
	return train_condition


## Part de la durée normale d'un arrêt : écourté quand le train est critique.
func stop_time_factor() -> float:
	return CRITICAL_STOP_TIME if condition() == Condition.CRITICAL else 1.0


func can_repair_train() -> bool:
	return train_condition < 1.0 and TrainRules.missing(REPAIR_COST, storage).is_empty()


## Réparation à la cabine : +REPAIR_STEP pour REPAIR_COST. Renvoie false si impossible.
func repair_train() -> bool:
	if not can_repair_train():
		return false
	TrainRules.pay(REPAIR_COST, storage)
	train_condition = minf(train_condition + REPAIR_STEP, 1.0)
	storage_changed.emit()
	condition_changed.emit()
	return true


## Réparation complète au dépôt d'une gare refuge.
func repair_train_at_depot() -> bool:
	if train_condition >= 1.0 or not TrainRules.missing(DEPOT_REPAIR_COST, storage).is_empty():
		return false
	TrainRules.pay(DEPOT_REPAIR_COST, storage)
	train_condition = 1.0
	storage_changed.emit()
	condition_changed.emit()
	return true


## L'équipage pendant le trajet (CrewLife) : travail, repos, maladie, pertes, demandes.
## Renvoie true si un éclaireur a guetté la voie.
func _crew_trajet(to_refuge: bool) -> bool:
	if crew.is_empty():
		_horde_damage = 0.0
		return false
	var context := CrewLife.Context.new()
	context.dorm_level = wagon_level(&"dormitory")
	context.horde_damage = _horde_damage
	context.to_refuge = to_refuge
	context.rng = RandomNumberGenerator.new()
	context.rng.seed = _rng.seed + stop_number * 101
	_horde_damage = 0.0
	var report: CrewLife.Report = CrewLife.run_trajet(crew, context)
	# Mort à bord : on récupère ce qu'il portait. Passé à la ruche ou parti : c'est perdu.
	for member: CrewMember in report.dead:
		_return_gear(member)
	var before: float = train_condition
	train_condition = clampf(train_condition + report.repair - report.train_damage, 0.0, 1.0)
	last_repair = maxf(train_condition - before, 0.0) if report.train_damage == 0.0 else 0.0
	last_crew_events = report.events
	crew_changed.emit()
	if train_condition != before:
		condition_changed.emit()
	return report.scouted


# --- Missions d'équipage (Capitaine) ----------------------------------------------

## Durée d'un arrêt joué par un équipier seul (minutes de jeu).
const MISSION_MINUTES: int = 90


## Envoie un équipier seul à l'arrêt choisi (current_zone) : l'arrêt est simulé, son
## butin rangé dans le stock. Ensuite, on prépare le trajet suivant comme après un arrêt.
func run_mission(member: CrewMember) -> MissionSim.Result:
	var rng := RandomNumberGenerator.new()
	rng.seed = current_seed + 43
	var night: bool = DayClock.is_night(clock_minutes)
	var horde: bool = roll_surprise(current_zone.biome, stop_number, current_seed, night) != null
	var result: MissionSim.Result = MissionSim.run(member, current_zone, stop_number, rng, horde)
	var free: int = storage_free()
	var left: int = 0
	for id: StringName in result.loot:
		var kept: int = mini(result.loot[id], free)
		if kept > 0:
			storage[id] = storage.get(id, 0) + kept
			free -= kept
		left += result.loot[id] - kept
	if left > 0:
		result.lines.append("Stock plein : %d objet(s) laissé(s) sur place." % left)
	if result.died:
		crew.erase(member)
		for other: CrewMember in crew:
			other.trust = clampi(other.trust + CrewLife.TRUST_LOSS, 0, 100)
	if horde:
		damage_train(MissionSim.HORDE_TRAIN_DAMAGE)
	clock_minutes += MISSION_MINUTES
	last_mission_lines = result.lines
	storage_changed.emit()
	crew_changed.emit()
	return result


# --- Soins et ordres à l'équipage ---------------------------------------------------

func can_bandage(member: CrewMember) -> bool:
	return member.health < 100 and TrainRules.missing(BANDAGE_COST, storage).is_empty()


## Panser un équipier : 1 tissu, +30 PV, un peu de confiance.
func bandage(member: CrewMember) -> bool:
	if not can_bandage(member):
		return false
	TrainRules.pay(BANDAGE_COST, storage)
	member.health = mini(member.health + BANDAGE_HEAL, 100)
	member.trust = mini(member.trust + BANDAGE_TRUST, 100)
	storage_changed.emit()
	crew_changed.emit()
	return true


## Le médicament qu'on donnerait (le plus faible disponible), null s'il n'y en a pas.
func medicine_for_crew() -> LootData:
	for loot: LootData in LOOT_TYPES:
		if loot.is_medicine() and storage_amount(loot.id) > 0:
			return loot
	return null


## Donner un médicament (par défaut le plus faible du stock) : l'infection baisse et on
## sait enfin où il en est.
func medicate(member: CrewMember, medicine: LootData = null) -> bool:
	if medicine == null:
		medicine = medicine_for_crew()
	if medicine == null or not medicine.is_medicine() or storage_amount(medicine.id) <= 0 \
			or (member.infection_known and member.infection == 0):
		return false
	storage[medicine.id] -= 1
	member.infection = maxi(member.infection - roundi(medicine.cure * 100.0), 0)
	member.infection_known = true
	member.infected = member.infection > 0
	member.trust = mini(member.trust + MEDICINE_TRUST, 100)
	storage_changed.emit()
	crew_changed.emit()
	return true


func toggle_rest(member: CrewMember) -> void:
	member.resting = not member.resting
	crew_changed.emit()


func quarantined_count() -> int:
	return crew.filter(func(m: CrewMember) -> bool: return m.quarantined).size()


func can_quarantine(member: CrewMember) -> bool:
	return member.quarantined or (has_wagon(&"infirmary") and quarantined_count() < QUARANTINE_BEDS)


## Isoler à l'infirmerie (ou l'en sortir) : il ne contamine plus personne.
func toggle_quarantine(member: CrewMember) -> bool:
	if not can_quarantine(member):
		return false
	member.quarantined = not member.quarantined
	crew_changed.emit()
	return true


## Le faire descendre du train (au prochain arrêt). Il rend son équipement.
func dismiss(member: CrewMember) -> void:
	crew.erase(member)
	if _return_gear(member):
		equipment_changed.emit()
	crew_changed.emit()


# --- Équipement de l'équipage ---------------------------------------------------------

## Le casier : les équipements possédés que le joueur ne porte pas. Un objet peut être
## en plusieurs exemplaires (repris à une recrue) : on n'en retire qu'un par objet porté.
func spare_items() -> Array[ItemData]:
	var spare: Array[ItemData] = owned_items.duplicate()
	for item: ItemData in loadout.equipped.values():
		var index: int = spare.find(item)
		if index >= 0:
			spare.remove_at(index)
	return spare


## Donne un équipement du casier à un équipier : ce qu'il portait à cet emplacement
## revient au casier.
func equip_member(member: CrewMember, item: ItemData) -> bool:
	if not member in crew or not item in spare_items():
		return false
	owned_items.remove_at(owned_items.find(item))
	var previous: ItemData = member.loadout.get_item(item.slot)
	if previous:
		owned_items.append(previous)
	member.loadout.equip(item)
	equipment_changed.emit()
	crew_changed.emit()
	return true


## Reprend ce qu'un équipier porte à cet emplacement : ça revient au casier.
func unequip_member(member: CrewMember, slot: ItemData.Slot) -> bool:
	var item: ItemData = member.loadout.get_item(slot)
	if item == null:
		return false
	member.loadout.unequip(slot)
	owned_items.append(item)
	equipment_changed.emit()
	crew_changed.emit()
	return true


## Ce que portait un équipier revient au casier. Renvoie true s'il portait quelque chose.
func _return_gear(member: CrewMember) -> bool:
	var items: Array[ItemData] = []
	items.assign(member.loadout.equipped.values())
	owned_items.append_array(items)
	member.loadout = Loadout.new()
	return not items.is_empty()


func can_fulfil_request(member: CrewMember) -> bool:
	return member.request_kind == &"deliver" and TrainRules.missing(CrewRequests.cost(member), storage).is_empty()


## Remplir une demande « donner » avec le stock. Renvoie false si impossible.
func fulfil_request(member: CrewMember) -> bool:
	if not can_fulfil_request(member):
		return false
	TrainRules.pay(CrewRequests.cost(member), storage)
	CrewRequests.complete(member)
	storage_changed.emit()
	crew_changed.emit()
	return true


# --- Carrière ----------------------------------------------------------------------

func grade_index() -> int:
	return Career.grade_index_for(merit)


## Le joueur a-t-il le grade pour décider ça (&"route", &"crew", &"build"...) ?
## Sinon, c'est le capitaine qui décide (voir CaptainDecisions).
func can(permission: StringName) -> bool:
	return Career.allows(grade_index(), permission)


## « Le capitaine décide (Caporal requis) ».
func locked_text(permission: StringName) -> String:
	return "Le capitaine décide (%s requis)" % Career.required_grade(permission)


func grade() -> GradeData:
	return Career.GRADES[grade_index()]


## Ajoute du mérite. Renvoie les grades obtenus (leur talent est à choisir).
func add_merit(amount: int) -> Array[GradeData]:
	var gained: Array[GradeData] = []
	if amount <= 0:
		return gained
	var before: int = grade_index()
	merit += amount
	for i: int in range(before + 1, grade_index() + 1):
		gained.append(Career.GRADES[i])
		pending_promotions.append(Career.GRADES[i])
	career_changed.emit()
	return gained


## Choisit le talent de la plus ancienne promotion en attente.
func choose_perk(perk: PerkData) -> bool:
	if pending_promotions.is_empty() or not perk in pending_promotions[0].perks:
		return false
	perks.append(perk)
	pending_promotions.pop_front()
	career_changed.emit()
	return true


## Somme d'un bonus de talent (nom de propriété de PerkData : &"max_health", &"armor"...).
func perk_bonus(stat: StringName) -> float:
	return Career.bonus(perks, stat)


## PV max : base + talents − palier d'infection.
## Armure totale : équipement porté + talents.
func armor() -> int:
	return loadout.armor() + int(perk_bonus(&"armor"))


## Protection contre l'exposition : équipement porté + talents (plafonnée).
func protection() -> float:
	return minf(loadout.protection() + perk_bonus(&"protection"), Loadout.MAX_PROTECTION)


func max_health() -> int:
	return maxi(BASE_HEALTH + int(perk_bonus(&"max_health")) - Infection.health_malus(infection), 1)


## Cases du sac : celles du sac porté, plus les talents (piles de BagSlots.STACK_SIZE).
func bag_capacity() -> int:
	return loadout.capacity() + int(perk_bonus(&"capacity"))


# --- Train ------------------------------------------------------------------------

## Voitures que la locomotive peut tirer (cabine comprise).
func max_cars() -> int:
	return TrainRules.max_cars(locomotive_level)


func beds() -> int:
	return TrainRules.beds(train, wagon_levels)


## Couchettes libres : combien de recrues le train peut encore accueillir.
func free_beds() -> int:
	return maxi(beds() - crew.size(), 0)


func storage_capacity() -> int:
	return TrainRules.storage_capacity(train, wagon_levels)


func wagon_level(id: StringName) -> int:
	return wagon_levels.get(id, 1)


## Combien de voitures de ce type dans le train.
func wagon_count(id: StringName) -> int:
	var count: int = 0
	for wagon: WagonData in train:
		if wagon.id == id:
			count += 1
	return count


## Pourquoi on ne peut pas agrandir ce type de voiture (Problem.NONE = c'est possible).
func upgrade_wagon_problem(wagon: WagonData) -> TrainRules.Problem:
	var next: WagonUpgrade = wagon.upgrade_to(wagon_level(wagon.id) + 1)
	return TrainRules.upgrade_wagon_problem(wagon, wagon_level(wagon.id), wagon_count(wagon.id), storage,
		next == null or is_known(next.plan))


## Agrandit toutes les voitures d'un type (niveau suivant), avec le stock.
func upgrade_wagon(wagon: WagonData) -> bool:
	if wagon_count(wagon.id) == 0 or upgrade_wagon_problem(wagon) != TrainRules.Problem.NONE:
		return false
	var level: int = wagon_level(wagon.id) + 1
	TrainRules.pay(TrainRules.upgrade_cost(wagon, level, wagon_count(wagon.id)), storage)
	wagon_levels[wagon.id] = level
	storage_changed.emit()
	train_changed.emit()
	return true


func storage_free() -> int:
	return maxi(storage_capacity() - storage_total(), 0)


## Construit une voiture avec le stock. Elle s'attelle en queue du train.
func build_wagon(wagon: WagonData) -> bool:
	if TrainRules.build_problem(wagon, train, locomotive_level, storage, is_known(wagon.plan)) != TrainRules.Problem.NONE:
		return false
	TrainRules.pay(wagon.cost, storage)
	train.insert(0, wagon)
	storage_changed.emit()
	train_changed.emit()
	return true


## Prend une offre de gare refuge (échange ou recrue), payée avec le stock.
## `done` : offre déjà prise pendant ce passage. Renvoie false si c'est impossible.
func use_refuge_offer(offer: RefugeOffer, rng: RandomNumberGenerator, done: bool = false) -> bool:
	if RefugeRules.problem(offer, storage, storage_free(), free_beds(), done or knows_plan(offer.reward_plan),
			can(&"recruit")) != RefugeRules.Problem.NONE:
		return false
	var recruit: CrewMember = RefugeRules.apply(offer, storage, rng, crew_names())
	add_plan(offer.reward_plan)
	storage_changed.emit()
	if recruit:
		crew.append(recruit)
		crew_changed.emit()
	return true


## L'étal du marchand de la gare refuge, pour ce passage (toujours le même pour une
## même gare au même arrêt).
func market_stall(refuge: RefugeData, rng_seed: int) -> Barter.Stall:
	return Barter.stall(refuge, rng_seed ^ hash(refuge.id if refuge else &""), owned_items, LOOT_TYPES,
		unfound_plans(), Barter.max_tier(stop_number))


func barter_problem(refuge: RefugeData, deal: Barter.Deal, stall: Barter.Stall) -> Barter.Problem:
	return Barter.problem(refuge, deal, stall, storage, storage_free(), owned_items, found_plans + researched_plans)


## Troc avec le marchand : ce que tu donnes sort du stock, ce que tu prends y entre ;
## équipements et plans achetés sont à toi. Renvoie false si l'échange ne passe pas.
func barter(refuge: RefugeData, deal: Barter.Deal, stall: Barter.Stall) -> bool:
	if barter_problem(refuge, deal, stall) != Barter.Problem.NONE:
		return false
	var plans: Array[StringName] = deal.plans.duplicate()
	var bought_items: bool = not deal.items.is_empty()
	Barter.apply(refuge, deal, stall, storage, owned_items)
	count(&"trades")
	for plan_id: StringName in plans:
		add_plan(plan_id)
	storage_changed.emit()
	if bought_items:
		equipment_changed.emit()
	return true


## Renforce la locomotive : elle tire une voiture de plus. Se fait au dépôt d'une
## gare refuge (c'est l'interface de la gare qui le propose).
func upgrade_locomotive() -> bool:
	if TrainRules.upgrade_problem(locomotive_level, storage) != TrainRules.Problem.NONE:
		return false
	TrainRules.pay(TrainRules.next_level(locomotive_level).cost, storage)
	locomotive_level += 1
	storage_changed.emit()
	train_changed.emit()
	return true


func storage_amount(id: StringName) -> int:
	return storage.get(id, 0)


func storage_total() -> int:
	var total: int = 0
	for amount: int in storage.values():
		total += amount
	return total


# --- Sauvegarde -------------------------------------------------------------------

## Toute la partie en dictionnaire simple (JSON). Les données de jeu (.tres) sont
## enregistrées par leur id.
func to_save() -> Dictionary:
	var crew_data: Array[Dictionary] = []
	for member: CrewMember in crew:
		crew_data.append(member.to_dict())
	var equipped: Array[String] = []
	for item: ItemData in loadout.equipped.values():
		equipped.append(String(item.id))
	return {
		"version": SAVE_VERSION,
		"label": "Jour %d · Arrêt n°%d : %s" % [DayClock.day(clock_minutes), stop_number,
			region().display_name if has_route_choice() else stop_name()],
		"stop_number": stop_number,
		"zone": String(current_zone.id) if current_zone else "",
		"refuge": String(current_refuge.id) if current_refuge else "",
		# Entiers 64 bits en texte : le JSON les arrondirait.
		"seed": str(current_seed),
		"rng_seed": str(_rng.seed),
		"rng_state": str(_rng.state),
		"storage": storage,
		"crew": crew_data,
		"companion": crew.find(companion) if companion else -1,
		"items": owned_items.map(func(item: ItemData) -> String: return String(item.id)),
		"equipped": equipped,
		"train": train.map(func(wagon: WagonData) -> String: return String(wagon.id)),
		"locomotive_level": locomotive_level,
		"wagon_levels": wagon_levels,
		"merit": merit,
		"perks": perks.map(func(perk: PerkData) -> String: return String(perk.id)),
		"pending_promotions": pending_promotions.map(func(g: GradeData) -> String: return String(g.id)),
		"infection": infection,
		"train_condition": train_condition,
		"energy": energy,
		"incident": String(incident),
		"incident_need": incident_need,
		"incident_rest": incident_rest,
		"clock": clock_minutes,
		"found_plans": found_plans.map(func(id: StringName) -> String: return String(id)),
		"researched_plans": researched_plans.map(func(id: StringName) -> String: return String(id)),
		"production_log": production_log,
		"order": String(current_order.data.id) if current_order else "",
		"order_amount": current_order.amount if current_order else 0,
		"route": route_options.map(func(option: StopOption) -> Dictionary: return {
			"zone": String(option.zone.id),
			"seed": str(option.seed),
			"order": String(option.order.data.id) if option.order else "",
			"order_amount": option.order.amount if option.order else 0,
			"event": String(option.event.id) if option.event else "",
			"scouted": option.scouted,
			"horde_spotted": option.horde_spotted,
		}),
		"route_by_captain": route_by_captain,
		"event": String(current_event.id) if current_event else "",
		"stats": stats,
	}


## Met une ancienne sauvegarde au format actuel, étape par étape. Renvoie un dictionnaire
## vide si c'est impossible (sauvegarde d'une version plus récente du jeu, ou illisible).
static func migrate_save(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("version", 0))
	if version < 1 or version > SAVE_VERSION:
		return {}
	var migrated: Dictionary = data.duplicate(true)
	while version < SAVE_VERSION:
		match version:
			1:
				migrated["stats"] = {} # rc6 : la partie n'avait pas encore de statistiques
		version += 1
		migrated["version"] = version
	return migrated


## Recharge une partie. Renvoie false (et ne change rien) si la sauvegarde est illisible.
func load_save(saved: Dictionary) -> bool:
	var data: Dictionary = migrate_save(saved)
	if data.is_empty() or not data.has("stop_number"):
		return false
	var zone: ZoneProfile = _find_by_id(ZONES, data.get("zone", ""))
	var refuge: RefugeData = _find_by_id(REFUGES + [TERMINUS], data.get("refuge", ""))
	if zone == null and refuge == null:
		return false
	stop_number = int(data["stop_number"])
	current_zone = zone
	current_refuge = refuge
	current_seed = str(data.get("seed", "0")).to_int()
	_rng.seed = str(data.get("rng_seed", "0")).to_int()
	_rng.state = str(data.get("rng_state", "0")).to_int()
	storage.clear()
	var saved_storage: Dictionary = data.get("storage", {})
	for id: String in saved_storage:
		storage[StringName(id)] = int(saved_storage[id])
	crew.clear()
	for entry: Dictionary in data.get("crew", []):
		crew.append(CrewMember.from_dict(entry))
	var companion_index: int = int(data.get("companion", -1))
	companion = crew[companion_index] if companion_index >= 0 and companion_index < crew.size() else null
	owned_items.clear()
	for id: String in data.get("items", []):
		var item: ItemData = ItemCatalog.get_item(StringName(id))
		if item:
			owned_items.append(item)
	loadout = Loadout.new()
	for id: String in data.get("equipped", []):
		var item: ItemData = ItemCatalog.get_item(StringName(id))
		if item:
			loadout.equip(item)
	train.clear()
	for id: String in data.get("train", []):
		var wagon: WagonData = _find_by_id(WAGON_TYPES, id)
		if wagon:
			train.append(wagon)
	if train.is_empty():
		train = START_TRAIN.duplicate()
	locomotive_level = clampi(int(data.get("locomotive_level", 1)), 1, TrainRules.max_level())
	wagon_levels.clear()
	var saved_levels: Dictionary = data.get("wagon_levels", {})
	for id: String in saved_levels:
		var wagon: WagonData = _find_by_id(WAGON_TYPES, id)
		if wagon:
			wagon_levels[StringName(id)] = clampi(int(saved_levels[id]), 1, wagon.max_level())
	merit = int(data.get("merit", 0))
	perks.clear()
	for id: String in data.get("perks", []):
		var perk: PerkData = Career.find_perk(StringName(id))
		if perk:
			perks.append(perk)
	pending_promotions.clear()
	for id: String in data.get("pending_promotions", []):
		var promotion: GradeData = _find_by_id(Career.GRADES, id)
		if promotion:
			pending_promotions.append(promotion)
	infection = clampf(float(data.get("infection", 0.0)), 0.0, 1.0)
	train_condition = clampf(float(data.get("train_condition", 1.0)), 0.0, 1.0)
	energy = clampi(int(data.get("energy", EngineRules.START_ENERGY)), 0, energy_capacity())
	incident = StringName(str(data.get("incident", "")))
	if incident != EngineRules.DRY and incident != EngineRules.BREAKDOWN:
		incident = &""
	incident_need = maxi(int(data.get("incident_need", 0)), 0)
	incident_rest = maxi(int(data.get("incident_rest", 0)), 0)
	clock_minutes = maxi(int(data.get("clock", DayClock.START_MINUTES)), 0)
	found_plans.clear()
	for id: String in data.get("found_plans", []):
		found_plans.append(StringName(id))
	researched_plans.clear()
	for id: String in data.get("researched_plans", []):
		researched_plans.append(StringName(id))
	production_log.clear()
	for entry: Variant in data.get("production_log", []):
		if entry is Dictionary:
			production_log.append({"stop": int(entry.get("stop", 0)), "produced": _amounts(entry.get("produced", {})),
				"consumed": _amounts(entry.get("consumed", {})), "note": str(entry.get("note", ""))})
	var order_data: OrderData = CaptainOrders.find(StringName(data.get("order", "")))
	current_order = CaptainOrders.Order.new(order_data, int(data.get("order_amount", 0))) if order_data else null
	# Voies de l'aiguillage (anciennes sauvegardes : la seule voie est l'arrêt enregistré).
	route_options.clear()
	for entry: Dictionary in data.get("route", []):
		var option_zone: ZoneProfile = _find_by_id(ZONES, entry.get("zone", ""))
		if option_zone == null:
			continue
		var option_order_data: OrderData = CaptainOrders.find(StringName(entry.get("order", "")))
		var option := StopOption.new(option_zone, str(entry.get("seed", "0")).to_int(),
			CaptainOrders.Order.new(option_order_data, int(entry.get("order_amount", 0))) if option_order_data else null,
			_find_by_id(EVENTS, entry.get("event", "")))
		option.scouted = bool(entry.get("scouted", false))
		option.horde_spotted = bool(entry.get("horde_spotted", false))
		route_options.append(option)
	current_event = _find_by_id(EVENTS, data.get("event", ""))
	route_by_captain = bool(data.get("route_by_captain", false))
	stats.clear()
	var saved_stats: Dictionary = data.get("stats", {})
	for id: String in saved_stats:
		stats[StringName(id)] = maxi(int(saved_stats[id]), 0)
	if route_options.is_empty() and current_zone and current_refuge == null:
		route_options.append(StopOption.new(current_zone, current_seed, current_order, current_event))
	storage_changed.emit()
	crew_changed.emit()
	equipment_changed.emit()
	train_changed.emit()
	career_changed.emit()
	infection_changed.emit()
	plans_changed.emit()
	energy_changed.emit()
	return true


## Quantités relues d'une sauvegarde (clés texte, nombres flottants du JSON).
static func _amounts(raw: Variant) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	if raw is Dictionary:
		for id: Variant in raw:
			amounts[StringName(str(id))] = int(raw[id])
	return amounts


static func _find_by_id(list: Array, id: String) -> Resource:
	for entry: Resource in list:
		if String(entry.get(&"id")) == id:
			return entry
	return null


## Tirage pondéré de `count` types d'arrêt différents dans une région, en évitant si
## possible de reprendre celui qu'on vient de faire.
func _pick_zones(biome: BiomeData, previous: ZoneProfile, count: int) -> Array[ZoneProfile]:
	var candidates: Array[ZoneProfile] = []
	for zone: ZoneProfile in ZONES:
		if zone.biome == biome and zone != previous:
			candidates.append(zone)
	if candidates.size() < count:
		for zone: ZoneProfile in ZONES:
			if zone.biome == biome and not zone in candidates:
				candidates.append(zone)
	var picked: Array[ZoneProfile] = []
	while picked.size() < count and not candidates.is_empty():
		var total: float = 0.0
		for zone: ZoneProfile in candidates:
			total += zone.weight
		var roll: float = _rng.randf() * total
		var chosen: ZoneProfile = candidates.back()
		for zone: ZoneProfile in candidates:
			roll -= zone.weight
			if roll <= 0.0:
				chosen = zone
				break
		picked.append(chosen)
		candidates.erase(chosen)
	return picked
