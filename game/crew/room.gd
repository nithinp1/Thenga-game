## The lobby and crew outlive the yard. ENet handles LAN. Online rooms use
## an optional Iroh link with the same host simulation and game messages.
## Neither transport opens sockets during solo play.
extends Node

signal changed
signal start_job
signal ended(reason: String)
signal received(slot: int, packet: Array)
signal member_left(slot: int)
signal message(slot: int, words: String)

const Discovery = preload("res://crew/discovery.gd")
const Route = preload("res://scripts/route.gd")
const PORT := 28741
const MAX_PLAYERS := 4
const VERSION := Discovery.PROTOCOL
const ONLINE_SECONDS := 54.0
const CONTROL := 0
const LIVE := 1
const SPEECH := 2
const HANDSHAKE_SECONDS := 7.5
const SILENCE_SECONDS := 12.0
# A slow PC may be building geometry while the others are already in
# the next yard. Keep its seat and the original connection alive.
const LOAD_SILENCE_SECONDS := 75.0
const LOAD_WAIT_SECONDS := 16.0
const Skins = preload("res://art/crew_skins.gd")
const CALLS := ["Ready below!","Heads up!","To the basket!","Come down!"]

var network: ENetConnection
var server
var link: Object
var online_host := false
var short_code := ""
var full_code := ""
var prefer_online := true
var discovery := Discovery.new()
var hosting := false
var connected := false
var in_game := false
var connecting := false
var locked := false
var lobby_visible := false
var advertising := false
var local_id := 0
var port := PORT
var epoch := 0
var job_number := 0
var first_level := 0
var loading := false
var loading_slots := {}
var loading_time := 0.0
var yard_epoch := -1
var retry_loaded := 0.0
var wipe_lock := false
var pin := ""
var nickname := ""
var preferred_skin := -1
var status := ""
var addresses: Array[String] = []
var address_index := 0
var players := {}
var peer_ids := {}
var waiting := {}
var pending_time := 0.0
var last_packet := 0.0
var heartbeat := 0.0
var last_activity := {}
var silenced := {}
var talk_enabled := false
var loopback := false
var leaving := false
var chat: Array[Dictionary] = []
var _buckets := {}
var _pending_control := {}
var _reset_budget := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -20
	nickname = "Climber%d"%randi_range(10,99)
	if not OS.get_cmdline_user_args().has("--playtest"):
		var config := ConfigFile.new()
		if config.load("user://crew.cfg")==OK:
			nickname = clean_name(config.get_value("player","name",nickname))
			var saved_skin = config.get_value("player","skin",-1)
			if Skins.valid(saved_skin): preferred_skin = saved_skin

func clean_name(raw: String) -> String:
	var cleaned := ""
	for character in raw.strip_edges().left(16):
		if character.unicode_at(0)<32 or character in ["|","#","[","]","<",">"]: continue
		cleaned += character
	return cleaned.strip_edges() if not cleaned.strip_edges().is_empty() else "Climber"

func set_name_for_room(raw: String) -> void:
	nickname = clean_name(raw)
	_save_profile()

func _save_profile() -> void:
	if OS.get_cmdline_user_args().has("--playtest"): return
	var config := ConfigFile.new()
	config.set_value("player","name",nickname)
	config.set_value("player","skin",preferred_skin)
	config.save("user://crew.cfg")

func label(slot: int) -> String:
	return players.get(slot,{}).get("name","Mate %d"%slot)

func skin_for(slot: int) -> int:
	if players.has(slot): return players[slot].skin
	return clampi(slot-1,0,MAX_PLAYERS-1)

func my_skin() -> int:
	if connected: return skin_for(local_id)
	return maxi(0,preferred_skin)

func choose_skin(choice: int) -> void:
	if in_game or connecting or not Skins.valid(choice): return
	preferred_skin = choice
	_save_profile()
	if not connected:
		changed.emit()
	elif hosting:
		players[local_id].skin = choice
		_roster()
	else:
		send_host(["skin",choice])

func tint(slot: int) -> Color:
	return Skins.TAGS[skin_for(slot)]

func _local_addresses() -> void:
	addresses.clear()
	address_index = 0
	if not loopback:
		for ip in IP.get_local_addresses():
			if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254.") or not ip.is_valid_ip_address(): continue
			if ip.begins_with("192.168."): addresses.push_front(ip)
			else: addresses.append(ip)
	addresses.append("127.0.0.1")

func invite() -> String:
	if not hosting: return ""
	if link: return short_code if not short_code.is_empty() else full_code
	if addresses.is_empty(): return ""
	return "%s:%d#%s"%[addresses[address_index],port,pin]

