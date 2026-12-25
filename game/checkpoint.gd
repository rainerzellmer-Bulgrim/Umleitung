extends RefCounted
## A versioned, bounded JSON save. No objects are deserialized from disk.
const G := preload("res://street.gd")
const PATH := "user://umleitung_mission.json"
const VERSION := 1
const MAX_BYTES := 262144
const MAX_POINTS := 1800

static func vec(p: Vector2) -> Array:
	return [p.x,p.y]

static func points(path: PackedVector2Array) -> Array:
	var result := []
	for p in path:
		result.append(vec(p))
	return result

static func capture(w) -> Dictionary:
	var agents := []
	for a in w.agents:
		agents.append({"p":vec(a.p),"hp":a.hp,"path":points(a.path),"goal":vec(a.goal),"shot":a.shot,"hit":a.hit,"pace":a.pace})
	var officers := []
	for o in w.officers:
		officers.append({"p":vec(o.p),"hp":o.hp,"path":points(o.path),"k":o.k,"shot":o.shot,"hit":o.hit})
	return {"version":VERSION,"mission":w.mission,"t":w.t,"joined":w.joined,
		"escorted":vec(w.escorted),"contact_path":points(w.contact_path),"contact_refresh":w.contact_refresh,
		"selected":w.selected,"target":w.target,"risk_until":w.risk_until,"incidents":w.incidents,
		"tram_call":w.tram_call,"market_open":w.market_open,"switches":w.switches,
		"dest":vec(w.dest),"dest_at":w.dest_at,"scatter":w.scatter,"agents":agents,"officers":officers,
		"residents":w.residents.map(func(a):return a.u),
		"loadout":w.loadout.duplicate(),"medic_used":w.medic_used,"prior_shift":w.prior_shift,"relay_charge":w.relay_charge,"pending_choice":w.pending_choice,"final_choice":w.final_choice,"redirected":w.redirected}

