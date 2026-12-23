## Run two hands against the same fruit, then switch seats and apply a full
## snapshot to a fresh scene. Tests use the game's real bill and flight code.
extends SceneTree
var room
var game
var team
var palm
var h
var a
var b
var c
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)

func _scene() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	team = game.crew
	palm = game.palm
	h = game.harvest
	a = team.workers[1]
	b = team.workers[2]
	c = team.workers[3]

func _crown(actor, angle: float) -> void:
	actor.phase = actor.Phase.CLIMB
	actor.angle = angle
	actor.height = actor.TOP
	actor.hand_goal = actor.TOP
	actor.reached_top = true
	actor.auto_look = false
	actor.yaw = 0
	actor.pitch = 0.92
	actor._pose(0.2)

func _look(actor, point: Vector3) -> void:
	var v: Vector3 = actor.global_basis.inverse()*(point-actor.eyes.global_position)
	actor.yaw = atan2(-v.x,-v.z)
	actor.pitch = atan2(v.y,Vector2(v.x,v.z).length())
	actor._pose(0)

func step(seconds: float) -> void:
	for i in ceili(60.0*seconds): team.advance(1.0/60.0,0,0,false,false)

func _race() -> void:
	for actor in [a,b]:
		_crown(actor,palm.NUT_ANGLES[0]+0.15)
		_look(actor,palm.nuts[0].global_position)
		check(actor.aimed_nut()==0,"Both climbers see the same nut")
		actor.click(0)
	step(0.62)
	check(a.held==palm.nuts[0] and b.held==null,"One owner after two swings")
	check(team.stats[1].cuts==1 and team.stats[2].cuts==0,"No duplicate cut")
	check(b.message.contains("first"),"Explain which cut won")
	check(h.pay()==0 and a.delivered==0,"No credit before a landing")

	# Pull a second player into the same cut, this time on a dry leaf.
	var d = team.workers[4]
	for actor in [b,d]:
		_crown(actor,1.13)
		_look(actor,palm.spot(0))
		check(actor.aimed_stem()==0,"Both see the same dry frond")
		actor.click(0)
	step(0.62)
	check(palm.cut[0] and team.stats[2].trims+team.stats[4].trims==1,"One trim")
	check(h.pay()==20,"Pay for the frond only once")

func _pass() -> void:
	a.toss(true)
	var f = h.flying[0]
	c.braced = true
	check(not team.intercept(f,c.eyes.global_position),"No transfer inside the thrower's hands")
	f.airborne = 0.15
	check(team.intercept(f,c.eyes.global_position) and f.stopped,"Braced teammate intercepts")
	step(0.36)
	check(c.held==palm.nuts[0] and a.delivered==0 and h.flying.is_empty(),"Catch is a transfer")
	check(h.relays==0,"No relay money until delivery")
	team.deposit(c)
	check(c.held!=null and h.pay()==20,"Cannot bank from across the yard")
	# Pass it on again. A second catch earns a contribution but no double pay.
	b.phase = b.Phase.YARD
	b.ground = game.yard.basket_position+Vector3(0,0,1.1)
	b._pose(0)
	b.braced = true
	c.toss(false)
	f = h.flying[0]
	f.airborne = 0.19
	check(team.intercept(f,b.eyes.global_position),"Second relay")
	step(0.32)
	b.start()
	team.deposit(b)
	step(0.1)
	check(h.baskets==1 and h.relays==1 and a.delivered==1 and b.delivered==1,"Single bank across the crew")
	check(h.pay()==140 and team.stats[3].catches==1 and team.stats[2].catches==1,"One coconut and two catch credits")

func _unready() -> void:
	a._catch_fruit(1)
	a.toss(true)
	var f = h.flying[0]
	f.airborne = 0.18
	c.braced = false
	check(team.intercept(f,c.eyes.global_position) and f.reported,"Unready teammate hit")
	check(c.startled>0 and h.bruised==1 and h.pay()==140,"No payment for a bruised nut")
	step(3.0)
	check(a.delivered==2 and h.flying.is_empty(),"Bounces do not pay again")

func _rescue() -> void:
	_crown(a,1.42)
	_crown(b,2.31)
	b._slip()
	check(team.help_target(a)==b,"Free hand near a slip")
	for i in 20: team.advance(1.0/60,0,0,true,false)
	check(b.phase==b.Phase.CLIMB and b.height>7.3 and b.falls==0,"Teammate stops the slide")
	check(team.stats[1].saves==1 and a.assist_time>0,"Record one assist and animate the hand")
	step(0.80)
	_crown(a,-0.12)
	b._slip()
	check(team.help_target(a)==null,"No reaching through the palm")
	b.tick(0.01,0,0,true)
	check(team.stats[1].saves==1,"A self recovery is separate from a teammate save")
	b.caught = 0

