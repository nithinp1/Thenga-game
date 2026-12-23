## Walk, jump and handle fruit on the ground. The same worker climbs the
## palm solo or in a crew. Only the host runs the crew's movement rules.
extends "res://scripts/climber.gd"

const Knockout = preload("res://crew/knockout.gd")
const WALK_SPEED := 3.55
const RUN_SPEED := 5.65
# The collision rim is 0.77 m from the centre. E reaches only a little
# beyond it, so crossing the yard can never accidentally start a climb.
const TREE_RIM := 0.77
const MOUNT_DISTANCE := 1.0
const JUMP_SPEED := 3.55
const GRAVITY := 9.81
const LAND_TIME := 0.18
const SCOOP_TIME := 0.43
const BASKET_REACH := 1.52
const FLOOR_THROW := 5.7
const FLOOR_POWER := 10.2
const SPAWNS := [Vector3(0,0,5.45),Vector3(1.75,0,4.91),Vector3(-1.84,0,4.83),Vector3(0.79,0,3.45)]
@onready var harvest = $"../Harvest"
var yard_started := false
var air_height := 0.0
var air_speed := 0.0
var landing := 0.0
var grab_buffer := 0.0
var down: Knockout
var pouring_for := 0
var immunity := 0.0
var slot := 0
var ground := Vector3.ZERO
var walking_velocity := Vector3.ZERO
var walking_cycle := 0.0
var pace := 0.0
var sprint := false
var startled := 0.0
var call := -1
var calling := 0.0
const ASSIST_TIME := 0.58
var assist_time := 0.0
var assist_point := Vector3.ZERO

func reach_for(mate) -> void:
	assist_time = ASSIST_TIME
	assist_point = to_local(mate.to_global(Vector3(0,-0.27,0.79)))

func enlist(team: Node, id: int, local: bool) -> void:
	crew = team
	yard_started = true
	slot = id
	ground = SPAWNS[id-1]
	yaw = atan2(ground.x,ground.z)
	pitch = 0.13
	body.dress(team.room.skin_for(id),local)
	_pose(0)

# The host evaluates misses, grip timing and recovery for everyone.
# Forward the same feedback to the guest who made the move.
func say(words: String, duration := 1.15) -> void:
	if crew and crew.room.hosting and slot!=crew.room.local_id:
		if words!=message or message_time<=0.12: crew.tell(slot,words,duration)
	super.say(words,duration)

func head_point() -> Vector3:
	return body.shirt.to_global(Knockout.HEAD)

func knock_out(velocity: Vector3) -> void:
	if down: return
	var hit := head_point()
	if held: toss(true)
	air_height = 0
	air_speed = 0
	landing = 0
	grab_buffer = 0
	var direction := Vector3(velocity.x,0,velocity.z)
	if phase!=Phase.YARD or direction.length()<0.04:
		direction = Vector3(hit.x,0,hit.z)-palm.position
	ground = Vector3(hit.x,0,hit.z)
	height = maxf(0,hit.y-EYE_LEVEL-0.015)
	yaw = atan2(direction.x,direction.z)
	pitch = 0
	angle = 0
	walking_velocity = Vector3.ZERO
	pace = 0
	braced = false
	charging = false
	charge = 0
	yard_turn = false
	assist_time = 0
	startled = 0
	message_time = 0
	swing = 0
	swing_nut = -1
	swing_index = -1
	follow_through = 0
	speed = 0
	turn_speed = 0
	hand_goal = 0
	reached_top = false
	pouring_for = 0
	fall = null
	_change(Phase.YARD)
	start_ragdoll()

func start_ragdoll() -> void:
	down = Knockout.new()
	down.begin(self)
	down.place(self)

func stand_up() -> void:
	if not down: return
	var where: Vector3 = body.to_global(down.pos[down.HIPS])
	ground = _inside_yard(Vector3(where.x,0,where.z))
	down.clear(self)
	down = null
	height = 0
	pitch = 0.08
	immunity = 1.7
	_change(Phase.YARD)
	_pose(0)

func wear_preference() -> void:
	var session = get_parent().room
	if not crew and session and session.preferred_skin>=0:
		body.dress(session.preferred_skin,true)

func enter_yard() -> void:
	if yard_started or phase!=Phase.YARD: return
	yard_started = true
	wear_preference()
	ground = Vector3(0,0,START_DISTANCE)
	yaw = 0.0
	pitch = 0.12
	_pose(0)

func airborne() -> bool:
	return air_height>0.0 or air_speed>0.0

func jump() -> void:
	if not yard_started or phase!=Phase.YARD or down or pouring_for or startled>0: return
	if airborne(): return
	air_speed = JUMP_SPEED
	landing = 0.0
	grab_buffer = 0.0
	effect.emit("step")

