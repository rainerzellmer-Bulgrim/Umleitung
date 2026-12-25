class_name Street
extends RefCounted

const AREA := Vector2(1280, 540)
const WALLS := [
	Rect2(29,40,208,114), Rect2(349,42,196,123),
	Rect2(751,24,181,96), Rect2(1011,23,230,78),
	Rect2(34,220,212,90), Rect2(356,209,187,94),
	Rect2(760,215,196,85), Rect2(1045,232,193,85),
	Rect2(385,433,181,89), Rect2(740,431,216,89)
]
const GATE := Rect2(265, 238, 65, 87)
const BOARDS := [Vector2(671,414),Vector2(296,380)]
const CONTACT := Vector2(1068,154)
const EXTRACT := Vector2(88,455)
const SHIFT_CONTACT := Vector2(296,181)
const SHIFT_EXTRACT := Vector2(1110,154)
const SHIFT_START := Vector2(1100,425)
const SHIFT_CYCLES := [
	[Vector2(855,178),Vector2(1020,174),Vector2(1000,323),Vector2(980,392),Vector2(697,389),Vector2(704,168)],
	[Vector2(307,104),Vector2(300,190),Vector2(310,343),Vector2(320,410)],
	[Vector2(627,120),Vector2(630,210),Vector2(567,200),Vector2(561,108)]
]
const SHIFT_RELEASED_CYCLES := [
	SHIFT_CYCLES[0],
	[Vector2(320,410),Vector2(445,389),Vector2(515,391),Vector2(320,389)],
	SHIFT_CYCLES[2]
]
const FINAL_RELAY := Vector2(296,181)
const FINAL_PUBLIC := Vector2(675,178)
const FINAL_COUNCIL := Vector2(1002,414)
const FINAL_EXTRACT := Vector2(1180,455)
const FINAL_CLOSED_CYCLES := [
	[Vector2(1030,174),Vector2(1120,174),Vector2(998,323),Vector2(979,365),Vector2(858,389),Vector2(862,173)],
	[Vector2(305,104),Vector2(290,162),Vector2(300,190),Vector2(300,104)],
	[Vector2(987,470),Vector2(1185,470),Vector2(1200,397),Vector2(995,389)]
]
const FINAL_OPEN_CYCLES := [
	FINAL_CLOSED_CYCLES[0],
	[Vector2(305,190),Vector2(305,220),Vector2(305,345),Vector2(300,190)],
	FINAL_CLOSED_CYCLES[2]
]
const FINAL_REDIRECT_CYCLES := [
	FINAL_CLOSED_CYCLES[0],
	[Vector2(320,410),Vector2(445,389),Vector2(515,391),Vector2(320,389)],
	FINAL_CLOSED_CYCLES[2]
]
const MISSIONS := ["last_connection","shift_change","line_break"]
const CREW := ["Nika","Ivo","Tessa","Rook"]
const ROLES := ["Scout","Netz","Sanität","Schutz"]
const MODULE_IDS := ["sprint","network","medic","shield"]
const MODULE_NAMES := ["Sprintlink","Stadtlink","Rettungsmodul","Schutzschicht"]
const MODULE_DESCRIPTIONS := [
	"Nika bewegt sich 20 % schneller.",
	"Ivo verkürzt den Tram-Abstand auf 7,5 s.",
	"Tessa heilt einmal einen nahen Verletzten.",
	"Rook startet mit 35 zusätzlichen LP."
]
const CYCLES := [
	[Vector2(862,173),Vector2(1030,174),Vector2(998,323),Vector2(979,365),Vector2(697,365),Vector2(704,168)],
	[Vector2(1002,415),Vector2(1176,389),Vector2(1202,475),Vector2(1001,469)],
	[Vector2(627,120),Vector2(630,210),Vector2(567,200),Vector2(561,108)]
]

