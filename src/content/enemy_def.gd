class_name EnemyDef
extends Resource
## Data definition for one Gloam enemy archetype.

@export var id: StringName = &""
@export var display_name: String = ""
@export var max_hp: int = 100
@export var speed: int = 3               ## position units (1/1000 column) per tick
@export var damage: int = 10             ## damage per bite against flora
@export var attack_interval_ticks: int = 30
@export var armor: int = 0               ## flat reduction vs. non-armor-piercing direct hits (min 1 damage)
@export var placeholder_color: Color = Color(0.09, 0.07, 0.12, 1.0)
