## A single host runs every climber, every flight, and the bill. Guests send
## controls, never outcomes. A guest's mouse still turns the view immediately.
extends Node
const Worker = preload("res://crew/worker.gd")
const Body = preload("res://scripts/body.gd")
const State = preload("res://crew/state.gd")
const Voice = preload("res://crew/voice.gd")
const Route = preload("res://scripts/route.gd")
const SNAPSHOT_RATE := 24.0
const INPUT_RATE := 40.0
const CATCH_RADIUS := 1.09
const HEAD_RADIUS := 0.327
const BODY_RADIUS := 0.31
const CHEST_DROP := 0.37
const HIP_DROP := 0.86
const REVIVE_REACH := 1.84
const WIPE_VIEW := 1.85
const RESCUE_REACH := 1.27
const RESCUE_DELAY := 0.18
const SWEEP_SECONDS := preload("res://scripts/ground_fruit.gd").SWEEP_SECONDS
const KEY_ACTIONS := ["use","jump","left","right","release","focus","warn","cancel","call0","call1","call2","call3"]

var room
var job
var h
var me
var workers := {}
var stats := {}
var inputs := {}
var controls_since := {}
var last_look := {}
var state := State.new()
var voice: Node
var epoch := 0
var next_send := 0.0
var next_input := 0.0
var look_number := 0
var look_lock := 0.0
var done := false
var defeat := false
var wipe_left := WIPE_VIEW
var has_world := false
var notice := ""
var notice_time := 0.0
var wait_for_bill := 0.0
var talk_text := ""
var talk_slot := 0
var talk_left := 0.0
var call_delay := 0.0

func setup(main, session) -> void:
	job = main
	room = session
	epoch = room.epoch
	me = job.player
	h = job.harvest
	h.crew = self
	voice = Voice.new()
	add_child(voice)
	voice.setup(self)
	room.changed.connect(sync_players)
	room.member_left.connect(_remove)
	room.received.connect(_packet)
	room.message.connect(_chat)
	state.setup(self)
	sync_players()
	has_world = room.hosting
	if not room.hosting: job.yard.set_process(false)
	note(job.yard.level.name+"   •   "+Route.brief(job.yard.level,true),3.6)

func sync_players() -> void:
	if not room.in_game or room.epoch!=epoch: return
	for slot in room.players:
		if workers.has(slot): continue
		var local: bool = slot==room.local_id
		var worker = me if local else _make_worker(slot)
		stats[slot] = {"cuts":0,"catches":0,"trims":0,"saves":0}
		workers[slot] = worker
		inputs[slot] = [0.0,0.0,false,false,false]
		controls_since[slot] = 0.0
		last_look[slot] = -1
		worker.enlist(self,slot,local)
		if room.hosting:
			worker.effect.connect(_sound.bind(slot))
			if not local:
				worker.picked.connect(h._picked.bind(slot))
				worker.launched.connect(h._launch.bind(slot))
				worker.trimmed.connect(job._cut.bind(slot))
				note(room.label(slot)+" joined the crew")
		if not local: voice.add_speaker(slot,worker)
		if done: worker.phase = worker.Phase.DONE
	me.eyes.make_current()
	next_send = 0

func _make_worker(id: int) -> Node3D:
	var worker := Worker.new()
	worker.name = "Worker%d"%id
	var body := Body.new()
	body.name = "Body"
	worker.add_child(body)
	var eye := Camera3D.new()
	eye.name = "Eyes"
	eye.fov = me.eyes.fov
	eye.near = me.eyes.near
	worker.add_child(eye)
	job.add_child(worker)
	return worker

func _remove(slot: int) -> void:
	if not workers.has(slot) or not room.in_game: return
	var actor = workers[slot]
	if actor.held:
		if room.hosting: actor.toss(true)
		else:
			actor.held.reparent(h,true)
			actor.held = null
	if h.shoe_target==slot: h.shoe_target = 0
	if h.culprit==slot: h.culprit = 0
	for flight in h.flying:
		if flight.sender==slot: flight.sender = 0
	for worker in workers.values():
		if worker.down and worker.down.helper==slot:
			worker.down.helper = 0
			worker.down.poured = 0
		if worker.pouring_for==slot: worker.pouring_for = 0
	workers.erase(slot)
	inputs.erase(slot)
	stats.erase(slot)
	state.forget(slot)
	voice.remove_speaker(slot)
	note(room.label(slot)+" left the yard")
	actor.queue_free()