func internet_available() -> bool:
	return ClassDB.class_exists(&"ThengaLink") and not loopback

func open_internet(display_name: String, as_host: bool, code:="") -> bool:
	if network or link: return false
	if not internet_available():
		status = "Extract the whole ZIP with thenga_link.dll beside the EXE."
		changed.emit()
		return false
	if not as_host:
		code = code.strip_edges()
		if code.is_empty():
			status = "Paste the host's Internet room code here."
			changed.emit()
			return false
		if code.contains("#") or (code.length()==4 and code.is_valid_int()):
			status = "That looks like a LAN invite. For different homes, choose Host online."
			changed.emit()
			return false
	discovery.stop()
	link = ClassDB.instantiate(&"ThengaLink")
	if not link or not link.open_room(as_host,code):
		link = null
		status = "Couldn't open Internet play. Please try again."
		changed.emit()
		return false
	set_name_for_room(display_name)
	online_host = as_host
	prefer_online = true
	lobby_visible = true
	connecting = true
	pending_time = ONLINE_SECONDS
	status = "Opening Internet play…"
	changed.emit()
	return true

func _open_host() -> void:
	hosting = true
	connected = true
	connecting = false
	lobby_visible = true
	local_id = 1
	first_level = Route.index(int(get_tree().get_meta("guest",0)))
	players[1] = {"name":nickname,"ready":true,"skin":Skins.initial(preferred_skin,players)}
	locked = false
	status = ""
	changed.emit()

func host_room(display_name: String) -> bool:
	if network or link: return false
	discovery.stop()
	network = ENetConnection.new()
	var error := network.create_host_bound("127.0.0.1" if loopback else "0.0.0.0",port,8,3)
	if error!=OK:
		network = null
		status = "Can't host on UDP %d. Is another room open here?"%port
		changed.emit()
		return false
	set_name_for_room(display_name)
	network.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_local_addresses()
	prefer_online = false
	pin = str(randi_range(1000,9999))
	discovery.loopback = loopback
	advertising = discovery.advertise(port)
	_open_host()
	return true

func search() -> void:
	if network or link: return
	discovery.loopback = loopback
	status = "" if discovery.search() else "LAN search unavailable. Enter the address directly."
	changed.emit()

func join_room(display_name: String, address: String, code: String) -> bool:
	if network or link: return false
	prefer_online = false
	var input := address.strip_edges()
	if input.contains("#"):
		code = input.get_slice("#",1)
		input = input.get_slice("#",0)
	var ip := input.get_slice(":",0)
	if ip=="localhost": ip = "127.0.0.1"
	var target_port := PORT
	if input.contains(":"): target_port = input.get_slice(":",1).to_int()
	if not ip.is_valid_ip_address() or ip.contains(":") or target_port<1024 or target_port>65534 or (loopback and ip!="127.0.0.1"):
		status = "Enter a host IPv4 address or paste the full invite."
		changed.emit()
		return false
	if code.strip_edges().length()!=4 or not code.strip_edges().is_valid_int():
		status = "Enter the four digits shown in the host's lobby."
		changed.emit()
		return false
	discovery.stop()
	network = ENetConnection.new()
	if network.create_host(1,3)!=OK:
		network = null
		status = "Couldn't start a connection. Try again."
		changed.emit()
		return false
	network.compress(ENetConnection.COMPRESS_RANGE_CODER)
	server = network.connect_to_host(ip,target_port,3)
	if not server:
		network.destroy()
		network = null
		status = "Could not reach this address."
		changed.emit()
		return false
	set_name_for_room(display_name)
	pin = code.strip_edges()
	connecting = true
	lobby_visible = true
	pending_time = HANDSHAKE_SECONDS
	status = "Connecting to "+ip+"…"
	changed.emit()
	return true

func _encode(data: Array, lane: int) -> PackedByteArray:
	var raw := var_to_bytes(data)
	# Packed float snapshots contain long runs of zeroes. Keeping them small
	# helps a guest on a slower route. Leave voice and control packets alone.
	if link and lane==LIVE: return raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return raw

func _send(peer, data: PackedByteArray, lane: int) -> void:
	if link:
		# A full native send queue is temporary. Preserve control order
		# across a load and drop stale movement until it drains.
		if not _pending_control.has(peer) and link.send_frame(peer,lane,data): return
		if lane==CONTROL:
			if not _pending_control.has(peer): _pending_control[peer] = []
			_pending_control[peer].append(data)
		return
	if not peer or peer.get_state()!=ENetPacketPeer.STATE_CONNECTED: return
	peer.send(lane,data,ENetPacketPeer.FLAG_RELIABLE if lane==CONTROL else 0)