var mission := "last_connection"
var prior_shift := "closed"
var loadout: Array[String] = []
var medic_used := false
var medic_target := -1
var medic_at := -99.0
var relay_charge := 0.0
var pending_choice := ""
var final_choice := ""
var redirected := false
var nav := AStarGrid2D.new()
var agents: Array[Dictionary] = []
var officers: Array[Dictionary] = []
var residents: Array[Dictionary] = []
var civilian_paths := [
	[Vector2(15,182), Vector2(1240,185)],
	[Vector2(14,389), Vector2(1259,389)],
	[Vector2(608,15), Vector2(606,529)],
	[Vector2(990,15), Vector2(1004,529)]
]
var t := 0.0
var state := "brief"
var paused := false
var joined := false
var escorted := Vector2.ZERO
var contact_path: PackedVector2Array = []
var contact_refresh := 0.0
var selected := -1
var target := -1
var risk_until := 0.0
var incidents := 0
var tram_call := -99.0
var market_open := false
var events: Array[String] = []
var fx: Array[Dictionary] = []
var switches := 0
var dest := Vector2(-1,-1)
var dest_at := -99.0
var scatter := 0.0
var _rng := RandomNumberGenerator.new()

func _init(id: String="last_connection", previous: String="closed", modules: Array=[]) -> void:
	mission = id if id in MISSIONS else MISSIONS[0]
	prior_shift = previous if previous in ["released","closed"] else "closed"
	loadout=normalize_modules(modules,2)
	reset()

static func normalize_modules(value: Variant, limit: int) -> Array[String]:
	var result: Array[String]=[]
	if not value is Array:
		return result
	for id in value:
		if result.size()>=clampi(limit,0,2):
			break
		if id is String and id in MODULE_IDS and id not in result:
			result.append(id)
	return result

static func max_health(i: int, modules: Array) -> float:
	return 105.0 if i<3 else (173.0 if "shield" in modules else 138.0)

func agent_speed(i: int) -> float:
	return 152.4 if i==0 and "sprint" in loadout else 127.0

func tram_interval() -> float:
	return 7.5 if "network" in loadout and agents.size()>1 and agents[1].hp>0 else 10.0

func try_medic() -> bool:
	if medic_used or "medic" not in loadout or agents[2].hp<=0:
		return false
	var candidate := -1
	var lowest := 0.56
	for i in range(agents.size()):
		var a: Dictionary = agents[i]
		var fraction: float = a.hp/a.max
		if a.hp>0 and fraction<=0.55 and fraction<lowest and agents[2].p.distance_to(a.p)<=65:
			lowest=fraction
			candidate=i
	if candidate<0:
		return false
	var recipient: Dictionary=agents[candidate]
	recipient.hp=minf(recipient.max,recipient.hp+35.0)
	medic_used=true
	medic_target=candidate
	medic_at=t
	events.append("medic")
	return true

func is_shift() -> bool:
	return mission=="shift_change"

func is_final() -> bool:
	return mission=="line_break"

func contact() -> Vector2:
	if is_final():
		return FINAL_RELAY
	return SHIFT_CONTACT if is_shift() else CONTACT

func extraction() -> Vector2:
	if is_final():
		return FINAL_EXTRACT
	return SHIFT_EXTRACT if is_shift() else EXTRACT

func contact_name() -> String:
	return "Mara" if is_shift() else "Tavi"

func patrols() -> Array:
	if is_final():
		if redirected:
			return FINAL_REDIRECT_CYCLES
		return FINAL_OPEN_CYCLES if prior_shift=="released" else FINAL_CLOSED_CYCLES
	if is_shift():
		return SHIFT_RELEASED_CYCLES if market_open else SHIFT_CYCLES
	return CYCLES

func resident_count() -> int:
	return 62 if is_shift() or (is_final() and prior_shift=="released") else 38

func visible_residents() -> int:
	return 38 if is_shift() and not market_open else resident_count()

func all_at_extraction() -> bool:
	var alive := 0
	for a in agents:
		if a.hp>0:
			alive += 1
			if a.p.distance_to(extraction())>78:
				return false
	return alive>0

