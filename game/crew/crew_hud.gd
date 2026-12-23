## Crew HUD borrows the same type, prompts, receipts and aiming as solo.
extends "res://ui/hud.gd"

var room
var team
var typing := false
var tab := false

func _fit(words: String, width: float, px:=20, font: Font=BODY) -> String:
	if font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width: return words
	var text := words
	while text.length()>0 and font.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		text = text.left(-1)
	return text+"…"

func _team_game() -> void:
	if room.loading or not team.has_world:
		var at := size*0.5
		_panel(Rect2(at-Vector2(257,74),Vector2(514,148)),PANEL,20)
		_text(at-Vector2(0,35),Route.title(job.yard.level_id).to_upper(),35,GOLD,DISPLAY,true)
		var caption := "Syncing with the host…"
		if room.hosting:
			caption = "Crew ready    %d / %d"%[room.players.size()-room.loading_slots.size(),room.players.size()]
		_text(at+Vector2(0,9),caption,21,PAPER,BODY,true)
		_text(at+Vector2(0,44),"Same room    •    "+Route.brief(job.yard.level,true),17,MINT,BODY,true)
		return
	if team.done:
		_team_bill()
		return
	_tags()
	_objective()
	var corner := Vector2(size.x-281,27)
	_panel(Rect2(corner,Vector2(250,78)),PANEL,15)
	var active: bool = team.speaking(room.local_id)
	draw_circle(corner+Vector2(21,23),6,room.tint(room.local_id))
	_text(corner+Vector2(37,23),_fit(room.nickname,127,18),18,PAPER)
	_right(corner+Vector2(232,23),"%d / 4"%room.players.size(),17,MINT)
	_text(corner+Vector2(15,54),"Esc  Crew    T  Chat    "+("V  Talking" if active else ("V  Talk" if room.talk_enabled else "Mic off")),16,MINT if active else FAINT)
	if active:
		var meter := corner+Vector2(0,86)
		_panel(Rect2(meter,Vector2(250,36)),PANEL,12)
		var quiet: bool = team.voice.quiet_seconds>1.2
		_text(meter+Vector2(13,18),"No input" if quiet else "Voice",16,GOLD if quiet else MINT)
		var bars := clampi(ceili(14.0*sqrt(team.voice.level*2.0)),0,14)
		for i in 14:
			_panel(Rect2(meter+Vector2(84+i*11,11),Vector2(8,14)),(GOLD if i>=12 else MINT) if i<bars else Color("34584d"),2)
	if team.notice_time>0 and harvest.result_time<=0:
		var words: String = team.notice
		var w := minf(size.x-660,BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+46)
		_panel(Rect2((size.x-w)*0.5,30,w,47),PANEL,15)
		_text(Vector2(size.x*0.5,53),_fit(words,w-23),20,GOLD,BODY,true)
	if team.down_count()>0: _fallen_list()
	if p.down:
		_down_view()
	elif p.phase==p.Phase.YARD:
		_ground_hints(typing)
	elif p.phase not in [p.Phase.APPROACH,p.Phase.DISMOUNT]:
		_altimeter()
		if p.phase==p.Phase.SLIP: _slipping()
		elif p.phase in [p.Phase.FALL,p.Phase.LAND]:
			draw_rect(Rect2(Vector2.ZERO,size),Color("8e361427"))
			_hint("","Oof!",ALERT)
		else: _guidance()
	_feedback()
	if team.talk_left>0 and not typing:
		var sender: String = room.label(team.talk_slot)
		var text := _fit(sender+"    "+team.talk_text,minf(670,size.x-88),19)
		var width := BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+32
		_panel(Rect2(29,192,width,39),PANEL,11)
		_text(Vector2(45,211),text,19,room.tint(team.talk_slot))
	if tab and not typing:
		var origin := size*0.5-Vector2(325,198)
		_panel(Rect2(origin,Vector2(650,396)),Color("0a2624fc"),23)
		_text(origin+Vector2(30,39),"YOUR CREW",33,GOLD,DISPLAY)
		_scoreboard(origin+Vector2(30,83))
		_text(origin+Vector2(30,320),"1   Ready below!       2   Heads up!       3   Basket       4   Come down!",18,PAPER)
		_text(origin+Vector2(30,361),"Space   Jump      •      Right click   Catch      •      F   Look      •      Esc   Crew",18,MINT)