func speaking(slot: int) -> bool:
	return voice!=null and voice.speaking(slot)

func note(words: String, duration:=1.85) -> void:
	notice = words
	notice_time = duration

func _chat(slot: int, words: String) -> void:
	talk_text = words
	talk_slot = slot
	talk_left = 4.7

func hands_full() -> bool:
	for worker in workers.values():
		if worker.held: return true
	return false

func in_air() -> bool:
	for worker in workers.values():
		if worker.airborne(): return true
	return false

func up_tree() -> int:
	var count := 0
	for worker in workers.values():
		if worker.phase not in [worker.Phase.YARD,worker.Phase.DONE]: count += 1
	return count

func broadcast(data: Array) -> void:
	if room.hosting: room.send_all(["event",epoch,data])

func tell(slot: int, words: String, duration:=1.2) -> void:
	if slot==room.local_id: me.say(words,duration)
	elif room.hosting: room.send_one(slot,["event",epoch,["tell",words,duration]])

func picked(slot: int, index: int, tree_id: int) -> void:
	stats[slot].cuts += 1
	workers[slot].message_time = 0.0
	broadcast(["pluck",slot,index,tree_id])

func trimmed(slot: int, index: int, tree_id: int) -> void:
	stats[slot].trims += 1
	tell(slot,"Clean cut   +₹20",0.92)
	broadcast(["trim",slot,index,tree_id])

func thrown(slot: int, fruit: MeshInstance3D) -> void:
	if workers.has(slot): workers[slot].message_time = 0
	fruit.set_meta("last_pass",slot)

func loose_near(worker=null) -> MeshInstance3D:
	return h.ground_fruit.nearest(worker)

## A touch is a transfer, not a landing. Pay and the goal advance only when
## this exact coconut comes to rest, even after multiple passes.
func intercept(flight, at: Vector3) -> bool:
	if flight.airborne<0.055 or at.y<0.47: return false
	var partner
	var best := CATCH_RADIUS
	for actor in workers.values():
		if actor.slot==flight.sender or actor.phase!=actor.Phase.YARD or actor.down or actor.pouring_for: continue
		var eye: Vector3 = actor.eyes.global_position
		var distance := Vector2(eye.x-at.x,eye.z-at.z).length()
		if actor.braced and not actor.held and actor.startled<=0 and at.y>=0.47+actor.air_height and at.y<=2.17+actor.air_height and distance<best:
			partner = actor
			best = distance
	if partner:
		flight.stopped = true
		flight.fruit.set_meta("relay",true)
		stats[partner.slot].catches += 1
		partner.receive_pass(flight.fruit)
		var words: String = room.label(partner.slot)+" caught it!"
		note(words)
		broadcast(["catch",partner.slot,words])
		return true
	var body_hit
	for actor in workers.values():
		if actor.slot==flight.sender or actor.down or actor.immunity>0: continue
		if actor.phase in [actor.Phase.LAND,actor.Phase.FALL,actor.Phase.DONE]: continue
		var head: Vector3 = actor.head_point()
		if head.distance_to(at)>HEAD_RADIUS:
			# Follow the shirt while jumping or climbing. Leave room for
			# the existing head hit and give raised hands first refusal.
			var drop := head.y-at.y
			var centre := head-Vector3.UP*clampf(drop,CHEST_DROP,HIP_DROP)
			if drop>0.26 and centre.distance_to(at)<BODY_RADIUS:
				body_hit = actor
			continue
		# The very same thenga cracks on impact. Its water stays with the
		# casualty so the ninth coconut can never make a rescue impossible.
		flight.fruit.set_meta("victim",room.label(actor.slot))
		flight._impact("teammate",h)
		flight.stopped = true
		flight.fruit.visible = false
		actor.knock_out(flight.velocity)
		return true
	if body_hit:
		flight.fruit.set_meta("victim",room.label(body_hit.slot))
		flight._impact("body",h)
		# A bruised coconut bounces away. Its landing cannot score again.
		flight.velocity = -flight.velocity*Vector3(0.24,0,0.24)+Vector3.UP*1.45
		return true
	return false

