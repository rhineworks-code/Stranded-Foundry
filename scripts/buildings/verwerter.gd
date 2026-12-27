extends "res://scripts/buildings/building.gd"
## Verwerter: zerlegt alles, was übrig ist, und zählt seinen Wert zusammen. Ist genug beisammen, prägt er eine Wertmarke.
## Wertmarken tauscht der eingebaute Materialdrucker gegen fertige Waren (Data.TAUSCH).
## Bänder dürfen von jeder Seite direkt hineinlaufen.

const PUFFER := 60
const TEMPO := 45.0              # Teile je Sekunde bei vollem Strom
const MARKEN_MAX := 200

var voll := 0                    # wartende Teile
var wert := 0.0                  # Wert der wartenden Teile
var punkte := 0.0                # auf dem Weg zur nächsten Marke
var fach := 0                    # fertige Marken im Ausgabefach
var letztes := ""
var gesamt := 0
var _rest := 0.0


func wants_power() -> bool:
	return voll > 0


func accepts(item: String) -> bool:
	return voll < PUFFER and item != "voucher" and not Data.FLUIDS.has(item)


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	voll += 1
	wert += Data.wert(item)
	letztes = item
	return true


func outputs() -> Array:
	return ["voucher"] if fach > 0 else []


func take(item: String) -> bool:
	if item != "voucher" or fach <= 0:
		return false
	fach -= 1
	return true


func contents() -> Dictionary:
	return {"voucher": fach} if fach > 0 else {}


func preis() -> float:
	return Data.marken_preis(world.marken_n)


func tick(dt: float) -> void:
	working = false
	if voll <= 0 or power_sat <= 0.0:
		return
	working = true
	anim += dt * power_sat
	_rest += TEMPO * power_sat * dt
	var n := mini(int(_rest), voll)
	if n <= 0:
		return
	_rest -= n
	var w := wert * n / voll
	wert -= w
	voll -= n
	gesamt += n
	punkte += w
	while punkte >= preis() and fach < MARKEN_MAX:
		punkte -= preis()
		fach += 1
		world.marken_n += 1
		world.on_produced("voucher", 1)
		Sfx.play_at("craft_done", center_px(), 0.6, 0.05)
	if fach >= MARKEN_MAX:
		punkte = minf(punkte, preis())


func ui_slots() -> Array:
	return [["Wertmarken", "voucher", fach], ["Zuletzt", letztes, 1 if letztes != "" else 0]]


func regler() -> Array:
	return [{"t": "Materialdrucker – tauscht Wertmarken aus deinem Inventar", "k": "", "laden": Data.TAUSCH}]


func info() -> String:
	var s := "Nächste Wertmarke: %d %%  (%d von %d Punkten)\n" % [int(100.0 * punkte / preis()), int(punkte), int(preis())]
	return s + "Verwertet: %d Teile. Je aufwendiger ein Teil, desto mehr zählt es. Bänder laufen von jeder Seite direkt hinein." % gesamt


func save_state() -> Dictionary:
	return {"n": voll, "w": snappedf(wert, 0.001), "p": snappedf(punkte, 0.001), "m": fach, "i": letztes, "g": gesamt}


func load_state(d: Dictionary) -> void:
	voll = int(d.get("n", 0))
	wert = float(d.get("w", 0.0))
	punkte = float(d.get("p", 0.0))
	fach = int(d.get("m", 0))
	letztes = str(d.get("i", ""))
	gesamt = int(d.get("g", 0))