func _jump_step(dt: float) -> void:
	landing = maxf(0.0,landing-dt)
	if not airborne(): return
	# Keep the footprint on the ground. The vertical arc only lifts the
	# body, camera and catch volume, so it cannot corrupt trunk distance.
	air_height += air_speed*dt-0.5*GRAVITY*dt*dt
	air_speed -= GRAVITY*dt
	if air_height<=0:
		air_height = 0.0
		air_speed = 0.0
		landing = LAND_TIME
		effect.emit("step")

func at_tree() -> bool:
	var tree = harvest.closest(ground)
	return tree!=null and ground.distance_squared_to(tree.position)<=MOUNT_DISTANCE*MOUNT_DISTANCE

func at_basket() -> bool:
	return ground.distance_to(yard.basket_position)<=BASKET_REACH

func looking_up_trunk() -> bool:
	# Looking up is an explicit way to bypass a pile of loose coconuts.
	if not at_tree() or pitch<=0.52: return false
	return basis.z.dot(ground.direction_to(harvest.closest(ground).position))< -0.62

func start() -> void:
	if phase!=Phase.YARD or startled>0 or down or airborne(): return
	if not yard_started:
		enter_yard()
		return
	grab_buffer = 0.0
	if held:
		if at_basket(): harvest.ground_fruit.deposit(self)
		else: say("Walk to the woven basket")
		return
	if crew and crew.nearest_down(self)!=null: return
	if not looking_up_trunk():
		if harvest.ground_fruit.take(self): return
		if harvest.ground_fruit.just_landed(self):
			grab_buffer = harvest.ground_fruit.GRAB_BUFFER
			return
		if pitch< -0.56:
			say("Move closer to a loose coconut",0.78)
			return
	if not at_tree():
		say("Step right up to the trunk",0.9)
		return
	palm = harvest.closest(ground)
	var offset: Vector3 = ground-palm.position
	angle = atan2(offset.x,offset.z)
	yaw = wrapf(yaw-angle,-PI,PI)
	walking_velocity = Vector3.ZERO
	pace = 0
	landing = 0
	braced = false
	super.start()

func centre_view() -> void:
	if yard_started and phase==Phase.YARD:
		var next = harvest.closest(ground,true)
		if not next: next = harvest.closest(ground)
		var v: Vector3 = (yard.basket_position if held else next.position)-ground
		yaw = atan2(-v.x,-v.z)
		pitch = (-0.78 if at_basket() else -0.33) if held else (0.68 if v.length()<1.1 else 0.18)
	else: super.centre_view()

func click(hand: int) -> void:
	if phase!=Phase.YARD:
		super.click(hand)
		return
	if held:
		if hold_time<0.28: return
		if hand==1: toss(true)
		elif collected(): say("Carry this one to the basket")
		else:
			charging = true
			charge = 0.0
	elif hand==0 and crew:
		say("Hold right click to catch a pass",0.95)

func _catch_fruit(index: int) -> void:
	if crew and not palm.attached(index):
		say("A mate got that one first!")
		return
	super._catch_fruit(index)

func collected() -> bool:
	return held!=null and held.get_meta("loose",false)

func pickup_bend() -> float:
	if not collected() or airborne() or hold_time>=SCOOP_TIME: return 0.0
	# Crouch first, then straighten as the fruit comes up to the palm.
	var t := hold_time/SCOOP_TIME
	return smoothstep(0,0.29,t)*(1.0-smoothstep(0.31,1.0,t))

func receive_pass(fruit: MeshInstance3D) -> void:
	fruit.reparent(body,true)
	held = fruit
	grab_start = fruit.position
	hold_time = 0.0
	charge = 0.0
	charging = false
	braced = false
	effect.emit("pluck")
	if not at_basket(): say("Carry it to the basket" if collected() else "Caught!   Carry it to the basket",1.05)

func toss(drop: bool) -> void:
	if phase==Phase.YARD and collected():
		harvest.ground_fruit.put_down(self)
		return
	if not crew or phase!=Phase.YARD or drop:
		super.toss(drop)
		return
	if not held: return
	var nut := held
	var direction := -eyes.global_basis.z
	var velocity := direction*lerpf(FLOOR_THROW,FLOOR_POWER,charge)
	held = null
	charge = 0.0
	charging = false
	follow_through = 0.36
	dropping = false
	launched.emit(nut,eyes.global_position+direction*0.43,velocity)
	effect.emit("toss")

func _change(to: Phase) -> void:
	if yard_started and to==Phase.DISMOUNT:
		ground = _inside_yard(palm.position+Basis(Vector3.UP,angle).z*1.43)
	super._change(to)

