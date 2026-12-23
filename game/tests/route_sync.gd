## Local transport check. Use --playtest --seat=1 / 2 with the same
## --port on one PC. Every transition uses the actual receipt action.
extends SceneTree
const Route = preload("res://scripts/route.gd")
const PATH := [0,1,2,2,3,4,0]
var room
var seat := 1
var count := 2
var port := 36242
var reports := {}
var ended := false
var conn
var old_pin := ""
var started := 0
var online := false

func _online_pair() -> bool:
	# The invite is passed only to the other local process. Never print
	# it in a report or put it under source control.
	var path := OS.get_environment("THENGA_TEST_DIR").path_join("invite-%d.tmp"%port)
	if seat==1:
		if not room.open_internet("Host",true): return false
		while not room.connected and room.connecting: await _frame()
		if not room.connected: return false
		var f := FileAccess.open(path,FileAccess.WRITE)
		if not f: return false
		f.store_string(room.full_code)
		f.close()
	else:
		while not FileAccess.file_exists(path) and Time.get_ticks_msec()-started<59000: await _frame()
		if not FileAccess.file_exists(path): return false
		var code := FileAccess.get_file_as_string(path)
		if not room.open_internet("Seat%d"%seat,false,code): return false
	return true

func _initialize() -> void:
	call_deferred("_run")

func _fail(why: String) -> void:
	printerr("ROUTE FAILED at seat ",seat," / ",why)
	quit(1)

func _frame() -> void:
	await process_frame
	if is_instance_valid(current_scene) and current_scene.is_node_ready():
		if current_scene.crew and not current_scene.reloading:
			current_scene.crew.advance(1.0/60.0,0,0,false,false)

