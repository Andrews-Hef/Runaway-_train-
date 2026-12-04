class_name Interactor
extends Area2D
## Portée d'interaction du joueur.
##
## Cible l'objet interactif le plus proche et gère l'appui maintenu sur Agir.
## Marche avec le clavier, la manette et le bouton tactile, car tous
## passent par l'action « interact ».

signal target_changed(target: Interactable)
signal interaction_completed(target: Interactable)

## Celui qui interagit (le joueur). Par défaut : le nœud parent.
var actor: Node2D
var target: Interactable = null
## Multiplicateur de vitesse pour une cible (outils). Injecté par la zone.
var speed_for: Callable = func(_target: Interactable) -> float: return 1.0
## Raison pour laquelle on ne peut pas utiliser la cible (« Sac plein ! »), vide sinon.
var block_reason_for: Callable = func(_target: Interactable) -> String: return ""

var _candidates: Array[Interactable] = []
var _hold: float = 0.0
## Agir doit être relâché avant de compter : après un menu ou un changement de scène, l'appui
## qui l'a provoqué ne doit pas relancer une interaction (un poste qui se rouvre en boucle).
var _wait_release: bool = false
## Appui simple (Options) : un appui a lancé l'action, elle continue seule jusqu'au bout.
var _auto: bool = false
var _was_pressed: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = PhysicsLayers.INTERACTION
	monitoring = true
	monitorable = false
	if actor == null:
		actor = get_parent() as Node2D
	area_entered.connect(add_candidate)
	area_exited.connect(remove_candidate)
	_wait_release = Input.is_action_pressed(&"interact")


## Coupe ou rétablit les interactions (menu ouvert, joueur agrippé…). En les rétablissant,
## un Agir encore enfoncé ne compte pas : il faut le relâcher puis appuyer à nouveau.
func set_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
	_hold = 0.0
	_auto = false
	if is_instance_valid(target):
		target.set_progress(0.0)
	if enabled:
		_wait_release = Input.is_action_pressed(&"interact")


## Pourquoi la cible actuelle est inutilisable (vide si elle l'est).
func block_reason() -> String:
	if not is_instance_valid(target):
		return ""
	return block_reason_for.call(target)


## true pendant qu'Agir est maintenu sur une cible (le joueur est occupé).
func is_holding() -> bool:
	return _hold > 0.0 and is_instance_valid(target)


func add_candidate(area: Area2D) -> void:
	var interactable := area as Interactable
	if interactable and not _candidates.has(interactable):
		_candidates.append(interactable)


func remove_candidate(area: Area2D) -> void:
	_candidates.erase(area as Interactable)


func _physics_process(delta: float) -> void:
	_refresh_target()
	var raw_pressed: bool = Input.is_action_pressed(&"interact")
	var just_pressed: bool = raw_pressed and not _was_pressed
	_was_pressed = raw_pressed
	if target == null:
		_hold = 0.0
		_auto = false
		return

	if not block_reason().is_empty():
		_hold = 0.0
		_auto = false
		target.set_progress(0.0)
		return

	if _wait_release:
		if raw_pressed:
			return
		_wait_release = false

	if PlaySettings.tap_to_interact:
		if just_pressed:
			_auto = true
		elif _auto and Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") != Vector2.ZERO:
			_auto = false # on bouge : l'action s'arrête
	if raw_pressed or _auto:
		_hold += delta * float(speed_for.call(target))
		target.set_progress(_hold / maxf(target.hold_time, 0.01))
		if _hold >= target.hold_time:
			var done: Interactable = target
			_hold = 0.0
			_auto = false
			done.set_progress(0.0)
			done.interact(actor)
			interaction_completed.emit(done)
	elif _hold > 0.0:
		_hold = 0.0
		target.set_progress(0.0)


func _refresh_target() -> void:
	var best: Interactable = null
	var best_distance: float = INF
	for candidate: Interactable in _candidates.duplicate():
		if not is_instance_valid(candidate):
			_candidates.erase(candidate)
			continue
		if not candidate.can_interact():
			continue
		var distance: float = global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best_distance = distance
			best = candidate

	if best == target:
		return
	if is_instance_valid(target):
		target.set_focused(false)
		target.set_progress(0.0)
	target = best
	_hold = 0.0
	_auto = false
	if target:
		target.set_focused(true)
	target_changed.emit(target)
