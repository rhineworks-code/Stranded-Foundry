extends RefCounted
## Alle Spielaktionen, die die gemeinsame Welt verändern.
## Einzelspieler & Host führen sie direkt aus, Clients schicken sie an den Server.
## Ablauf: Der Auslöser zahlt vorab (prepay), der Server führt aus und gibt mit
## {"inv": {...}} zurück, was der Auslöser bekommt bzw. zurückerstattet wird; optional {"err": Text}.


const SENSE_R := 2.0           # Schnittradius der Motorsense in Kacheln


static func exec(world, game, a: String, p: Array) -> Dictionary:
	match a:
		"place":
			var type: String = p[0]
			var pos := Vector2i(p[1], p[2])
			var d: int = p[3]
			var ex = world.building_at(pos)
			if Data.is_flat_belt(type) and ex != null and ex.type == type:
				ex.dir = d
				world.belts_dirty = true
				return {"inv": {type: 1}}
			if type == "container" and ex != null and ex.type == "container" and ex.pos == pos:
				# auf den Stapel stellen
				var se: String = world.stapel_error(ex)
				if se != "":
					return {"err": se, "inv": {type: 1}}
				ex.stapeln(d)
				world.belts_dirty = true
				if p.size() > 4 and p[4] is Dictionary and not p[4].is_empty():
					ex.einstellen(p[4].merged({"l": ex.ebenen() - 1}, true))
				return {}
			var up = world.upgradable(type, pos, d)
			if up != null:
				return {"inv": world.upgrade(up, type, d), "n": 1}
			var err: String = world.can_place(type, pos, d)
			if err != "":
				return {"err": err, "inv": {type: 1}}
			var gruen: Dictionary = world.schneiden(world.footprint(type, pos, d))      # Unterholz auf dem Bauplatz
			var nb = world.place(type, pos, d)
			if type == "teleport_belt" or type.begins_with("hypertube") or Data.is_rail(type):
				nb.auto_link()
			if p.size() > 4 and p[4] is Dictionary and not p[4].is_empty():
				nb.alles_einstellen(p[4])
			return {"n": 1} if gruen.is_empty() else {"inv": gruen, "n": 1}
		"viele":
			# mehrere Gebäude auf einmal (Bauplan, Aufrüsten, Rückgängig)
			var vi := {}
			var vn := 0
			var ve := ""
			for e in p[0]:
				if not e is Array or e.size() < 4 or not world.SCRIPTS.has(str(e[0])) or str(e[0]) in Data.UNANTASTBAR:
					continue
				var vr := exec(world, game, "place", e)
				_dazu(vi, vr.get("inv", {}))
				vn += int(vr.get("n", 0))
				ve = str(vr.get("err", ve))
			return {"inv": vi, "n": vn, "err": ve} if ve != "" and vn == 0 else {"inv": vi, "n": vn}
		"weg_viele", "weg_einzeln":
			var wi := {}
			for e in p[0]:
				var wb = world.building_at(Vector2i(int(e[0]), int(e[1])))
				if wb == null or wb.type in Data.UNANTASTBAR:
					continue
				var wn: int = wb.ebenen() if a == "weg_viele" and wb.type == "container" else 1
				for i in wn:
					_dazu(wi, world.remove(wb))
			return {"inv": wi}
		"heimat_ruf":
			if world.heimat == null:
				return {}
			var hr: String = world.heimat.rufen(Vector2i(int(p[0]), int(p[1])))
			return {} if hr == "" else {"err": hr}
		"heimat_arche":
			if world.heimat != null:
				world.heimat.arche_ort = [Vector2i(int(p[0]), int(p[1])), int(p[2])]
			return {}
		"heimat_arche_da":
			if world.heimat != null:
				world.heimat.arche_da()
			return {}
		"heimat_name":
			if world.heimat != null:
				world.heimat.taufen(str(p[0]))
			return {}
		"heimat_ereignis":
			if world.heimat != null and p[0] is Dictionary:
				world.heimat.ereig.starten(p[0])
			return {}
		"heimat_fest":
			if world.heimat == null:
				return {}
			var hf: String = world.heimat.ereig.hindernis_fest()
			if hf == "" and not Net.is_client():
				world.heimat.ereig.ausloesen("stadtfest")
			return {} if hf == "" else {"err": hf}
		"heimat_order":
			if world.heimat == null:
				return {}
			var ho: String = world.heimat.handel.bestellen(int(p[0]))
			return {} if ho == "" else {"err": ho}
		"heimat_ablehnen":
			if world.heimat != null:
				world.heimat.handel.ablehnen(int(p[0]))
			return {}
		"heimat_setzling":
			if world.heimat != null:
				world.heimat.setzling(Vector2i(int(p[0]), int(p[1])), int(p[2]))
			return {}
		"heimat_baum":
			if world.heimat != null:
				world.heimat.ausgewachsen(Vector2i(int(p[0]), int(p[1])), int(p[2]))
			return {}
		"heimat_beruf":
			if world.heimat != null:
				world.heimat.beruf_stellen(str(p[0]), int(p[1]))
			return {}
		"stil":
			# Einstellungen eines anderen Gebäudes übernehmen
			var sb = world.building_at(Vector2i(p[0], p[1]))
			if sb == null or not p[3] is Dictionary:
				return {}
			sb.signal_stellen(p[3])
			if not sb.nimmt_einstellung(str(p[2]), p[3]):
				return {}
			return {"inv": sb.einstellen(p[3])}
		"kabel":
			# p = [[[x, y, x, y], …], bezahltes Kupferkabel, den Rest vormerken?]
			return world.Kabel.verlegen(world, p[0], int(p[1]), p.size() > 2 and int(p[2]) == 1)
		"kabel_weg":
			var kn := 0
			for e in p[0]:
				var kk := Vector4i(int(e[0]), int(e[1]), int(e[2]), int(e[3]))
				if world.kabel.has(kk):
					kn += world.Kabel.kosten_von(world, kk)
					world.Kabel.weg(world, kk)
				world.kabel_g.erase(kk)
			world.geist_rev += 1
			return {"inv": {"copper_cable": kn}} if kn > 0 else {}
		"geist":
			for e in p[0]:
				world.geist_dazu(str(e[0]), Vector2i(int(e[1]), int(e[2])), int(e[3]), e[4] if e.size() > 4 and e[4] is Dictionary else {})
			return {}
		"geist_weg":
			for e in p[0]:
				world.geister.erase(Vector2i(int(e[0]), int(e[1])))
			world.Kabel.putzen(world)
			world.geist_rev += 1
			return {}
		"geist_t":
			for e in p[0]:
				if e is Array and e.size() >= 9 and world.geister_t.size() < 4000:
					world.geister_t[world.geist_schl(e)] = e
			world.geist_rev += 1
			return {}
		"geist_t_weg":
			for e in p[0]:
				world.geister_t.erase(str(e))
			world.geist_rev += 1
			return {}
		"tier_futter":
			return world.tiere.versorgen(int(p[0]), str(p[1]), str(p[2]))
		"tier_partner":
			world.tiere.annehmen(int(p[0]), str(p[1]), str(p[2]), str(p[3]), int(p[4]))
			return {}
		"tier_frei":
			world.tiere.loslassen(str(p[0]))
			return {}
		"tier_befehl":
			world.tiere.befehl(str(p[0]), str(p[1]))
			return {}
		"tier_name":
			world.tiere.taufen(str(p[0]), str(p[1]))
			return {}
		"tier_fx":
			world.hz.fx.emit(str(p[0]), Vector2(float(p[1]), float(p[2])) * 32.0, Vector2(float(p[3]), float(p[4])))
			return {}
		"tier_ruf":
			if str(p[0]) == Net.wer() and game != null and game.has_method("tier_ruf"):
				game.tier_ruf(str(p[1]), int(p[2]), Vector2(float(p[3]), float(p[4])))
			return {}
		"tier_fund":
			if str(p[0]) == Net.wer() and game != null and game.has_method("tier_fund"):
				game.tier_fund(str(p[1]), int(p[2]), str(p[3]))
			return {}
		"bau":
			return world.bau.build(p[0])
		"bau_weg":
			return world.bau.demolish(p[0])
		"bau_stil":
			world.bau.restyle(int(p[0]), str(p[1]), int(p[2]), p[3])
			return {}
		"bau_kaputt":
			var bp: Dictionary = world.bau.remove(int(p[0]))
			if not bp.is_empty():
				var bc: Vector2 = world.bau.center_of(bp)
				world.hz.fx.emit("explosion", bc * 32.0, 1)
			return {}
		"tp_link":
			var a1 = world.building_at(Vector2i(p[0], p[1]))
			if a1 == null or a1.type != "teleport_belt":
				return {}
			var e: String = a1.connect_to(world.building_at(Vector2i(p[2], p[3])))
			return {"err": e} if e != "" else {}
		"vb_ebene":
			# Vertikalband: Ebene am Eingang (0) oder Ausgang (1) wählen
			var vb = world.building_at(Vector2i(p[0], p[1]))
			if vb != null and vb.type in Data.VERTICALS:
				vb.setze_ebene(int(p[2]), int(p[3]))
				world.belts_dirty = true
			return {}
		"vb_seite":
			# Vertikalband: Eingang vom Band am Boden (2), aus dem Container davor (0) oder von selbst (-1)
			var vs = world.building_at(Vector2i(p[0], p[1]))
			if vs != null and vs.type in Data.VERTICALS:
				vs.setze_seite(int(p[2]))
				world.belts_dirty = true
			return {}
		"modul":
			# Module in den nächsten freien Platz eines Produktionsgebäudes setzen (p[3] = Anzahl)
			var mb = world.building_at(Vector2i(p[0], p[1]))
			var mr := int(p[3])
			while mb != null and mr > 0 and mb.modul_rein(str(p[2])):
				mr -= 1
			return {"inv": {str(p[2]): mr}} if mr > 0 else {}
		"modul_raus":
			var mw = world.building_at(Vector2i(p[0], p[1]))
			var mi: String = mw.modul_raus(int(p[2])) if mw != null else ""
			return {"inv": {mi: 1}} if mi != "" else {}
		"cont_um":
			# eine Ebene eines Containerstapels umdrehen: Eingang und Ausgang tauschen die Seite
			var cu = world.building_at(Vector2i(p[0], p[1]))
			if cu != null and cu.type == "container":
				cu.umdrehen(int(p[2]))
			return {}
		"ht_link":
			# zwei Teile der Hypertube verbinden
			var h1 = world.building_at(Vector2i(p[0], p[1]))
			if h1 == null or not h1.type.begins_with("hypertube"):
				return {}
			var he: String = h1.connect_to(world.building_at(Vector2i(p[2], p[3])))
			return {"err": he} if he != "" else {}
		"ht_unlink":
			var h2 = world.building_at(Vector2i(p[0], p[1]))
			if h2 != null and h2.type.begins_with("hypertube"):
				h2.unlink()
			return {}
		"gl_link":
			# zwei Teile der Magnetbahn verbinden
			var g1 = world.building_at(Vector2i(p[0], p[1]))
			if g1 == null or not Data.is_rail(g1.type):
				return {}
			var ge: String = g1.connect_to(world.building_at(Vector2i(p[2], p[3])))
			return {"err": ge} if ge != "" else {}
		"gl_unlink":
			var g2 = world.building_at(Vector2i(p[0], p[1]))
			if g2 != null and Data.is_rail(g2.type):
				g2.unlink()
			return {}
		"fern_neu":
			var fs = world.fern.station(Vector2i(p[0], p[1]))
			var fe: String = world.fern.einsetzen(fs) if fs != null else "Hier ist keine Station"
			return {"err": fe, "inv": {str(p[2]): 1}} if fe != "" else {}
		"fern_ab":
			return {"inv": world.fern.entfernen(int(p[0]))}
		"fern_set":
			world.fern.aendern(int(p[0]), p[1])
			return {}
		"fern_wagen":
			return {"inv": world.fern.wagen(int(p[0]), 1 if int(p[1]) > 0 else -1)}
		"fern_weg":
			world.fern.weg_setzen(p)
			return {}
		"ht_ride":
			# jemand reist: beide Stationen laufen so lange mit
			for q in [Vector2i(p[0], p[1]), Vector2i(p[2], p[3])]:
				var h3 = world.building_at(q)
				if h3 != null and h3.type == "hypertube":
					h3.ride = maxf(h3.ride, clampf(float(p[4]), 0.0, 600.0))
			return {}
		"tp_unlink":
			var a2 = world.building_at(Vector2i(p[0], p[1]))
			if a2 != null and a2.type == "teleport_belt":
				a2.unlink()
			return {}
		"tp_swap":
			# Richtung der Verbindung umdrehen
			var a3 = world.building_at(Vector2i(p[0], p[1]))
			if a3 != null and a3.type == "teleport_belt":
				var m = a3.mate()
				if m != null:
					if a3.mode == "in":
						m.connect_to(a3)
					else:
						a3.connect_to(m)
				else:
					a3.mode = "out" if a3.mode == "in" else "in"
			return {}
		"orient":
			var b = world.building_at(Vector2i(p[0], p[1]))
			if b != null and Data.is_belt(b.type):
				b.dir = int(p[2])
				world.belts_dirty = true
			elif b != null and Data.is_inserter(b.type):
				b.dir = posmod(int(p[2]), 4)
			return {}
		"remove":
			var b = world.building_at(Vector2i(p[0], p[1]))
			if b == null or b.type in Data.UNANTASTBAR:
				return {}
			return {"inv": world.remove(b)}
		"deco":
			var t := Vector2i(p[0], p[1])
			var dv: int = world.deco_at(t)
			if dv == world.NO_DECO:
				return {}
			if Data.deco_is_busch(dv):
				# mit der Motorsense fällt alles im Umkreis
				var r := clampf(float(p[2]), 0.0, SENSE_R) if p.size() > 2 else 0.0
				var tiles := [t]
				for y in range(-int(r), int(r) + 1):
					for x in range(-int(r), int(r) + 1):
						if (x != 0 or y != 0) and Vector2(x, y).length() <= r + 0.3:
							tiles.append(t + Vector2i(x, y))
				return {"inv": world.schneiden(tiles)}
			world.remove_deco(t)
			return {"inv": world.ernte(t, dv)}
		"mine":
			var t := Vector2i(p[0], p[1])
			var rt: int = world.resource_type(t)
			if not Data.res_minable(rt, "hand"):
				return {}
			world.deplete(t, 1)
			world.on_produced(Data.RES_ITEM[rt], 1)
			return {"inv": {Data.RES_ITEM[rt]: 1}}
		"pickup":
			var b = world.building_at(Vector2i(p[0], p[1]))
			if b == null or not Data.is_belt(b.type):
				return {}
			var got := {}
			for n in int(p[2]):
				if b.items.is_empty():
					break
				var e: Dictionary = b.items.pop_front()
				b._rest_n = -1
				got[e["item"]] = got.get(e["item"], 0) + int(e["n"])
			return {"inv": got}
		"insert":
			var b = world.building_at(Vector2i(p[0], p[1]))
			var item: String = p[2]
			var n := 0
			if b != null and b.type == "container":
				n = b.rein(int(p[4]) if p.size() > 4 else 0, item, int(p[3]))
			elif b != null:
				b.pause.erase(item)
				while n < int(p[3]) and b.accepts(item) and b.insert(item):
					n += 1
			return {"inv": {item: int(p[3]) - n}, "n": n}
		"take":
			var b = world.building_at(Vector2i(p[0], p[1]))
			var got := {}
			if b != null and b.type == "container":
				# eine Ebene leeren, auf Wunsch nur eine Sorte
				var l: int = clampi(int(p[2]), 0, b.ebenen() - 1) if p.size() > 2 else 0
				for k in (b.lager[l].keys() if p.size() < 4 else [str(p[3])]):
					var m: int = b.raus(l, k, Data.CONT_CAP)
					if m > 0:
						got[k] = m
				return {"inv": got}
			var guard := 0
			while b != null and guard < 5000:
				guard += 1
				var outs: Array = b.outputs()
				if outs.is_empty() or not b.take(outs[0]):
					break
				got[outs[0]] = got.get(outs[0], 0) + 1
			return {"inv": got}
		"nimm":
			# aus einem Platz im Fenster entnehmen: [x, y, Gegenstand, Anzahl, Platz, Ebene]
			var b = world.building_at(Vector2i(p[0], p[1]))
			if b == null or b.type == "ship" or str(p[2]) == "":
				return {}
			var zahl := clampi(int(p[3]), 0, 5000)
			var nm: int = b.raus(clampi(int(p[5]), 0, b.ebenen() - 1), str(p[2]), zahl) if b.type == "container" else b.entnehmen(str(p[2]), zahl, str(p[4]))
			if nm > 0 and str(p[4]) != "Ausgang" and not b.type in ["container", "chest"]:
				b.pause[str(p[2])] = b.PAUSE           # sonst legen Band und Greifarm es gleich wieder hinein
			return {"inv": {p[2]: nm}} if nm > 0 else {}
		"tausch":
			# Wertmarken gegen Ware: p = [x, y, Nummer im Angebot]; die Marken sind schon bezahlt
			var ang: Array = Data.TAUSCH[int(p[2])] if int(p[2]) >= 0 and int(p[2]) < Data.TAUSCH.size() else []
			var vb = world.building_at(Vector2i(p[0], p[1]))
			if ang.is_empty() or vb == null or vb.type != "recycler" or not world.kennt(ang[0]):
				return {"err": "Das gibt es hier nicht", "inv": {"voucher": ang[2]} if not ang.is_empty() else {}}
			return {"inv": {ang[0]: ang[1]}}
		"recipe":
			var b = world.building_at(Vector2i(p[0], p[1]))
			if b == null or not b.type in Data.REZEPTER or b.recipe == p[2] or not str(p[2]) in Data.machine_recipes(b.type):
				return {}
			return {"inv": b.set_recipe(p[2])}
		"research":
			world.start_research(p[0], str(p[1]) if p.size() > 1 else "")
			return {}
		# ---------- Mehrspieler-Komfort ----------
		"marker_add":
			# p[0]: Marker (markers.gd); die Nummer vergibt der Server, alle führen in derselben Reihenfolge aus
			if world.markers.size() >= 300:
				return {"err": "Zu viele gemeinsame Marker"}
			var nm: Dictionary = world.Markers.clean(p[0])
			nm["id"] = world.Markers.next_id(world.markers)
			world.markers.append(nm)
			return {}
		"marker_set":
			for i in world.markers.size():
				if int(world.markers[i]["id"]) == int(p[0]):
					var ch: Dictionary = world.Markers.clean(p[1])
					ch["id"] = int(p[0])
					if ch["by"] == "":
						ch["by"] = world.markers[i]["by"]
					world.markers[i] = ch
			return {}
		"marker_del":
			for m in world.markers.duplicate():
				if int(m["id"]) == int(p[0]):
					world.markers.erase(m)
			return {}
		"task_add":
			world.tasks.append({"id": world._task_id, "text": str(p[0]).left(120), "done": false, "by": str(p[1])})
			world._task_id += 1
			if game != null and game.has_method("on_tasks_changed"):
				game.on_tasks_changed()
			return {}
		"task_toggle", "task_del":
			for t in world.tasks.duplicate():
				if int(t["id"]) == int(p[0]):
					if a == "task_del":
						world.tasks.erase(t)
					else:
						t["done"] = not t["done"]
						t["by"] = str(p[1]) if p.size() > 1 else t["by"]
			if game != null and game.has_method("on_tasks_changed"):
				game.on_tasks_changed()
			return {}
		# ---------- Gefahren & Entdeckungen ----------
		"loot":
			return world.hz.loot(Vector2i(p[0], p[1]))
		"shoot":
			if p[0] == "x":
				pass  # Fehlschuss: nur Munition verbraucht
			elif p[0] == "c":
				world.hz.damage_enemy({"kind": "creature", "id": int(p[1])}, float(p[2]))
			else:
				world.hz.damage_enemy({"kind": "nest", "id": Vector2i(int(p[1]), int(p[2]))}, float(p[3]))
			return {}
		"schuss":
			# p = [Munition, [["c", id, Schaden] | ["n", x, y, Schaden], …], [] | [x, y, x2, y2, Umkreis, Schaden]]
			for h in p[1]:
				if h[0] == "c":
					world.hz.damage_enemy({"kind": "creature", "id": int(h[1])}, float(h[2]))
				else:
					world.hz.damage_enemy({"kind": "nest", "id": Vector2i(int(h[1]), int(h[2]))}, float(h[3]))
			if p.size() > 2 and p[2].size() == 6:
				world.hz.rakete(Vector2(p[2][0], p[2][1]), Vector2(p[2][2], p[2][3]), float(p[2][4]), float(p[2][5]))
			return {}
		"destroy":
			var b = world.building_at(Vector2i(p[0], p[1]))
			if b == null or b.type in Data.UNANTASTBAR:
				return {}
			if b.type != "rover":
				world.geist_dazu(b.type, b.pos, b.dir, b.alles_einstellung())      # zum Wiederaufbau vormerken
			var dk: Array = world.kabel_an.get(b.pos, []).duplicate()
			world.remove(b)
			for k in dk:
				world.kabel_g[k] = true
			world.Kabel.putzen(world)
			world.hz.fx.emit("explosion", b.center_px(), b.size.x)
			if game != null and game.has_method("on_building_destroyed"):
				game.on_building_destroyed(b)
			return {}
		"nest_dead":
			world.hz.kill_nest(Vector2i(p[0], p[1]))
			return {}
		"survey":
			world.sv.ping(Vector2(float(p[0]), float(p[1])), float(p[2]), int(p[3]))
			return {}
		"bots_go":
			var n: int = world.sv.send_all()
			if n > 0:
				world.message.emit("%d Sonar-Roboter %s los" % [n, "fliegt" if n == 1 else "fliegen"])
				world.on_produced("survey_start", 1)
			else:
				world.message.emit("Sonar: " + world.sv.fertig_text())
			return {}
		"bots_auto":
			world.sv.auto = bool(p[0])
			world.sv._auto_t = 0.0
			world.message.emit("Sonar-Roboter erkunden jetzt selbst" if world.sv.auto else "Sonar-Roboter warten auf deinen Auftrag")
			if world.sv.auto:
				world.on_produced("survey_start", 1)
			return {}
		"bots_recall":
			world.sv.recall_all()
			world.message.emit("Sonar-Roboter kehren zur %s zurück" % Data.schiff)
			return {}
		"bot_add":
			var it := str(p[0])
			for k in world.sv.KINDS:
				if world.sv.KINDS[k]["item"] == it:
					world.sv.add_bot(k)
					world.message.emit(world.sv.KINDS[k]["name"] + " an Bord der " + Data.schiff)
					return {}
			return {"inv": {it: 1}}
		"weather":
			world.hz.set_weather(str(p[0]), float(p[1]))
			world.message.emit("Wetter: " + world.hz.WEATHER_NAMES.get(str(p[0]), "") + ("" if p[0] != "clear" else " – es klart auf"))
			return {}
		"strike":
			var r: Dictionary = world.hz.lightning(Vector2(float(p[0]), float(p[1])))
			world.hz.fx.emit("lightning", r["pos"], r["rod"])
			return {}
		"meteor":
			world.hz.fx.emit("meteor", Vector2(int(p[0]) * 32 + 16, int(p[1]) * 32 + 16), int(p[2]))
			world.hz.meteor(Vector2i(p[0], p[1]), int(p[2]))
			return {}
		"krater_weg":
			for e in p[0]:
				world.hz.krater_weg(Vector2i(int(e[0]), int(e[1])))
			return {}
		"bd_los":
			var hb = _zentrale(world, p)
			if hb != null and hb.type == "trupp":
				hb.ev_los_wer(p)
			elif hb != null and hb.type == "drone_hub":
				hb.ev_los(str(p[2]), p[3], p[4], float(p[5]), p[6], p[7], str(p[8]))
			return {}
		"bd_da":
			var hd = _zentrale(world, p)
			if hd == null or not hd.type in ["drone_hub", "trupp"]:
				return {}
			var f: Dictionary = hd.ev_da(int(p[2]))
			if f.is_empty() or hd.type == "trupp" and hd.angekommen(f):
				return {}
			var ok := true
			match f["a"]:
				"bau":
					var x: Array = f["x"]
					var bq := Vector2i(int(x[1]), int(x[2]))
					ok = not f["i"].is_empty() and (world.can_place(str(x[0]), bq, int(x[3])) == "" or world.upgradable(str(x[0]), bq, int(x[3])) != null)
					if ok:
						exec(world, game, "place", x)
				"kabel":
					var fk := Vector4i(int(f["x"][0]), int(f["x"][1]), int(f["x"][2]), int(f["x"][3]))
					ok = not f["i"].is_empty() and world.Kabel.fehler(world, world.Kabel.von(fk), world.Kabel.nach(fk)) == ""
					if ok:
						world.Kabel.dazu(world, fk)
				"teil":
					ok = not f["i"].is_empty() and int(world.bau.build([f["x"]]).get("n", 0)) > 0
				"pflege":
					var pb = world.building_at(Vector2i(int(f["x"][0]), int(f["x"][1])))
					if pb != null:
						pb.hp = minf(pb.max_hp(), pb.hp + pb.max_hp() * 0.35)
				"bring":
					ok = game == null or not game.has_method("on_lieferung") or game.on_lieferung(f)
			if not ok:
				for i in f["i"]:
					hd.add_to(hd.rest, i, int(f["i"][i]))
			if game != null and f["a"] in ["bau", "teil", "kabel"]:
				Sfx.play_at("drohne_baut", Vector2(float(f["z"][0]), float(f["z"][1])) * 32.0, 0.7, 0.12)
			f["i"] = {}
			return {}
		"bring":
			# Wunschliste: p = [Zentrale x, y, Lager x, y, Gegenstand, Anzahl, Spieler, Ziel x, Ziel y]
			var hz_ = world.building_at(Vector2i(p[0], p[1]))
			if hz_ == null or hz_.type != "drone_hub" or not hz_.liefern or hz_.daheim() <= 0:
				return {}
			hz_.ev_los("bring", [p[2], p[3]], [float(p[7]), float(p[8])], world.height_at(Vector2(float(p[7]), float(p[8]))), {str(p[4]): clampi(int(p[5]), 1, hz_.TRAGLAST)}, int(p[6]), "b")
			return {}
		"station":
			world.station_fertig(int(p[0]))
			return {}
		"alt":
			# alternatives Rezept: der Datenkern ist schon bezahlt
			return {} if world.alt_freischalten(str(p[0])) else {"inv": {"data_core": 1}, "err": "Dieses Rezept ist schon freigeschaltet"}
		"launch":
			world.on_produced("aurora_start", 1)
			if game != null and game.has_method("launch_ship"):
				game.launch_ship()
			return {}
	return {}


