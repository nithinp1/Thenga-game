## Movement is expressed as a height and an angle around the palm.
## One source of truth keeps smooth and hand-over-hand climbing consistent.
extends Node3D

enum Phase { YARD, APPROACH, CLIMB, SLIP, FALL, LAND, DISMOUNT, DONE }

const Fall = preload("res://scripts/fall.gd")
const Route = preload("res://scripts/route.gd")
const EYE_LEVEL := 1.61
const TOP := 7.64
const REACH := 7.38
const UP_SPEED := 1.83
const DOWN_SPEED := 2.36
const TURN_SPEED := 2.05
const HAND_STEP := 0.47
const CATCH_TIME := 1.28
const HIVE_ARC := 0.72
const SWING_TIME := 0.53
const CONTACT := 0.215
const START_DISTANCE := 7.7
const ORDER := 3
const YARD_PITCH := -1.245
const CHARGE_SECONDS := 0.82
const CRUISE_SPEED := 7.6
const FULL_SPEED := 14.2

signal effect(sound: String)
signal trimmed(index: int)
signal picked(index: int)
signal launched(nut: MeshInstance3D, origin: Vector3, velocity: Vector3)
signal finished

@onready var palm = $"../Palm"
@onready var yard = $"../Yard"
@onready var eyes: Camera3D = $Eyes
@onready var body = $Body

var crew: Node
var phase := Phase.YARD
var height := 0.0
var angle := 0.0
var speed := 0.0
var turn_speed := 0.0
var manual := false
var next_hand := 0
var hand_goal := 0.0
var braced := false
var sensitivity := 0.0023
var yaw := 0.0
var pitch := 0.35
var time := 0.0
var elapsed := 0.0
var quiet_look := 0.0
var slipping_from := 0.0
var grace := 0.0
var last_side_step := 0
var falls := 0
var fall: Fall
var caught := 0
var swing := 0.0
var swing_index := -1
var swing_nut := -1
var held: MeshInstance3D
var hold_time := 0.0
var grab_start := Vector3.ZERO
var charge := 0.0
var charging := false
var follow_through := 0.0
var dropping := false
var yard_turn := false
var starting_look := Vector2.ZERO
var shoulder_turn := 0.0
var delivered := 0
var contact_point := Vector3.ZERO
var message := ""
var message_time := 0.0
var last_step := 0
var last_radius := 0.79
var reached_top := false
var auto_look := false
var previous_grip := false
var camera_motion := 1.0

func _ready() -> void:
	_pose(0.0)

func say(words: String, duration := 1.15) -> void:
	message = words
	message_time = duration

func change_mode() -> void:
	manual = not manual
	next_hand = 0
	hand_goal = height
	speed = 0.0
	say("Hand over hand" if manual else "Smooth climb")

func look(offset: Vector2) -> void:
	if phase in [Phase.DONE,Phase.LAND,Phase.FALL]:
		return
	if offset.length_squared()<0.01:
		return
	quiet_look = 0.0
	auto_look = false
	yard_turn = false
	yaw = wrapf(yaw-offset.x*sensitivity,-PI,PI)
	pitch = clampf(pitch-offset.y*sensitivity,-1.51,1.44)

func yard_heading() -> float:
	# Turn over a shoulder instead of looking directly into the bark.
	var direction := -2.48 if yard.evening else 2.48
	if palm.number>0:
		# Look back toward the open courtyard from the outer palms.
		direction = atan2(palm.position.x,palm.position.z)
	var relative := wrapf(direction-angle,-PI,PI)
	# Leave a little more space on the side occupied by the coconut.
	if absf(relative)<0.85: return 0.85 if relative>=-0.18 else -0.85
	return relative

func centre_view() -> void:
	auto_look = false
	yard_turn = false
	if held:
		# Look out over the open side of the yard. No tracking of targets.
		yaw = yard_heading()
		pitch = YARD_PITCH
	else:
		yaw = 0.0
		pitch = 0.89 if at_crown() else (0.35 if phase==Phase.YARD else 0.0)

func at_crown() -> bool:
	return phase == Phase.CLIMB and height >= REACH

func near_hive() -> bool:
	return palm.threat==Route.Threat.HIVE and height>1.55 and height<6.42 and phase==Phase.CLIMB

func gust_risk() -> bool:
	return phase==Phase.CLIMB and palm.windy and height>=2.12 and height<REACH and not held

func squirrel_risk() -> bool:
	if phase!=Phase.CLIMB or not palm.squirrel_near(height): return false
	return absf(wrapf(angle-palm.squirrel_angle(),-PI,PI))<1.34

func aligned_with_hive() -> bool:
	return absf(wrapf(angle,-PI,PI)) < HIVE_ARC