static func number(v: Variant, lo: float, hi: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

static func integer(v: Variant, lo: int, hi: int) -> bool:
	return number(v,lo,hi) and floorf(float(v))==float(v)

static func pos(v: Variant) -> bool:
	# Team commands near an edge include a small formation offset.
	return v is Array and v.size()==2 and number(v[0],-32,G.AREA.x+32) and number(v[1],-32,G.AREA.y+32)

static func path_ok(v: Variant) -> bool:
	if not v is Array or v.size()>MAX_POINTS:
		return false
	for p in v:
		if not pos(p):
			return false
	return true

static func unpack_pos(v: Array) -> Vector2:
	return Vector2(v[0],v[1])

static func unpack_path(v: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in v:
		result.append(unpack_pos(p))
	return result

static func valid(d: Variant) -> bool:
	if not d is Dictionary or d.get("version")!=VERSION or not d.get("mission") in G.MISSIONS:
		return false
	if not number(d.get("t"),0,165):
		return false
	var t: float = d.t
	var modules: Variant=d.get("loadout",[])
	if not modules is Array or modules!=G.normalize_modules(modules,2):
		return false
	var spent: Variant=d.get("medic_used",false)
	if not spent is bool or (spent and "medic" not in modules):
		return false
	var shift: bool = d.mission=="shift_change"
	var finale: bool = d.mission=="line_break"
	var tracks: Array = G.FINAL_CLOSED_CYCLES if finale else (G.SHIFT_CYCLES if shift else G.CYCLES)
	if finale:
		if not d.get("prior_shift") in ["released","closed"] or not number(d.get("relay_charge"),0,3) or not d.get("redirected") is bool:
			return false
		for k in ["pending_choice","final_choice"]:
			if not d.get(k) in ["","public","council"]:
				return false
		if d.get("market_open")!=(d.prior_shift=="released") or d.get("joined")!=(d.relay_charge>=3):
			return false
		if (d.pending_choice!="" or d.final_choice!="") and not d.joined:
			return false
		if d.pending_choice!="" and d.final_choice!="":
			return false
	for k in ["joined","market_open"]:
		if not d.get(k) is bool:
			return false
	for k in ["escorted","dest"]:
		if not pos(d.get(k)):
			return false
	for k in ["contact_refresh","risk_until","tram_call","dest_at","scatter"]:
		if not number(d.get(k),-99,t+10):
			return false
	if not path_ok(d.get("contact_path")) or not integer(d.get("selected"),-1,3) or not integer(d.get("target"),-1,2):
		return false
	if not integer(d.get("incidents"),0,10000) or not integer(d.get("switches"),0,10000):
		return false
	if not d.get("agents") is Array or d.agents.size()!=4 or not d.get("officers") is Array or d.officers.size()!=tracks.size():
		return false
	var alive := false
	for i in range(4):
		var a: Variant = d.agents[i]
		if not actor_ok(a,G.max_health(i,modules),t) or not pos(a.get("goal")) or not number(a.get("pace"),0,100000):
			return false
		alive = alive or a.hp>0
	if not alive:
		return false
	for i in range(tracks.size()):
		var o: Variant = d.officers[i]
		if not actor_ok(o,78,t) or not integer(o.get("k"),0,tracks[i].size()-1):
			return false
	if not d.get("residents") is Array or d.residents.size()!=(62 if shift or (finale and d.prior_shift=="released") else 38):
		return false
	for u in d.residents:
		if not number(u,0,1):
			return false
	return true

static func actor_ok(a: Variant, max_hp: float, t: float) -> bool:
	return a is Dictionary and pos(a.get("p")) and number(a.get("hp"),0,max_hp) and path_ok(a.get("path")) and number(a.get("shot"),0,t+5) and number(a.get("hit"),-2,t)

static func restore(d: Variant):
	if not valid(d):
		return null
	var w = G.new(d.mission,d.get("prior_shift","closed"),d.get("loadout",[]))
	w.medic_used=d.get("medic_used",false)
	if w.is_final():
		w.relay_charge=float(d.relay_charge)
		w.pending_choice=d.pending_choice
		w.final_choice=d.final_choice
		w.redirected=d.redirected
	w.state="active"
	w.paused=true
	for k in ["t","contact_refresh","risk_until","tram_call","dest_at","scatter"]:
		w.set(k,float(d[k]))
	for k in ["selected","target","incidents","switches"]:
		w.set(k,int(d[k]))
	w.joined=d.joined
	w.market_open=d.market_open
	w.escorted=unpack_pos(d.escorted)
	w.dest=unpack_pos(d.dest)
	w.contact_path=unpack_path(d.contact_path)
	w.rebuild()
	for i in range(4):
		var a: Dictionary = d.agents[i]
		restore_actor(w.agents[i],a)
		w.agents[i].goal=unpack_pos(a.goal)
		w.agents[i].pace=float(a.pace)
	for i in range(w.officers.size()):
		restore_actor(w.officers[i],d.officers[i])
		w.officers[i].k=int(d.officers[i].k)
	for i in range(w.residents.size()):
		w.residents[i].u=float(d.residents[i])
	return w

static func restore_actor(target: Dictionary, a: Dictionary) -> void:
	target.p=unpack_pos(a.p)
	target.path=unpack_path(a.path)
	for k in ["hp","shot","hit"]:
		target[k]=float(a[k])

static func write(w, path: String=PATH) -> bool:
	if w.state!="active":
		return false
	var data := capture(w)
	if not valid(data):
		return false
	var payload := JSON.stringify(data,"",true,true)
	if payload.to_utf8_buffer().size()>MAX_BYTES:
		return false
	var temp := path+".tmp"
	var f := FileAccess.open(temp,FileAccess.WRITE)
	if not f:
		return false
	f.store_string(payload)
	f.flush()
	var err := f.get_error()
	f.close()
	if err!=OK:
		return false
	# Rename in the same directory: a process death leaves the previous
	# complete snapshot or the new one; incomplete temp files are ignored.
	return DirAccess.rename_absolute(temp,path)==OK

static func read(path: String=PATH):
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:
		return null
	var json := JSON.new()
	if json.parse(f.get_as_text())!=OK:
		return null
	return restore(json.data)

static func clear(path: String=PATH) -> bool:
	var ok := true
	for candidate in [path,path+".tmp"]:
		if FileAccess.file_exists(candidate):
			ok = (DirAccess.remove_absolute(candidate)==OK) and ok
	return ok
