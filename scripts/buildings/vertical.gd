extends "res://scripts/buildings/belt.gd"
## Vertikalband: ein Förderband, das innerhalb seiner Kachel nach oben oder unten läuft. Es verbindet die Ebenen
## eines Containerstapels mit einem Band am Boden (oder zwei Stapel miteinander). Laufrichtung wie bei jedem Band:
## hinten hinein, vorne hinaus. Steht hinten ein Container, holt es sich dort die Teile selbst; steht vorne einer,
## legt es sie hinein.
## p läuft von 0 bis lang: eine halbe Kachel waagerecht, dann der Schacht, dann wieder eine halbe Kachel.

var ein := 1              # Ebene am Eingang (hinten), 1 = Boden
var aus := 1              # Ebene am Ausgang (vorne)
var lang := 1.0
var fest := false         # Ebenen von Hand gewählt: nicht mehr von selbst anpassen
var rev := 0              # ändert sich mit der Bauform (für die Ansicht)
var y_ein := 0.0          # sichtbare Höhe der Enden über dem eigenen Fuß
var y_aus := 0.0
var _form := ""
var lauf := 0.0          # Weg der leeren Tragbleche (nur Optik)


func _init_building() -> void:
	super._init_building()
	_laenge()


# ---------- Anschlüsse ----------
func _cont(t: Vector2i):
	var b = world.building_at(t)
	return b if b != null and b.type == "container" else null


## Container hinten, aus dem das Band Teile holt
func quelle():
	return _cont(pos - dir_vec())


## Container vorne, in den es Teile legt
func ziel():
	return _cont(pos + dir_vec())


## Nimmt das Band hinten Teile von einem Förderband oder Greifarm an?
func offen() -> bool:
	return ein == 1 and quelle() == null


func hoehe() -> float:
	return maxf(maxf(y_ein, y_aus), 0.0) + 0.95


func form() -> String:
	return _form


## Bauform an einem Ort: "Höhe hinten_Höhe vorne_Container hinten_Container vorne"
static func form_of(world, p: Vector2i, dir: int, a: int, z: int) -> Array:
	var fuss: float = world.stand_y(p, Vector2i.ONE)
	var r := [0.0, 0.0, 0, 0]
	for i in 2:
		var c = world.building_at(p + Data.DIRS[dir] * (1 if i == 1 else -1))
		var l := z if i == 1 else a
		var y := (l - 1) * Data.CONT_H
		if c != null and c.type == "container":
			r[2 + i] = 1
			y += world.stand_y(c.pos, c.size) - fuss
		r[i] = snappedf(maxf(y, 0.0), 0.02)
	return r


## Welche Ebene passt hier von selbst? Die unterste ab Ebene 2, die noch kein anderes Vertikalband gleicher Art bedient
static func freie_ebene(world, c, vorne: bool, ich) -> int:
	var belegt := {}
	for y in range(-1, c.size.y + 1):
		for x in range(-1, c.size.x + 1):
			var b = world.building_at(c.pos + Vector2i(x, y))
			if b == null or b == ich or not Data.is_vertical(b.type):
				continue
			if vorne and b.ziel() == c:
				belegt[b.aus] = true
			elif not vorne and b.quelle() == c:
				belegt[b.ein] = true
	for l in range(2, c.ebenen() + 1):
		if not belegt.has(l):
			return l
	return 1 if not belegt.has(1) else c.ebenen()


## Vorschlag beim Aufstellen: [Ebene hinten, Ebene vorne]
static func plan(world, p: Vector2i, dir: int, ich = null) -> Array:
	var r := [1, 1]
	for i in 2:
		var c = world.building_at(p + Data.DIRS[dir] * (1 if i == 1 else -1))
		if c != null and c.type == "container":
			r[i] = freie_ebene(world, c, i == 1, ich)
	return r


## nach dem Aufstellen oder wenn nebenan gestapelt wurde
func von_selbst() -> void:
	if fest:
		return
	var r := plan(world, pos, dir, self)
	if quelle() != null and ein == 1:
		ein = r[0]
	if ziel() != null and aus == 1:
		aus = r[1]
	_laenge()


## Ebene von Hand wählen: seite 0 = hinten, 1 = vorne
func setze_ebene(seite: int, l: int) -> void:
	l = clampi(l, 1, Data.CONT_MAX)
	fest = true
	if seite == 0:
		ein = l
	else:
		aus = l
	_laenge()


## Länge und Bauform nachführen. Teile unterwegs rücken im Verhältnis mit; wird das Band kürzer als der Platz,
## den sie brauchen, stehen die letzten vor dem Eingang (p < 0) und laufen von selbst nach
func _laenge() -> void:
	var l := 1.0 + absf(aus - ein) * Data.CONT_H
	if absf(l - lang) > 0.001:
		var grenze := INF
		for it in items:
			it["p"] = minf(float(it["p"]) * l / lang, grenze)
			grenze = float(it["p"]) - gap
		lang = l
		_rest_n = -1
	cap = maxi(2, int(floor(lang / gap + 0.001)))
	if world == null:
		return
	var f := form_of(world, pos, dir, ein, aus)
	y_ein = f[0]
	y_aus = f[1]
	var s := "%.2f_%.2f_%d_%d" % f
	if s != _form:
		_form = s
		rev += 1


func update_curve() -> void:
	curve = 0
	# steht an einem Ende etwas anderes als ein Container, liegt dieses Ende am Boden
	var h = world.building_at(pos - dir_vec())
	var v = world.building_at(pos + dir_vec())
	if h != null and h.type != "container":
		ein = 1
	if v != null and v.type != "container":
		aus = 1
	_laenge()


