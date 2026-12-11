class_name PetStats
extends Node
## Necesidades de la mascota (0..100). Bajan poco a poco con el tiempo y suben
## con las acciones (comer, bañarse, dormir, acariciar). La salud es la media
## de las demás. Las monedas y el nivel se ganan cuidándola.

signal changed

const NAMES := ["hunger", "hygiene", "sleep", "happiness"]
## Puntos que pierde cada necesidad por minuto de juego.
const DECAY_PER_MIN := {"hunger": 2.0, "hygiene": 1.2, "sleep": 1.0, "happiness": 1.5}
const XP_PER_LEVEL := 100

var hunger := 85.0
var hygiene := 90.0
var sleep := 70.0
var happiness := 95.0
var coins := 1250
var level := 1
var xp := 0
var sleeping := false


func health() -> float:
	return (hunger + hygiene + sleep + happiness) / 4.0


func _process(delta: float) -> void:
	for n in NAMES:
		var rate: float = DECAY_PER_MIN[n] / 60.0
		if n == "sleep" and sleeping:
			rate = -12.0 / 60.0  # dormir recupera el sueño
		set(n, clampf(get(n) - rate * delta, 0.0, 100.0))
	changed.emit()


## Sube una necesidad, da monedas y experiencia (cuidar a la mascota).
func care(stat: String, amount: float, reward := 5) -> void:
	set(stat, clampf(get(stat) + amount, 0.0, 100.0))
	coins += reward
	xp += reward * 2
	while xp >= XP_PER_LEVEL:
		xp -= XP_PER_LEVEL
		level += 1
	changed.emit()
