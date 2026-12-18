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

## "producer", "shooter", "blocker", "lobber", "twin_shooter" (alternates own
## lane and one adjacent lane), "pulser" (Frostfern chill pulse), "hazard"
## (Caltrop Creeper: never blocks), or "beam" (Heartroot piercing beam).
@export var behavior: StringName = &"blocker"

# Combat (shooter / lobber / other attackers)
@export var damage: int = 0
@export var attack_interval_ticks: int = 60
@export var projectile_kind: StringName = &""
@export var projectile_speed: int = 0  ## direct shots: units per tick
@export var flight_ticks: int = 0      ## lobbed shots: ticks from fire to impact
@export var splash_radius: int = 0     ## lobbed shots: radius in position units
@export var ignores_armor: bool = false
## Direct shots / beams that can hit flying enemies (Gloam Moths). Lobbed shots never hit flyers.
@export var hits_air: bool = false
## Pulser / hazard: how long applied chill lasts (ticks).
@export var chill_ticks: int = 0
## Beam (Heartroot): charge time in Golden Hour and from Dusk onward (moonlit bonus).
@export var charge_ticks: int = 0
@export var dusk_charge_ticks: int = 0
## Beam: damage dealt to every enemy ahead in the lane.
@export var beam_damage: int = 0

# Production (producer)
@export var produce_value: int = 0
@export var first_produce_ticks: int = 0
@export var produce_interval_ticks: int = 0

# Placeholder / greybox art
@export var placeholder_color: Color = Color(0.56, 0.94, 0.78, 1.0)


## True when this flora's attack can strike flying Gloam (the golden wing mark
## shown on its card). Direct shooters / twin shooters opt in with `hits_air`;
## Heartroot's beam always pierces everything ahead in its lane, flyers included.
func hits_flyers() -> bool:
	return hits_air or behavior == &"beam"
