extends Node2D
## Le terminus : la partie est gagnée. Le train est arrivé en gare de Port-Clair ; un bilan
## du voyage (jours, arrêts, ennemis abattus, ressources, équipage…), le record, puis une
## nouvelle partie ou l'écran titre. La partie finie n'est plus à reprendre : ses
## sauvegardes sont effacées (les records restent, voir Records).

const TITLE_SCENE: String = "res://levels/title/title.tscn"
const TILE_SIZE: int = 16
## La gare au fond, le train à quai devant elle.
const STATION_AT: Vector2 = Vector2(300, 122)
const RAILS_ROW: int = 8
const GRAND_STATION: Texture2D = preload("res://assets/sprites/props/grand_station.png")
const LAMP_POST: Texture2D = preload("res://assets/sprites/props/lamp_post.png")
const ICON_TIMER: Texture2D = preload("res://assets/ui/icons/timer.png")
const ICON_ORDER: Texture2D = preload("res://assets/ui/icons/order.png")
const ICON_KILLS: Texture2D = preload("res://assets/ui/icons/items/weapon_pipe.png")
const ICON_CRATE: Texture2D = preload("res://assets/ui/icons/crate.png")
const ICON_BED: Texture2D = preload("res://assets/ui/icons/bed.png")
const ICON_HAMMER: Texture2D = preload("res://assets/ui/icons/hammer.png")
const ICON_BALANCE: Texture2D = preload("res://assets/ui/icons/balance.png")
const ICON_STATION: Texture2D = preload("res://assets/ui/icons/station.png")

@onready var _ground: TileMapLayer = $Ground
@onready var _train: Train = $Train
@onready var _panel_box: VBoxContainer = %Box

## Le voyage le plus court ? (pour les tests)
var new_record: bool = false


func _ready() -> void:
	Audio.play_music(&"title")
	Audio.play(&"promotion")
	var days: int = DayClock.day(GameState.clock_minutes)
	new_record = Records.note_victory(days, GameState.stop_number)
	SaveStore.erase(SaveStore.RESUME)
	SaveStore.erase(SaveStore.CHECKPOINT)
	_paint_ground()
	_build_station()
	_train.set_wagon_count(GameState.train.size() - 1)
	_train.position = Vector2(60, (RAILS_ROW + 0.5) * TILE_SIZE)
	_fill_panel(days)


## Rangée de rails, quai pavé devant, gare derrière (même sol que les gares refuges).
func _paint_ground() -> void:
	# Large : l'écran 20:9 montre plus de côtés que le 16:9.
	for y: int in 18:
		for x: int in range(-6, 37):
			var tile: int = Refuge.Ground.COBBLE
			if y == RAILS_ROW:
				tile = Refuge.Ground.RAILS
			elif y == RAILS_ROW + 1:
				tile = Refuge.Ground.EDGE
			elif y > RAILS_ROW + 3:
				tile = Refuge.Ground.FLOWERS if (x * 7 + y * 3) % 11 == 0 else Refuge.Ground.LAWN_A
			_ground.set_cell(Vector2i(x, y), 0, Vector2i(tile, 0))


func _build_station() -> void:
	var station := Sprite2D.new()
	station.texture = GRAND_STATION
	station.centered = false
	station.offset = -Refuge.PIVOTS[GRAND_STATION]
	station.position = STATION_AT
	add_child(station)
	move_child(station, _ground.get_index() + 1)
	for x: float in [40.0, 200.0, 440.0]:
		var lamp := Sprite2D.new()
		lamp.texture = LAMP_POST
		lamp.centered = false
		lamp.offset = -Refuge.PIVOTS[LAMP_POST]
		lamp.position = Vector2(x, (RAILS_ROW + 3.2) * TILE_SIZE)
		add_child(lamp)


## Le bilan du voyage : une pastille par chiffre, le record, les deux boutons.
func _fill_panel(days: int) -> void:
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override(&"separation", 6)
	title_row.add_child(MenuKit.icon(ICON_STATION, 16.0))
	var title := MenuKit.label("Terminus !", MenuKit.GOLD)
	title.add_theme_font_size_override(&"font_size", 16)
	title_row.add_child(title)
	_panel_box.add_child(title_row)
	var subtitle := MenuKit.label("Le train entre en gare de Port-Clair, au bout de la ligne. Vous êtes sauvés.")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_box.add_child(subtitle)
	var grade := MenuKit.label("Grade atteint : %s" % GameState.grade().display_name, MenuKit.MUTED)
	grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_box.add_child(grade)
	var facts := HFlowContainer.new()
	facts.name = "Facts"
	facts.alignment = FlowContainer.ALIGNMENT_CENTER
	facts.add_theme_constant_override(&"h_separation", 8)
	for fact: Array in facts_list(days):
		facts.add_child(MenuKit.chip(fact[0], fact[1], Color.WHITE, fact[2]))
	_panel_box.add_child(facts)
	var record := MenuKit.label("Nouveau record : le voyage le plus court !" if new_record else Records.summary(),
		MenuKit.GOOD if new_record else MenuKit.MUTED)
	record.name = "Record"
	record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_box.add_child(record)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 8)
	var again := MenuKit.action("Nouvelle partie", func() -> void: Campaign.start_new(get_tree()))
	again.name = "NewGame"
	buttons.add_child(again)
	var title_button := MenuKit.action("Écran titre", func() -> void: get_tree().change_scene_to_file(TITLE_SCENE))
	title_button.name = "Title"
	buttons.add_child(title_button)
	_panel_box.add_child(buttons)
	MenuKit.focus_later(again)


## [icône, texte, infobulle] : les chiffres du voyage.
static func facts_list(days: int) -> Array[Array]:
	var stats: Dictionary[StringName, int] = GameState.stats
	return [
		[ICON_TIMER, "%d jours" % days, "Durée du voyage"],
		[ICON_ORDER, "%d arrêts" % stats.get(&"searched", 0), "Arrêts fouillés"],
		[ICON_KILLS, "%d abattus" % stats.get(&"kills", 0), "Infectés et pillards abattus"],
		[ICON_CRATE, "%d ressources" % stats.get(&"harvested", 0), "Ressources rapportées au train"],
		[ICON_BED, ("%d à bord" % GameState.crew.size()) if not GameState.crew.is_empty() else "arrivé seul",
			"Équipiers arrivés à bon port"],
		[ICON_HAMMER, "%d fabriqués" % stats.get(&"crafted", 0), "Équipements fabriqués"],
		[ICON_BALANCE, "%d trocs" % stats.get(&"trades", 0), "Échanges avec les marchands des gares"],
	]
