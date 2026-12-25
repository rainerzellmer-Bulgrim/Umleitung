extends SceneTree
const G := preload("res://street.gd")
const C := preload("res://checkpoint.gd")
const MAIN := preload("res://main.tscn")
const CP := "user://modules_qa_checkpoint.json"
const RECORD := "user://modules_qa_record.json"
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

func equip(board,index: int) -> void:
	tap(board,board.module_rect(index).get_center())

func win01(board) -> void:
	tap(board,Vector2(640,536))
	tap(board,G.CONTACT+Vector2(0,66))
	advance(board.world,16)
	tap(board,G.EXTRACT+Vector2(0,66))
	advance(board.world,23)
	board._physics_process(0)
	check(board.world.state=="win","Opening mission remains playable")

func win02(board, release: bool) -> void:
	tap(board,Vector2(960,535))
	tap(board,Vector2(640,536))
	if release:
		tap(board,G.BOARDS[1]+Vector2(0,112))
	tap(board,board.world.contact()+Vector2(0,66))
	advance(board.world,18)
	tap(board,board.world.extraction()+Vector2(0,66))
	advance(board.world,26)
	board._physics_process(0)
	check(board.world.state=="win","Second mission wins with current module combination")

func win03(board,choice: String) -> void:
	tap(board,Vector2(960,535))
	tap(board,Vector2(640,536))
	tap(board,G.FINAL_RELAY+Vector2(0,66))
	advance(board.world,20)
	tap(board,(G.FINAL_PUBLIC if choice=="public" else G.FINAL_COUNCIL)+Vector2(0,66))
	advance(board.world,23)
	tap(board,board.world.extraction()+Vector2(0,66))
	advance(board.world,23)
	board._physics_process(0)
	check(board.world.state=="win" and board.last_final_choice==choice,"Finale wins with current combination")

