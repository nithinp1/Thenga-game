## The interface is drawn in logical pixels and scales with the game window.
extends Control

const BODY = preload("res://ui/Barlow-SemiBold.ttf")
const DISPLAY = preload("res://ui/BarlowCondensed-ExtraBold.ttf")
const MALAYALAM = preload("res://ui/NotoSansMalayalam.ttf")
const Route = preload("res://scripts/route.gd")
const INK = Color("0b2d2a")
const PANEL = Color("092824ee")
const GOLD = Color("ffcc58")
const PAPER = Color("fff9e4")
const MINT = Color("a2e2b1")
const FAINT = Color("bfcec2")
const ALERT = Color("ff8350")
const SHADOW = Color("05151596")
var job
var p
var tree:
	get: return p.palm
var harvest
var pointer := Vector2(-10,-10)
var actions := {}
var fade := GradientTexture1D.new()

func setup(main) -> void:
	job = main
	p = main.player
	harvest = main.harvest
	var fallbacks: Array[Font] = [MALAYALAM]
	BODY.set_fallbacks(fallbacks)
	DISPLAY.set_fallbacks(fallbacks)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("031c1900"),Color("041e1bcf")])
	fade.gradient = gradient
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not job or job.crew or (not job.menu and p.phase not in [p.Phase.DONE,p.Phase.YARD]):
		return
	if event is InputEventMouseMotion:
		pointer = event.position
		mouse_default_cursor_shape = CURSOR_ARROW
		for rect in actions:
			if rect.has_point(pointer):
				mouse_default_cursor_shape = CURSOR_POINTING_HAND
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for rect in actions:
			if rect.has_point(event.position):
				job.action(actions[rect])
				accept_event()
				return

func _draw() -> void:
	if not job:
		return
	actions.clear()
	if job.crew or (job.room and job.room.lobby_visible): return
	if job.menu:
		_menu()
		return
	if p.phase==p.Phase.YARD and p.yard_started:
		_objective()
		_pause_key()
		_ground_hints()
		_feedback()
		return
	if p.phase in [p.Phase.YARD,p.Phase.DONE]:
		_title(p.phase==p.Phase.DONE)
		return
	if p.phase in [p.Phase.APPROACH,p.Phase.DISMOUNT]:
		return
	_objective()
	_altimeter()
	_pause_key()
	if p.phase==p.Phase.SLIP:
		_slipping()
	elif p.phase in [p.Phase.FALL,p.Phase.LAND]:
		draw_rect(Rect2(Vector2.ZERO,size),Color("8e361427"))
		_hint("","Oof!",ALERT)
	else:
		_guidance()
	_feedback()