func _flush_control() -> void:
	for peer in _pending_control.keys():
		var queue: Array = _pending_control[peer]
		while not queue.is_empty():
			if not link.send_frame(peer,CONTROL,queue.front()): break
			queue.pop_front()
		if queue.is_empty(): _pending_control.erase(peer)

func send_host(data: Array, lane:=CONTROL) -> void:
	if connected and not hosting: _send(server,_encode(data,lane),lane)

func send_all(data: Array, lane:=CONTROL, except:=0) -> void:
	if not hosting: return
	var bytes := _encode(data,lane)
	for peer in peer_ids:
		if peer_ids[peer]!=except: _send(peer,bytes,lane)

func send_one(slot: int, data: Array, lane:=CONTROL) -> void:
	if not hosting: return
	for peer in peer_ids:
		if peer_ids[peer]==slot: _send(peer,_encode(data,lane),lane)

func _roster() -> void:
	send_all(["roster",players,locked,first_level])
	changed.emit()

func choose_first_level(step: int) -> void:
	if not hosting or in_game: return
	first_level = Route.index(first_level+step)
	_roster()

func toggle_ready() -> void:
	if connected and not hosting and not in_game: send_host(["ready"])

func toggle_lock() -> void:
	if not hosting: return
	locked = not locked
	_roster()

func begin(retry:=false) -> void:
	if not hosting or loading: return
	epoch += 1
	if job_number==0: job_number = first_level+1
	elif not retry: job_number = Route.index(job_number)+1
	if wipe_lock:
		wipe_lock = false
		if locked: toggle_lock()
	loading_slots.clear()
	for id in players: loading_slots[id] = true
	send_all(["begin",epoch,job_number])
	if network: network.flush()
	_enter_yard()

# The autoload owns this barrier. An acknowledgement can arrive while
# the scene is being replaced, before the new shift has any listeners.
func _enter_yard() -> void:
	loading = true
	loading_time = 0.0
	yard_epoch = -1
	in_game = true
	lobby_visible = false
	get_tree().set_meta("guest",job_number-1)
	start_job.emit()

func yard_ready(for_epoch: int) -> void:
	if not in_game or for_epoch!=epoch: return
	yard_epoch = epoch
	if hosting:
		loading_slots.erase(local_id)
		_release_crew()
	else:
		send_host(["loaded",epoch])
		retry_loaded = 1.5

func _release_crew() -> void:
	if not hosting or not loading or yard_epoch!=epoch: return
	if not loading_slots.is_empty() and loading_time<LOAD_WAIT_SECONDS: return
	loading = false
	send_all(["go",epoch])
	if network: network.flush()
	changed.emit()

func say(words: String) -> void:
	if not connected or words.strip_edges().is_empty(): return
	if hosting: _chat(1,words)
	else: send_host(["chat",words.left(96)])

func _chat(slot: int, words: String) -> void:
	var clean := words.strip_edges().replace("\n"," ").replace("\r"," ").left(96)
	if clean.is_empty(): return
	if hosting: send_all(["said",slot,clean])
	if silenced.has(slot): return
	chat.append({"name":label(slot),"slot":slot,"words":clean})
	if chat.size()>30: chat.pop_front()
	message.emit(slot,clean)
	changed.emit()

func kick(slot: int) -> void:
	if not hosting or slot==1: return
	for peer in peer_ids:
		if peer_ids[peer]==slot:
			_deny(peer,"The host closed your seat.")
			_remove(peer)
			return

func _deny(peer, explanation: String) -> void:
	_send(peer,var_to_bytes(["denied",explanation]),CONTROL)
	waiting.erase(peer)
	if link: link.close_peer(peer)
	else: peer.peer_disconnect_later()

func _accept(peer, data: Array) -> void:
	if not waiting.has(peer): return
	if data.size()!=5 or data[0]!="hello" or data[1]!=VERSION or typeof(data[3])!=TYPE_STRING:
		_deny(peer,"Use the same THENGA build as the host.")
		return
	if not data[4] is int or (data[4]!=-1 and not Skins.valid(data[4])):
		_deny(peer,"Choose a skin from the lobby and try again.")
		return
	if locked or players.size()>=MAX_PLAYERS:
		_deny(peer,"This room is locked." if locked else "All four seats are taken.")
		return
	# The native peer already checked the Internet code inside the
	# encrypted connection. Only a direct LAN peer needs a separate PIN.
	if not link and data[2]!=pin:
		_deny(peer,"That room code didn't match. Check with the host.")
		return
	waiting.erase(peer)
	var slot := 2
	while players.has(slot): slot += 1
	peer_ids[peer] = slot
	last_activity[peer] = 0.0
	if in_game: loading_slots[slot] = true
	players[slot] = {"name":clean_name(data[3]),"ready":in_game,"skin":Skins.initial(data[4],players)}
	_send(peer,var_to_bytes(["welcome",slot,players,epoch,locked,job_number,first_level]),CONTROL)
	_roster()

