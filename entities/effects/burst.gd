class_name Burst
extends CPUParticles2D
## Petite gerbe de pixels qui retombe : une récolte finie (couleur de la ressource), un
## coup qui touche (sang, ou violet pour un infecté). Se détruit toute seule.

const LIFETIME: float = 0.4

## Couleur d'un coup sur un infecté (le violet, réservé à l'infection) et sur un pillard.
const INFECTED_HIT: Color = Color(0.62, 0.3, 0.85)
const RAIDER_HIT: Color = Color(0.72, 0.12, 0.12)


static func spawn(parent: Node, at: Vector2, color: Color, amount: int = 8, speed: float = 42.0) -> Burst:
	var burst := Burst.new()
	burst.position = at
	burst.amount = amount
	burst.lifetime = LIFETIME
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.direction = Vector2.UP
	burst.spread = 70.0
	burst.initial_velocity_min = speed * 0.5
	burst.initial_velocity_max = speed
	burst.gravity = Vector2(0.0, 160.0)
	burst.scale_amount_min = 1.0
	burst.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	burst.color_ramp = fade
	burst.z_index = 5
	burst.finished.connect(burst.queue_free)
	parent.add_child(burst)
	burst.emitting = true
	return burst
