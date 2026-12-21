class_name RFStatSchema
extends Resource
## Declares the stats your game has and their base values and limits.
## The plugin never assumes any stat exists; it only knows what you list here.

@export var base_values: Dictionary[StringName, float] = {}
## Optional lower bound per stat, applied after all modifiers.
@export var min_values: Dictionary[StringName, float] = {}
## Optional upper bound per stat, applied after all modifiers.
@export var max_values: Dictionary[StringName, float] = {}