func distance_to_stem(index: int) -> float:
	return absf(wrapf(palm.TRIM_ANGLES[index] - angle,-PI,PI))

func nearest_stem() -> int:
	var best := -1
	for i in palm.dry.size():
		if not palm.cut[i] and (best<0 or distance_to_stem(i)<distance_to_stem(best)):
			best = i
	return best

## Aim tests a short cylinder around the camera ray at the stem's base.
## A stem behind the trunk or outside arm's reach cannot be cut.
func aimed_stem() -> int:
	if not at_crown():
		return -1
	var best := -1
	var miss := 0.134
	for i in palm.dry.size():
		if palm.cut[i] or distance_to_stem(i)>1.29:
			continue
		var to_base: Vector3 = palm.spot(i) - eyes.global_position
		var depth := to_base.dot(-eyes.global_basis.z)
		if depth <= 0 or to_base.length()>1.13:
			continue
		var gap := (to_base + eyes.global_basis.z*depth).length()
		if gap < miss:
			best = i
			miss = gap
	return best

func nearest_nut() -> int:
	var best := -1
	var arc := INF
	for i in palm.nuts.size():
		if not palm.attached(i): continue
		var gap := absf(wrapf(palm.NUT_ANGLES[i]-angle,-PI,PI))
		if gap<arc:
			best = i
			arc = gap
	return best

func aimed_nut() -> int:
	if not at_crown() or held: return -1
	# An exact surface takes priority over forgiving aim around the edges.
	# If two fruit overlap, the closest skin wins, regardless of centre.
	var near_miss := -1
	var gap := 0.152
	var visible := -1
	var depth := INF
	var stem := aimed_stem()
	if stem>=0:
		var band: Vector3 = palm.spot(stem)-eyes.global_position
		gap = minf(gap,band.cross(eyes.global_basis.z).length())
		depth = minf(palm.aim_depth(palm.dry[stem],palm.bands[stem],eyes),
			palm.aim_depth(palm.dry[stem],palm.stems[stem],eyes))
	for i in palm.nuts.size():
		if not palm.attached(i): continue
		if absf(wrapf(palm.NUT_ANGLES[i]-angle,-PI,PI))>1.42: continue
		var offset: Vector3 = palm.nuts[i].global_position-eyes.global_position
		if offset.length()>1.40 or offset.dot(eyes.global_basis.z)>=0: continue
		var distance := offset.cross(eyes.global_basis.z).length()
		if distance>0.19: continue
		var front: float = palm.aim_depth(palm.nuts[i],palm.skins[i],eyes)
		if front<depth:
			visible = i
			depth = front
		if distance<gap:
			near_miss = i
			gap = distance
	return visible if depth<INF else near_miss

func _catch_fruit(index: int) -> void:
	held = palm.detach(index,body)
	if not held: return
	grab_start = held.position
	hold_time = 0.0
	charging = false
	charge = 0.0
	auto_look = false
	yard_turn = true
	starting_look = Vector2(yaw,pitch)
	shoulder_turn = yard_heading()
	picked.emit(index)
	effect.emit("pluck")

func release_throw() -> void:
	if held and charging:
		toss(false)

func toss(drop: bool) -> void:
	if not held: return
	var forward := -eyes.global_basis.z
	var origin := eyes.global_position+forward*0.44
	var velocity := forward*lerpf(CRUISE_SPEED,FULL_SPEED,charge)
	if drop:
		origin = held.global_position
		velocity = Vector3.DOWN*0.32
	var nut := held
	held = null
	charging = false
	charge = 0.0
	dropping = drop
	follow_through = 0.36
	yard_turn = false
	launched.emit(nut,origin,velocity)
	effect.emit("toss")

func chappal_hit() -> void:
	if phase!=Phase.CLIMB or braced: return
	if held: toss(true)
	swing = 0.0
	swing_nut = -1
	swing_index = -1
	_slip()

func start() -> void:
	if phase != Phase.YARD:
		return
	_change(Phase.APPROACH)
	hand_goal = 0.0
	next_hand = 0
	message_time = 0.0
	effect.emit("step")

