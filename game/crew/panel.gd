## Mouse and keyboard room controls, lobby, text chat and the non-pausing menu.
extends "res://crew/crew_hud.gd"
const Skins = preload("res://art/crew_skins.gd")
const Lineup = preload("res://crew/lineup.gd")
const BOARD := Color("0a2a27f9")
const SOFT := Color("153c35")
const WIDTH := 594.0
var page := ""
var name_field: LineEdit
var internet_code: LineEdit
var address: LineEdit
var code: LineEdit
var chat_box: LineEdit
var stage
var toast := ""
var toast_left := 0.0
var return_page := ""
var first_room := 0
var last_size := Vector2.ZERO
var build_label := "v"+str(ProjectSettings.get_setting("application/config/version",""))

func setup(main) -> void:
	super.setup(main)
	room = main.room
	team = main.crew
	name_field = _field("Your name",16)
	name_field.text = room.nickname
	internet_code = _field("Paste or enter room code",120)
	internet_code.text_submitted.connect(func(_text): _action("online_join"))
	address = _field("Host IP or pasted invite",74)
	code = _field("Code",4)
	chat_box = _field("Message the crew…",96)
	chat_box.text_submitted.connect(_send_chat)
	name_field.text_submitted.connect(func(_text):
		if _internet(): internet_code.grab_focus()
		else: address.grab_focus())
	address.text_submitted.connect(func(_text):
		if address.text.contains("#"): _action("join")
		else: code.grab_focus())
	code.text_submitted.connect(func(_text): _action("join"))
	room.changed.connect(_refresh)
	room.ended.connect(_room_closed)
	_refresh()