## Drohnenzentrale an einer Kachel oder ein Arbeitstrupp der Bewohner (heimat/trupp.gd)
static func _zentrale(world, p: Array):
	if int(p[0]) == -999999:
		return world.heimat.trupps[int(p[1])] if world.heimat != null else null
	return world.building_at(Vector2i(int(p[0]), int(p[1])))


static func _dazu(d: Dictionary, was: Dictionary) -> void:
	for k in was:
		d[k] = int(d.get(k, 0)) + int(was[k])


## Kosten, die der Auslöser vorab zahlt (damit nichts doppelt verbaut wird)
static func prepay(a: String, p: Array) -> Dictionary:
	match a:
		"place":
			return {p[0]: -1}
		"viele":
			var su := {}
			for e in p[0]:
				if e is Array and e.size() >= 4 and Data.buildings.has(str(e[0])) and not str(e[0]) in Data.UNANTASTBAR:
					su[e[0]] = int(su.get(e[0], 0)) - 1
			return su
		"bau":
			var sum := {}
			for e in p[0]:
				if not e is Array or e.size() < 9:
					continue
				var c: Dictionary = preload("res://scripts/bau/bauwerk.gd").cost(str(e[0]))
				for i in c:
					sum[i] = sum.get(i, 0) - int(c[i])
			return sum
		"insert", "modul":
			return {p[2]: -int(p[3])}
		"kabel":
			return {"copper_cable": -int(p[1])}
		"fern_neu":
			return {str(p[2]): -1}
		"fern_wagen":
			return {"rail_wagon": -1} if int(p[1]) > 0 else {}
		"tausch":
			return {"voucher": -int(Data.TAUSCH[int(p[2])][2])} if int(p[2]) >= 0 and int(p[2]) < Data.TAUSCH.size() else {}
		"tier_futter":
			return {str(p[2]): -1} if str(p[2]) != "" else {}
		"shoot":
			return {"ammo": -1}
		"schuss":
			return {str(p[0]): -1} if str(p[0]) != "" else {}
		"alt":
			return {"data_core": -1}
		"bot_add":
			return {str(p[0]): -1}
	return {}