func extraction_count() -> Vector2i:
	var result := Vector2i.ZERO
	for a in agents:
		if a.hp>0:
			result.y+=1
			if a.p.distance_to(extraction())<=78:
				result.x+=1
	return result

func reset() -> void:
	t = 0.0
	state = "brief"
	paused = false
	joined = false
	escorted = contact()
	contact_refresh = 0.0
	contact_path.clear()
	selected = -1
	target = -1
	risk_until = 0.0
	incidents = 0
	tram_call = -99.0
	market_open = is_final() and prior_shift=="released"
	relay_charge=0
	pending_choice=""
	final_choice=""
	redirected=false
	medic_used=false
	medic_target=-1
	medic_at=-99.0
	switches = 0
	dest = Vector2(-1,-1)
	dest_at = -99.0
	scatter = 0.0
	events.clear()
	fx.clear()
	residents.clear()
	agents.clear()
	officers.clear()
	_rng.seed = 7134
	for i in range(4):
		agents.append({"p": (SHIFT_START if is_shift() else Vector2(143,421)) + Vector2((i % 2)*30,(i / 2)*22), "hp": max_health(i,loadout),
			"max":max_health(i,loadout),"path":PackedVector2Array(),"goal":Vector2(-1,-1),"shot":0.0,"hit":-2.0,"pace":0.0})
	for i in range(patrols().size()):
		officers.append({"p": patrols()[i][0],"hp":78.0,"max":78.0,"k":1,"path":PackedVector2Array(),"shot":2.0+i,"hit":-2.0})
	for i in range(resident_count()):
		residents.append({"l":i%4, "u":_rng.randf(), "dir":1 if i>=38 or i%3>0 else -1, "pace":_rng.randf_range(0.025,0.07), "bias":_rng.randf_range(-10,10), "tone":i%6})
	rebuild()

func rebuild() -> void:
	nav.region = Rect2i(0,0,64,27)
	nav.cell_size = Vector2(20,20)
	nav.offset = Vector2(10,10)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for y in range(27):
		for x in range(64):
			var id := Vector2i(x,y)
			nav.set_point_solid(id, blocked_static(nav.get_point_position(id)))

func blocked_static(p: Vector2) -> bool:
	for w: Rect2 in WALLS:
		if w.grow(8).has_point(p):
			return true
	return not market_open and GATE.grow(7).has_point(p)

func point_cell(p: Vector2) -> Vector2i:
	var cell := Vector2i(clampf(floorf(p.x/20),0,63),clampf(floorf(p.y/20),0,26))
	if not nav.is_point_solid(cell):
		return cell
	for rad in range(1,8):
		var best := Vector2i(-1,-1)
		var dist := INF
		for x in range(cell.x-rad,cell.x+rad+1):
			for y in range(cell.y-rad,cell.y+rad+1):
				if not nav.is_in_bounds(x,y) or nav.is_point_solid(Vector2i(x,y)):
					continue
				var z := Vector2i(x,y)
				var s := nav.get_point_position(z).distance_squared_to(p)
				if s < dist:
					dist = s
					best = z
		if best.x >= 0:
			return best
	return Vector2i(-1,-1)

func route(a: Vector2,b: Vector2) -> PackedVector2Array:
	var start := point_cell(a)
	var end := point_cell(b)
	if start.x < 0 or end.x < 0:
		return PackedVector2Array()
	var p := nav.get_point_path(start,end)
	if not p.is_empty():
		p.remove_at(0)
	if not blocked_static(b):
		p.append(b)
	return p

func dispatch(p: Vector2) -> void:
	if state != "active":
		return
	target = -1
	if is_final():
		pending_choice=""
	dest = p
	dest_at = t
	var offsets := [Vector2(-15,-12), Vector2(15,-12),Vector2(-15,12),Vector2(15,12)]
	for i in range(agents.size()):
		var a: Dictionary = agents[i]
		if a.hp > 0 and (selected < 0 or i == selected):
			var offset: Vector2 = offsets[i] if selected < 0 else Vector2.ZERO
			a.goal = p + offset
			a.path = route(a.p,a.goal)
	events.append("order")

