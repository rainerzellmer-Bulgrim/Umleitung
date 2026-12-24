extends SceneTree
const G := preload("res://street.gd")
const C := preload("res://checkpoint.gd")
const MAIN := preload("res://main.tscn")
const CP := "user://finale_qa_checkpoint.json"
const RECORD := "user://finale_qa_record.json"
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ",label)
	else:
		failed+=1
		push_error(label)

func advance(w,seconds: float) -> void:
	for i in range(ceili(seconds*60)):
		w.update(1.0/60)
		if w.state!="active":
			break

func cleanup() -> void:
	C.clear(CP)
	if FileAccess.file_exists(RECORD):
		DirAccess.remove_absolute(RECORD)

func open_board():
	var board=MAIN.instantiate()
	board.checkpoint_path=CP
	board.record_path=RECORD
	root.add_child(board)
	board.muted=true
	return board

func tap(board,point: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index=0
	event.position=point
	event.pressed=true
	board._input(event)

func select_final(board) -> void:
	tap(board,Vector2(960,535))
	tap(board,Vector2(960,535))
	tap(board,Vector2(640,536))

func finish_m2(board,release: bool) -> void:
	tap(board,Vector2(960,535))
	tap(board,Vector2(640,536))
	if release:
		tap(board,G.BOARDS[1]+Vector2(0,112))
	tap(board,board.world.contact()+Vector2(0,66))
	advance(board.world,17)
	tap(board,board.world.extraction()+Vector2(0,66))
	advance(board.world,25)
	board._physics_process(0)
	check(board.world.state=="win" and board.last_shift_choice==("released" if release else "closed"),"M02 wins and saves "+str(release))

func complete_final(board,choice: String) -> void:
	var w=board.world
	tap(board,w.contact()+Vector2(0,66))
	advance(w,20)
	print("archive ",w.prior_shift," ",w.joined," HP ",w.agents.map(func(a):return a.hp))
	check(w.joined and w.state=="active","Relay is reached and held")
	if w.joined:
		tap(board,(G.FINAL_PUBLIC if choice=="public" else G.FINAL_COUNCIL)+Vector2(0,66))
		advance(w,22)
		print("decision ",w.final_choice," state ",w.state)
		check(w.final_choice==choice,"Chosen recipient receives records")
		tap(board,w.extraction()+Vector2(0,66))
		advance(w,22)
		board._physics_process(0)
		print("final ",w.prior_shift," ",choice," ",w.state," t ",w.t," HP ",w.agents.map(func(a):return a.hp))
		check(w.state=="win" and board.best_final<INF and board.last_final_choice==choice,"Complete finale with team and persistent recipient")

func begin() -> void:
	var args := OS.get_cmdline_user_args()
	if "--write-open" in args or "--write-closed" in args:
		cleanup()
		var release := "--write-open" in args
		var b=open_board()
		b.unlocked=true
		b.best=28
		b.save()
		finish_m2(b,release)
		b.free()
		b=open_board()
		check(b.last_shift_choice==("released" if release else "closed"),"M02 result survives separate scene")
		select_final(b)
		check(b.world.is_final() and b.world.market_open==release,"M03 starts with actual prior choice")
		tap(b,G.FINAL_RELAY+Vector2(0,66))
		advance(b.world,20)
		check(b.world.joined,"Archive held before interruption")
		tap(b,G.FINAL_PUBLIC+Vector2(0,66))
		advance(b.world,1)
		b._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		check(C.read(CP)!=null,"Finale checkpoint saved mid-route")
		# Change profile after saving to deliberately simulate later replay.
		b.last_shift_choice="closed" if release else "released"
		b.save()
		b.free()
	elif "--read-open" in args or "--read-closed" in args:
		var release := "--read-open" in args
		var b=open_board()
		check(b.world.is_final() and b.world.paused and b.world.market_open==release and b.world.prior_shift==("released" if release else "closed"),"New process restores original branch despite changed profile")
		check(b.world.joined and b.world.pending_choice=="public","Archive and pending decision restored")
		tap(b,Vector2(881,660))
		advance(b.world,22)
		check(b.world.final_choice=="public","Resumed route delivers chosen recipient")
		tap(b,b.world.extraction()+Vector2(0,66))
		advance(b.world,22)
		b._physics_process(0)
		check(b.world.state=="win" and b.last_final_choice=="public" and C.read(CP)==null,"Finale completes after restart")
		b.free()
		b=open_board()
		check(b.last_final_choice=="public" and b.best_final<INF,"Final choice persisted after reload")
		b.free()
		cleanup()
	else:
		cleanup()
		var closed=G.new("line_break","closed")
		var opened=G.new("line_break","released")
		check(closed.blocked_static(G.GATE.get_center()) and not opened.blocked_static(G.GATE.get_center()),"Prior choice changes physical service gate")
		check(closed.visible_residents()==38 and opened.visible_residents()==62,"Prior release creates 24 extra workers")
		check(closed.patrols()[1][0]!=opened.patrols()[1][0],"Guard begins elsewhere between branches")
		var p1: PackedVector2Array=closed.route(closed.agents[0].p,closed.contact())
		var p2: PackedVector2Array=opened.route(opened.agents[0].p,opened.contact())
		check(not p1.is_empty() and not p2.is_empty() and p1!=p2,"Two traversable routes differ in pathfinding")
		var via_gate := false
		for p in p2:
			if G.GATE.has_point(p):
				via_gate=true
		check(via_gate,"Open route really traverses service gate")
		closed.state="active"
		check(not closed.choose_terminal("public"),"Recipient cannot be picked before archive")
		closed.agents[0].p=closed.contact()
		closed._final_objective(1)
		check(closed.relay_charge==1 and not closed.joined,"Archive needs sustained presence")
		closed.agents[0].p=Vector2(90,455)
		closed._final_objective(0.1)
		check(closed.relay_charge==0,"Leaving archive resets hold")
		check(closed.press_city(1) and closed.redirected and closed.blocked_static(G.GATE.get_center()),"Werksruf reroutes patrol but preserves prior closed gate")
		check(not closed.press_city(1),"Werksruf is idempotent")
		var bad=C.capture(closed)
		bad.prior_shift="released"
		check(C.restore(bad)==null,"Inconsistent inherited gate is rejected")
		var old=C.capture(G.new("last_connection"))
		for k in ["prior_shift","relay_charge","pending_choice","final_choice","redirected"]:
			old.erase(k)
		check(C.restore(old)!=null,"Pre-0.1.5 checkpoint without finale fields is still readable")
		var b=open_board()
		tap(b,Vector2(116,660))
		check(b.notice_panel.visible and b.notice_text.text.contains(Engine.get_license_text()),"Offline notices show actual engine license")
		tap(b,Vector2(1000,582))
		check(not b.notice_panel.visible and b.world.state=="brief","Touch closes notices without starting mission")
		b.unlocked=true
		b.best=29
		b.save()
		tap(b,Vector2(960,535))
		tap(b,Vector2(960,535))
		check(b.world.is_shift(),"Old profile does not unlock finale")
		tap(b,Vector2(315,535))
		finish_m2(b,true)
		tap(b,Vector2(960,535))
		tap(b,Vector2(640,536))
		check(b.world.is_final() and b.world.prior_shift=="released","M02 success unlocks and initializes finale")
		tap(b,G.BOARDS[1]+Vector2(0,112))
		check(b.world.redirected and b.world.dest==Vector2(-1,-1),"Werksruf label triggers action, not movement")
		complete_final(b,"public")
		tap(b,Vector2(315,535))
		check(b.world.is_shift(),"Return to earlier scene after finale")
		tap(b,Vector2(640,536))
		b.world.t=164.99
		b._physics_process(0.06)
		check(b.world.state=="lose" and b.last_shift_choice=="released","Failed replay preserves prior successful shift")
		tap(b,Vector2(640,536))
		tap(b,Vector2(1164,661))
		check(b.last_shift_choice=="released" and C.read(CP)==null,"Abandoned replay does not change successful choice")
		tap(b,Vector2(315,535))
		finish_m2(b,false)
		tap(b,Vector2(960,535))
		tap(b,Vector2(640,536))
		complete_final(b,"council")
		check(b.last_final_choice=="council","Latest successful finale replaces prior recipient")
		# A final mission loss or abandonment cannot alter the earlier completed finale.
		tap(b,Vector2(640,536))
		b.world.t=164.99
		b._physics_process(0.06)
		check(b.world.state=="lose" and b.last_final_choice=="council","Finale loss preserves prior result")
		tap(b,Vector2(640,536))
		tap(b,Vector2(1164,661))
		check(b.last_final_choice=="council" and C.read(CP)==null,"Finale abandonment preserves prior result")
		b.free()
		cleanup()
	print("FAILED COUNT: ",failed)
	quit(failed)
func _initialize() -> void:
	call_deferred("begin")