func _tags() -> void:
	for slot in team.workers:
		if slot==room.local_id: continue
		var actor = team.workers[slot]
		if not actor.visible or not actor.body.head: continue
		var point: Vector3 = actor.body.head.global_position
		if p.eyes.is_position_behind(point): continue
		var pos: Vector2 = p.eyes.unproject_position(point)
		var dist: float = p.eyes.global_position.distance_to(point)
		if dist<0.68: continue
		var words: String = room.label(slot)
		if actor.down: words += "   •   "+("Reviving" if actor.down.helper else "KO")
		elif actor.calling>0 and actor.call>=0 and not room.silenced.has(slot): words = room.CALLS[actor.call]
		elif actor.braced and actor.phase==actor.Phase.YARD: words += "   •   Catching"
		var tint: Color = ALERT if actor.down else room.tint(slot)
		var w := minf(216,BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+31)
		pos.y -= clampf(163.0/dist+24,36,168)
		if p.at_crown() and p.pitch<0: pos.y -= 6
		if pos.x<0 or pos.y<0 or pos.x>size.x or pos.y>size.y: continue
		if pos.distance_to(size*0.5)<82: pos.y = size.y/2-89
		var live: bool = team.speaking(slot)
		_panel(Rect2(pos-Vector2(w/2,16),Vector2(w,32)),tint if live else PANEL,13)
		_text(pos,_fit(words,w-15,17),17,INK if live else tint,BODY,true)
		draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,16),pos+Vector2(5,16),pos+Vector2(0,21)]),tint)

func _fallen_list() -> void:
	if p.down: return
	var row := 0
	for mate in team.workers.values():
		if not mate.down or mate.down.waking>0: continue
		var delta: Vector3 = mate.down.face-p.eyes.global_position
		var forward: Vector3 = -p.eyes.global_basis.z
		var bearing := wrapf(atan2(delta.x,delta.z)-atan2(forward.x,forward.z),-PI,PI)
		var pos := Vector2(30,246+row*48)
		_panel(Rect2(pos,Vector2(272,42)),PANEL,12)
		var centre := pos+Vector2(22,21)
		var dir := Vector2(-sin(bearing),-cos(bearing))
		var edge := dir.orthogonal()*6.5
		draw_colored_polygon(PackedVector2Array([centre+dir*11,centre-dir*8+edge,centre-dir*4,centre-dir*8-edge]),ALERT)
		_text(pos+Vector2(40,21),_fit(room.label(mate.slot)+"   •   KO",156,18),18,ALERT)
		_right(pos+Vector2(255,21),"%.1f m"%delta.length(),17,PAPER)
		row += 1

func _down_view() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("351e331c"))
	var centre := Vector2(size.x*0.5,size.y-187)
	_panel(Rect2(centre-Vector2(228,47),Vector2(456,91)),PANEL,19)
	var waking: bool = p.down.waking>0
	var line := "BACK ON YOUR FEET!" if waking else ("CREW DOWN" if team.defeat else "KNOCKED OUT")
	_text(centre-Vector2(0,16),line,39,MINT if waking else GOLD,DISPLAY,true)
	var detail := "Wait for a mate with coconut water"
	if team.defeat: detail = "Nobody left to pour the water"
	elif waking: detail = "Coconut water to the rescue"
	elif p.down.helper: detail = room.label(p.down.helper)+" is reviving you"
	_text(centre+Vector2(0,21),_fit(detail,425,19),19,PAPER,BODY,true)
	if p.down.helper: _water_bar(p.down.poured/p.down.POUR_TIME)
	if not team.defeat and not waking and not typing: _hint("T","Call for help    /    Voice and chat still work",MINT)

