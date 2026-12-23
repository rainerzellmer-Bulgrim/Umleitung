extends SceneTree
const G := preload("res://street.gd")
const C := preload("res://checkpoint.gd")
const MAIN := preload("res://main.tscn")
const CP := "user://campaign_qa_checkpoint.json"
const RECORD := "user://campaign_qa_record.json"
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
	var board = MAIN.instantiate()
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

func route_test(release: bool) -> float:
	var w = G.new("shift_change")
	w.state="active"
	check(w.contact()!=G.CONTACT and w.extraction()!=G.EXTRACT,"Second mission has different objectives")
	if release:
		var old: Vector2 = w.patrols()[1][0]
		check(w.visible_residents()==38 and w.blocked_static(G.GATE.get_center()),"Depot is closed before shift")
		check(w.press_city(1),"Shift releases depot")
		check(w.visible_residents()==62 and not w.blocked_static(G.GATE.get_center()),"Shift opens gate and releases 24 workers")
		check(w.patrols()[1][0]!=old,"Depot guard takes a different route after shift")
		check(not w.press_city(1),"Second shift tap is idempotent")
		var worker: Vector2 = w.point_person(41)
		advance(w,1.0)
		check(worker!=w.point_person(41),"Workers move autonomously after shift")
	w.dispatch(w.contact())
	advance(w,17)
	print("shift release=",release," joined=",w.joined," state=",w.state," HP=",w.agents.map(func(a):return a.hp))
	check(w.joined and w.state=="active","Reach Mara (release=%s)" % release)
	w.dispatch(w.extraction())
	advance(w,25)
	print("shift result=",w.state," time=",w.t," escort=",w.escorted," team=",w.extraction_count())
	check(w.state=="win","Complete whole-team extraction (release=%s)" % release)
	var hp := 0.0
	for a in w.agents:
		hp+=float(a.hp)
	return hp

func begin() -> void:
	var args := OS.get_cmdline_user_args()
	if "--write-shift" in args:
		cleanup()
		var board=open_board()
		board.unlocked=true
		board.save()
		tap(board,Vector2(960,535))
		tap(board,Vector2(640,536))
		tap(board,G.BOARDS[1]+Vector2(0,112))
		tap(board,board.world.contact()+Vector2(0,66))
		advance(board.world,17)
		board._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		check(board.world.is_shift() and board.world.joined and C.read(CP)!=null,"First process saves active second mission")
		board.free()
	elif "--read-shift" in args:
		var board=open_board()
		check(board.world.is_shift() and board.world.paused and board.world.joined and board.world.market_open and board.unlocked,"New process restores mission 02 including shift and escort")
		tap(board,Vector2(881,660))
		tap(board,board.world.extraction()+Vector2(0,66))
		advance(board.world,25)
		board._physics_process(0)
		check(board.world.state=="win" and board.best_shift<INF and C.read(CP)==null,"Resumed mission finishes and records its own result")
		check(board.last_shift_choice=="released","Mission decision recorded on victory")
		board.free()
		board=open_board()
		check(board.best_shift<INF and board.last_shift_choice=="released","Completed shift decision survives application restart")
		board.free()
		cleanup()
	else:
		cleanup()
		var direct := route_test(false)
		var changed := route_test(true)
		check(changed>direct,"Shift diversion has measurable squad survival benefit")
		# Extraction is a team objective, not simply contact proximity.
		var w=G.new("shift_change")
		w.state="active"
		w.joined=true
		w.escorted=w.extraction()
		w.agents[0].p=w.extraction()
		w._contact(0)
		check(w.state=="active","One agent at pickup is not enough")
		for a in w.agents:
			a.p=w.extraction()
		w._contact(0)
		check(w.state=="win","All surviving agents and Mara at pickup win")
		# Old profiles without campaign fields must still unlock from their recorded win.
		var f := FileAccess.open(RECORD,FileAccess.WRITE)
		f.store_string('{"time":28.5,"quiet":true}')
		f.close()
		var scene=open_board()
		check(scene.unlocked and scene.best==28.5 and scene.best_shift==INF,"Old best time migrates and unlocks scene 02")
		tap(scene,Vector2(960,535))
		check(scene.world.is_shift() and scene.world.state=="brief","Campaign selects second briefing")
		tap(scene,Vector2(640,536))
		check(scene.world.state=="active" and scene.world.is_shift(),"Start second mission from briefing")
		tap(scene,G.BOARDS[1]+Vector2(0,112))
		check(scene.world.market_open and scene.world.dest==Vector2(-1,-1),"Touch label releases shift without move command")
		tap(scene,Vector2(510,450))
		tap(scene,Vector2(640,450))
		check(scene.world.dest==Vector2(640,384),"Rapid rerouting uses latest visible command")
		tap(scene,scene.world.contact()+Vector2(0,66))
		check(scene.world.dest==scene.world.contact(),"Objective tap routes directly to Mara")
		scene._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		var d=C.capture(scene.world)
		check(d.mission=="shift_change" and C.valid(d),"Shift state validates in checkpoint schema")
		d.mission="missing"
		check(C.restore(d)==null,"Unknown mission cannot restore")
		scene.free()
		cleanup()
		# A truly new campaign cannot skip the opening mission; its win unlocks the second.
		scene=open_board()
		tap(scene,Vector2(960,535))
		check(not scene.world.is_shift(),"Second mission locked before first win")
		tap(scene,Vector2(640,536))
		scene.world.dispatch(G.CONTACT)
		advance(scene.world,16)
		scene.world.dispatch(G.EXTRACT)
		advance(scene.world,23)
		scene._physics_process(0)
		check(scene.world.state=="win" and scene.unlocked,"First mission win unlocks second")
		scene.free()
		scene=open_board()
		check(scene.unlocked and scene.best<INF,"Campaign unlock survives scene reload")
		tap(scene,Vector2(960,535))
		tap(scene,Vector2(315,535))
		check(not scene.world.is_shift(),"Campaign can return to mission one")
		scene.free()
		cleanup()
	print("FAILED COUNT: ",failed)
	quit(failed)

func _initialize() -> void:
	call_deferred("begin")
