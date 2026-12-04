class_name EventData
extends Resource
## Un événement d'arrêt. Il est tiré pour chaque voie de l'aiguillage, annoncé sur sa carte
## (ou gardé en surprise), puis joué dans la zone. Trois sortes, selon ses champs :
## - danger qui expose à découvert (exposure_rate > 0) : pluie infectée, brume de spores ;
## - attaque du train (horde_mix rempli, surprise) : horde d'infectés, raid de pillards ;
## - aubaine (extra_caches) : convoi abandonné, des caisses en plus.
## Un événement = un fichier .tres dans data/events/, listé dans GameState.EVENTS.

@export var id: StringName
@export var display_name: String
## Annoncé sur la carte de l'aiguillage (pluie). false : surprise à l'arrivée (horde).
@export var announced: bool = true
## Sur la carte de l'aiguillage et au trajet (« Pluie infectée annoncée »).
@export var forecast_text: String
@export_multiline var description: String
## Chance d'arriver selon le biome (id de BiomeData -> 0 à 1). Absent = jamais.
@export var chances: Dictionary[StringName, float] = {}
## Premier arrêt où il peut arriver.
@export var min_stop: int = 3

@export_group("Déroulé")
## Début, en part de la durée de l'arrêt (min, max).
@export var start_window: Vector2 = Vector2(0.2, 0.45)
## Alerte avant le début, en secondes.
@export var warning_time: float = 8.0
## Durée, en secondes (min, max).
@export var duration: Vector2 = Vector2(30.0, 45.0)

@export_group("Effets")
## Exposition par seconde à découvert (réduite par la protection). 0 : pas un danger météo.
@export var exposure_rate: float = 0.0
## Plantes infectées qui poussent pendant l'événement (min, max).
@export var sprouts: Vector2i = Vector2i(3, 5)
## Infectés qui sortent au début (min, max).
@export var extra_infected: Vector2i = Vector2i(1, 2)
## Caisses à fouiller en plus dans la zone (min, max), dès l'arrivée.
@export var extra_caches: Vector2i = Vector2i.ZERO

@export_group("Textes du danger")
## Ambiance à l'écran pendant le danger (Weather) : &"infected_rain", &"spore_mist".
@export var weather: StringName = &"infected_rain"
## Tonnerre au début, bruit de pluie pendant.
@export var stormy: bool = true
## Mot du HUD : « Pluie dans 8 s », puis « Pluie 0:35 · à découvert ! ».
@export var hud_label: String = "Pluie"
@export var warning_toast: String = "Le ciel se couvre : une pluie infectée arrive ! Trouve un abri."
@export var end_toast: String = "La pluie cesse. Des plantes infectées ont poussé."
## Aubaine : message à l'arrivée.
@export var arrival_toast: String = ""

@export_group("Horde")
## Délai entre l'arrivée et la horde, en secondes (min, max).
@export var horde_delay: Vector2 = Vector2(6.0, 12.0)
## Taille de la horde (min, max), plus 1 tous les `horde_growth` arrêts.
@export var horde_size: Vector2i = Vector2i(5, 7)
@export var horde_growth: int = 5
@export var horde_max: int = 12
## Composition : id d'EnemyData -> poids (un ennemi pas encore apparu à cet arrêt est écarté).
## Vide : pas une attaque du train.
@export var horde_mix: Dictionary[StringName, float] = {}
## Message et son à l'arrivée de l'attaque.
@export var horde_toast: String = "Une horde ! Elle fonce sur le train : défends-le !"
@export var horde_sound: StringName = &"horde"
## État du train perdu à chaque coup, par point de dégât de l'ennemi.
@export var train_damage_per_hit: float = 0.02


func is_hazard() -> bool:
	return exposure_rate > 0.0


func is_attack() -> bool:
	return not horde_mix.is_empty()


## Chance d'arriver à cet arrêt, dans ce biome.
func chance_for(biome: BiomeData, stop_number: int) -> float:
	if biome == null or stop_number < min_stop:
		return 0.0
	return chances.get(biome.id, 0.0)