func down_count() -> int:
	var total := 0
	for worker in workers.values():
		if worker.down and worker.down.waking<=0: total += 1
	return total

func nearest_down(worker):
	if worker.down or worker.airborne() or worker.phase!=worker.Phase.YARD: return null
	var result
	var best := REVIVE_REACH
	for mate in workers.values():
		if not mate.down or mate.down.waking>0 or not mate.down.landed: continue
		if mate.down.helper not in [0,worker.slot]: continue
		var head: Vector3 = mate.down.face
		var gap: float = Vector2(worker.ground.x-head.x,worker.ground.z-head.z).length()
		if gap<best:
			best = gap
			result = mate
	return result

# Held E is a continuous action. Losing focus, walking away or letting go
# gives the coconut back. A slot can only pour for one partner at a time.
func _revives(dt: float) -> void:
	for worker in workers.values(): worker.pouring_for = 0
	for patient in workers.values():
		if not patient.down or patient.down.waking>0: continue
		var ko = patient.down
		var helper
		for other in workers.values():
			if other.down or other.held or other.pouring_for or other.startled>0 or not inputs[other.slot][4]: continue
			if nearest_down(other)==patient:
				helper = other
				break
		if not helper:
			ko.helper = 0
			ko.poured = 0
			continue
		ko.helper = helper.slot
		helper.pouring_for = patient.slot
		var before: float = ko.poured
		ko.poured += dt
		if before<ko.POUR_TIME*0.4 and ko.poured>=ko.POUR_TIME*0.4:
			_play_from(helper.slot,"pour")
			broadcast(["fx",helper.slot,"pour"])
		if ko.poured<ko.POUR_TIME: continue
		ko.waking = 0.001
		ko.helper = 0
		helper.pouring_for = 0
		stats[helper.slot].saves += 1
		var words: String = room.label(helper.slot)+" revived "+room.label(patient.slot)+" with coconut water!"
		note(words,2.4)
		job.sound.meme("wow")
		job.sound.play("ready")
		broadcast(["revive",helper.slot,words,patient.slot])

## Another braced climber can take the weight. Check after both players
## have moved so the slipping player's own attempt always comes first.
func help_target(helper):
	if helper.phase!=helper.Phase.CLIMB or helper.held or helper.swing>0 or helper.assist_time>0: return null
	for mate in workers.values():
		if mate.phase!=mate.Phase.SLIP or mate.palm!=helper.palm: continue
		if absf(wrapf(mate.angle-helper.angle,-PI,PI))>1.55: continue
		if helper.eyes.global_position.distance_to(mate.eyes.global_position)<=RESCUE_REACH:
			return mate
	return null

func _help() -> void:
	for helper in workers.values():
		if not helper.braced: continue
		var mate = help_target(helper)
		if not mate or mate.elapsed<RESCUE_DELAY: continue
		mate._recover()
		stats[helper.slot].saves += 1
		helper.reach_for(mate)
		var words: String = room.label(helper.slot)+" saved "+room.label(mate.slot)+"!"
		note(words)
		broadcast(["help",helper.slot,words,mate.slot])

func stagger(actor) -> void:
	actor.startled = 0.85
	if actor.held: actor.toss(true)
	tell(actor.slot,"Ayyo!   Hold right click to catch",1.45)

func scored(slot: int, kind: String, at: Vector3) -> void:
	var source: String = room.label(slot) if workers.has(slot) else "Crew"
	h.last_result = source+"   •   "+h.last_result
	broadcast(["score",kind,at,h.last_result])

func _play_from(slot: int, clip: String) -> void:
	if slot==room.local_id: job.sound.play(clip)
	elif workers.has(slot): job.sound.play_near(clip,workers[slot].eyes)

func _sound(clip: String, slot: int) -> void:
	# The host's own effects are already connected by job.gd.
	if slot!=room.local_id: _play_from(slot,clip)
	broadcast(["fx",slot,clip])

