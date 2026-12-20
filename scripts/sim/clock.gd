extends RefCounted
## Le temps du jeu, en secondes de jeu depuis le jour 1 à minuit.
## Une seconde réelle vaut SCALE secondes de jeu : une journée dure 48 minutes.

const DAY := 86400.0
const HOUR := 3600.0
const SCALE := 30.0
const START := 7.0 * HOUR        # la partie commence le jour 1 à 07 h 00
const SLEEP_SPEED := 12.0        # le temps file quand tous les joueurs vivants dorment
const SUNRISE := 7.25            # fin octobre
const SUNSET := 18.5


static func day(t: float) -> int:
	return int(floor(t / DAY)) + 1


## Heure de la journée, de 0 à 24.
static func hour(t: float) -> float:
	return fposmod(t, DAY) / HOUR


static func text(t: float) -> String:
	var h := hour(t)
	return "Jour %d, %d h %02d" % [day(t), int(h), int(fposmod(h, 1.0) * 60.0)]


## Lumière du jour, de 0 (nuit noire) à 1 (plein jour), avec une aube et un crépuscule d'une heure.
static func daylight(t: float) -> float:
	var h := hour(t)
	return smoothstep(SUNRISE - 0.75, SUNRISE + 0.5, h) * (1.0 - smoothstep(SUNSET - 0.5, SUNSET + 0.75, h))


static func is_night(t: float) -> bool:
	return daylight(t) < 0.15


## Température de l'air (°C) : un automne frais, le creux juste avant l'aube.
## "meteo" : "clair", "couvert", "pluie" ou "brouillard".
static func air_temperature(t: float, meteo: String) -> float:
	var h := hour(t)
	var cycle := cos((h - 15.0) / 24.0 * TAU)   # maximum vers 15 h
	var base := 8.5 + cycle * (5.5 if meteo == "clair" else 3.0)
	if meteo == "pluie":
		base -= 1.5
	# Le froid s'installe au fil des jours : un demi-degré de moins par jour, jusqu'à -6.
	return base - minf(6.0, float(day(t) - 1) * 0.5)