func _remove(peer) -> void:
	_pending_control.erase(peer)
	waiting.erase(peer)
	last_activity.erase(peer)
	if not peer_ids.has(peer): return
	var slot: int = peer_ids[peer]
	peer_ids.erase(peer)
	member_left.emit(slot)
	players.erase(slot)
	loading_slots.erase(slot)
	silenced.erase(slot)
	_buckets.erase(slot)
	_roster()
	_release_crew()

func _from_guest(peer, data: Array) -> void:
	if not peer_ids.has(peer):
		_accept(peer,data)
		return
	var slot: int = peer_ids[peer]
	last_activity[peer] = 0.0
	var op: String = data[0]
	if not _buckets.has(slot): _buckets[slot] = {}
	var count: int = _buckets[slot].get(op,0)+1
	var limit: int = {"chat":4,"ready":6,"loaded":4,"skin":16,"voice":65,"move":90,"key":45,"ping":5,"leave":1}.get(op,0)
	if count>limit: return
	_buckets[slot][op] = count
	match op:
		"loaded":
			if not in_game or data.size()!=2 or data[1]!=epoch: return
			loading_slots.erase(slot)
			if loading: _release_crew()
			else: send_one(slot,["go",epoch])
		"leave":
			_remove(peer)
			if link: link.close_peer(peer)
			else: peer.peer_disconnect()
		"skin":
			if not in_game and data.size()==2 and Skins.valid(data[1]):
				players[slot].skin = data[1]
				_roster()
		"ready":
			if not in_game:
				players[slot].ready = not players[slot].ready
				_roster()
		"chat":
			if data.size()==2 and data[1] is String: _chat(slot,data[1])
		"key","move","voice":
			if in_game and not loading and not loading_slots.has(slot) and data.size()>=3 and data[1]==epoch:
				received.emit(slot,data)

# Validate host-provided seats before any UI or gameplay code uses the data.
func _valid_roster(listing, seat: int) -> bool:
	if not listing is Dictionary or listing.size()>MAX_PLAYERS: return false
	if not listing.has(1) or not listing.has(seat): return false
	for id in listing:
		if not id is int or id<1 or id>MAX_PLAYERS: return false
		var info = listing[id]
		if not info is Dictionary or not info.get("name") is String or not info.get("ready") is bool: return false
		if info.name!=clean_name(info.name) or not Skins.valid(info.get("skin")): return false
	return true

func _from_host(data: Array) -> void:
	last_packet = 0.0
	match data[0]:
		"denied","end":
			if data.size()==2: leave(str(data[1]).left(120))
		"welcome":
			if not connecting or data.size()!=7 or not data[1] is int or data[1]<2 or not data[5] is int: return
			if not _valid_roster(data[2],data[1]) or not data[3] is int or data[3]<0 or not data[4] is bool: return
			if not data[6] is int or data[5]<0 or data[5]>Route.STOPS.size() or (data[3]>0 and data[5]==0): return
			local_id = data[1]
			players = data[2]
			epoch = data[3]
			locked = data[4]
			job_number = data[5]
			first_level = Route.index(data[6])
			connected = true
			connecting = false
			status = ""
			changed.emit()
			if epoch>0: _enter_yard()
		"roster":
			if not connected or data.size()!=4 or not _valid_roster(data[1],local_id) or not data[2] is bool or not data[3] is int: return
			for slot in players.keys():
				if not data[1].has(slot):
					member_left.emit(slot)
					silenced.erase(slot)
			players = data[1]
			locked = data[2]
			first_level = Route.index(data[3])
			changed.emit()
		"begin":
			if connected and data.size()==3 and data[1] is int and data[1]>epoch and data[2] is int and data[2]>=1 and data[2]<=Route.STOPS.size():
				epoch = data[1]
				job_number = data[2]
				_enter_yard()
		"go":
			if connected and loading and data.size()==2 and data[1]==epoch and yard_epoch==epoch:
				loading = false
				changed.emit()
		"said":
			if connected and data.size()==3 and data[1] is int and players.has(data[1]) and data[2] is String:
				_chat(data[1],data[2])
		"world","event","voice":
			if connected and in_game and data.size()>=3 and data[1]==epoch: received.emit(1,data)