func _event(data: Array) -> void:
	if data.size()<2 or not data[0] is String: return
	if data[0]=="finish":
		if data[1] is PackedFloat32Array: state.read(data[1])
		return
	if data.size()<3: return
	match data[0]:
		"fx":
			if data[1] is int and data[2] is String: _play_from(data[1],data[2])
		"tell":
			if data[1] is String and data[2] is float and is_finite(data[2]):
				me.say(data[1].left(120),clampf(data[2],0,5))
		"revive":
			if data[2] is String: note(data[2].left(115),2.4)
			job.sound.meme("wow")
			job.sound.play("ready")
		"catch","help":
			if data[2] is String: note(data[2].left(96))
			if data[0]=="help" and data.size()==4 and workers.has(data[1]) and workers.has(data[3]):
				workers[data[1]].reach_for(workers[data[3]])
		"score":
			if data.size()!=4 or not data[1] is String or not data[2] is Vector3 or not data[3] is String: return
			if not data[2].is_finite(): return
			h.result_time = 1.58
			h.last_result = data[3].left(100)
			h.play_impact(data[1])
			if data[1] in ["uncle","teammate","body","mirror","yard"]:
				job._chips(data[2],Color("c3f6ff") if data[1]=="mirror" else Color("ffcc58"))
		"reaction":
			if data[1] is String and data[2] is String: h._reaction(data[1].left(120),data[2].left(120))
		"hop":
			if data[2] is float and is_finite(data[2]) and data[2]>0: job.sound.rebound(data[2])
		"pluck","trim":
			if data.size()!=4 or not data[2] is int or not data[3] is int: return
			if data[3]<0 or data[3]>=job.palms.size(): return
			var tree = job.palms[data[3]]
			var i: int = data[2]
			if data[0]=="pluck":
				if i>=0 and i<tree.nuts.size(): job._chips(tree.nuts[i].global_position)
			elif i>=0 and i<tree.dry.size():
				if data[1]==room.local_id: job.last_cut_time = me.time
				if not tree.cut[i]: job._chips(tree.spot(i))
		"call":
			if data[1] is int and data[2] is int: _call(data[1],data[2])

func _call(slot: int, line: int) -> void:
	if line<0 or line>=room.CALLS.size() or not workers.has(slot) or room.silenced.has(slot): return
	workers[slot].call = line
	workers[slot].calling = 1.8
	_chat(slot,room.CALLS[line])
	_play_from(slot,"whistle" if line==1 else "ready")

func look(offset: Vector2) -> void:
	if room.loading or done or me.down or defeat: return
	me.look(offset)
	look_number += 1
	look_lock = 0.18

func action(key: String) -> void:
	if room.loading or done or defeat or not has_world or (me.down and not key.begins_with("call")): return
	if key.begins_with("call"):
		if call_delay>0: return
		call_delay = 0.85
	if room.hosting:
		_apply(me,key)
	else:
		if key=="focus":
			me.centre_view()
			look_lock = 0.18
		room.send_host(["key",epoch,key,me.yaw,me.pitch,look_number])

func _apply(actor,key: String) -> void:
	if defeat or ((actor.down or actor.pouring_for) and not key.begins_with("call")): return
	match key:
		"use": actor.start()
		"jump": actor.jump()
		"left": actor.click(0)
		"right": actor.click(1)
		"release": actor.release_throw()
		"focus": actor.centre_view()
		"warn":
			if actor.held: h.warn(actor.slot)
			else: _apply(actor,"call1")
		"cancel":
			actor.charging = false
			actor.charge = 0
		"call0","call1","call2","call3":
			if actor.calling>1.23: return
			var index := int(key.right(1))
			_call(actor.slot,index)
			broadcast(["call",actor.slot,index])

func _aim(actor, yaw, pitch, seq) -> void:
	if actor.down or not yaw is float or not pitch is float or not seq is int: return
	if not is_finite(yaw) or not is_finite(pitch) or absf(yaw)>7.0: return
	if seq<=last_look[actor.slot]: return
	last_look[actor.slot] = seq
	actor.look(Vector2(actor.yaw-yaw,actor.pitch-pitch)/actor.sensitivity)
	actor._pose(0.0)