func tick(dt: float, vertical: float, around: float, grip: bool) -> void:
	if not yard_started:
		super.tick(dt,0,0,false)
		return
	immunity = maxf(0,immunity-dt)
	if down:
		time += dt
		down.advance_time(dt)
		down.place(self)
		if down.waking>0:
			down.waking += dt
			if down.waking>=Knockout.WAKE_TIME: stand_up()
		return
	if pouring_for:
		vertical = 0
		around = 0
		grip = false
	calling = maxf(0,calling-dt)
	assist_time = maxf(0,assist_time-dt)
	startled = maxf(0,startled-dt)
	if phase!=Phase.YARD:
		var exiting := phase==Phase.DISMOUNT
		super.tick(dt,vertical,around,grip)
		if exiting and phase==Phase.YARD:
			yaw = atan2(ground.x-palm.position.x,ground.z-palm.position.z)
			pitch = 0.17
			_pose(dt)
		return
	time += dt
	elapsed += dt
	message_time = maxf(0,message_time-dt)
	follow_through = maxf(0,follow_through-dt)
	_jump_step(dt)
	if grab_buffer>0:
		grab_buffer = maxf(0,grab_buffer-dt)
		if pouring_for or held or startled>0 or harvest.ground_fruit.take(self):
			grab_buffer = 0.0
	braced = crew!=null and grip and not held and startled<=0
	if held:
		hold_time += dt
		if charging: charge = minf(1,charge+dt/CHARGE_SECONDS)
	var speed_limit := RUN_SPEED if sprint else WALK_SPEED
	if braced: speed_limit = 2.20
	if startled>0: speed_limit *= 0.18
	var move := Vector3(around,0,-vertical).limit_length(1).rotated(Vector3.UP,yaw)
	var acceleration := 12.0 if airborne() else 29.0
	walking_velocity = walking_velocity.move_toward(move*speed_limit,dt*acceleration)
	var from := ground
	ground = _inside_yard(ground+walking_velocity*dt)
	var distance := ground.distance_to(from)
	pace = minf(1.0,distance/(dt*WALK_SPEED)) if dt>0 and not airborne() else 0
	if not airborne():
		var last_cycle := walking_cycle
		walking_cycle += distance*4.3
		if floori(last_cycle/PI)!=floori(walking_cycle/PI): effect.emit("step")
	_pose(dt)

func _inside_yard(point: Vector3) -> Vector3:
	point.x = clampf(point.x,-7.9,7.9)
	point.z = clampf(point.z,-9.7,8.0)
	point = _outside_box(point,yard.house_position,yard.house_angle,Vector2(4.67,3.66))
	point = _outside_box(point,yard.scooter_position,yard.scooter_angle,Vector2(1.11,0.54))
	point = _outside_disc(point,yard.well_position,1.38)
	point = _outside_disc(point,yard.basket_position,0.83)
	for tree in harvest.palms:
		point = _outside_disc(point,tree.position,TREE_RIM)
	return point

func _outside_box(point: Vector3, centre: Vector3, heading: float, half: Vector2) -> Vector3:
	var local := (point-centre).rotated(Vector3.UP,-heading)
	if absf(local.x)>=half.x or absf(local.z)>=half.y: return point
	if half.x-absf(local.x)<half.y-absf(local.z):
		local.x = half.x*(1 if local.x>=0 else -1)
	else: local.z = half.y*(1 if local.z>=0 else -1)
	return centre+local.rotated(Vector3.UP,heading)

func _outside_disc(point: Vector3, centre: Vector3, radius: float) -> Vector3:
	var v := point-centre
	if v.length()>radius: return point
	return centre+(v.normalized() if not v.is_zero_approx() else Vector3.BACK)*radius

func _pose(dt: float) -> void:
	if not yard_started:
		super._pose(dt)
		return
	if down:
		down.place(self)
		return
	if phase==Phase.YARD or phase==Phase.DONE:
		basis = Basis(Vector3.UP,yaw)
		position = ground+Vector3.UP*(EYE_LEVEL+air_height)
		var bounce := 0.025*pace*absf(sin(walking_cycle))-0.043*sin(PI*landing/LAND_TIME)
		var bend := pickup_bend()*camera_motion
		eyes.position = Vector3(0,bounce*camera_motion-0.108*bend,-0.135-0.045*bend)
		eyes.rotation = Vector3(pitch,0,0.08*sin(startled*21)*startled*camera_motion)
		body.position = Vector3(0,0,-0.795)
		body.visible = phase==Phase.YARD
		body.walk(self)
		return
	body.position = Vector3.ZERO
	if phase in [Phase.APPROACH,Phase.DISMOUNT]:
		var entering := phase==Phase.APPROACH
		var progress := smoothstep(0,1.28,elapsed) if entering else 1.0-smoothstep(0,0.8,elapsed)
		basis = Basis(Vector3.UP,angle)
		position = palm.to_global(palm.core(EYE_LEVEL))
		eyes.position = to_local(ground+Vector3.UP*EYE_LEVEL).lerp(Vector3(0,0,0.76),progress)
		eyes.rotation = Vector3(lerpf(0.17,pitch,progress),yaw*progress,0)
		body.position = eyes.position-Vector3(0,0,0.76)
		body.visible = not body.first_person or progress>0.86
		body.animate(self,dt)
		return
	super._pose(dt)
	if body.head: body.look_at_work(self)
