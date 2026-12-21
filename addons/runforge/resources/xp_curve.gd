class_name RFXpCurve
extends Resource
## XP needed to go from level N to N+1 = base * N^exponent * multiplier.
## Override xp_for_level in a subclass for any other formula.

@export var base: float = 100.0
@export var exponent: float = 1.3
## Global scale, handy for difficulty settings.
@export var multiplier: float = 1.0
## 0 means no cap.
@export var max_level: int = 0


func xp_for_level(level: int) -> int:
	return maxi(1, roundi(base * pow(maxf(level, 1), exponent) * multiplier))