func _read(peer, raw: PackedByteArray, lane:=CONTROL) -> void:
	if link and lane==LIVE:
		raw = raw.decompress_dynamic(1500 if hosting else 8192,FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty() or raw.size()>(1500 if hosting else 8192): return
	var value = bytes_to_var(raw)
	if not value is Array or value.size()<1 or not value[0] is String: return
	if hosting: _from_guest(peer,value)
	elif peer==server: _from_host(value)

func _new_peer(peer) -> void:
	if hosting: waiting[peer] = HANDSHAKE_SECONDS
	else:
		server = peer
		_send(peer,var_to_bytes(["hello",VERSION,pin,nickname,preferred_skin]),CONTROL)

func _disconnected(peer) -> void:
	if hosting: _remove(peer)
	else: leave("Lost contact with the host. You can join again.")

func _poll_online() -> void:
	for i in 192:
		var event: Array = link.next_event()
		if event.is_empty(): return
		match event[0]:
			"ready":
				if not online_host: continue
				short_code = event[1]
				full_code = event[2]
				if not connected: _open_host()
				else: changed.emit()
			"status":
				status = event[1]
				changed.emit()
			"connect": _new_peer(event[1])
			"data": _read(event[1],event[3],event[2])
			"left": _disconnected(event[1])
			"failed": leave(event[1])
		if not link: return

func _poll_lan() -> void:
	for i in 192:
		var item := network.service()
		if not item or item[0]==ENetConnection.EVENT_NONE: break
		var peer: ENetPacketPeer = item[1] if item.size()>1 else null
		match item[0]:
			ENetConnection.EVENT_CONNECT: _new_peer(peer)
			ENetConnection.EVENT_RECEIVE: _read(peer,peer.get_packet())
			ENetConnection.EVENT_DISCONNECT: _disconnected(peer)
			ENetConnection.EVENT_ERROR: leave("The network stopped. Try opening a new room.")
		if not network: return

func _process(dt: float) -> void:
	discovery.poll(dt,self)
	if not network and not link: return
	_reset_budget -= dt
	if _reset_budget<=0:
		_reset_budget = 1.0
		_buckets.clear()
	if link:
		_flush_control()
		_poll_online()
	else: _poll_lan()
	if not network and not link: return
	if loading:
		loading_time += dt
		if hosting: _release_crew()
		elif yard_epoch==epoch:
			retry_loaded -= dt
			if retry_loaded<=0:
				send_host(["loaded",epoch])
				retry_loaded = 1.5
	heartbeat -= dt
	if heartbeat<=0:
		heartbeat = 1.0
		if hosting: send_all(["ping"],LIVE)
		elif connected: send_host(["ping"],LIVE)
	if hosting:
		for peer in waiting.keys():
			waiting[peer] -= dt
			if waiting[peer]<=0: _deny(peer,"Join timed out.")
		for peer in peer_ids.keys():
			last_activity[peer] += dt
			var limit := LOAD_SILENCE_SECONDS if loading or loading_slots.has(peer_ids[peer]) else SILENCE_SECONDS
			if last_activity[peer]>limit:
				_remove(peer)
				if link: link.close_peer(peer)
				else: peer.peer_disconnect_now()
	elif connecting:
		pending_time -= dt
		if pending_time<=0: leave("Room timed out. Try the full code." if link else "No reply. Check the host address and network.")
	else:
		last_packet += dt
		if last_packet>(LOAD_SILENCE_SECONDS if loading else SILENCE_SECONDS): leave("Host stopped responding. You can join again.")

func _close_transport() -> void:
	discovery.stop()
	if network or link:
		if hosting: send_all(["end","The host has ended this room."])
		elif connected: send_host(["leave"])
	if link:
		link.close_room()
		link = null
	if network:
		network.flush()
		network.destroy()
		network = null
	server = null
	_pending_control.clear()
	online_host = false
	short_code = ""
	full_code = ""

func leave(reason:="") -> void:
	if leaving: return
	leaving = true
	_close_transport()
	peer_ids.clear()
	players.clear()
	waiting.clear()
	last_activity.clear()
	_buckets.clear()
	silenced.clear()
	chat.clear()
	connected = false
	connecting = false
	advertising = false
	last_packet = 0.0
	heartbeat = 0.0
	in_game = false
	hosting = false
	talk_enabled = false
	local_id = 0
	epoch = 0
	job_number = 0
	first_level = 0
	loading = false
	loading_slots.clear()
	yard_epoch = -1
	wipe_lock = false
	pin = ""
	locked = false
	status = reason
	lobby_visible = not reason.is_empty()
	leaving = false
	ended.emit(reason)
	changed.emit()

func _exit_tree() -> void:
	_close_transport()