func choose_terminal(choice: String) -> bool:
	if not is_final() or state!="active" or not joined or final_choice!="" or not choice in ["public","council"]:
		return false
	dispatch(FINAL_PUBLIC if choice=="public" else FINAL_COUNCIL)
	pending_choice=choice
	return true

func regroup() -> void:
	var sum := Vector2.ZERO
	var n := 0
	for a in agents:
		if a.hp > 0:
			sum += a.p
			n += 1
	selected = -1
	if n > 0:
		dispatch(sum/float(n))

func tram() -> Rect2:
	var dt := t-tram_call
	if dt < 1.15 or dt > 6.95:
		return Rect2()
	return Rect2(Vector2(1380 - (dt-1.15)*280,331),Vector2(230,49))

func visible(a: Vector2,b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b)/9.0)
	var train := tram()
	for k in range(1,steps):
		var p := a.lerp(b,float(k)/steps)
		if blocked_static(p) or (train.has_area() and train.grow(2).has_point(p)):
			return false
	return true

func press_city(i: int) -> bool:
	if state != "active":
		return false
	if i == 0:
		if t-tram_call < tram_interval():
			return false
		tram_call = t
		events.append("tram")
	elif is_final():
		if redirected:
			return false
		redirected=true
		officers[1].path=PackedVector2Array()
		officers[1].k=0
		events.append("redirect")
	else:
		if market_open:
			return false
		market_open = true
		rebuild()
		scatter = t+9.0
		for a in agents:
			if a.hp > 0 and a.goal.x >= 0:
				a.path = route(a.p,a.goal)
		if is_shift():
			# The depot opens; its patrol takes over the worker corridor.
			officers[1].path=PackedVector2Array()
			officers[1].k=0
			for worker in range(38,residents.size()):
				residents[worker].u=float(worker-38)/24.0*0.12
				residents[worker].dir=1
		events.append("market")
	switches += 1
	return true

func point_person(i: int) -> Vector2:
	var a: Dictionary = residents[i]
	if (is_shift() or is_final()) and i>=38:
		# Two streams leave the depot and cross the southern concourse.
		var u: float = a.u
		var p := Vector2(296,326).lerp(Vector2(296,389),u/0.18) if u<0.18 else Vector2(296,389).lerp(Vector2(1245,389),(u-0.18)/0.82)
		if is_final() and not redirected:
			p=Vector2(296,326).lerp(Vector2(296,181),u/0.23) if u<0.23 else Vector2(296,181).lerp(Vector2(1245,181),(u-0.23)/0.77)
		return p+Vector2(0,float(a.bias))
	var path: Array = civilian_paths[a.l]
	var start: Vector2 = path[0]
	var end: Vector2 = path[1]
	var p := start.lerp(end,a.u)
	if (market_open or redirected) and a.l == 1 and p.x >= 252 and p.x <= 428:
		p.y -= sin(clampf((p.x-252)/176,0,1)*PI)*63
	if a.l == 2:
		p.x += float(a.bias)
	else:
		p.y += float(a.bias)
	return p

func walk(a: Dictionary, speed: float, dt: float) -> void:
	var path: PackedVector2Array = a.path
	if path.is_empty():
		return
	var p: Vector2 = a.p
	var wanted := p.move_toward(path[0],speed*dt)
	var train := tram()
	if train.has_area() and train.grow(7).has_point(wanted) and not train.grow(7).has_point(p):
		return
	a.p = wanted
	if a.has("pace"):
		a.pace += p.distance_to(wanted)
	if wanted.distance_squared_to(path[0]) < 0.15:
		path.remove_at(0)
		a.path = path

func shoot(from: Dictionary,to: Dictionary,team: bool,damage: float) -> void:
	to.hp = maxf(0,to.hp-damage)
	to.hit = t
	fx.append({"a":from.p,"b":to.p,"color":Color("#8af5d9") if team else Color("#ff8f86"),"until":t+0.12})
	events.append("shot")

