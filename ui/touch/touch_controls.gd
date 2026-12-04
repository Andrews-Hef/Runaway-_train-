extends CanvasLayer
## Couche des contrôles tactiles (joystick + boutons).
##
## Visible seulement quand le dernier périphérique utilisé est le tactile
## (voir l'autoload InputMode) : toucher l'écran les affiche, utiliser
## un clavier ou une manette les masque.

const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

@onready var _root: Control = $Root


func _ready() -> void:
	# Toujours actif, même jeu en pause : quand un menu met le jeu en pause pendant qu'on
	# appuie (casier, rencontre), le doigt qui se lève doit encore arriver aux boutons et au
	# joystick. Sinon Agir reste enfoncé (le poste se rouvre en boucle) ou le personnage
	# marche tout seul après la pause. Les menus en pause couvrent l'écran : on ne peut pas
	# appuyer sur ces contrôles à travers eux.
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputMode.changed.connect(_on_input_mode_changed)
	_on_input_mode_changed(InputMode.current)


## Changement de scène pendant qu'on tient le joystick : il disparaît sans voir le doigt
## se lever, on relâche ses directions.
func _exit_tree() -> void:
	if InputMode.is_touch():
		for action: StringName in MOVE_ACTIONS:
			Input.action_release(action)


func _on_input_mode_changed(_device: int) -> void:
	_root.visible = InputMode.is_touch()