func input_tile() -> Vector2i:
	return pos - dir_vec()


func next_belt():
	return super.next_belt() if aus == 1 and ziel() == null else null


# ---------- Annahme von hinten ----------
func try_put(item: String, p: float, n := 1, merge := false) -> bool:
	return p < 0.45 and offen() and super.try_put(item, p, n, merge)


func find_slot(_p: float) -> float:
	return -1.0


func accepts(item: String) -> bool:
	return offen() and (can_insert_at(0.0) or (heap and _heap_at(item, 0.0, 1) >= 0))


func drop(item: String, n: int, merge := false) -> bool:
	return try_put(item, 0.0, n, merge)


# ---------- Bewegung ----------
func tick(dt: float) -> void:
	var weit := speed * dt
	if not items.is_empty():
		var over := _advance(weit, lang)
		if float(items[0]["p"]) >= lang - 0.0001:
			_abgeben(over)
	_holen(weit)
	working = not items.is_empty() and _rest_n < 0
	if working or items.is_empty():
		lauf = fposmod(lauf + weit, 1.0)


func _abgeben(over: float) -> void:
	var c = ziel()
	if c != null:
		var it: Dictionary = items[0]
		var n: int = c.rein(aus - 1, it["item"], int(it["n"]))
		if n > 0:
			it["n"] = int(it["n"]) - n
			if int(it["n"]) <= 0:
				items.remove_at(0)
			_rest_n = -1
	elif aus == 1:
		var m := items.size()
		_give(over)
		if items.size() != m:
			_rest_n = -1


## Teile aus dem Container hinten aufs Band holen
func _holen(weit: float) -> void:
	if items.size() >= cap:
		return
	var c = quelle()
	if c == null or ein > c.ebenen() or int(c.summe[ein - 1]) <= 0:
		return
	var q := 0.0
	if not items.is_empty():
		q = float(items[-1]["p"]) - gap
		if q < -0.0001:
			return
		q = clampf(q, 0.0, weit)
	var item: String = c.lager[ein - 1].keys()[0]
	var n: int = c.raus(ein - 1, item, Data.STACK if heap else 1)
	if n > 0:
		insert_at(item, q, n)


# ---------- Anzeige ----------
## Ort eines Teils im Raum: x = entlang der Laufrichtung (-0,5 … 0,5), y = Höhe über dem Fuß
func ort(p: float) -> Vector2:
	if p < 0.5:
		return Vector2(p - 0.5, y_ein)
	var h := lang - 1.0
	if p <= 0.5 + h:
		return Vector2(0.0, lerpf(y_ein, y_aus, (p - 0.5) / h if h > 0.001 else 1.0))
	return Vector2(p - h - 0.5, y_aus)


func item_pos(p: float) -> Vector2:
	return center_px() + Vector2(dir_vec()) * ort(p).x * T


static func _ebene_text(l: int) -> String:
	return "Boden (Ebene 1)" if l == 1 else "Ebene %d" % l


func info() -> String:
	var h := "Container, %s" % _ebene_text(ein) if quelle() != null else ("Förderband am Boden" if ein == 1 else _ebene_text(ein))
	var v := "Container, %s" % _ebene_text(aus) if ziel() != null else ("Förderband am Boden" if aus == 1 else _ebene_text(aus))
	return "Von: %s\nNach: %s\n%s" % [h, v, super.info()]


## Was fehlt oder klemmt: [Art, Text] oder []
func stoerung() -> Array:
	var c = quelle()
	var z = ziel()
	if c == null and z == null:
		return ["setup", "Kein Lagercontainer angeschlossen – hinten oder vorne muss einer stehen"]
	if c != null and ein > c.ebenen():
		return ["setup", "Hinten gibt es keine Ebene %d – der Stapel ist nur %d hoch" % [ein, c.ebenen()]]
	if z != null and aus > z.ebenen():
		return ["setup", "Vorne gibt es keine Ebene %d – der Stapel ist nur %d hoch" % [aus, z.ebenen()]]
	if z == null:
		var v = world.building_at(pos + dir_vec())
		if v == null:
			return ["setup", "Vorne fehlt ein Förderband oder ein Container"]
		if not (Data.is_belt(v.type) or Data.is_splitter(v.type)):
			return ["setup", "%s nimmt vom Vertikalband nichts an – Förderband dazwischen setzen" % Data.item_name(v.type)]
		if Data.is_belt(v.type) and (v.dir + 2) % 4 == dir:
			return ["setup", "Das Band vorne läuft dem Vertikalband entgegen"]
	elif not items.is_empty() and z.frei(aus - 1) <= 0:
		return ["full", "Ebene %d ist voll" % aus]
	if c == null:
		var h = world.building_at(pos - dir_vec())
		if h == null and items.is_empty():
			return ["setup", "Hinten fehlt ein Förderband, das Teile bringt"]
	return []


func save_state() -> Dictionary:
	var d := super.save_state()
	d["ein"] = ein
	d["aus"] = aus
	if fest:
		d["fest"] = true
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	ein = clampi(int(d.get("ein", 1)), 1, Data.CONT_MAX)
	aus = clampi(int(d.get("aus", 1)), 1, Data.CONT_MAX)
	fest = bool(d.get("fest", false))
	lang = 1.0 + absf(aus - ein) * Data.CONT_H      # Teile stehen schon richtig: nicht umrechnen
	_laenge()