func _packet(slot: int, data: Array) -> void:
	if data.size()<3 or data[1]!=epoch: return
	if data[0]=="voice":
		voice.receive(slot,data)
		return
	if room.hosting:
		if not workers.has(slot) or done: return
		var actor = workers[slot]
		if data[0]=="move" and data.size()==11:
			if not (data[2] is float and data[3] is float and is_finite(data[2]) and is_finite(data[3])): return
			if not (data[4] is bool and data[5] is bool and data[9] is bool and data[10] is bool): return
			inputs[slot] = [clampf(data[2],-1,1),clampf(data[3],-1,1),data[4],data[5],data[10]]
			controls_since[slot] = 0.0
			if actor.manual!=data[9]: actor.change_mode()
			_aim(actor,data[6],data[7],data[8])
		elif data[0]=="key" and data.size()==6 and data[2] is String and data[2] in KEY_ACTIONS:
			_aim(actor,data[3],data[4],data[5])
			_apply(actor,data[2])
	elif data[0]=="world" and data[2] is PackedFloat32Array and not done:
		state.read(data[2])
	elif data[0]=="event" and data[2] is Array and not data[2].is_empty():
		_event(data[2])

func advance(dt: float, vertical: float, around: float, grip: bool, sprint: bool, use_held:=false) -> void:
	if room.epoch!=epoch or not room.in_game: return
	if room.loading: return
	notice_time = maxf(0,notice_time-dt)
	talk_left = maxf(0,talk_left-dt)
	call_delay = maxf(0,call_delay-dt)
	look_lock = maxf(0,look_lock-dt)
	voice.tick(dt)
	if not done:
		if room.hosting:
			inputs[1] = [vertical,around,grip,sprint,use_held]
			_simulate(dt)
		else:
			next_input -= dt
			if has_world and next_input<=0:
				room.send_host(["move",epoch,vertical,around,grip,sprint,me.yaw,me.pitch,look_number,me.manual,use_held],room.LIVE)
				next_input = 1.0/INPUT_RATE
			state.animate(dt)
		for actor in workers.values():
			if actor==me: continue
			# Keep close teammates from covering the local camera on the same trunk.
			var separation: float = actor.eyes.global_position.distance_to(me.eyes.global_position)
			actor.visible = actor.down!=null or separation>0.48
		job.sound.update_hazards(me)
	if room.hosting:
		next_send -= dt
		if next_send<=0:
			if workers.size()>1: room.send_all(["world",epoch,state.pack()],room.LIVE)
			next_send = 1.0/SNAPSHOT_RATE if not done else 0.35
	job.hud.queue_redraw()

func _simulate(dt: float) -> void:
	job.job_time += dt
	var steadied := {}
	for slot in workers:
		var actor = workers[slot]
		if slot!=1:
			controls_since[slot] += dt
			if controls_since[slot]>0.38:
				inputs[slot] = [0.0,0.0,false,false,false]
				actor.charging = false
		var axes: Array = inputs[slot]
		actor.sprint = axes[3]
		actor.tick(dt,axes[0],axes[1],axes[2])
		if actor.phase==actor.Phase.CLIMB and actor.braced: steadied[actor.palm.number] = true
	if not steadied.is_empty(): _help()
	for tree in job.palms:
		tree.update_wind(dt,steadied.has(tree.number))
	h.tick(dt)
	for actor in workers.values(): actor.delivered = me.delivered
	var fallen := down_count()
	if not defeat and fallen==workers.size() and fallen>0:
		defeat = true
		if not room.locked:
			room.wipe_lock = true
			room.toggle_lock()
		note("Everyone is down!",WIPE_VIEW)
	if defeat:
		wipe_left -= dt
		if wipe_left<=0: finish()
		return
	_revives(dt)
	if fallen==0 and h.filled() and up_tree()==0 and not hands_full() and h.flying.is_empty():
		wait_for_bill += dt
		if not in_air() and wait_for_bill>=(SWEEP_SECONDS if loose_near() else 0.52): finish()
	else: wait_for_bill = 0

func finish() -> void:
	if done: return
	done = true
	for actor in workers.values():
		actor.phase = actor.Phase.DONE
		actor.body.visible = defeat and actor.down!=null
	if room.hosting: broadcast(["finish",state.pack()])
	job._finish()