func click(hand: int) -> void:
	if phase == Phase.YARD:
		start()
		return
	if phase != Phase.CLIMB or swing>0.0:
		return
	if held:
		if hold_time<0.34: return
		if hand==1:
			toss(true)
		elif pitch>-0.13:
			say("Look down into the yard",0.85)
		else:
			charging = true
			charge = 0.0
			yard_turn = false
		return
	if at_crown():
		if hand==0 and (palm.remaining() or nearest_nut()>=0):
			swing_nut = aimed_nut()
			swing_index = aimed_stem() if swing_nut<0 else -1
			swing = 0.0001
			if swing_nut>=0:
				var fruit: Node3D = palm.nuts[swing_nut]
				contact_point = to_local(fruit.global_position+fruit.global_basis.y*0.133)
			elif swing_index>=0:
				contact_point = to_local(palm.spot(swing_index))
			else:
				contact_point = to_local(eyes.global_position-eyes.global_basis.z*0.65)
			effect.emit("swing")
		return
	if not manual or braced or speed < -0.01:
		return
	if hand != next_hand:
		say("Other hand!   " + ("Left click" if next_hand==0 else "Right click"),0.58)
		return
	if hand_goal-height > HAND_STEP*1.2:
		return
	hand_goal = minf(TOP, hand_goal + HAND_STEP)
	if hand_goal >= REACH:
		hand_goal = TOP
	next_hand = 1-hand
	message_time = 0

func _change(to: Phase) -> void:
	phase = to
	elapsed = 0.0

func _slip() -> void:
	_change(Phase.SLIP)
	auto_look = false
	yard_turn = false
	turn_speed = 0.0
	slipping_from = height
	speed = 0.0
	hand_goal = height
	braced = false
	swing = 0.0
	message_time = 0.0
	effect.emit("slip")

func _recover() -> void:
	_change(Phase.CLIMB)
	caught += 1
	speed = 0.0
	grace = 1.4
	hand_goal = height
	next_hand = 0
	say("Caught!   Circle past the hive" if near_hive() else "Caught!   Back on the palm",1.2)
	effect.emit("grip")

func _move(dt: float, vertical: float, around: float, grip: bool) -> void:
	braced = grip
	if braced and not previous_grip:
		effect.emit("grip")
	if held:
		hold_time += dt
		if yard_turn and hold_time>0.25:
			var ease := smoothstep(0.25,1.15,hold_time)
			pitch = lerpf(starting_look.y,YARD_PITCH,ease)
			yaw = lerp_angle(starting_look.x,shoulder_turn,ease)
			if hold_time>=1.15: yard_turn = false
		if charging: charge = minf(1.0,charge+dt/CHARGE_SECONDS)
	if swing>0.0:
		speed = 0.0
		turn_speed = 0.0
		var before := swing
		swing += dt
		if before<CONTACT and swing>=CONTACT:
			if swing_nut>=0:
				_catch_fruit(swing_nut)
			elif swing_index>=0:
				trimmed.emit(swing_index)
				effect.emit("cut")
			else:
				say("Aim at a coconut or a yellow band",0.8)
		if swing>=SWING_TIME:
			swing = 0.0
			swing_index = -1
			swing_nut = -1
		return
	turn_speed = move_toward(turn_speed,around*TURN_SPEED*(0.18 if grip else 1.0),dt*12.2)
	angle = wrapf(angle+turn_speed*dt,-PI,PI)
	var side_step := roundi(angle*12.0/TAU)
	if side_step!=last_side_step and absf(speed)<0.5:
		effect.emit("grip")
	last_side_step = side_step
	if held:
		speed = 0.0
		hand_goal = height
		if vertical<0.0: say("Send the coconut down first",0.25)
		return
	var desired := 0.0
	if grip:
		hand_goal = height
		speed = 0.0
	elif vertical<0:
		desired = -DOWN_SPEED
		hand_goal = height
	elif manual:
		desired = minf(2.65, maxf(0.0,(hand_goal-height)*17.0))
	else:
		desired = vertical * UP_SPEED
	speed = move_toward(speed,desired,dt*13.0)
	height = clampf(height+speed*dt,0.0,TOP)
	if manual and speed<0.0:
		hand_goal = height
	elif manual and height>=hand_goal:
		height = hand_goal
		speed = 0.0
	if height==TOP:
		speed = 0.0
	if height<=0.0 and vertical<0 and not grip:
		_change(Phase.DISMOUNT)
		return
	# The hive has a generous approach warning and a narrow contact zone.
	var crossing: bool = height >= palm.HIVE_Y - EYE_LEVEL - 0.32 and height < palm.HIVE_Y - 0.48
	if crossing and near_hive() and aligned_with_hive() and grace<=0.0:
		_slip()
		return
	# A firm grip stops a running squirrel or a gust. A hive must be
	# skirted. Both climbing modes and every crew member use these rules.
	if not braced and grace<=0.0 and not held and (palm.squirrel_bump(height,angle) or (gust_risk() and palm.gale())):
		_slip()
		return
	if height >= REACH and not reached_top:
		reached_top = true
		auto_look = quiet_look>0.40 and absf(yaw)<0.5 and pitch>-0.35
		effect.emit("ready")
	if height<REACH-0.42:
		reached_top = false
		auto_look = false
	if auto_look:
		pitch = lerpf(pitch,0.88,1.0-exp(-6.0*dt))
	var step := roundi(height/HAND_STEP)
	if step != last_step:
		last_step = step
		effect.emit("step")

