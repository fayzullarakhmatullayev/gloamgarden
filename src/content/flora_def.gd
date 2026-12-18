class_name FloraDef
extends Resource
## Data definition for one flora card. Tuning lives here (or in .tres later),
## never in the simulation's rule code.

@export var id: StringName = &""
@export var display_name: String = ""
@export var role: String = ""
@export var description: String = ""
@export var cost: int = 0
@export var recharge_ticks: int = 300
@export var max_hp: int = 80

## "producer", "shooter", "blocker", or "lobber".
@export var behavior: StringName = &"blocker"

# Combat (shooter / lobber)
@export var damage: int = 0
@export var attack_interval_ticks: int = 60
@export var projectile_kind: StringName = &""
@export var projectile_speed: int = 0  ## direct shots: units per tick
@export var flight_ticks: int = 0      ## lobbed shots: ticks from fire to impact
@export var splash_radius: int = 0     ## lobbed shots: radius in position units
@export var ignores_armor: bool = false

# Production (producer)
@export var produce_value: int = 0
@export var first_produce_ticks: int = 0
@export var produce_interval_ticks: int = 0

# Placeholder / greybox art
@export var placeholder_color: Color = Color(0.56, 0.94, 0.78, 1.0)
