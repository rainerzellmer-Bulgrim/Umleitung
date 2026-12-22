extends SceneTree

const G := preload("res://street.gd")
const MAIN := preload("res://main.tscn")
var failed := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)
	else:
		print("PASS ",label)

func advance(w, seconds: float) -> void:
	for i in range(ceili(seconds*60)):
		w.update(1.0/60)
		if w.state!="active":
			break

func begin() -> void:
	var w = G.new()
	w.state="active"
	var p := Vector2(220,193)
	w.dispatch(p)
	check(not w.agents[0].path.is_empty(),"Tap dispatches entire squad")
	w.selected=2
	var prev: Vector2 = w.agents[0].goal
	w.dispatch(Vector2(312,176))
	check(w.agents[0].goal==prev and w.agents[2].goal!=prev,"Individual portrait selects only one agent")
	w.regroup()
	check(w.selected<0,"Regroup restores automatic squad selection")
	w.paused=true
	advance(w,2.0)
	check(is_equal_approx(w.t,0),"Pause stops simulation")
	w.paused=false
	var before: Vector2 = w.point_person(1)
	var old := Rect2(265,238,65,87).get_center()
	check(w.blocked_static(old),"Market barrier initially closed")
	check(w.press_city(1) and not w.blocked_static(old),"Market opens a physical path")
	check(not w.press_city(1),"Market action cannot repeat after opening")
	check(w.press_city(0),"Tram can be called")
	check(not w.press_city(0),"Repeated tram tap is ignored during cooldown")
	advance(w,3)
	var train: Rect2 = w.tram()
	var center: Vector2 = train.get_center()
	check(train.has_area() and not w.visible(center-Vector2(0,37),center+Vector2(0,37)),"Moving tram blocks lines of sight")
	var actor := {"p":center-Vector2(0,35),"path":PackedVector2Array([center+Vector2(0,50)])}
	var hold: Vector2 = actor.p
	w.walk(actor,127,0.06)
	check(actor.p==hold,"Moving tram prevents agents entering its footprint")
	advance(w,5)
	check(not w.tram().has_area(),"Crossing opens after tram leaves")
	check(before!=w.point_person(1),"Public space residents actually move")
	w.reset()
	w.state="active"
	w.press_city(1)
	w.press_city(0)
	w.dispatch(G.CONTACT)
	advance(w,16)
	print("First approach: ",w.state," joined ",w.joined," alarms ",w.incidents, " team ",w.agents.map(func(a):return a.hp))
	check(w.joined and w.state=="active","Reach contact through functioning opposition")
	w.dispatch(G.EXTRACT)
	advance(w,23)
	print("Return: ",w.state," contact ",w.escorted," time ",w.t)
	check(w.state=="win","Escort reaches extraction")
	w.reset()
	w.state="active"
	w.dispatch(G.CONTACT)
	advance(w,16)
	check(w.joined,"Direct route viable without using city actions")
	w.dispatch(G.EXTRACT)
	advance(w,23)
	check(w.state=="win","Direct route returns successfully")
	w.reset()
	w.state="active"
	w.t=164.99
	advance(w,0.2)
	check(w.state=="lose","Timeout fails gracefully")
	var scene = MAIN.instantiate()
	scene.checkpoint_path="user://smoke_qa_checkpoint.json"
	scene.record_path="user://smoke_qa_best.json"
	scene.discard_checkpoint()
	root.add_child(scene)
	scene.muted=true
	var tap := InputEventScreenTouch.new()
	tap.index=0
	tap.position=Vector2(640,536)
	tap.pressed=true
	scene._input(tap)
	check(scene.world.state=="active","Start opens live board")
	tap.position=Vector2(671,526)
	scene._input(tap)
	check(scene.world.tram_call>=0,"Tapping tram label calls tram")
	check(scene.world.dest==Vector2(-1,-1),"Tram label does not issue move order")
	tap.position=Vector2(296,492)
	scene._input(tap)
	check(scene.world.market_open and scene.world.dest==Vector2(-1,-1),"Tapping market label opens market without moving team")
	scene._input(tap)
	check(scene.world.switches==2 and scene.world.dest==Vector2(-1,-1),"Disabled label consumes tap without move order")
	var edge: Vector2 = scene.label_rect(scene.marker_label_pos(G.BOARDS[0]),scene.city_label(0)).end-Vector2(1,1)
	check(scene.city_hit(0,edge),"Visible label edge also accepts taps")
	tap.position=Vector2(510,450)
	scene._input(tap)
	check(scene.world.dest==Vector2(510,384),"Adjacent road still accepts normal move order")
	scene._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(scene.world.paused,"App background automatically pauses")
	scene.click(Vector2(881,660))
	check(not scene.world.paused,"Player can resume after background pause")
	scene.click(Vector2(881,660))
	check(scene.world.paused,"Pause button wired")
	scene.click(Vector2(1164,661))
	check(scene.world.state=="brief","Menu restores opening view")
	scene.discard_checkpoint()
	scene.free()
	var settings_path := "user://smoke_qa_best.json"
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)
	scene = MAIN.instantiate()
	scene.checkpoint_path="user://smoke_qa_checkpoint.json"
	scene.record_path=settings_path
	root.add_child(scene)
	scene.click(Vector2(640,536))
	scene.click(Vector2(1050,660))
	check(scene.muted and scene.best==INF,"Fresh player can mute before first victory")
	scene.discard_checkpoint()
	scene.free()
	scene = MAIN.instantiate()
	scene.checkpoint_path="user://smoke_qa_checkpoint.json"
	scene.record_path=settings_path
	root.add_child(scene)
	check(scene.muted and scene.best==INF,"Mute persists with no best time")
	scene.discard_checkpoint()
	scene.free()
	DirAccess.remove_absolute(settings_path)
	print("FAILED COUNT: ",failed)
	quit(failed)

func _initialize() -> void:
	call_deferred("begin")
