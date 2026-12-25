extends Node2D

const G := preload("res://street.gd")
const CHECKPOINT := preload("res://checkpoint.gd")
const BACKDROP := preload("res://backdrop.gd")
const BG := Color("#121828")
const INK := Color("#e6edf9")
const MUTED := Color("#b4c3db")
const MINT := Color("#99f3d9")
const GOLD := Color("#ffd097")
const ROSE := Color("#ffaaa0")
const AGENT_COL := [Color("#b7aaff"),Color("#ffd09a"),Color("#95ead0"),Color("#90c9ff")]
const CIV := [Color("#cba58b"),Color("#a6bacf"),Color("#cbb2cd"),Color("#819fae"),Color("#d2b88a"),Color("#9eaaa5")]
const HUD_Y := 606.0
const START := Rect2(442,497,396,76)
const PREVIOUS := Rect2(205,497,218,76)
const NEXT := Rect2(857,497,218,76)
const NOTICES := Rect2(19,615,200,88)
const ARMORY := Rect2(1045,615,219,88)
const ARMORY_CLOSE := Rect2(475,601,330,75)
const CLOSE_NOTICE := Rect2(905,555,200,58)
const SAVE := "user://umleitung_test_v1.json"
var world = G.new()
var font := ThemeDB.fallback_font
var note := ""
var wall_clock := 0.0
var muted := false
var best := INF
var best_shift := INF
var best_final := INF
var equipped: Array[String] = []
var armory_open := false
var armory_note := ""
var last_final_choice := ""
var unlocked := false
var last_shift_choice := ""
var backdrop: Node2D
var notice_panel: Panel
var notice_text: RichTextLabel
var sounds: Dictionary = {}
var last_shot := -1.0
var _last_event_at := 0.0
var checkpoint_path := CHECKPOINT.PATH
var record_path := SAVE
var checkpoint_elapsed := 0.0
var restored := false

