## Real ENet sockets using the loopback interface only.
extends SceneTree
const Room = preload("res://crew/room.gd")
var failures := 0
var checks := 0
var port := randi_range(33200,39500)
var rooms := []

func _initialize() -> void:
	call_deferred("_run")

func tick(frames:=8) -> void:
	for i in frames: await process_frame

func create() -> Node:
	var room := Room.new()
	room.port = port
	room.loopback = true
	root.add_child(room)
	rooms.append(room)
	return room

func verify(test: bool, title: String) -> void:
	checks += 1
	if not test:
		failures += 1
		push_error(title)

func _run() -> void:
	var host := create()
	var buddy := create()
	var second := create()
	var third := create()
	var fifth := create()
	verify(host.host_room("Host"),"Host room")
	verify(host._valid_roster(host.players,1),"Current seat belongs to this room")
	verify(not host._valid_roster({1:{"name":"Host","ready":true}, 5:{"name":"Extra","ready":false}},5),"No invalid shirt or spawn index")
	verify(not host._valid_roster({1:{"name":"Host"}},1),"No incomplete seats")
	verify(not host.host_room("Same port"),"Reject double host")
	buddy.search()
	await tick()
	verify(buddy.discovery.results.size()==1,"Discover local room")
	verify(not buddy.join_room("Me","bad","1234"),"Bad address")
	buddy.join_room("Guest","127.0.0.1:"+str(port),"0000")
	await tick(18)
	verify(not buddy.connected and buddy.status.contains("code"),"Deny wrong PIN "+buddy.status)
	verify(buddy.join_room("Muthu",host.invite(),""),"Parse invite")
	await tick(20)
	verify(buddy.connected and host.players.size()==2,"Admitted peer "+buddy.status)
	buddy.toggle_ready()
	await tick()
	verify(host.players.get(2,{}).get("ready",false),"Ready switch")
	host.toggle_lock()
	second.join_room("Ashok",host.invite(),"")
	await tick(20)
	verify(not second.connected and second.status.contains("locked"),"Locked lobby")
	host.toggle_lock()
	second.join_room("Ashok",host.invite(),"")
	third.join_room("Salim",host.invite(),"")
	await tick(24)
	verify(host.players.size()==4 and buddy.players.size()==4,"Four slots")
	fifth.join_room("Fifth",host.invite(),"")
	await tick(18)
	verify(not fifth.connected and fifth.status.contains("four"),"Reject fifth")
	buddy.say("വണക്കം!")
	await tick()
	verify(host.chat.size()==1 and third.chat.size()==1,"Chat relay")
	host.begin()
	await tick()
	verify(buddy.in_game and second.epoch==1,"Start together")
	var free: int = third.local_id
	third.leave()
	await tick()
	verify(host.players.size()==3,"Depart cleanly")
	fifth.join_room("Fifth",host.invite(),"")
	await tick(20)
	verify(fifth.in_game and fifth.local_id==free,"Late join fills slot")
	host.kick(free)
	await tick(16)
	verify(not fifth.connected and host.players.size()==3,"Kick one")
	host.begin()
	await tick()
	verify(buddy.epoch==2 and second.epoch==2,"Switch jobs together")
	host.leave()
	await tick()
	verify(not buddy.connected and not second.connected,"Host exit")
	for room in rooms: room.queue_free()
	await tick(2)
	print("THENGA room   %d checks   %d failed"%[checks,failures])
	quit(1 if failures else 0)
