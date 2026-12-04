class_name Haptics
extends RefCounted
## Petites vibrations qui rendent les coups et les récoltes concrets : le téléphone en
## tactile, la manette sinon. Rien au clavier. Coupées dans les Options (PlaySettings).
## Android : demande la permission VIBRATE (export_presets.cfg).

## [durée en ms, force 0..1].
const PATTERNS: Dictionary[StringName, Array] = {
	&"hit": [25, 0.45], # un coup porté qui touche
	&"hurt": [70, 0.8], # un coup reçu
	&"grabbed": [160, 0.9], # agrippé au sol
	&"freed": [40, 0.6],
	&"harvest": [18, 0.35], # une récolte finie
	&"horde": [260, 1.0], # la horde arrive
	&"death": [400, 1.0],
}

## Dernière vibration demandée (pour les tests).
static var last: StringName = &""


static func pulse(kind: StringName) -> void:
	if not PlaySettings.vibrations or not PATTERNS.has(kind):
		return
	last = kind
	var pattern: Array = PATTERNS[kind]
	var duration_ms: int = pattern[0]
	var strength: float = pattern[1]
	if InputMode.is_touch():
		Input.vibrate_handheld(duration_ms, strength)
	elif InputMode.current == InputMode.Device.GAMEPAD:
		for pad: int in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, strength * 0.6, strength, duration_ms / 1000.0)