func _text(pos: Vector2, words: String, px: int, tint:=PAPER, face: Font=BODY, center:=false, shadow:=false) -> void:
	var width := face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin := pos + Vector2(-width/2 if center else 0,px*0.34)
	if shadow:
		draw_string(face,origin+Vector2(1,3),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,SHADOW)
	draw_string(face,origin,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _panel(rect: Rect2, colour:=PANEL, radius:=12) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	draw_style_box(box,rect)

func _key(pos: Vector2, label: String, tint:=PAPER) -> float:
	var w := maxf(32.0,BODY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+16)
	_panel(Rect2(pos-Vector2(0,15),Vector2(w,32)),tint.darkened(0.28),6)
	_panel(Rect2(pos-Vector2(0,15),Vector2(w,29)),tint,6)
	_text(pos+Vector2(w*0.5,-1),label,18,INK,BODY,true)
	return w

func _pause_key() -> void:
	_panel(Rect2(size.x-157,30,122,46),PANEL,23)
	_key(Vector2(size.x-147,53),"Esc")
	_text(Vector2(size.x-93,53),"Pause",18)

func _button(rect: Rect2, label: String, action: String, primary:=false) -> void:
	var hover := rect.has_point(pointer)
	var tint := GOLD if primary else Color("214840")
	if hover: tint = tint.lightened(0.16)
	_panel(rect,tint,10)
	_text(rect.get_center(),label,22,INK if primary else PAPER,BODY,true)
	actions[rect] = action

func _shade() -> void:
	draw_set_transform(Vector2(size.x,size.y*0.45),PI/2)
	draw_texture_rect(fade,Rect2(0,0,size.y*0.55,size.x),false)
	draw_set_transform(Vector2.ZERO)

func _title(done: bool) -> void:
	_shade()
	_pause_key()
	var y := size.y-130.0
	draw_line(Vector2(58,y-66),Vector2(105,y-66),GOLD,4,true)
	_text(Vector2(119,y-66),"ALAPPUZHA    /    "+job.yard.level.name.to_upper()+"      •      "+harvest.uncle.nickname,19,GOLD,BODY,false,true)
	if not done:
		_level_picker()
		var coop := Rect2(size.x-393,30,219,46)
		_panel(coop,Color("285e4f") if coop.has_point(pointer) else PANEL,23)
		_key(coop.position+Vector2(11,23),"M",MINT)
		_text(coop.position+Vector2(56,23),"Play co-op",20,PAPER)
		for k in 3:
			var dot := coop.position+Vector2(173+k*12,20+absi(k-1)*2)
			draw_circle(dot,4,MINT)
			draw_line(dot+Vector2(-4,8),dot+Vector2(4,8),MINT,4,true)
		actions[coop] = "crew"
		actions[Rect2(size.x-157,30,122,46)] = "pause"
		_text(Vector2(53,y-1),"THENGA",110,PAPER,DISPLAY,false,true)
		var sub := "Harvest "+Route.brief(job.yard.level,false)+".   Press E at a trunk to climb."
		_text(Vector2(59,y+66),sub,25,PAPER,BODY,false,true)
		var x := size.x-326
		actions[Rect2(x,y-4,267,75)] = "mount"
		_panel(Rect2(x,y-4,267,75),GOLD,14)
		_panel(Rect2(x+19,y+11,49,46),INK,9)
		_text(Vector2(x+43,y+33),"W",27,PAPER,DISPLAY,true)
		_text(Vector2(x+83,y+33),"Enter yard",26,INK)
		draw_polyline(PackedVector2Array([Vector2(x+232,y+38),Vector2(x+240,y+28),Vector2(x+248,y+38)]),INK,3,true)
		_key(Vector2(x+8,y-38),"C")
		_text(Vector2(x+55,y-38),"Hand over hand" if p.manual else "Smooth climb",22,PAPER,BODY,false,true)
	else:
		_receipt()

func _level_picker() -> void:
	var id: int = job.yard.level_id
	_panel(Rect2(38,30,369,82),PANEL,18)
	_button(Rect2(49,43,47,55),"‹","previous_level")
	_button(Rect2(349,43,47,55),"›","next_level")
	_text(Vector2(115,53),"LEVEL %02d  /  %02d     •     %d PALMS"%[id+1,Route.STOPS.size(),job.palms.size()],17,MINT,DISPLAY)
	_text(Vector2(114,82),job.yard.level.name,27,PAPER,DISPLAY)
	for i in Route.STOPS.size():
		_panel(Rect2(115+i*43,103,38,3),GOLD if i==id else Color("3a6058"),1)

func _next_label() -> String:
	var next := Route.index(job.yard.level_id+1)
	return ("Loop to " if next==0 else "Next   /   ")+str(Route.STOPS[next].name)+"    [R]"

func _receipt() -> void:
	var x := size.x-489.0
	var y := (size.y-550.0)*0.5
	_text(Vector2(55,size.y-126),"JOB COMPLETE",85,PAPER,DISPLAY,false,true)
	_text(Vector2(59,size.y-65),"%d coconuts     /     %d %s     /     %d s" % [p.delivered,harvest.trims(),"frond" if harvest.trims()==1 else "fronds",roundi(job.job_time)],24,PAPER,BODY,false,true)
	_panel(Rect2(x,y,432,550),PANEL,22)
	_text(Vector2(x+28,y+44),"TODAY'S PAY",37,GOLD,DISPLAY)
	_text(Vector2(x+308,y+44),"തേങ്ങ",25,PAPER,MALAYALAM)
	_text(Vector2(x+29,y+84),harvest.uncle.nickname+"     /     ALAPPUZHA",17,FAINT)
	draw_dashed_line(Vector2(x+29,y+112),Vector2(x+403,y+112),FAINT,1,6)
	var rows := [
		["Good coconuts",p.delivered-harvest.lost-harvest.bruised,(p.delivered-harvest.lost-harvest.bruised)*harvest.NUT_PAY],
		["Basket bonus",harvest.baskets,harvest.baskets*harvest.BASKET_BONUS],
		["Dry fronds",harvest.trims(),harvest.trims()*harvest.TRIM_PAY],
		["Broken mirrors",harvest.mirrors_broken,-harvest.mirrors_broken*harvest.MIRROR_BILL],
		["Scooter dents",harvest.dents,-harvest.dents*harvest.DENT_BILL],
		["Roof tiles",harvest.tiles,-harvest.tiles*harvest.ROOF_BILL]
	]
	for i in rows.size():
		var row: Array = rows[i]
		var point := Vector2(x+29,y+145+35*i)
		var colour := PAPER if row[1] else Color("9ab4a9")
		_text(point,"%s   × %d"%[row[0],row[1]],20,colour)
		_right(Vector2(x+402,point.y),_cash(row[2]),21,ALERT if row[2]<0 else colour)
	draw_dashed_line(Vector2(x+29,y+352),Vector2(x+403,y+352),FAINT,1,6)
	_text(Vector2(x+29,y+386),"TAKE HOME",25,PAPER,DISPLAY)
	_right(Vector2(x+402,y+386),_cash(harvest.pay()),32,GOLD if harvest.pay()>=0 else ALERT)
	_text(Vector2(x+29,y+431),"Lost  %d     Bruised  %d     Uncle hits  %d     Falls  %d"%[harvest.lost,harvest.bruised,harvest.uncle.hits,p.falls],18,FAINT)
	_button(Rect2(x+26,y+465,380,59),_next_label(),"restart",true)

func _cash(value: int) -> String:
	return ("−" if value<0 else "")+"₹"+str(absi(value))

func _right(pos: Vector2, words: String, px: int, tint: Color) -> void:
	_text(pos-Vector2(BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x,0),words,px,tint)

func _objective() -> void:
	var full: bool = harvest.filled()
	var target: int = harvest.goal()
	var progress: int = harvest.progress()
	_panel(Rect2(30,27,308,154),PANEL,16)
	_text(Vector2(49,50),Route.title(job.yard.level_id).to_upper(),20,MINT,DISPLAY)
	_right(Vector2(318,50),_cash(harvest.pay()),20,GOLD if harvest.pay()>=0 else ALERT)
	var prompt := "ORDER FILLED" if full else ("EACH PALM" if job.yard.level.each else "EITHER PALM")
	_text(Vector2(49,81),prompt,23,PAPER,DISPLAY)
	_right(Vector2(318,81),"%d / %d"%[progress,target] if not full else "%d picked"%p.delivered,19,GOLD)
	var gap: float = 274.0/job.palms.size()
	for i in job.palms.size():
		var palm = job.palms[i]
		var active: bool = palm==tree and p.phase!=p.Phase.YARD
		var done: bool = harvest.tree_done(palm)
		var x: float = 49.0+i*gap
		var ink: Color = INK if active else Route.COLOURS[i]
		var tint: Color = Route.COLOURS[i] if active else Color("245047")
		var count: int = palm.delivered
		var label: String = palm.letter+"  "+str(count)
		if job.yard.level.each: label += "/"+str(harvest.target())
		_panel(Rect2(x,103,gap-5,31),tint,7)
		_text(Vector2(x+(gap-5)/2,118),label,17,ink,DISPLAY,true)
		var fraction := float(progress)/target if not job.yard.level.each else minf(1.0,float(count)/harvest.target())
		_panel(Rect2(x,135,gap-5,4),Color("3a6259"),2)
		if fraction>0: _panel(Rect2(x,135,(gap-5)*fraction,4),MINT if done else GOLD,2)
	var extra := "Trims  %d / %d"%[harvest.trims(),job.palms.size()*3]
	_text(Vector2(50,159),extra,17,FAINT)
	_right(Vector2(318,159),"Relays  %d"%harvest.relays if job.crew else "Basket  %d"%harvest.baskets,17,FAINT)

func _palm_tags() -> void:
	if p.held or p.down or p.pitch< -0.55 or harvest.filled(): return
	for palm in job.palms:
		var dist: float = p.ground.distance_to(palm.position)
		if dist<1.5 or dist>16.5: continue
		var point: Vector3 = palm.to_global(palm.core(2.4))
		if p.eyes.is_position_behind(point): continue
		var at: Vector2 = p.eyes.unproject_position(point)
		if not Rect2(87,114,size.x-174,size.y-258).has_point(at): continue
		if at.x<422 and at.y<210: continue
		if at.distance_to(size*0.5)<65: at.y -= 68
		var done: bool = harvest.tree_done(palm)
		var label: String = "Done" if done else Route.THREATS[palm.threat]
		var tone: Color = MINT if done else Route.COLOURS[palm.number]
		var w := BODY.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+54.0
		_panel(Rect2(at-Vector2(w/2,16),Vector2(w,32)),PANEL,10)
		var badge := at+Vector2(17-w/2,0)
		draw_circle(badge,12,tone,true,-1,true)
		_text(badge,palm.letter,18,INK,DISPLAY,true)
		_text(badge+Vector2(18,0),label,16,PAPER)

func _feedback() -> void:
	if harvest.result_time>0.0:
		var words: String = harvest.last_result
		var w := BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+47
		var y := 61.0 - 17.0*maxf(0,1.0-((1.58-harvest.result_time)*7))
		_panel(Rect2((size.x-w)/2,y-26,w,52),PANEL,15)
		_text(Vector2(size.x*0.5,y),words,22,ALERT if words.contains("−") else MINT,BODY,true)

func _altimeter() -> void:
	var x := size.x-57.0
	var y := size.y*0.5
	_panel(Rect2(x-26,y-112,52,224),PANEL,26)
	for i in 17:
		var at := y+90-i*11.25
		var w := 10 if i%4==0 else 5
		var filled: bool = i<=16*p.height/p.TOP
		draw_line(Vector2(x-w,at),Vector2(x+w,at),GOLD if filled else Color("668174"),2,true)
	var indicator: float = y+90-180*p.height/p.TOP
	_panel(Rect2(x-81,indicator-17,70,34),GOLD,8)
	_text(Vector2(x-46,indicator),"%.1f m"%p.height,18,INK,BODY,true)

func _hint(key: String, text: String, colour:=PAPER, offset:=0) -> void:
	var width := BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+44.0
	var kw := maxf(32.0,BODY.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+16.0)
	if key: width += kw+14.0
	var x := (size.x-width)*0.5
	var y := size.y-79.0-offset
	_panel(Rect2(x,y-28,width,56),PANEL,14)
	if key:
		_key(Vector2(x+20,y),key,colour)
		x += kw+14
	_text(Vector2(x+22,y),text,22,colour)

# Show a small white-and-gold grip only on settled, reachable fruit.
# No tag is drawn for a fruit that is still in flight.
func _pickup_ring(nut: MeshInstance3D) -> void:
	var point := nut.global_position
	if p.eyes.is_position_behind(point): return
	var centre: Vector2 = p.eyes.unproject_position(point)
	if not Rect2(Vector2.ZERO,size).grow(-20).has_point(centre): return
	var edge: Vector2 = p.eyes.unproject_position(point+p.eyes.global_basis.x*0.18)
	var radius := clampf(centre.distance_to(edge),19,81)
	for i in 4:
		var start := i*PI/2.0+0.35
		draw_arc(centre,radius,start,start+0.86,12,SHADOW,6,true)
		draw_arc(centre,radius,start,start+0.86,12,GOLD,3,true)

func _ground_hints(typing_chat:=false) -> void:
	var squad = job.crew
	var c := size/2
	draw_circle(c,4,SHADOW)
	draw_circle(c,2.5,MINT if p.braced else PAPER)
	if p.charging:
		draw_arc(c,20,0,TAU,40,SHADOW,5,true)
		draw_arc(c,20,-PI/2,-PI/2+TAU*p.charge,40,GOLD,4,true)
	if typing_chat: return
	_palm_tags()
	var mate = squad.nearest_down(p) if squad else null
	if mate:
		if p.held:
			_hint("Right click","Put it down, then hold E to revive "+job.room.label(mate.slot),GOLD)
		elif mate.down.helper==p.slot:
			_water_bar(mate.down.poured/mate.down.POUR_TIME)
			_hint("Hold E","Pouring coconut water for "+job.room.label(mate.slot)+"…",MINT)
		else:
			_hint("Hold E","Revive "+job.room.label(mate.slot)+" with coconut water",MINT)
		return
	var fruit = harvest.ground_fruit
	var loose: MeshInstance3D = fruit.nearest(p) if not p.held and not p.airborne() and not p.looking_up_trunk() else null
	if loose: _pickup_ring(loose)
	if not squad and job.can_settle() and fruit.nearest():
		_hint("Enter","Take the bill    /    %d s to collect more fruit"%ceili(fruit.SWEEP_SECONDS-job.bill_wait),MINT,67)
	elif p.message_time>0: _hint("",p.message,GOLD,67)
	var target: int = p.slot if squad else 1
	if (harvest.shoe_left>0 and harvest.shoe_target==target) or (harvest.uncle.preparing and harvest.culprit==target):
		_hint("Shift","Run!   Chappal incoming",ALERT)
	elif p.held:
		if p.at_basket() and not p.airborne(): _hint("E","Put it in the basket    +₹30",GOLD)
		elif p.collected(): _hint("F","Face the basket    /    Right click  put down",GOLD)
		else: _hint("F","Face basket    /    Left click  pass    /    Right click  drop",GOLD)
	elif p.braced:
		_hint("Right click","Hands up!    Catch a pass for +₹40 on delivery",MINT)
	elif p.airborne():
		if squad: _hint("Right click","Hold to catch in the air",MINT)
	elif loose:
		_hint("E","Pick up coconut    /    Look up the trunk to climb" if p.at_tree() else "Pick up coconut    /    Basket bonus +₹30",GOLD)
	elif squad and squad.down_count()>0:
		_hint("Shift","Run to your teammate    /    Hold E nearby to revive",ALERT)
	elif squad and squad.wait_for_bill>0 and fruit.nearest():
		_hint("E","Gather loose coconuts    /    Bill in %d s"%maxi(0,ceili(squad.SWEEP_SECONDS-squad.wait_for_bill)),MINT)
	elif squad and harvest.filled() and squad.up_tree()==0:
		_hint("","Waiting for the last coconut" if squad.hands_full() or not harvest.flying.is_empty() else "Settling the bill…",MINT)
	elif p.at_tree() and fruit.just_landed(p):
		_hint("E","Pick up the coconut as it settles",GOLD)
	elif p.at_tree():
		var near = harvest.closest(p.ground)
		if p.pitch< -0.56: _hint("Mouse","Look up at the palm to climb")
		elif harvest.tree_done(near) and not harvest.filled():
			_hint("F","Palm "+near.letter+" done    /    Face another palm    /    E  climb again",MINT)
		else:
			var hazard: String = Route.THREATS[near.threat]
			if near.windy and hazard!="Gusts": hazard += " + gusts"
			_hint("E","Climb palm "+near.letter+"    /    "+hazard,GOLD)
	elif squad and harvest.filled(): _hint("4","Call the crew down    /    Hold right click to catch",MINT)
	elif job.yard.level.each and not harvest.filled() and harvest.progress()>0:
		_hint("F","Face an unfinished palm    /    E  pick up fruit or climb    /    Shift  run")
	elif fruit.nearest(): _hint("E","Pick up loose coconuts nearby    /    Shift  run    /    Space  jump")
	elif squad and squad.up_tree()>0: _hint("Right click","Hold to catch    /    Space  jump    /    Shift  run")
	else: _hint("WASD","Walk to palm    /    E  at trunk    /    Space  jump    /    Shift  run")

func _water_bar(value: float) -> void:
	var origin := Vector2(size.x*0.5-159,size.y-129)
	_panel(Rect2(origin,Vector2(318,14)),PANEL,7)
	_panel(Rect2(origin+Vector2(3,3),Vector2(312*clampf(value,0.01,1),8)),MINT,5)

func _slipping() -> void:
	var t: float = clampf(p.elapsed/p.CATCH_TIME,0.0,1.0)
	var c := size*0.5
	draw_rect(Rect2(Vector2.ZERO,size),Color("d948203a"))
	draw_arc(c,54,0,TAU,64,SHADOW,10,true)
	draw_arc(c,54,-PI/2,TAU*(1.0-t)-PI/2,64,GOLD,8,true)
	_key(c-Vector2(33,0),"Space",GOLD)
	_text(c+Vector2(0,94),"GRAB THE TRUNK!",38,PAPER,DISPLAY,true,true)

func _guidance() -> void:
	var c := size*0.5
	var hit: int = p.aimed_stem()
	var nut: int = p.aimed_nut()
	var nearest: int = p.nearest_nut()
	var stem: int = p.nearest_stem()
	var colour := MINT if nut>=0 else (GOLD if hit>=0 else PAPER)
	if p.at_crown() and (p.held or nearest>=0 or stem>=0):
		draw_circle(c,5,SHADOW)
		draw_circle(c,3,PAPER if p.held else colour)
		if p.held and p.charging:
			draw_arc(c,19,0,TAU,48,SHADOW,6,true)
			draw_arc(c,19,-PI/2,-PI/2+TAU*p.charge,48,GOLD,4,true)
		elif not p.held and p.swing<=0 and p.pitch>-0.2:
			draw_arc(c,11,0,TAU,36,SHADOW,4,true)
			draw_arc(c,11,0,TAU,36,colour,2,true)
		if nut>=0 and p.swing<=0:
			_selected_fruit(tree.nuts[nut].global_position)
		if p.time-job.last_cut_time<0.24:
			draw_arc(c,14+110*(p.time-job.last_cut_time),0,TAU,48,GOLD,2,true)
	if job.crew:
		var mate = job.crew.help_target(p)
		if mate:
			_hint("Space","Hold to save "+job.room.label(mate.slot)+"!",ALERT)
			return
	if (harvest.shoe_left>0 and (not job.crew or harvest.shoe_target==p.slot)) or (harvest.uncle.preparing and (not job.crew or harvest.culprit==p.slot)):
		_hint("Space","Chappal!   Hold to brace or dodge with A / D",ALERT)
		return
	if p.message_time>0:
		_hint("",p.message,MINT if p.grace>0.0 or p.time-job.last_cut_time<1.6 else GOLD,69)
	if job.crew and job.crew.down_count()>0 and not p.held and job.crew.up_tree()+job.crew.down_count()>=job.room.players.size():
		_hint("S","Climb down to revive a teammate    /    Hold E near them",ALERT)
	elif p.near_hive() and p.aligned_with_hive():
		_hint("A / D","Circle away from the bees",GOLD)
	elif p.gust_risk() and tree.gust_in()<tree.GUST_WARNING:
		_hint("Hold Space","Gust!   Keep gripping" if p.braced else "Gust incoming!   Brace until it passes",MINT if p.braced else ALERT)
	elif p.squirrel_risk():
		_hint("Hold Space","Let the squirrel pass    /    A D  circle behind the trunk",MINT if p.braced else GOLD)
	elif p.braced and tree.squirrel_near(p.height):
		_hint("Release Space","Clear!    Keep climbing or circle away",MINT)
	elif p.held:
		if p.charging:
			_hint("Release","Throw coconut",GOLD)
		elif p.pitch>=-0.13:
			_hint("F","Look down into the yard",GOLD)
		else:
			_hint("Left click","Throw    /    Hold for power    /    Right click  drop    /    Q  warn",GOLD)
	elif p.braced:
		_hint("Space","Gripping   /   Release to climb",MINT)
	elif p.at_crown():
		if nut>=0:
			_hint("Left click","Cut & catch coconut",MINT)
		elif hit>=0:
			_hint("Left click","Trim frond   +₹20",GOLD)
		elif harvest.filled():
			var tip := "Climb down for pay"
			if nearest>=0 or stem>=0:
				tip += "    /    F  look up" if p.pitch<0.08 or absf(p.yaw)>1.48 else "    /    A D  circle for more"
			_hint("S",tip,MINT)
		elif harvest.tree_done(tree) or nearest<0:
			_hint("S","Palm "+tree.letter+" done    /    Climb down and press F for another palm",MINT)
		elif p.pitch<0.08 or absf(p.yaw)>1.48:
			_hint("F","Look back up at the coconuts",PAPER)
		elif nearest>=0:
			var diff: float = wrapf(tree.NUT_ANGLES[nearest]-p.angle,-PI,PI)
			if absf(diff)>1.42:
				_hint("D" if diff>0 else "A","Circle right for coconuts" if diff>0 else "Circle left for coconuts")
			else:
				_target(tree.nuts[nearest].global_position)
				_hint("Mouse","Aim at a green coconut    /    A D  circle")
	elif harvest.filled():
		_hint("S","Climb down for pay",MINT)
	elif harvest.tree_done(tree):
		_hint("S","Head down to the next palm",MINT)
	elif p.manual:
		_hint("Left click" if p.next_hand==0 else "Right click","Reach up    /    A D  circle    /    S  down")
	else:
		_hint("W / S","Climb    /    A D  circle    /    Space  grip")

## Mark the coconut the blade will actually cut when the bunch overlaps.
func _selected_fruit(point: Vector3) -> void:
	var centre: Vector2 = p.eyes.unproject_position(point)
	var edge: Vector2 = p.eyes.unproject_position(point+p.eyes.global_basis.x*0.154)
	var radius := centre.distance_to(edge)
	for i in 4:
		var a := PI*(0.25+0.5*i)
		draw_arc(centre,radius,a-0.223,a+0.223,15,SHADOW,6,true)
		draw_arc(centre,radius,a-0.223,a+0.223,15,PAPER,2.7,true)

func _target(point: Vector3) -> void:
	var pos: Vector2 = p.eyes.unproject_position(point)
	if p.eyes.is_position_behind(point) or not Rect2(70,90,size.x-195,size.y-205).has_point(pos):
		_hint("F","Face the palm",PAPER,70 if p.message_time<=0 else 140)
		return
	var r := 23+sin(float(p.time)*4)*2
	for i in 4:
		var a := i*PI/2.0+0.39
		draw_arc(pos,r,a,a+0.79,9,SHADOW,6,true)
		draw_arc(pos,r,a,a+0.79,9,GOLD,3,true)

func _menu() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0619188f"))
	var a := size*0.5-Vector2(290,341)
	_panel(Rect2(a,Vector2(580,682)),Color("0b2b28fc"),24)
	_text(a+Vector2(36,54),"PAUSED",53,PAPER,DISPLAY)
	_text(a+Vector2(430,56),"THENGA",29,GOLD,DISPLAY)
	var x := a.x+37
	for i in 5:
		var y := a.y+109+i*54
		var keys: String = ["Climb mode    [C]","Mouse sensitivity","Camera bob","Sound","Meme sounds"][i]
		_text(Vector2(x,y),keys,21)
		match i:
			0: _button(Rect2(x+258,y-24,247,48),"Hand over hand" if p.manual else "Smooth","mode")
			1:
				_button(Rect2(x+258,y-24,56,48),"-","slower")
				_text(Vector2(x+380,y),"%d%%"%roundi(p.sensitivity*100.0/0.0023),21,PAPER,BODY,true)
				_button(Rect2(x+449,y-24,56,48),"+","faster")
			2: _button(Rect2(x+258,y-24,247,48),"On" if p.camera_motion>0 else "Off","motion")
			3: _button(Rect2(x+258,y-24,247,48),job.sound.mode_label(),"sound")
			4: _button(Rect2(x+258,y-24,247,48),"On" if job.sound.memes else "Off","memes")
	draw_line(Vector2(x,a.y+365),a+Vector2(542,365),Color("32584b"),2)
	var lines := [
		"Alternate mouse buttons to climb.    S  down    Space  grip" if p.manual else "Palm    W / S  climb      A / D  circle      Space  grip or recover",
		"Yard    E  pick up or climb at trunk      Space  jump      Shift  run",
		"Left click   Cut & catch or trim     F   Reset view     Q   Warn",
		"Click or hold   Throw       Right click   Drop       F11   Fullscreen"
	]
	for i in lines.size():
		_text(Vector2(x,a.y+397+i*32),lines[i],18,FAINT)
	_button(Rect2(x,a.y+534,506,58),"Resume    [Esc]","resume",true)
	_button(Rect2(x,a.y+605,247,48),"Restart    [R]","restart")
	_button(Rect2(x+259,a.y+605,247,48),"Quit","quit")
