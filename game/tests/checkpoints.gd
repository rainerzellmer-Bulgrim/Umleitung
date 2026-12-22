extends SceneTree

const G := preload("res://street.gd")
const C := preload("res://checkpoint.gd")
const MAIN := preload("res://main.tscn")
const TEST_PATH := "user://checkpoint_qa.json"
const RESTART_PATH := "user://checkpoint_restart_qa.json"
var failures := 0

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ",label)
	else:
		failures += 1
		push_error(label)

func advance(w, seconds: float) -> void:
	for i in range(ceili(seconds*60)):
		w.update(1.0/60)
		if w.state!="active":
			break

func same(a: Variant,b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size():
			return false
		for k in a:
			if not b.has(k) or not same(a[k],b[k]):
				return false
		return true
	if a is Array and b is Array:
		if a.size()!=b.size():
			return false
		for i in range(a.size()):
			if not same(a[i],b[i]):
				return false
		return true
	if a is float or b is float:
		return absf(float(a)-float(b))<0.0000001
	return a==b

func put(path: String, data: String) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(data)
	f.close()

func new_board(path: String=TEST_PATH):
	var board = MAIN.instantiate()
	board.checkpoint_path=path
	board.record_path="user://checkpoint_qa_best.json"
	root.add_child(board)
	# Synthetic tests run multiple simulation seconds in a single frame.
	board.muted=true
	return board

func begin() -> void:
	var args := OS.get_cmdline_user_args()
	if "--write-restart" in args:
		C.clear(RESTART_PATH)
		var board = new_board(RESTART_PATH)
		board.click(Vector2(640,536))
		board.world.press_city(1)
		board.world.dispatch(G.CONTACT)
		advance(board.world,16)
		board._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		check(board.world.joined and FileAccess.file_exists(RESTART_PATH),"First process stores joined escort")
		board.free()
	elif "--read-restart" in args:
		var board = new_board(RESTART_PATH)
		check(board.world.state=="active" and board.world.paused and board.world.joined and board.world.market_open,"Second process opens mission paused with escort and open passage")
		if board.world.state=="active":
			board.click(Vector2(881,660))
			board.world.dispatch(G.EXTRACT)
			advance(board.world,23)
			board._physics_process(0)
			check(board.world.state=="win" and not FileAccess.file_exists(RESTART_PATH),"Second process completes mission and clears checkpoint")
		board.free()
		C.clear(RESTART_PATH)
	else:
		full_suite()
	if FileAccess.file_exists("user://checkpoint_qa_best.json"):
		DirAccess.remove_absolute("user://checkpoint_qa_best.json")
	print("FAILED COUNT: ",failures)
	quit(failures)

func full_suite() -> void:
	C.clear(TEST_PATH)
	check(C.read(TEST_PATH)==null,"No checkpoint opens a clean game")
	var w = G.new()
	w.state="active"
	w.press_city(1)
	w.press_city(0)
	w.dispatch(G.CONTACT)
	advance(w,4)
	w.selected=2
	w.target=1
	check(C.write(w,TEST_PATH),"Write active tram and moving squad")
	var copy = C.read(TEST_PATH)
	check(copy!=null and copy.paused,"Restore returns paused active world")
	if copy==null:
		return
	check(same(C.capture(w),C.capture(copy)),"All persistent simulation fields round-trip within floating point precision")
	check(copy.tram()==w.tram() and not copy.blocked_static(G.GATE.get_center()),"Tram geometry and dynamic navigation restored")
	copy.paused=false
	advance(copy,12)
	advance(w,12)
	check(same(C.capture(w),C.capture(copy)) and w.joined,"Restored and uninterrupted simulation reach identical contact")
	w.selected=-1
	copy.selected=-1
	w.dispatch(G.EXTRACT)
	copy.dispatch(G.EXTRACT)
	advance(w,3)
	advance(copy,3)
	check(same(C.capture(w),C.capture(copy)),"Escort path, damage and patrols stay deterministic")
	check(C.write(w,TEST_PATH),"Atomic replacement writes latest snapshot")
	put(TEST_PATH+".tmp","incomplete replacement")
	copy=C.read(TEST_PATH)
	check(copy!=null and same(C.capture(copy),C.capture(w)),"Interrupted temporary write does not replace valid save")
	copy.paused=false
	advance(copy,23)
	check(copy.state=="win","Restored mid-escort checkpoint can win")
	var d := C.capture(w)
	d.version=99
	check(C.restore(d)==null,"Future schema rejected")
	d=C.capture(w)
	d.agents[0].hp=999
	check(C.restore(d)==null,"Invalid health rejected")
	d=C.capture(w)
	d.agents[0].path=[[1e40,0]]
	check(C.restore(d)==null,"Invalid path rejected")
	d=C.capture(w)
	d.selected=1.5
	check(C.restore(d)==null,"Fractional index rejected")
	d=C.capture(w)
	d.erase("residents")
	check(C.restore(d)==null,"Missing field rejected")
	d=C.capture(w)
	d.t=NAN
	check(C.restore(d)==null,"Nonfinite time rejected")
	put(TEST_PATH,"{\"version\":")
	check(C.read(TEST_PATH)==null,"Truncated JSON rejected")
	put(TEST_PATH,"x".repeat(C.MAX_BYTES+1))
	check(C.read(TEST_PATH)==null,"Oversized checkpoint rejected")
	var board = new_board()
	check(board.world.state=="brief","Corrupt save falls back to briefing")
	board.click(Vector2(640,536))
	check(FileAccess.file_exists(TEST_PATH),"Starting mission creates checkpoint")
	board.world.dispatch(G.CONTACT)
	advance(board.world,8)
	board._process(5.1)
	copy=C.read(TEST_PATH)
	check(copy!=null and is_equal_approx(copy.t,board.world.t),"Periodic checkpoint keeps latest progress")
	board.world.press_city(1)
	board._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(board.world.paused and C.read(TEST_PATH).market_open,"Application pause persists latest action")
	board.free()
	board=new_board()
	check(board.world.paused and board.world.market_open,"Real scene initialization restores checkpoint")
	board.click(Vector2(881,660))
	check(not board.world.paused,"Resume button continues restored mission")
	board.click(Vector2(1164,661))
	check(board.world.state=="brief" and C.read(TEST_PATH)==null,"Menu removes active mission checkpoint")
	board.click(Vector2(640,536))
	board.world.t=164.99
	board._physics_process(0.06)
	check(board.world.state=="lose" and not FileAccess.file_exists(TEST_PATH),"Loss discards checkpoint")
	board.click(Vector2(640,536))
	board.world.dispatch(G.CONTACT)
	advance(board.world,16)
	board.world.dispatch(G.EXTRACT)
	advance(board.world,23)
	board._physics_process(0)
	check(board.world.state=="win" and not FileAccess.file_exists(TEST_PATH),"Victory discards checkpoint")
	board.free()
	check(C.clear(TEST_PATH) and not FileAccess.file_exists(TEST_PATH+".tmp"),"Cleanup removes temporary file too")

func _initialize() -> void:
	call_deferred("begin")