func begin() -> void:
	var args := OS.get_cmdline_user_args()
	if "--write-loadout" in args:
		cleanup()
		var b=open_board()
		b.best=28
		b.best_shift=27
		b.unlocked=true
		b.last_shift_choice="released"
		b.save()
		tap(b,Vector2(1150,660))
		equip(b,2)
		equip(b,3)
		tap(b,Vector2(640,640))
		tap(b,Vector2(960,535))
		tap(b,Vector2(960,535))
		tap(b,Vector2(640,536))
		check(b.world.loadout==["medic","shield"] and b.world.agents[3].hp==173,"Finale starts with chosen active modules")
		b.world.agents[0].hp=40
		check(b.world.try_medic(),"Medic charge used before pause")
		tap(b,G.FINAL_RELAY+Vector2(0,66))
		advance(b.world,2)
		b._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		check(C.read(CP)!=null,"Checkpoint saves active modules and spent charge")
		# Deliberately change profile after snapshot to simulate a different future loadout.
		b.equipped=G.normalize_modules(["sprint","network"],2)
		b.save()
		b.free()
	elif "--read-loadout" in args:
		var b=open_board()
		check(b.equipped==["sprint","network"] and b.world.loadout==["medic","shield"],"New process separates profile from frozen active modules")
		check(b.world.medic_used and b.world.agents[0].hp==75 and b.world.agents[3].max==173,"Used heal and extra health survive restart")
		b.world.agents[0].hp=40
		check(not b.world.try_medic(),"Reload cannot refresh used heal")
		tap(b,Vector2(1164,661))
		check(b.world.state=="brief" and C.read(CP)==null,"Abandon active mission safely")
		tap(b,Vector2(640,536))
		check(b.world.loadout==["sprint","network"] and not b.world.medic_used and b.world.agents[3].max==138,"Next mission snapshots new profile only")
		b.free()
		cleanup()
	else:
		cleanup()
		var w=G.new("last_connection","closed",["sprint","shield"])
		check(is_equal_approx(w.agent_speed(0),127*1.2) and w.agent_speed(1)==127,"Sprint module changes only Nika speed")
		check(w.agents[3].hp==173 and w.agents[3].max==173,"Shield adds exactly 35 Rook health")
		var base=G.new()
		w.state="active"
		base.state="active"
		w.selected=0
		base.selected=0
		w.dispatch(Vector2(230,420))
		base.dispatch(Vector2(230,420))
		advance(w,0.3)
		advance(base,0.3)
		check(w.agents[0].p.distance_to(Vector2(230,420))<base.agents[0].p.distance_to(Vector2(230,420)),"Sprint has measured movement effect")
		var net=G.new("last_connection","closed",["network","medic"])
		net.state="active"
		check(net.press_city(0) and base.press_city(0),"Tram commands work on both loadouts")
		net.t=net.tram_call+7.6
		base.t=base.tram_call+7.6
		check(net.press_city(0) and not base.press_city(0),"Network module permits earlier second tram")
		net.agents[1].hp=0
		check(net.tram_interval()==10,"Network effect requires Ivo alive")
		net.agents[0].hp=40
		check(net.try_medic() and net.agents[0].hp==75,"Nearby wounded agent heals automatically")
		net.agents[0].hp=40
		check(not net.try_medic() and net.agents[0].hp==40,"Heal cannot repeat during same mission")
		net.reset()
		check(not net.medic_used,"New mission refreshes heal once")
		net.agents[0].hp=40
		net.agents[0].p=Vector2(500,400)
		check(not net.try_medic(),"Medic cannot heal distant agent")
		net.agents[0].p=net.agents[2].p
		net.agents[0].hp=0
		check(not net.try_medic(),"Medic does not revive fallen agent")
		var d=C.capture(w)
		check(C.restore(d)!=null,"Module-aware checkpoint validates boosted health")
		d.loadout=["sprint","sprint"]
		check(C.restore(d)==null,"Duplicate module snapshots rejected")
		d=C.capture(w)
		d.loadout=["sprint"]
		check(C.restore(d)==null,"Boosted health cannot exist without shield")
		var old=C.capture(G.new())
		old.erase("loadout")
		old.erase("medic_used")
		check(C.restore(old)!=null,"Older checkpoint with no module fields remains valid")

		var b=open_board()
		check(b.module_slots()==0,"No module slots before first win")
		tap(b,Vector2(1150,660))
		equip(b,0)
		check(b.armory_open and b.equipped.is_empty(),"Locked armory cannot equip")
		tap(b,Vector2(640,640))
		win01(b)
		check(b.module_slots()==1,"First success unlocks exactly one slot")
		tap(b,Vector2(1150,660))
		equip(b,0)
		equip(b,3)
		check(b.equipped==["sprint"],"One-slot budget forbids second module")
		tap(b,Vector2(640,640))
		win01(b)
		check(b.module_slots()==1 and b.equipped==["sprint"],"Replay cannot farm new slots")
		win02(b,true)
		check(b.world.loadout==["sprint"] and b.module_slots()==2,"Second success opens exactly two slots")
		tap(b,Vector2(1150,660))
		equip(b,3)
		equip(b,2)
		check(b.equipped==["sprint","shield"],"Second slot can be equipped, third rejected")
		tap(b,Vector2(640,640))
		win03(b,"public")
		check(b.module_slots()==2,"Finale cannot create a third slot")
		tap(b,Vector2(1150,660))
		equip(b,0)
		equip(b,3)
		equip(b,1)
		equip(b,2)
		check(b.equipped==["network","medic"],"Modules can be exchanged freely between missions")
		tap(b,Vector2(640,640))
		check(b.world.loadout==["sprint","shield"],"Completed mission snapshot not retroactively changed")
		b.free()
		b=open_board()
		check(b.equipped==["network","medic"] and b.module_slots()==2,"Profile loadout persists independently")
		win02(b,false)
		win03(b,"council")
		tap(b,Vector2(640,536))
		check(not b.toggle_module(3),"Cannot change loadout in an active mission")
		b.world.t=164.99
		b._physics_process(0.06)
		check(b.equipped==["network","medic"] and b.module_slots()==2,"Loss preserves chosen loadout and earned slots")
		b.free()
		cleanup()
	print("FAILED COUNT: ",failed)
	quit(failed)
func _initialize() -> void:
	call_deferred("begin")