func _retaliation() -> void:
	_crown(b,-1.4)
	for i in [2,3]:
		palm.detach(i,h).visible = false
		h.impact("uncle",h.uncle.head.global_position,-1,2,palm.nuts[i])
	check(h.culprit==2 and h.uncle.preparing,"The customer knows who hit him")
	step(1.3)
	check(h.shoe_left>0 and h.shoe_target==2,"The chappal flies toward the guest")
	step(1.2)
	check(b.phase==b.Phase.SLIP and a.phase==a.Phase.CLIMB,"Only the thrower slips")
	b.tick(0.02,0,0,true)
	check(b.phase==b.Phase.CLIMB and b.caught==1,"Catch a guest's slip")
	b.braced = false
	b.chappal_hit()
	step(1.45)
	check(b.phase==b.Phase.FALL and b.falls==1,"Ragdoll after a missed catch")
	step(3.2)
	check(b.phase==b.Phase.CLIMB and b.height<0.1 and b.delivered==4 and h.pay()==140,"Keep progress after a fall")

func _disconnect() -> void:
	var d = team.workers[4]
	d._catch_fruit(4)
	step(0.55)
	check(d.held==palm.nuts[4],"Leaving with a coconut")
	team._remove(4)
	room.players.erase(4)
	check(h.flying.size()==1 and h.flying[0].sender==0,"Disconnected player drops the fruit")
	check(not team.workers.has(4) and not team.voice.speakers.has(4),"Free the old seat and its audio")
	step(3.4)
	check(a.delivered==5 and h.flying.is_empty() and not palm.attached(4),"Settle the dropped coconut exactly once")
	room.players[4] = {"name":"New mate","ready":true}
	team.sync_players()
	check(team.stats[4].cuts==0 and team.workers[4].held==null,"Replacement starts with empty hands")

func _gather() -> void:
	var at := Vector3(-3.2,0,4.8)
	var nut: MeshInstance3D = palm.detach(5,h)
	h._launch(nut,at+Vector3.UP,Vector3.DOWN,1)
	step(1.55)
	check(nut.get_meta("loose",false) and team.loose_near()!=null,"Safe landings become available")
	check(a.delivered==6,"Initial landing scored once")
	var receipt: int = h.pay()
	c.ground = at+Vector3.RIGHT
	c._pose(0)
	c.start()
	check(c.held==nut and c.collected(),"E collects a settled coconut")
	var d = team.workers[4]
	d.ground = at
	d.start()
	check(not d.held,"A second player cannot collect the same fruit")
	step(0.33)
	c.click(0)
	c.release_throw()
	check(c.held==nut and not c.charging,"Collected coconut cannot be thrown for a second payment")
	c.click(1)
	check(not c.held and h.flying.is_empty() and team.loose_near(d)==nut,"Set down a coconut for a teammate")
	d.start()
	d.ground = game.yard.basket_position+Vector3.RIGHT
	d.start()
	step(0.1)
	check(not d.held and not nut.get_meta("loose",false),"Deposit removes the pickup")
	check(h.pay()==receipt+30 and a.delivered==6 and h.relays==1 and h.baskets==2,"Only the basket bonus changes")

func _late_join() -> void:
	a._catch_fruit(6)
	step(0.9)
	var earlier: PackedFloat32Array = team.state.pack()
	_crown(b,1.77)
	b._catch_fruit(7)
	step(0.55)
	var latest: PackedFloat32Array = team.state.pack()
	var pay: int = h.pay()
	var packet_size := var_to_bytes(["world",team.epoch,latest]).size()
	check(packet_size<1350,"World fits a single datagram")
	game.reloading = true
	game.queue_free()
	await process_frame
	await process_frame
	room.hosting = false
	room.local_id = 3
	_scene()
	team.state.read(latest)
	team.state.animate(0.02)
	check(team.has_world and c.delivered==6 and h.pay()==pay,"Join the in-progress ledger")
	check(a.held==palm.nuts[6] and b.held==palm.nuts[7] and not c.held,"Join while two people carry fruit")
	check(not palm.attached(0) and palm.attached(8) and palm.cut[0],"Correct fronds and fruit in a new scene")
	check(h.uncle.hits==2 and b.falls==1 and h.relays==1,"Rebuild customer and personal stats")
	check(team.stats[1].saves==1,"A late arrival sees saves")
	check(team.stats[2].cuts==1 and team.stats[1].cuts==3,"Rebuild pick counts")
	team.state.read(earlier)
	check(b.held==palm.nuts[7],"Late packet cannot restore removed fruit")
	var invalid := latest.duplicate()
	invalid[0] += 50
	invalid[5] = NAN
	team.state.read(invalid)
	check(team.state.serial==int(latest[0]),"Reject invalid coordinates")

func _run() -> void:
	room = root.get_node_or_null("CrewRoom")
	if not room:
		room = preload("res://crew/room.gd").new()
		room.name = "CrewRoom"
		root.add_child(room)
	room.port = randi_range(39600,42200)
	room.loopback = true
	check(room.host_room("Achu"),"Open loopback host")
	for slot in [2,3,4]: room.players[slot] = {"name":"Mate%d"%slot,"ready":true}
	room.begin()
	_scene()
	_race()
	_pass()
	_unready()
	_rescue()
	_retaliation()
	_disconnect()
	_gather()
	await _late_join()
	game.reloading = true
	room.leave()
	game.queue_free()
	await create_timer(0.25).timeout
	print("THENGA team   %d checks   %d failed"%[checks,failures])
	quit(1 if failures else 0)