func _ready() -> void:
	backdrop = BACKDROP.new()
	backdrop.z_index = -2
	add_child(backdrop)
	build_notices()
	for s in ["order","shot","market","tram","joined","alarm","win"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/"+s+".wav")
		p.volume_db = -13.0 if s=="shot" else -7.0
		add_child(p)
		sounds[s] = p
	var file := FileAccess.open(record_path,FileAccess.READ)
	if file:
		var record = JSON.parse_string(file.get_as_text())
		if record is Dictionary:
			var b = record.get("time",0)
			if (b is float or b is int) and b > 0 and b < 166:
				best = float(b)
			muted = record.get("quiet",false) == true
			b = record.get("shift_time",0)
			if (b is float or b is int) and b > 0 and b < 166:
				best_shift = float(b)
			unlocked = record.get("unlocked",false)==true or best<INF or best_shift<INF
			if record.get("shift_choice","") in ["released","closed"]:
				last_shift_choice=record.shift_choice
			b=record.get("final_time",0)
			if (b is float or b is int) and b>0 and b<166:
				best_final=float(b)
			if record.get("final_choice","") in ["public","council"]:
				last_final_choice=record.final_choice
			equipped=G.normalize_modules(record.get("loadout",[]),module_slots())

	var previous = CHECKPOINT.read(checkpoint_path)
	if previous:
		world = previous
		unlocked = unlocked or world.is_shift() or world.is_final()
		refresh_backdrop()
		restored = true
		msg("Einsatz wiederhergestellt. Tippe auf Weiter.")
	elif FileAccess.file_exists(checkpoint_path):
		CHECKPOINT.clear(checkpoint_path)
		msg("Der letzte Einsatz konnte nicht wiederhergestellt werden.")

func build_notices() -> void:
	notice_panel=Panel.new()
	notice_panel.position=Vector2(150,90)
	notice_panel.size=Vector2(980,540)
	notice_panel.z_index=20
	var style := StyleBoxFlat.new()
	style.bg_color=Color("#19243a")
	style.border_color=MINT
	style.set_border_width_all(2)
	notice_panel.add_theme_stylebox_override("panel",style)
	add_child(notice_panel)
	notice_text=RichTextLabel.new()
	notice_text.position=Vector2(26,22)
	notice_text.size=Vector2(928,428)
	notice_text.add_theme_font_size_override("normal_font_size",22)
	notice_text.scroll_active=true
	notice_text.bbcode_enabled=false
	var body := "ENGINE- UND DRITTANBIETERHINWEISE\n\n"
	body += "Godot "+str(Engine.get_version_info().get("string",""))+"\n\n"+Engine.get_license_text()+"\n\n"
	for component in Engine.get_copyright_info():
		body += str(component.get("name",""))+"\n"
		for part in component.get("parts",[]):
			for holder in part.get("copyright",[]):
				body += str(holder)+"\n"
			body += str(part.get("license",""))+"\n"
		body += "\n"
	var texts := Engine.get_license_info()
	for key in texts:
		body += str(key)+"\n"+str(texts[key])+"\n\n"
	notice_text.text=body
	notice_panel.add_child(notice_text)
	var close := Button.new()
	close.position=Vector2(755,465)
	close.size=Vector2(200,58)
	close.text="Schließen"
	close.add_theme_font_size_override("font_size",25)
	close.pressed.connect(func():notice_panel.hide())
	notice_panel.add_child(close)
	notice_panel.hide()

func save_checkpoint() -> void:
	checkpoint_elapsed = 0.0
	if world.state=="active" and not CHECKPOINT.write(world,checkpoint_path):
		msg("Spielstand konnte nicht gespeichert werden.")

func discard_checkpoint() -> void:
	restored = false
	checkpoint_elapsed = 0.0
	if not CHECKPOINT.clear(checkpoint_path):
		push_warning("Mission checkpoint could not be removed")

func save() -> void:
	var temp := record_path+".tmp"
	var f := FileAccess.open(temp,FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify({"time":best if best<INF else 0,"shift_time":best_shift if best_shift<INF else 0,
		"unlocked":unlocked,"shift_choice":last_shift_choice,"final_time":best_final if best_final<INF else 0,"final_choice":last_final_choice,"loadout":equipped,"quiet":muted}))
	f.flush()
	var err := f.get_error()
	f.close()
	if err==OK:
		DirAccess.rename_absolute(temp,record_path)

func module_slots() -> int:
	# Best time is a one-time completion record, not farmable currency.
	return int(best<INF)+int(best_shift<INF)

func module_rect(i: int) -> Rect2:
	return Rect2(155+(i%2)*495,202+(i/2)*177,475,157)

func toggle_module(i: int) -> bool:
	if world.state=="active" or i<0 or i>=G.MODULE_IDS.size():
		return false
	var id: String=G.MODULE_IDS[i]
	if id in equipped:
		equipped.erase(id)
		armory_note=G.MODULE_NAMES[i]+" abgewählt."
	elif equipped.size()<module_slots():
		equipped.append(id)
		armory_note=G.MODULE_NAMES[i]+" ausgerüstet."
	else:
		armory_note="Erst ein Modul abwählen." if module_slots()>0 else "Schließe Einsatz 01 ab, um den ersten Platz zu öffnen."
		return false
	save()
	return true

func armory_click(p: Vector2) -> void:
	if ARMORY_CLOSE.has_point(p):
		armory_open=false
		return
	for i in range(4):
		if module_rect(i).has_point(p):
			toggle_module(i)
			return

func refresh_backdrop() -> void:
	if backdrop:
		backdrop.shift=world.is_shift() or world.is_final()
		backdrop.finale=world.is_final()
		backdrop.queue_redraw()

func select_mission(id: String) -> void:
	discard_checkpoint()
	world=G.new(id,last_shift_choice,equipped)
	refresh_backdrop()
	note=""

func start_mission() -> void:
	discard_checkpoint()
	world=G.new(world.mission,last_shift_choice,equipped)
	world.state="active"
	save_checkpoint()
	if world.is_final():
		msg("Die Arbeiter halten den Serviceweg offen." if world.prior_shift=="released" else "Depot geschlossen. Nutzt den freien Tramweg.")
	else:
		msg("Mara wartet am Depot. Alle Überlebenden müssen zur Abholung." if world.is_shift() else "Tavi wartet an der Klinik. Du steuerst zunächst das ganze Team.")

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and armory_open:
		armory_open=false
		return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and notice_panel and notice_panel.visible:
		notice_panel.hide()
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and world and world.state=="active":
		world.paused = not world.paused
		restored = false
		save_checkpoint()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if world and world.state=="active":
			world.paused = true
			for p: AudioStreamPlayer in sounds.values():
				p.stop()
			save_checkpoint()

func msg(s: String) -> void:
	note = s
	_last_event_at = wall_clock

func _physics_process(dt: float) -> void:
	world.update(dt)
	for e in world.events:
		if e == "win":
			if world.is_final():
				best_final=minf(best_final,world.t)
				last_final_choice=world.final_choice
			elif world.is_shift():
				best_shift=minf(best_shift,world.t)
				last_shift_choice="released" if world.market_open else "closed"
			else:
				best=minf(best,world.t)
				unlocked=true
			save()
			discard_checkpoint()
		elif e=="lose":
			discard_checkpoint()
		if e=="medic":
			msg("Tessa stabilisiert "+G.CREW[world.medic_target]+" · +35 LP (bis zum Maximum)")
		elif e=="archive":
			msg("Archiv gesichert. Wählt: öffentlich senden oder dem Rat anvertrauen.")
		elif e=="decision":
			msg("Daten öffentlich. Alle zur Abholung!" if world.final_choice=="public" else "Daten beim Rat. Alle zur Abholung!")
		elif e=="redirect":
			msg("Werksruf aktiv. Die Depotwache und der Strom wechseln den Weg.")
		elif e=="joined":
			msg("Mara ist bei euch. Alle zur Abholung!" if world.is_shift() else "Tavi ist bei euch. Bringt sie zur markierten Abholung.")
		elif e=="alarm":
			msg("Kontakt mit Vektor. Befehl ändern oder Sichtlinie unterbrechen.")
		elif e=="tram":
			msg("Tram unterwegs. Beim Vorbeifahren blockiert sie Sicht und Laufwege.")
		elif e=="market":
			msg("Schicht frei! Arbeiter strömen hinaus, die Depotwache wechselt den Weg." if world.is_shift() else "Die Marktpassage ist offen. Passanten ändern ihren Weg.")
		if not muted and sounds.has(e):
			if e!="shot" or wall_clock-last_shot>0.105:
				sounds[e].play()
				if e=="shot":
					last_shot=wall_clock
	world.events.clear()

func _process(dt: float) -> void:
	wall_clock += dt
	if world.state=="active":
		checkpoint_elapsed += dt
		if checkpoint_elapsed >= 5.0:
			save_checkpoint()
	queue_redraw()

func button_rect(i: int) -> Rect2:
	return Rect2(19+i*150,615,142,88)

func click(p: Vector2) -> void:
	if notice_panel and notice_panel.visible:
		return
	if armory_open:
		armory_click(p)
		return
	if world.state!="active" and ARMORY.has_point(p):
		armory_open=true
		armory_note=""
		return
	if world.state!="active" and NOTICES.has_point(p):
		notice_panel.show()
		return
	var y := p.y
	if world.state in ["brief","win","lose"]:
		if PREVIOUS.has_point(p) and (world.is_shift() or world.is_final()):
			select_mission("shift_change" if world.is_final() else "last_connection")
		elif NEXT.has_point(p) and world.is_shift() and best_shift<INF and last_shift_choice!="":
			select_mission("line_break")
		elif NEXT.has_point(p) and unlocked and not world.is_shift() and not world.is_final():
			select_mission("shift_change")
		elif START.has_point(p):
			start_mission()
		return
	if y >= HUD_Y:
		for i in range(4):
			if button_rect(i).has_point(p) and world.agents[i].hp>0:
				world.selected = i
				return
		if Rect2(625,615,170,88).has_point(p):
			world.regroup()
		elif Rect2(806,615,182,88).has_point(p):
			world.paused = not world.paused
			restored = false
			save_checkpoint()
		elif Rect2(1002,615,123,88).has_point(p):
			muted = not muted
			if muted:
				for s: AudioStreamPlayer in sounds.values():
					s.stop()
			save()
		elif Rect2(1140,615,124,88).has_point(p):
			discard_checkpoint()
			world=G.new(world.mission,last_shift_choice,equipped)
			note=""
		return
	if y < 66:
		return
	var q := p - Vector2(0,66)
	for i in range(G.BOARDS.size()):
		if city_hit(i,q):
			if not world.press_city(i):
				msg("Tram noch unterwegs." if i==0 else ("Werksruf bereits aktiv." if world.is_final() else ("Schicht bereits freigegeben." if world.is_shift() else "Die Marktpassage ist bereits offen.")))
			return
	# The mission marker must remain actionable even if a patrol is nearby.
	if world.is_final() and world.joined and world.final_choice=="":
		if marker_hit(q,G.FINAL_PUBLIC,"ÖFFENTLICH"):
			world.choose_terminal("public")
			return
		elif marker_hit(q,G.FINAL_COUNCIL,"AN DEN RAT"):
			world.choose_terminal("council")
			return
	var objective: Vector2 = world.extraction() if world.joined else world.contact()
	var objective_name: String = "ABHOLUNG" if world.joined else ("ARCHIV" if world.is_final() else world.contact_name())
	if (not world.is_final() or not world.joined or world.final_choice!="") and marker_hit(q,objective,objective_name):
		world.dispatch(objective)
		return
	var guard := -1
	var closest := 45.0
	for i in range(world.officers.size()):
		var o: Dictionary = world.officers[i]
		var dis: float = q.distance_to(o.p)
		if o.hp>0 and dis<closest:
			closest=dis
			guard=i
	if guard>=0:
		world.target=guard
		msg("Vektor markiert. Agenten in erreichbarer Sicht reagieren.")
	else:
		world.dispatch(q)

func _input(e: InputEvent) -> void:
	if armory_open and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		armory_open=false
		return
	if notice_panel and notice_panel.visible:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
			notice_panel.hide()
		elif e is InputEventScreenTouch and e.pressed and CLOSE_NOTICE.has_point(e.position):
			notice_panel.hide()
		elif e is InputEventScreenDrag:
			var scrollbar := notice_text.get_v_scroll_bar()
			scrollbar.value=clampf(scrollbar.value-e.relative.y,0,scrollbar.max_value)
		return
	if e is InputEventScreenTouch:
		if e.pressed and e.index==0:
			click(e.position)
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			click(e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE or e.keycode==KEY_SPACE:
			if world.state=="active":
				world.paused = not world.paused
				restored = false
				save_checkpoint()
		if e.keycode>=KEY_1 and e.keycode<=KEY_4 and world.state=="active":
			var i: int = e.keycode-KEY_1
			if world.agents[i].hp>0:
				world.selected=i

func txt(p: Vector2,s: String,size: int,col: Color=INK) -> void:
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func center(p: Vector2,s: String,size: int,col: Color=INK) -> void:
	var wid := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	txt(p-Vector2(wid/2,0),s,size,col)

func label_rect(p: Vector2,s: String) -> Rect2:
	var wid := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	return Rect2(p-Vector2(wid/2+6,21),Vector2(wid+12,27))

func label(p: Vector2,s: String,col: Color=MINT) -> void:
	draw_rect(label_rect(p,s),Color("#121b2bea"))
	center(p,s,21,col)

func oval(p: Vector2,rx: float,ry: float,col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := i*TAU/24
		pts.append(p+Vector2(cos(a)*rx,sin(a)*ry))
	draw_colored_polygon(pts,col)

func figure(p: Vector2,coat: Color,unit: bool=false,stride: float=0,kind: int=0)->void:
	oval(p+Vector2(3,2),12 if unit else 9,5,Color("#07112192"))
	var walk: float = sin(stride*0.16)*3
	draw_line(p+Vector2(-3,-8),p+Vector2(-5+walk,1),coat.darkened(0.40),3.7,true)
	draw_line(p+Vector2(3,-8),p+Vector2(5-walk,1),coat.darkened(0.34),3.7,true)
	var corners := PackedVector2Array([p+Vector2(-8,-20),p+Vector2(-10,-10),p+Vector2(-5,-5),p+Vector2(6,-6),p+Vector2(10,-10),p+Vector2(7,-20)])
	draw_colored_polygon(corners,coat)
	draw_line(p+Vector2(-8,-18),p+Vector2(6,-20),coat.lightened(0.25),2,true)
	draw_circle(p+Vector2(0,-23),5,coat.lightened(0.31),true,-1,true)
	if unit:
		draw_rect(Rect2(p+Vector2(-4,-24),Vector2(8,2)),Color("#1a293d"))
		if kind==3:
			draw_rect(Rect2(p+Vector2(7,-20),Vector2(7,14)),coat.darkened(0.19))

func marker_hit(q: Vector2,p: Vector2,title: String) -> bool:
	return q.distance_to(p)<31 or label_rect(marker_label_pos(p),title).has_point(q)

func city_label(i: int) -> String:
	if i==0:
		return "TRAM RUFEN" if world.t-world.tram_call>=world.tram_interval() else "TRAM %ds" % ceili(world.tram_interval()-(world.t-world.tram_call))
	if world.is_final():
		return "WERKSRUF AKTIV" if world.redirected else "WERKSRUF"
	if world.is_shift():
		return "SCHICHT FREI" if world.market_open else "SCHICHT START"
	return "MARKT OFFEN" if world.market_open else "MARKT ÖFFNEN"

func marker_label_pos(p: Vector2) -> Vector2:
	return p+Vector2(0,51)

func city_hit(i: int,q: Vector2) -> bool:
	var p: Vector2 = G.BOARDS[i]
	return q.distance_to(p)<43 or label_rect(marker_label_pos(p),city_label(i)).has_point(q)

func node_marker(p: Vector2,s: String,color: Color,available: bool=true) -> void:
	var col := color if available else MUTED
	draw_circle(p,27,Color(col,0.14),true,-1,true)
	draw_arc(p,25,0,TAU,32,col,2,true)
	draw_line(p+Vector2(-8,0),p+Vector2(8,0),col,2,true)
	draw_line(p+Vector2(0,-8),p+Vector2(0,8),col,2,true)
	label(marker_label_pos(p),s,col)

func track_render() -> void:
	var train: Rect2 = world.tram()
	if train.has_area():
		draw_rect(Rect2(train.position+Vector2(5,9),train.size),Color("#070d1d99"))
		draw_rect(train,Color("#bd824d"))
		draw_rect(Rect2(train.position+Vector2(4,-8),train.size-Vector2(8,8)),Color("#ecc088"))
		draw_rect(Rect2(train.position+Vector2(6,23),Vector2(train.size.x-12,9)),Color("#553b3b"))
		for j in range(8):
			draw_rect(Rect2(train.position+Vector2(10+j*26,24),Vector2(18,6)),Color("#ffe6a9"))
		draw_rect(train,Color("#ffe4aa"),false,2)
	elif world.t-world.tram_call<1.15:
		for j in range(21):
			draw_rect(Rect2(j*66,330,37,2),Color("#f9b37a"))

func scenery() -> void:
	draw_set_transform(Vector2(0,66))
	if not world.market_open:
		draw_rect(G.GATE,Color("#5a3e52"))
		draw_rect(G.GATE.grow(-3),Color("#9a6775"),false,2)
		for j in range(10):
			draw_line(G.GATE.position+Vector2(2,7+j*7),G.GATE.position+Vector2(G.GATE.size.x-2,7+j*7),Color("#342939"),1)
	else:
		draw_rect(G.GATE,Color("#8ed8ac36"))
	for j in range(48):
		var p := Vector2(fposmod(j*113.0,1268)+4,fposmod(j*79+wall_clock*67,532))
		draw_line(p,p+Vector2(-3,6),Color("#99b9e632"),1)
	for i in range(world.visible_residents()):
		var p: Vector2 = world.point_person(i)
		var tram: Rect2 = world.tram()
		if tram.has_area() and tram.has_point(p):
			continue
		figure(p,CIV[int(world.residents[i].tone)],false,world.t*70+i*11)
	track_render()
	for a in world.agents:
		var path: PackedVector2Array = a.path
		if path.size()>0 and a.hp>0 and (world.selected<0 or a==world.agents[world.selected]):
			var last: Vector2 = a.p
			for p in path:
				draw_dashed_line(last,p,Color("#a8e7d863"),1.3,7,true)
				last = p
	if world.t-world.dest_at<1.3:
		draw_arc(world.dest,16,0,TAU,24,MINT,1.6,true)
	for i in range(world.officers.size()):
		var o: Dictionary = world.officers[i]
		if o.hp>0:
			if world.target==i:
				draw_arc(o.p,24,0,TAU,30,ROSE,2.5,true)
			figure(o.p,Color("#ca7885"),true,world.t*44,3)
			draw_rect(Rect2(o.p+Vector2(-10,-34),Vector2(o.hp/o.max*20,3)),ROSE)
		else:
			draw_line(o.p+Vector2(-7,1),o.p+Vector2(8,1),Color("#ae707d"),4,true)
	for i in range(world.agents.size()):
		var a: Dictionary = world.agents[i]
		if a.hp <= 0:
			draw_line(a.p+Vector2(-8,1),a.p+Vector2(8,1),AGENT_COL[i],4,true)
			continue
		if world.selected<0 or world.selected==i:
			oval(a.p,19,7,Color("#96eed753"))
		figure(a.p,AGENT_COL[i],true,a.pace,i)
		if G.MODULE_IDS[i] in world.loadout:
			draw_arc(a.p,21,0,TAU,24,AGENT_COL[i],1.6,true)
		if world.medic_target==i and world.t-world.medic_at<1.6:
			draw_arc(a.p+Vector2(0,-10),30+world.t-world.medic_at,0,TAU,32,MINT,3,true)
			label(a.p+Vector2(0,-42),"+ LP",MINT)
		if world.t-a.hit<0.15:
			draw_arc(a.p+Vector2(0,-12),14,0,TAU,20,ROSE,2,true)
		draw_rect(Rect2(a.p+Vector2(-13,-37),Vector2(26,4)),BG)
		draw_rect(Rect2(a.p+Vector2(-13,-37),Vector2(a.hp/a.max*26,4)),MINT)
	if world.is_final():
		label(G.GATE.get_center()+Vector2(0,-12),"SERVICE OFFEN" if world.market_open else "SERVICE ZU",MINT if world.market_open else ROSE)
		if not world.joined:
			node_marker(world.contact(),"ARCHIV",GOLD)
			draw_rect(Rect2(world.contact()+Vector2(-30,-31),Vector2(60,5)),BG)
			draw_rect(Rect2(world.contact()+Vector2(-30,-31),Vector2(60*world.relay_charge/3,5)),GOLD)
		elif world.final_choice=="":
			node_marker(G.FINAL_PUBLIC,"ÖFFENTLICH",GOLD)
			node_marker(G.FINAL_COUNCIL,"AN DEN RAT",MINT)
			if world.pending_choice!="":
				var chosen := G.FINAL_PUBLIC if world.pending_choice=="public" else G.FINAL_COUNCIL
				draw_arc(chosen,34,0,TAU,32,INK,2,true)
		else:
			node_marker(world.extraction(),"ABHOLUNG",GOLD)
	else:
		figure(world.escorted,GOLD,true,world.t*58 if world.joined else 0)
		if world.joined:
			label(world.escorted+Vector2(0,25),world.contact_name(),GOLD)
			node_marker(world.extraction(),"ABHOLUNG",GOLD)
		else:
			node_marker(world.contact(),world.contact_name(),GOLD)
	for f in world.fx:
		draw_line(f.a+Vector2(0,-14),f.b+Vector2(0,-13),f.color,2.4,true)
	var dt: float = world.t-world.tram_call
	node_marker(G.BOARDS[0],city_label(0),MINT,dt>=world.tram_interval())
	node_marker(G.BOARDS[1],city_label(1),MINT,not world.redirected if world.is_final() else not world.market_open)
	draw_set_transform(Vector2.ZERO)

func button(r: Rect2,name: String,sub: String="",on: bool=false,col: Color=MINT) -> void:
	draw_rect(r,Color("#314153") if on else Color("#202b40"))
	draw_rect(r,col if on else Color("#526278"),false,2)
	center(r.position+Vector2(r.size.x/2,36 if not sub.is_empty() else 53),name,27,INK)
	if not sub.is_empty():
		center(r.position+Vector2(r.size.x/2,65),sub,19,col)

func _draw() -> void:
	scenery()
	draw_rect(Rect2(0,0,1280,66),BG)
	draw_line(Vector2(0,65),Vector2(1280,65),Color("#465870"),1)
	txt(Vector2(19,40),"UMLEITUNG",29,INK)
	txt(Vector2(260,40),"LINIENBRUCH" if world.is_final() else ("SCHICHTWECHSEL" if world.is_shift() else "LETZTE VERBINDUNG"),23,MUTED)
	var head := "ARCHIV 06" if world.is_final() else ("DEPOT 06" if world.is_shift() else "KLINIK 06")
	if world.state=="active":
		head = "ABHOLUNG" if world.joined else ("MARA ERREICHEN" if world.is_shift() else "TAVI ERREICHEN")
		if world.is_shift() and world.joined:
			var counts: Vector2i = world.extraction_count()
			head="ABHOLUNG %d/%d" % [counts.x,counts.y]
		if world.is_final():
			if not world.joined:
				head="ARCHIV %d%%" % int(world.relay_charge/3*100)
			elif world.final_choice=="":
				head="EMPFÄNGER WÄHLEN"
			else:
				var count: Vector2i = world.extraction_count()
				head="ABHOLUNG %d/%d" % [count.x,count.y]
		txt(Vector2(1053,39),"ALARM" if world.t<world.risk_until else "UNAUFFÄLLIG",23,ROSE if world.t<world.risk_until else MINT)
	txt(Vector2(718,39),head,25,GOLD)
	draw_rect(Rect2(0,HUD_Y,1280,114),BG)
	for i in range(4):
		var a: Dictionary = world.agents[i]
		var r := button_rect(i)
		button(r,G.CREW[i],G.ROLES[i]+" · "+str(ceili(a.hp)),world.selected==i or world.selected<0,AGENT_COL[i])
		if G.MODULE_IDS[i] in world.loadout:
			draw_rect(Rect2(r.end-Vector2(16,16),Vector2(10,10)),MUTED if i==2 and world.medic_used else AGENT_COL[i])
	button(Rect2(625,615,170,88),"Sammeln","Vier als Team")
	button(Rect2(806,615,182,88),"Weiter" if world.paused else "Pause","Befehle planen",world.paused)
	button(Rect2(1002,615,123,88),"Ton aus" if muted else "Ton an")
	button(Rect2(1140,615,124,88),"Menü")
	if not note.is_empty() and wall_clock-_last_event_at<6 and world.state=="active":
		label(Vector2(640,596),note,GOLD)
	if world.paused and world.state=="active":
		label(Vector2(640,114),"EINSATZ WIEDERHERGESTELLT · Weiter tippen" if restored else "TAKTIKPAUSE · Befehle gehen trotzdem",GOLD)
	if world.state!="active":
		draw_rect(Rect2(0,0,1280,720),Color("#0a0f1abd"))
		draw_rect(Rect2(182,143,916,463),Color("#19243af8"))
		draw_rect(Rect2(182,143,916,463),Color("#839cb2"),false,2)
		center(Vector2(640,198),"AKT 1 · ENTWICKLUNGSBUILD / SZENE %02d" % (3 if world.is_final() else (2 if world.is_shift() else 1)),22,MINT)
		if world.state=="brief":
			center(Vector2(640,275),"LINIENBRUCH" if world.is_final() else ("SCHICHTWECHSEL" if world.is_shift() else "LETZTE VERBINDUNG"),48,INK)
			if world.is_final():
				center(Vector2(640,345),"Tavi und Maras Hinweise führen zum Archiv der Vektor-Verträge.",23,INK)
				center(Vector2(640,386),"Am Archiv 3 Sekunden warten. Dann öffentlich senden oder dem Rat geben.",21,MUTED)
				center(Vector2(640,430),"Serviceweg offen, Arbeiter helfen." if world.prior_shift=="released" else "Serviceweg geschlossen, Tramweg frei.",23,GOLD)
				center(Vector2(640,465),"Alle Überlebenden müssen zurück zur Abholung.",20,MUTED)
			elif world.is_shift():
				center(Vector2(640,345),"Tavis Hinweis führt zur Depot-Technikerin Mara.",25,INK)
				center(Vector2(640,386),"Schicht freigeben: das Tor öffnet, Arbeiter und Wache ziehen um.",22,MUTED)
				center(Vector2(640,430),"Bring Mara UND alle überlebenden Agenten zur Abholung.",22,GOLD)
				if last_shift_choice!="":
					center(Vector2(640,465),"Letzter Erfolg: Schicht freigegeben" if last_shift_choice=="released" else "Letzter Erfolg: Depot geschlossen",19,MUTED)
			else:
				center(Vector2(640,351),"Hol Tavi von der Klinik und bring sie zur Abholung.",24,INK)
				center(Vector2(640,394),"Boden antippen: Team bewegen. Knoten antippen: Stadt ändern.",21,MUTED)
				center(Vector2(640,438),"Tram und Marktpassage können deinen Rückweg verändern.",21,MUTED)
			if not note.is_empty() and wall_clock-_last_event_at<6:
				center(Vector2(640,470),note,19,GOLD)
			button(START,"Einsatz starten","")
		elif world.state=="win":
			center(Vector2(640,272),"AKT 1 ABGESCHLOSSEN" if world.is_final() else ("MARA IST SICHER" if world.is_shift() else "TAVI IST SICHER"),44,MINT)
			center(Vector2(640,350),"Zeit %d s   ·   Alarme %d   ·   Eingriffe %d" % [ceili(world.t),world.incidents,world.switches],25,INK)
			var record: float = best_final if world.is_final() else (best_shift if world.is_shift() else best)
			center(Vector2(640,394),"Bestzeit %d s" % ceili(record if record<INF else world.t),20,MUTED)
			var consequence := "Tavi kennt jemanden im Depot. Schichtwechsel freigeschaltet."
			if world.is_final():
				consequence="Die Verträge sind öffentlich. Die Stadt kennt die Wahrheit." if world.final_choice=="public" else "Der Rat besitzt die Verträge. Er kann die Stadt vertreten."
			elif world.is_shift():
				consequence = "Die Arbeiter sind frei. Mara hat die Schichtliste." if world.market_open else "Das Depot bleibt geschlossen. Mara hat die Schichtliste."
			center(Vector2(640,440),consequence,22,GOLD)
			center(Vector2(640,476),"%d Modulplätze verfügbar · %d ausgerüstet" % [module_slots(),equipped.size()],19,MUTED)
			button(START,"Noch einmal","")
		else:
			center(Vector2(640,278),"EINSATZ BEENDET",47,ROSE)
			center(Vector2(640,349),"Nutze Tram, Werksruf oder einen anderen Weg." if world.is_final() else ("Versuche es mit der Schichtfreigabe oder einem anderen Weg." if world.is_shift() else "Versuche es über die Marktpassage oder mit der Tram."),23,INK)
			center(Vector2(640,392),"Die Sicherheitskräfte sehen nicht durch Gebäude oder den Zug.",20,MUTED)
			button(START,"Neu starten","")
		if world.is_final():
			button(PREVIOUS,"02 · Zurück")
		elif world.is_shift():
			button(PREVIOUS,"01 · Zurück")
			if best_shift<INF and last_shift_choice!="":
				button(NEXT,"03 · Weiter","Linienbruch",true)
			else:
				button(NEXT,"03 · Gesperrt","Erst Einsatz 02")
		elif unlocked:
			button(NEXT,"02 · Weiter","Schichtwechsel",true)
		else:
			button(NEXT,"02 · Gesperrt","Erst Einsatz 01")
		button(NOTICES,"Lizenzen")
		button(ARMORY,"Module","%d/%d Plätze" % [equipped.size(),module_slots()],module_slots()>equipped.size())
	if armory_open:
		draw_armory()

func draw_armory() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("#0c1123f5"))
	center(Vector2(640,78),"AGENTEN · MODULE",42,INK)
	center(Vector2(640,119),"Ausgerüstet %d / %d · Ein Platz je erstem Erfolg in Szene 01 und 02" % [equipped.size(),module_slots()],23,GOLD)
	center(Vector2(640,153),"Zwischen Einsätzen frei umstecken. Im Einsatz wirken Module automatisch.",21,MUTED)
	for i in range(4):
		var r := module_rect(i)
		var active: bool=G.MODULE_IDS[i] in equipped
		draw_rect(r,Color("#283c48") if active else Color("#1b263b"))
		draw_rect(r,AGENT_COL[i] if active else Color("#53677c"),false,2)
		draw_circle(r.position+Vector2(48,57),31,Color(AGENT_COL[i],0.18))
		figure(r.position+Vector2(48,67),AGENT_COL[i],true,0,i)
		txt(r.position+Vector2(87,35),G.CREW[i]+" · "+G.ROLES[i],23,AGENT_COL[i])
		txt(r.position+Vector2(87,71),G.MODULE_NAMES[i],28,INK)
		txt(r.position+Vector2(18,107),G.MODULE_DESCRIPTIONS[i],20,MUTED)
		txt(r.position+Vector2(18,140),"AKTIV · ABWÄHLEN" if active else ("ANTIPPEN · AUSRÜSTEN" if equipped.size()<module_slots() else "KEIN FREIER PLATZ"),19,MINT if active else MUTED)
	center(Vector2(640,584),armory_note if not armory_note.is_empty() else "Auswahl gilt ab dem nächsten Einsatz.",21,GOLD)
	button(ARMORY_CLOSE,"Zurück","",true)