func _scoreboard(at: Vector2) -> void:
	for item in [["CREW",0],["PICKS",198],["CATCHES",273],["TRIMS",371],["SAVES",447],["FALLS",525]]:
		_text(at+Vector2(item[1],0),item[0],17,FAINT,DISPLAY)
	var row := 0
	for slot in range(1,5):
		if not team.workers.has(slot): continue
		var base := at+Vector2(0,39+44*row)
		var stats: Dictionary = team.stats[slot]
		_panel(Rect2(base-Vector2(0,19),Vector2(583,38)),Color("21423b"),9)
		draw_circle(base+Vector2(17,0),6,room.tint(slot))
		_text(base+Vector2(33,0),_fit(room.label(slot),152,20),20,room.tint(slot))
		for pair in [[stats.cuts,216],[stats.catches,301],[stats.trims,391],[stats.saves,466],[team.workers[slot].falls,542]]:
			_text(base+Vector2(pair[1],0),str(pair[0]),19,PAPER,BODY,true)
		row += 1

func _team_bill() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("061b1980"))
	var left := size*0.5-Vector2(586,301)
	var right := left+Vector2(685,0)
	_panel(Rect2(left,Vector2(651,602)),PANEL,22)
	_text(left+Vector2(33,46),Route.title(job.yard.level_id).to_upper()+"     •     "+harvest.uncle.nickname,19,MINT)
	_text(left+Vector2(29,126),"GAME OVER" if team.defeat else "SHIFT COMPLETE",69,ALERT if team.defeat else PAPER,DISPLAY)
	var summary := "%d coconuts     •     %d trim%s     •     %d s"%[p.delivered,harvest.trims(),"" if harvest.trims()==1 else "s",roundi(job.job_time)]
	if team.defeat: summary = "Everyone got knocked out. No one left to revive you."
	_text(left+Vector2(33,189),summary,22,GOLD)
	_scoreboard(left+Vector2(34,253))
	_text(left+Vector2(33,492),"Bruised   %d      Lost   %d      Uncle hits   %d"%[harvest.bruised,harvest.lost,harvest.uncle.hits],20,PAPER)
	_button(Rect2(left+Vector2(31,527),Vector2(274,52)),"Crew settings","menu")
	_button(Rect2(left+Vector2(317,527),Vector2(303,52)),"End room" if room.hosting else "Leave room","confirm")
	_panel(Rect2(right,Vector2(488,602)),PANEL,22)
	_text(right+Vector2(29,50),"JOB LOST" if team.defeat else "CREW PAY",41,GOLD,DISPLAY)
	_text(right+Vector2(347,50),"തേങ്ങ",26,PAPER,MALAYALAM)
	var rows := [["Good coconuts",p.delivered-harvest.lost-harvest.bruised,harvest.NUT_PAY],
		["Basket bonus",harvest.baskets,harvest.BASKET_BONUS],
		["Team relays",harvest.relays,harvest.RELAY_BONUS],
		["Fronds",harvest.trims(),harvest.TRIM_PAY],
		["Mirrors",harvest.mirrors_broken,-harvest.MIRROR_BILL],
		["Scooter dents",harvest.dents,-harvest.DENT_BILL],["Tiles",harvest.tiles,-harvest.ROOF_BILL]]
	for i in rows.size():
		var line: Vector2 = right+Vector2(31,126+i*42)
		var amount: int = rows[i][1]*rows[i][2]
		_text(line,"%s  × %d"%[rows[i][0],rows[i][1]],21,PAPER if amount else FAINT)
		_right(line+Vector2(422,0),_cash(amount),22,ALERT if amount<0 else MINT)
	draw_dashed_line(right+Vector2(31,417),right+Vector2(452,417),FAINT,1.3,7)
	_text(right+Vector2(31,461),"TAKE HOME",28,PAPER,DISPLAY)
	_right(right+Vector2(453,461),_cash(0 if team.defeat else harvest.pay()),38,ALERT if team.defeat or harvest.pay()<0 else GOLD)
	if room.hosting: _button(Rect2(right+Vector2(29,517),Vector2(430,61)),"Retry yard    [R]" if team.defeat else _next_label(),"start",true)
	else: _text(right+Vector2(244,546),"Host can retry this yard" if team.defeat else "Next   /   "+Route.STOPS[Route.index(room.job_number)].name+"    •    Waiting for host",19,FAINT,BODY,true)