func _field(prompt: String, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = prompt
	field.max_length = limit
	field.add_theme_font_override("font",BODY)
	field.add_theme_font_size_override("font_size",21)
	field.add_theme_color_override("font_color",PAPER)
	field.add_theme_color_override("font_placeholder_color",Color("91a99f"))
	field.add_theme_color_override("caret_color",MINT)
	for mode in ["normal","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("09221f")
		box.border_color = GOLD if mode=="focus" else Color("43615a")
		box.set_border_width_all(2 if mode=="focus" else 1)
		box.set_content_margin_all(11)
		box.set_corner_radius_all(9)
		field.add_theme_stylebox_override(mode,box)
	field.hide()
	add_child(field)
	return field

func blocked() -> bool:
	return page!="" or typing

func _internet() -> bool:
	return room.prefer_online and not room.loopback

func _base() -> Vector2:
	return Vector2(size.x-WIDTH-54,(size.y-706)*0.5)

func _position(field: LineEdit, at: Vector2, width: float) -> void:
	field.position = at
	field.size = Vector2(width,53)

func _refresh() -> void:
	if not room or not is_instance_valid(name_field): return
	if page in ["setup","room"] and room.connected: page = "room"
	if page=="room" and not room.connected: page = "setup"
	var home: bool = page=="setup" and not room.connecting
	name_field.visible = home
	internet_code.visible = home and _internet()
	address.visible = home and not _internet()
	code.visible = address.visible
	chat_box.visible = (page=="room" and room.connected) or typing
	var at := _base()
	_position(name_field,at+Vector2(34,123),526)
	_position(internet_code,at+Vector2(34,320),398)
	_position(address,at+Vector2(34,320),384)
	_position(code,at+Vector2(432,320),128)
	if page=="room": _position(chat_box,at+Vector2(34,494),526)
	elif typing: _position(chat_box,Vector2(32,size.y-93),720)
	update_cursor()
	job.hud.queue_redraw()
	queue_redraw()

func update_cursor() -> void:
	if not room or not job or job.reloading: return
	var free: bool = blocked() or (team!=null and team.done)
	mouse_filter = Control.MOUSE_FILTER_STOP if free else Control.MOUSE_FILTER_IGNORE
	if not team:
		free = free or job.menu or p.phase==p.Phase.DONE or (p.phase==p.Phase.YARD and not p.yard_started)
	if not job.automated:
		var target := Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED
		if Input.mouse_mode!=target: Input.mouse_mode=target

func _process(dt: float) -> void:
	if not job or job.reloading: return
	if size!=last_size:
		last_size = size
		_refresh()
	if stage: stage.pose(dt)
	if team or page!="":
		toast_left = maxf(0,toast_left-dt)
		queue_redraw()

func _show(text: String) -> void:
	toast = text
	toast_left = 2.35

func open_lobby() -> void:
	if team:
		open_menu()
		return
	if job.menu: job.set_menu(false)
	page = "room" if room.connected else "setup"
	room.lobby_visible = true
	if not stage:
		stage = Lineup.new()
		job.add_child(stage)
		stage.show_crew(job)
	_refresh()

func open_menu() -> void:
	if not team or job.reloading: return
	team.action("cancel")
	team.voice.stop_talking()
	typing = false
	page = "crew"
	tab = false
	_refresh()

func clear_panels() -> void:
	if stage:
		stage.close()
		stage = null
	page = ""
	typing = false
	tab = false
	if chat_box: chat_box.release_focus()
	room.lobby_visible = false
	_refresh()

func _room_closed(reason: String) -> void:
	toast_left = 0.0
	chat_box.clear()
	if team or job.reloading: return
	page = "setup"
	room.lobby_visible = true
	if not reason.is_empty(): room.status = reason
	_refresh()

func _send_chat(words: String) -> void:
	room.say(words)
	chat_box.clear()
	if typing: clear_panels()

func handle(event: InputEvent) -> bool:
	if event is InputEventKey:
		var down: bool = event.pressed
		var key: Key = event.physical_keycode
		if event.echo: return blocked()
		if down and page in ["setup","room"] and not room.connecting and key in [KEY_LEFT,KEY_RIGHT]:
			var focus := get_viewport().gui_get_focus_owner()
			if not focus is LineEdit:
				_action("previous_skin" if key==KEY_LEFT else "next_skin")
				get_viewport().set_input_as_handled()
				return true
		if down and key==KEY_ESCAPE:
			if page=="confirm": page = return_page
			elif typing: clear_panels()
			elif page=="setup":
				if room.connecting: room.leave()
				else: _action("back")
			elif page=="room":
				return_page = page
				page = "confirm"
			elif page=="crew": clear_panels()
			elif team: open_menu()
			else: return false
			_refresh()
			get_viewport().set_input_as_handled()
			return true
		if not blocked() and down and key==KEY_M and (team or (p.phase==p.Phase.YARD and not p.airborne()) or p.phase==p.Phase.DONE):
			open_lobby()
			get_viewport().set_input_as_handled()
			return true
		if team:
			if key==KEY_V and not down:
				team.voice.stop_talking()
				return true
			if not blocked():
				if key==KEY_TAB:
					tab = down
					get_viewport().set_input_as_handled()
					return true
				if key==KEY_T and down and not team.done:
					tab = false
					team.action("cancel")
					team.voice.stop_talking()
					typing = true
					_refresh()
					chat_box.grab_focus()
					get_viewport().set_input_as_handled()
					return true
				if key==KEY_V and down and not team.done:
					if room.talk_enabled: team.voice.start_talking()
					else: team.note("Esc   •   Enable push-to-talk in Crew settings")
					return true
	return blocked()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		mouse_default_cursor_shape = CURSOR_ARROW
		for rect in actions:
			if rect.has_point(pointer): mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for rect in actions:
			if not rect.has_point(event.position): continue
			_action(actions[rect])
			accept_event()
			return

func _action(key: String) -> void:
	if job.reloading: return
	match key:
		"previous_skin","next_skin":
			var step := -1 if key=="previous_skin" else 1
			room.choose_skin(posmod(room.my_skin()+step,Skins.NAMES.size()))
		"internet","lan":
			if room.connecting or room.connected: return
			room.discovery.stop()
			room.prefer_online = key=="internet"
			first_room = 0
			room.status = ""
		"online_host": room.open_internet(name_field.text,true)
		"online_join": room.open_internet(name_field.text,false,internet_code.text)
		"paste":
			if not job.automated:
				var pasted := DisplayServer.clipboard_get().strip_edges()
				if pasted.length()<=120:
					internet_code.text = pasted
					internet_code.grab_focus()
					internet_code.caret_column = pasted.length()
					room.status = ""
				else: room.status = "Paste just the code your host copied."
		"host": room.host_room(name_field.text)
		"join": room.join_room(name_field.text,address.text,code.text)
		"find":
			first_room = 0
			room.search()
		"more":
			first_room += 2
			if first_room>=room.discovery.results.size(): first_room = 0
		"copy","copy_full":
			if not room.hosting: return
			var invite: String = room.full_code if key=="copy_full" else room.invite()
			if not job.automated: DisplayServer.clipboard_set(invite)
			_show(key)
		"address":
			if not room.addresses.is_empty(): room.address_index = (room.address_index+1)%room.addresses.size()
		"lock": room.toggle_lock()
		"earlier": room.choose_first_level(-1)
		"later": room.choose_first_level(1)
		"ready": room.toggle_ready()
		"start":
			if room.hosting: room.begin(team!=null and team.defeat)
		"resume": clear_panels()
		"back":
			room.discovery.stop()
			room.status = ""
			clear_panels()
		"leave": room.leave()
		"confirm":
			return_page = page
			page = "confirm"
		"cancel": page = return_page
		"menu": open_menu()
		"mic":
			room.talk_enabled = not room.talk_enabled
			if not room.talk_enabled: team.voice.stop_talking()
		"mode","sound","memes","slower","faster","motion","fullscreen":
			job.action(key)
			job._save_settings()
		_:
			var slot := int(key.get_slice("/",1))
			if key.begins_with("skin/"):
				room.choose_skin(slot)
			elif key.begins_with("pick/") and slot<room.discovery.results.size():
				address.text = room.discovery.results[slot].ip
				code.clear()
				code.grab_focus()
			elif key.begins_with("kick/"): room.kick(slot)
			elif key.begins_with("mute/"):
				if room.silenced.has(slot): room.silenced.erase(slot)
				else: room.silenced[slot] = true
	_refresh()

func _draw() -> void:
	actions.clear()
	if not job or not room or job.reloading: return
	if page in ["setup","room"]:
		_lobby()
		return
	if team:
		if page=="": _team_game()
		if typing: _chat_history()
		if page=="crew": _menu_crew()
	if page=="confirm":
		draw_rect(Rect2(Vector2.ZERO,size),Color("061918a6"))
		var origin := size*0.5-Vector2(285,128)
		_panel(Rect2(origin,Vector2(570,256)),BOARD,24)
		_text(origin+Vector2(35,52),"END ROOM?" if room.hosting else "LEAVE ROOM?",38,GOLD,DISPLAY)
		_text(origin+Vector2(35,111),"Everyone will return to solo play." if room.hosting else "Your crew can carry on without you.",21,PAPER)
		_button(Rect2(origin+Vector2(33,165),Vector2(244,56)),"Stay","cancel",true)
		_button(Rect2(origin+Vector2(292,165),Vector2(244,56)),"End room" if room.hosting else "Leave","leave")

func _lobby() -> void:
	_shade()
	draw_rect(Rect2(Vector2.ZERO,size),Color("051b1b25"))
	var at := _base()
	var intro := Vector2(58,at.y+55)
	_panel(Rect2(intro-Vector2(5,22),Vector2(360,40)),PANEL,18)
	_text(intro+Vector2(13,-3),"ALAPPUZHA    /    PRIVATE CO-OP",19,MINT,DISPLAY)
	_right(intro+Vector2(337,-3),build_label,17,PAPER)
	_text(intro+Vector2(-5,76),"THENGA",94,PAPER,DISPLAY,false,true)
	_skin_picker(at)
	_panel(Rect2(at,Vector2(WIDTH,706)),BOARD,24)
	if page=="setup": _setup_screen(at)
	else: _waiting_room(at)

# The animated crew and their name tags use the same horizontal centres.
func lineup_x(index: int) -> float:
	var count: int = maxi(1,room.players.size()) if room.connected else 1
	var span := minf(_base().x-84.0,191.0*count)
	return _base().x*0.5+(index+0.5-float(count)*0.5)*span/count

func _cycle_button(pos: Vector2, step: int) -> void:
	var rect := Rect2(pos,Vector2(54,43))
	var hover: bool = rect.has_point(pointer) and not room.connecting
	_panel(rect,Color("386b59") if hover else Color("214840"),11)
	var c := rect.get_center()
	draw_polyline(PackedVector2Array([c+Vector2(-step*4,-7),c+Vector2(step*4,0),c+Vector2(-step*4,7)]),PAPER,3.0,true)
	if not room.connecting: actions[rect] = "next_skin" if step>0 else "previous_skin"

func _skin_picker(at: Vector2) -> void:
	var index := 0
	var choice: int = room.my_skin()
	var count: int = maxi(1,room.players.size()) if room.connected else 1
	for slot in range(1,5):
		if not (room.players.has(slot) if room.connected else slot==1): continue
		var mine: bool = slot==room.local_id or not room.connected
		var caption: String = "YOU" if mine else room.label(slot)
		var colour: Color = Skins.TAGS[choice] if mine else room.tint(slot)
		var centre := Vector2(lineup_x(index),at.y+519)
		caption = _fit(caption,minf((at.x-84)/count-28,142),18)
		var w := BODY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+30
		_panel(Rect2(centre-Vector2(w*0.5,17),Vector2(w,34)),colour if mine else PANEL,16)
		_text(centre,caption,18,INK if mine else colour,BODY,true)
		index += 1
	var width := minf(598.0,at.x-80)
	var origin := Vector2((at.x-width)*0.5,at.y+556)
	_panel(Rect2(origin,Vector2(width,148)),BOARD,23)
	_cycle_button(origin+Vector2(20,15),-1)
	_cycle_button(origin+Vector2(width-74,15),1)
	_text(origin+Vector2(width/2,22),"YOUR SKIN",15,FAINT,DISPLAY,true)
	_text(origin+Vector2(width/2,48),Skins.NAMES[choice].to_upper(),27,Skins.TAGS[choice],DISPLAY,true)
	var spacing := (width-46.0)/Skins.NAMES.size()
	var radius := minf(20.0,spacing*0.32)
	for i in Skins.NAMES.size():
		var c := origin+Vector2(23+(i+0.5)*spacing,103)
		var rect := Rect2(c-Vector2(spacing*0.5,31),Vector2(spacing,62))
		if not room.connecting: actions[rect] = "skin/%d"%i
		if i==choice:
			draw_arc(c,radius+5,0,TAU,48,GOLD,3,true)
		elif rect.has_point(pointer) and not room.connecting:
			draw_arc(c,radius+5,0,TAU,48,PAPER,2,true)
		draw_circle(c,radius,Skins.SHIRTS[i],true,-1,true)
		draw_arc(c,radius-3,0.1*PI,0.9*PI,24,Skins.ACCENTS[i],3,true)
		if i==choice:
			var check := PackedVector2Array([c+Vector2(-8,-1),c+Vector2(-2,5),c+Vector2(9,-7)])
			draw_polyline(check,SHADOW,5,true)
			draw_polyline(check,PAPER,3,true)

func _mode_tab(at: Vector2, label: String, action_id: String, selected: bool) -> void:
	var rect := Rect2(at,Vector2(132,42))
	var bg := MINT if selected else (Color("34705b") if rect.has_point(pointer) else SOFT)
	_panel(rect,bg,10)
	_text(rect.get_center(),label,19,INK if selected else FAINT,BODY,true)
	actions[rect] = action_id

func _setup_screen(at: Vector2) -> void:
	_text(at+Vector2(32,54),"PLAY CO-OP",43,PAPER,DISPLAY)
	if room.connecting:
		_right(at+Vector2(560,53),"INTERNET" if room.link else "LAN",18,MINT)
		var centre := at+Vector2(297,259)
		var offset := Time.get_ticks_msec()/305.0
		draw_arc(centre,29,0,TAU,48,SOFT,6,true)
		draw_arc(centre,29,offset,offset+4.0,38,MINT,6,true)
		_text(at+Vector2(297,333),_fit(room.status,510,22),22,GOLD,BODY,true)
		_text(at+Vector2(297,374),"Keep the game open while you connect.",18,FAINT,BODY,true)
		_button(Rect2(at+Vector2(34,573),Vector2(526,59)),"Cancel","leave")
		return
	_mode_tab(at+Vector2(283,32),"Internet","internet",_internet())
	_mode_tab(at+Vector2(428,32),"LAN","lan",not _internet())
	_text(at+Vector2(34,99),"YOUR NAME",18,FAINT,DISPLAY)
	_right(at+Vector2(560,99),"UP TO 4 PLAYERS",16,FAINT)
	if _internet():
		_online_setup(at)
		return
	_button(Rect2(at+Vector2(34,193),Vector2(526,59)),"Host a private room","host",true)
	_text(at+Vector2(34,290),"JOIN A FRIEND",20,PAPER,DISPLAY)
	_button(Rect2(at+Vector2(34,389),Vector2(254,54)),"Join room","join")
	_button(Rect2(at+Vector2(301,389),Vector2(259,54)),"Searching…" if room.discovery.remaining>0 else "Find on LAN","find")
	var found: Array = room.discovery.results
	if not found.is_empty():
		for i in mini(2,found.size()-first_room):
			var r: Dictionary = found[i+first_room]
			var line: String = r.name+"   /   "+r.ip+"   /   %d of 4   /   "%r.count+r.stage
			_button(Rect2(at+Vector2(34,460+i*53),Vector2(526,45)),_fit(line,493,22),"pick/%d"%(i+first_room))
		if found.size()>2: _mini(at+Vector2(432,569),128,"More rooms","more")
	else:
		_text(at+Vector2(35,481),"Play over the same Wi-Fi, LAN or a reachable host IP.",20,FAINT)
		_text(at+Vector2(35,518),"Paste a friend's full invite into the address box.",20,FAINT)
	var status: String = room.status
	if status.is_empty(): status = "Only invite friends you trust. No account needed."
	_text(at+Vector2(34,588),_fit(status,385 if found.size()>2 else 528,19),19,ALERT if not room.status.is_empty() else MINT)
	_button(Rect2(at+Vector2(34,626),Vector2(526,51)),"Back to solo    [Esc]","back")

func _online_setup(at: Vector2) -> void:
	_button(Rect2(at+Vector2(34,193),Vector2(526,59)),"Host online","online_host",true)
	_text(at+Vector2(34,290),"JOIN BY CODE",20,PAPER,DISPLAY)
	_button(Rect2(at+Vector2(444,320),Vector2(116,53)),"Paste","paste")
	_button(Rect2(at+Vector2(34,389),Vector2(526,54)),"Join room","online_join")
	_text(at+Vector2(35,481),"Play from different homes. No game account needed.",19,PAPER)
	_text(at+Vector2(35,515),"Internet rooms use Iroh’s public playtest relays.",18,FAINT)
	var alert: String = room.status
	if not room.internet_available():
		alert = "Extract the entire ZIP. Keep thenga_link.dll beside THENGA.exe."
	if alert.is_empty():
		_text(at+Vector2(35,585),"Share your code privately with friends you trust.",19,MINT)
	else:
		draw_multiline_string(BODY,at+Vector2(35,572),alert,HORIZONTAL_ALIGNMENT_LEFT,525,19,2,ALERT)
	_button(Rect2(at+Vector2(34,626),Vector2(526,51)),"Back to solo    [Esc]","back")

func _online_invite(at: Vector2, small: bool) -> void:
	var backup: bool = room.short_code.is_empty()
	var label: String = "Full code ready" if backup else room.short_code
	var copied: bool = toast_left>0 and toast=="copy"
	var full_copied: bool = toast_left>0 and toast=="copy_full"
	if small:
		_text(at+Vector2(30,102),label,22,MINT)
		_mini(at+Vector2(328,85),94,"Copied!" if copied else "Copy","copy")
		_mini(at+Vector2(434,85),106,"Unlock" if room.locked else "Lock","lock")
		_text(at+Vector2(30,147),"Private Internet room",18,FAINT)
		if not backup: _mini(at+Vector2(328,129),212,"Full code copied" if full_copied else "Copy full code","copy_full")
		return
	_panel(Rect2(at+Vector2(34,85),Vector2(318,52)),Color("08221f"),10)
	_text(at+Vector2(193,111),label,22,MINT,BODY,true)
	_button(Rect2(at+Vector2(363,85),Vector2(197,52)),"Copied!" if copied else ("Copy full code" if backup else "Copy code"),"copy",true)
	if backup:
		_text(at+Vector2(36,163),"Your friend can paste this longer code in Join by code.",18,FAINT)
	else:
		_text(at+Vector2(36,163),"INTERNET   /   Share privately",18,FAINT)
		_mini(at+Vector2(363,146),197,"Full code copied" if full_copied else "Copy full code","copy_full")

func _waiting_room(at: Vector2) -> void:
	_text(at+Vector2(32,50),"CREW LOBBY",43,PAPER,DISPLAY)
	_right(at+Vector2(560,48),"%d  /  4"%room.players.size(),24,GOLD)
	if room.hosting and room.link:
		_online_invite(at,false)
	elif room.hosting:
		_button(Rect2(at+Vector2(34,86),Vector2(303,49)),room.addresses[room.address_index]+"   ›","address")
		_button(Rect2(at+Vector2(350,86),Vector2(210,49)),"Invite copied" if toast_left>0 else "Copy invite","copy",true)
		_text(at+Vector2(36,164),"ROOM CODE     "+room.pin,23,MINT,DISPLAY)
		_text(at+Vector2(299,164),"Click the IP to change adapters" if room.advertising else "Direct invites only",18,FAINT)
	else:
		_text(at+Vector2(34,104),"Connected to "+room.label(1)+"'s room",22,MINT)
		_text(at+Vector2(34,153),"Ready up, then the host can start the job.",19,FAINT)
	for id in range(1,5):
		var y := 194+55*(id-1)
		var present: bool = room.players.has(id)
		_panel(Rect2(at+Vector2(34,y),Vector2(526,47)),SOFT if present else Color("0d302c"),10)
		draw_circle(at+Vector2(58,y+23),8,room.tint(id) if present else Color("39534b"))
		if present:
			_text(at+Vector2(83,y+15),_fit(room.label(id),216,19),19,PAPER)
			_text(at+Vector2(83,y+34),Skins.NAMES[room.skin_for(id)],15,room.tint(id))
		else:
			_text(at+Vector2(83,y+23),"Open seat",20,Color("68867b"))
		if not present: continue
		var status: String = "Host" if id==1 else ("Ready" if room.players[id].ready else "Waiting")
		if id==room.local_id: status += "  •  You"
		_right(at+Vector2(469,y+23),status,18,MINT if room.players[id].ready else GOLD)
		if room.hosting and id!=1: _mini(at+Vector2(483,y+6),69,"Kick","kick/%d"%id)
	var id: int = room.first_level
	if room.hosting:
		_mini(at+Vector2(34,420),44,"‹","earlier")
		_mini(at+Vector2(516,420),44,"›","later")
	_text(at+Vector2(297,437),Route.title(id).to_upper()+"     •     %d PALMS"%Route.STOPS[id].roots.size(),20,GOLD,DISPLAY,true)
	if room.chat.size()>0:
		var msg: Dictionary = room.chat.back()
		_text(at+Vector2(34,474),_fit(msg.name+"    "+msg.words,520,18),18,room.tint(msg.slot))
	else:
		_text(at+Vector2(297,474),"Harvest "+Route.brief(Route.STOPS[id],true)+" and return together.",17,MINT,BODY,true)
	_button(Rect2(at+Vector2(34,562),Vector2(526,57)),"Start job" if room.hosting else ("Ready!" if room.players[room.local_id].ready else "Ready up"),"start" if room.hosting else "ready",true)
	if room.hosting:
		_button(Rect2(at+Vector2(34,634),Vector2(254,46)),"Unlock room" if room.locked else "Lock room","lock")
		_button(Rect2(at+Vector2(300,634),Vector2(260,46)),"End room","confirm")
	else: _button(Rect2(at+Vector2(34,634),Vector2(526,46)),"Leave room","leave")

func _mini(at: Vector2, width: float, text: String, action_id: String) -> void:
	var rect := Rect2(at,Vector2(width,35))
	_panel(rect,Color("3c6c59") if rect.has_point(pointer) else Color("28534b"),8)
	_text(rect.get_center(),text,17,PAPER,BODY,true)
	actions[rect] = action_id

func _chat_history() -> void:
	_panel(Rect2(20,size.y-306,744,277),BOARD,18)
	for i in mini(5,room.chat.size()):
		var row: Dictionary = room.chat[-1-i]
		_text(Vector2(41,size.y-126-i*35),_fit(row.name+"     "+row.words,690,19),19,room.tint(row.slot))

func _menu_crew() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0318158f"))
	var left := size*0.5-Vector2(579,323)
	var right := left+Vector2(591,0)
	_panel(Rect2(left,Vector2(570,646)),BOARD,24)
	_panel(Rect2(right,Vector2(566,646)),BOARD,24)
	_text(left+Vector2(30,49),"YOUR CREW",40,PAPER,DISPLAY)
	_right(left+Vector2(540,48),"Game stays live",17,GOLD)
	if room.hosting and room.link:
		_online_invite(left,true)
	elif room.hosting:
		_mini(left+Vector2(30,86),253,room.addresses[room.address_index]+"  ›","address")
		_mini(left+Vector2(297,86),115,"Copied" if toast_left>0 else "Copy invite","copy")
		_mini(left+Vector2(425,86),115,"Unlock" if room.locked else "Lock room","lock")
		_text(left+Vector2(31,150),"Room code    "+room.pin,20,MINT)
	else:
		_text(left+Vector2(31,106),"Host     "+room.label(1),22,MINT)
		_text(left+Vector2(31,150),"Private Internet room" if room.link else "Play with friends on a trusted network.",19,FAINT)
	for id in range(1,5):
		var y := 180+(id-1)*57
		_panel(Rect2(left+Vector2(30,y),Vector2(510,50)),SOFT,10)
		if not room.players.has(id):
			_text(left+Vector2(54,y+24),"Empty seat",19,FAINT)
			continue
		draw_circle(left+Vector2(49,y+25),6,room.tint(id))
		_text(left+Vector2(67,y+24),_fit(room.label(id),223),20,PAPER)
		if id==room.local_id: _right(left+Vector2(516,y+24),"You",19,MINT)
		else:
			_mini(left+Vector2(336,y+7),99,"Unmute" if room.silenced.has(id) else "Mute","mute/%d"%id)
			if room.hosting: _mini(left+Vector2(446,y+7),82,"Kick","kick/%d"%id)
	_text(left+Vector2(30,446),"V   Hold to talk      T   Text      Tab   Crew scores",20,PAPER)
	_text(left+Vector2(30,484),"1   Ready below      2   Heads up      3   Basket      4   Down",18,FAINT)
	_text(left+Vector2(30,523),"E  Use     Space  Jump     Hold right click  Catch",19,FAINT)
	_button(Rect2(left+Vector2(30,563),Vector2(510,57)),"End room" if room.hosting else "Leave room","confirm")
	_text(right+Vector2(29,49),"SETTINGS",40,PAPER,DISPLAY)
	var settings := [
		["Proximity voice","Hold V to talk" if room.talk_enabled else "Mic off","mic"],
		["Climbing","Hand over hand" if p.manual else "Smooth","mode"],
		["Sound",job.sound.mode_label(),"sound"],
		["Camera bob","On" if p.camera_motion>0 else "Off","motion"]]
	for index in settings.size():
		var row: Array = settings[index]
		var y := 90+index*70
		_text(right+Vector2(31,y+25),row[0],21)
		_button(Rect2(right+Vector2(277,y),Vector2(259,50)),row[1],row[2])
	_text(right+Vector2(31,396),"Mouse sensitivity",21)
	_button(Rect2(right+Vector2(277,372),Vector2(61,47)),"−","slower")
	_text(right+Vector2(408,396),"%d%%"%roundi(p.sensitivity*100.0/0.0023),20,PAPER,BODY,true)
	_button(Rect2(right+Vector2(475,372),Vector2(61,47)),"+","faster")
	_text(right+Vector2(31,457),"Meme sounds",21)
	_button(Rect2(right+Vector2(277,433),Vector2(259,48)),"On" if job.sound.memes else "Off","memes")
	_text(right+Vector2(30,509),"Hold V to talk when enabled. Distant voices get quieter.",18,FAINT)
	_text(right+Vector2(30,537),"Hold E beside a downed mate to pour coconut water.",18,MINT)
	_button(Rect2(right+Vector2(30,563),Vector2(506,57)),"Back    [Esc]","resume",true)