## Called once per game update. Tests supply the same controls as the keyboard.
func tick(dt: float, vertical: float, around: float, grip: bool) -> void:
	time += dt
	elapsed += dt
	grace = maxf(0, grace-dt)
	message_time = maxf(0,message_time-dt)
	follow_through = maxf(0.0,follow_through-dt)
	quiet_look += dt
	match phase:
		Phase.YARD:
			if vertical>0:
				start()
		Phase.APPROACH:
			yaw = move_toward(yaw,0.0,dt*3.8)
			pitch = lerpf(pitch,0.18,1.0-exp(-3.7*dt))
			if elapsed>=1.28:
				_change(Phase.CLIMB)
				effect.emit("grip")
		Phase.CLIMB:
			_move(dt,vertical,around,grip)
		Phase.SLIP:
			height = maxf(0.0,slipping_from-0.46*elapsed-0.45*elapsed*elapsed)
			if grip:
				_recover()
			elif elapsed>=CATCH_TIME:
				_change(Phase.FALL)
				falls += 1
				basis = Basis(Vector3.UP,angle)
				fall = Fall.new()
				fall.start(self)
		Phase.FALL:
			fall.simulate(dt)
			height = maxf(0.0,fall.pos[0].y-fall.floor_y-EYE_LEVEL+0.26)
			if fall.landed or elapsed>1.5:
				_change(Phase.LAND)
				height = 0.0
				effect.emit("thud")
		Phase.LAND:
			fall.simulate(dt)
			if elapsed>1.06:
				fall = null
				_reset_at_tree()
				say("Back on your feet",1.1)
		Phase.DISMOUNT:
			if elapsed>=0.8:
				_change(Phase.YARD)
				angle = 0.0
				pitch = 0.35
				yaw = 0.0
				speed = 0.0
				next_hand = 0
				hand_goal = 0.0
	previous_grip = grip
	_pose(dt)

func _reset_at_tree() -> void:
	_change(Phase.CLIMB)
	height = 0.0
	hand_goal = 0.0
	speed = 0.0
	next_hand = 0
	turn_speed = 0.0
	pitch = 0.04
	yaw = 0.0
	grace = 0.6
	last_step = 0

func _pose(dt: float) -> void:
	if fall:
		fall.pose(self,smoothstep(0.32,1.06,elapsed) if phase==Phase.LAND else 0.0)
		return
	var distant := 0.0
	var roll := 0.0
	var away := 0.0
	var stride := height/HAND_STEP*PI
	var moving := minf(1,absf(speed)/UP_SPEED)
	match phase:
		Phase.YARD,Phase.DONE:
			distant = 1.0
		Phase.APPROACH:
			distant = 1.0-smoothstep(0,1.28,elapsed)
		Phase.SLIP:
			roll = sin(elapsed*11)*0.051
			away = 0.18*smoothstep(0,0.35,elapsed)
		Phase.DISMOUNT:
			distant = smoothstep(0,0.8,elapsed)
			yaw = lerpf(yaw,0,1.0-exp(-7.0*dt))
			pitch = lerpf(pitch,0.35,1.0-exp(-7.0*dt))
	var h := height+EYE_LEVEL
	var rotation_around := lerp_angle(angle,0.0,distant)
	var tilt: Quaternion = palm.quaternion.slerp(Quaternion.IDENTITY,distant)
	basis = Basis(tilt) * Basis(Vector3.UP,rotation_around)
	position = palm.to_global(palm.core(h)).lerp(Vector3(0,EYE_LEVEL,0),distant)
	var target_radius := 0.76 + away + 0.10*smoothstep(REACH-0.49,TOP,height) - (0.057 if braced else 0.0)
	# Lean forward over the trunk to see the yard past your own knees.
	var lean := smoothstep(0.38,1.36,-pitch)
	target_radius -= (0.29*cos(yaw)-0.038)*lean
	last_radius = lerpf(last_radius,target_radius,1.0-exp(-13.0*dt))
	var bob := 0.018*cos(stride*2.0)*moving + 0.004*sin(time*2.52)
	var side_lean := -0.395*sin(yaw)*lean*(1.0-distant)
	eyes.position = Vector3(side_lean+0.024*sin(stride)*moving*camera_motion, bob*camera_motion, lerpf(last_radius,START_DISTANCE,distant))
	eyes.rotation = Vector3(pitch,yaw,(roll - turn_speed*0.018 + sin(stride)*0.014*moving)*camera_motion)
	body.visible = distant<0.008 and phase!=Phase.LAND
	if body.visible:
		body.animate(self,dt)