func _report(id: int, msg: String) -> void:
	reports[id] = msg

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--playtest"):
		_fail("Supply --playtest")
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="): port = int(arg.get_slice("=",1))
		if arg.begins_with("--seat="): seat = int(arg.get_slice("=",1))
		if arg.begins_with("--size="): count = int(arg.get_slice("=",1))
		if arg=="--internet": online = true
	Engine.max_fps = 65
	started = Time.get_ticks_msec()
	room = root.get_node_or_null("CrewRoom")
	if not room:
		room = load("res://crew/room.gd").new()
		room.name = "CrewRoom"
		root.add_child(room)
	room.loopback = not online
	room.port = port
	room.message.connect(_report)
	room.ended.connect(func(_reason): ended = true)
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frame()
	if online:
		if not await _online_pair():
			_fail("internet setup "+room.status)
			return
	elif seat==1:
		if not room.host_room("Host"):
			_fail("host "+room.status)
			return
		room.pin = "5823"
		print("LAN ready ",room.network.get_local_port())
	else:
		if not room.join_room("Seat%d"%seat,"127.0.0.1:"+str(port),"5823"):
			_fail("join "+room.status)
			return
		print("LAN guest connecting to ",room.server.get_remote_port())
	var max_wait := 108000 if online else 18000
	while room.players.size()<count and Time.get_ticks_msec()-started<max_wait and not ended: await _frame()
	if room.players.size()!=count:
		_fail("lobby "+room.status)
		return
	conn = room.link if online else room.network
	old_pin = room.pin
	var id: int = room.local_id
	var skin: int = room.my_skin()
	if seat==1:
		room.toggle_lock()
		current_scene.panel._action("start")
	for k in PATH.size():
		var deadline := Time.get_ticks_msec()+28000
		var ready := false
		while not ended and Time.get_ticks_msec()<deadline:
			await _frame()
			if not is_instance_valid(current_scene) or not current_scene.crew: continue
			var crew = current_scene.crew
			if crew.epoch!=k+1 or room.loading or not crew.has_world: continue
			var transport = room.link if online else room.network
			if transport!=conn or room.local_id!=id or not room.locked or room.pin!=old_pin or room.my_skin()!=skin or room.players.size()!=count:
				_fail("lost seat, session or room settings")
				return
			if current_scene.yard.level_id!=PATH[k] or current_scene.palms.size()!=Route.STOPS[PATH[k]].roots.size():
				_fail("wrong property")
				return
			ready = true
			break
		if not ready:
			_fail("waiting for level "+str(k+1)+" / "+room.status)
			return
		var team = current_scene.crew
		var trees: Array = current_scene.palms
		# Independent trees can have identical fruit and frond indices.
		# Populate two palms, then require every peer to see those exact states.
		if seat==1:
			for j in [0,trees.size()-1]:
				var tree = trees[j]
				var worker = team.workers[1 if j==0 else 2]
				worker.palm = tree
				worker.ground = tree.position+Vector3.BACK*0.84
				worker._pose(0)
				worker.start()
				var nut: MeshInstance3D = tree.detach(4,current_scene.harvest)
				nut.global_position = tree.position+Vector3(1.25,0.123,0.5)
				nut.set_meta("loose",true)
				current_scene.harvest.impact("yard",nut.global_position,-1,worker.slot,nut)
				tree.sever(2)
			var size_bytes := var_to_bytes(["event",team.epoch,["finish",team.state.pack()]]).size()
			if size_bytes>=8192:
				_fail("snapshot exceeds online transport limit")
				return
		var seen := false
		while not ended and Time.get_ticks_msec()<deadline:
			await _frame()
			if team.workers[2].palm!=trees.back() or current_scene.harvest.trims()!=2: continue
			if trees[0].attached(4) or trees.back().attached(4) or not trees.back().nuts[4].get_meta("loose",false): continue
			if trees[0].delivered!=1 or trees.back().delivered!=1 or team.me.delivered!=2: continue
			seen = true
			break
		if not seen:
			_fail("tree state did not arrive")
			return
		if seat!=1: room.say("seen%d"%k)
		else:
			if not await _heard("seen%d"%k,deadline): return
			if k==0:
				if not _finish_mango(team,trees): return
			else:
				team.defeat = k==2
				team.finish()
		while not team.done and not ended and Time.get_ticks_msec()<deadline: await _frame()
		if not team.done or team.defeat!=(k==2):
			_fail("result mismatch")
			return
		if k==0 and (not team.h.filled() or trees[0].delivered!=9 or trees[1].delivered!=6):
			_fail("crew received a bill before both palms were ready")
			return
		print("Seat ",id,"   epoch ",room.epoch,"   ",current_scene.yard.level.name,"   palms ",trees.size(),"   connected ",room.players.size())
		if seat!=1: room.say("done%d"%k)
		else:
			if not await _heard("done%d"%k,deadline): return
			if k+1<PATH.size():
				# Keep diagnostic chat well under the four messages/s cap.
				await create_timer(0.8).timeout
				current_scene.panel._action("start")
		if k+1==PATH.size():
			if seat==1: room.say("complete")
			else:
				while reports.get(1)!="complete" and Time.get_ticks_msec()<deadline: await _frame()
			for n in 7: await _frame()
	print("ROUTE OK seat ",id,"   ",PATH.size()," yards / same connection")
	quit(0)

# First yard only. Return everyone to the ground, overfill A and leave B
# one short. Let the host's normal settlement logic send the final receipt.
func _finish_mango(team, trees: Array) -> bool:
	for actor in team.workers.values():
		actor.phase = actor.Phase.YARD
	# Coconut 4 on each tree already landed during the snapshot check.
	var a = trees[0]
	var b = trees[1]
	for i in a.nuts.size():
		if a.attached(i): team.h.impact("yard",a.position,-1,1,a.detach(i,team.h))
	for i in b.nuts.size():
		if not b.attached(i): continue
		if b.delivered==team.h.target()-1: break
		team.h.impact("yard",b.position,-1,2,b.detach(i,team.h))
	team.advance(1.0/60.0,0,0,false,false)
	if team.wait_for_bill>0 or team.done or team.h.progress()!=11:
		_fail("surplus on palm A covered a missing coconut on B")
		return false
	for i in b.nuts.size():
		if not b.attached(i): continue
		team.h.impact("yard",b.position,-1,2,b.detach(i,team.h))
		break
	return true

func _heard(msg: String, until: int) -> bool:
	while not ended and Time.get_ticks_msec()<until:
		var all_ready := true
		for peer in range(2,count+1):
			if reports.get(peer)!=msg: all_ready = false
		if all_ready: return true
		await _frame()
	_fail("report "+msg+" "+str(reports))
	return false