func near_agent(p: Vector2, radius: float) -> bool:
	for a in agents:
		if a.hp>0 and a.p.distance_to(p)<radius:
			return true
	return false

func _final_objective(dt: float) -> void:
	if not joined:
		if near_agent(FINAL_RELAY,36):
			relay_charge=minf(3.0,relay_charge+dt)
		else:
			relay_charge=0.0
		if relay_charge>=3.0:
			joined=true
			events.append("archive")
		return
	if final_choice=="":
		if pending_choice!="" and near_agent(FINAL_PUBLIC if pending_choice=="public" else FINAL_COUNCIL,36):
			final_choice=pending_choice
			pending_choice=""
			events.append("decision")
		return
	if all_at_extraction():
		state="win"
		events.append("win")

func _contact(dt: float) -> void:
	if is_final():
		_final_objective(dt)
		return
	if not joined:
		for a in agents:
			if a.hp > 0 and a.p.distance_to(contact()) < 33.0:
				joined = true
				events.append("joined")
				break
		return
	var closest: Dictionary = {}
	var distance := INF
	for a in agents:
		if a.hp <= 0:
			continue
		var m: float = escorted.distance_squared_to(a.p)
		if m < distance:
			distance = m
			closest = a
	if closest.is_empty():
		return
	var near: Vector2 = closest.p
	if escorted.distance_to(near) > 27.0:
		if t >= contact_refresh:
			contact_refresh = t+0.24
			contact_path = route(escorted,near)
		var row := {"p":escorted,"path":contact_path}
		walk(row,91,dt)
		escorted = row.p
		contact_path = row.path
	if escorted.distance_to(extraction()) < 48 and (not is_shift() or all_at_extraction()):
		state = "win"
		events.append("win")

func update(dt: float) -> void:
	if state != "active" or paused:
		return
	dt = clampf(dt,0,0.06)
	t += dt
	for a in residents:
		a.u = fposmod(a.u+a.dir*a.pace*dt*(1.9 if t<risk_until else 1.0),1.0)
	for i in range(agents.size()):
		if agents[i].hp > 0:
			walk(agents[i],agent_speed(i),dt)
	for i in range(officers.size()):
		var o: Dictionary = officers[i]
		if o.hp <= 0:
			continue
		var seen := {}
		var distance := 185.0 if t < risk_until else 125.0
		for a in agents:
			var r: float = a.p.distance_to(o.p)
			if a.hp > 0 and r < distance and visible(a.p,o.p):
				distance = r
				seen = a
		if not seen.is_empty():
			if t >= risk_until:
				incidents += 1
				events.append("alarm")
			risk_until = t+3.0
			if t >= float(o.shot):
				shoot(o,seen,false,11)
				o.shot = t+0.74
		else:
			if o.path.is_empty():
				var track: Array = patrols()[i]
				o.path = route(o.p,track[int(o.k)])
				o.k = (o.k+1)%track.size()
			walk(o,70,dt)
	for a in agents:
		if a.hp <= 0 or t < float(a.shot):
			continue
		var pick := -1
		var distance := 152.0
		for i in range(officers.size()):
			var o: Dictionary = officers[i]
			var r: float = a.p.distance_to(o.p)
			if o.hp <= 0 or r > 165.0 or not visible(a.p,o.p):
				continue
			if i == target:
				pick = i
				break
			if r < distance:
				distance = r
				pick = i
		if pick >= 0 and (t<risk_until or pick==target):
			shoot(a,officers[pick],true,14 if a==agents[3] else 11)
			a.shot = t+0.62
	fx = fx.filter(func(f): return f.until > t)
	try_medic()
	_contact(dt)
	var alive := 0
	for a in agents:
		alive += int(a.hp > 0)
	if state!="win" and (alive == 0 or t > 165):
		state = "lose"
		events.append("lose")
