## A host answers a small, explicit LAN query. Room codes never enter adverts.
extends RefCounted

# Use the same revision for LAN discovery and the room handshake. An
# incompatible build should never appear as a room you can select.
const PROTOCOL := "THENGA-6-1"
const QUERY := PROTOCOL+"-FIND"
const REPLY := PROTOCOL+"-HERE"
var socket: PacketPeerUDP
var results: Array[Dictionary] = []
var next_query := 0.0
var remaining := 0.0
var loopback := false

func stop() -> void:
	if socket: socket.close()
	socket = null
	remaining = 0
	results.clear()

func advertise(port: int) -> bool:
	stop()
	socket = PacketPeerUDP.new()
	var error := socket.bind(port+1,"127.0.0.1" if loopback else "0.0.0.0")
	if error!=OK:
		stop()
		return false
	return true

func search() -> bool:
	stop()
	socket = PacketPeerUDP.new()
	if socket.bind(0,"127.0.0.1" if loopback else "0.0.0.0")!=OK:
		stop()
		return false
	socket.set_broadcast_enabled(not loopback)
	remaining = 3.25
	next_query = 0
	return true

func poll(dt: float, room) -> void:
	if not socket: return
	if not room.hosting:
		remaining -= dt
		next_query -= dt
		if remaining<=0:
			socket.close()
			socket = null
			remaining = 0
			return
		if next_query<=0:
			next_query = 0.83
			for ip in ["127.0.0.1"] if loopback else ["127.0.0.1","255.255.255.255"]:
				socket.set_dest_address(ip,room.port+1)
				socket.put_packet(QUERY.to_ascii_buffer())
	for packet in mini(16,socket.get_available_packet_count()):
		var data := socket.get_packet()
		if data.size()>128: continue
		var ip := socket.get_packet_ip()
		var text := data.get_string_from_utf8()
		if room.hosting:
			if text!=QUERY or room.locked: continue
			socket.set_dest_address(ip,socket.get_packet_port())
			var listing := "%s|%s|%d|%s"%[REPLY,room.nickname,room.players.size(),"Job" if room.in_game else "Lobby"]
			socket.put_packet(listing.to_utf8_buffer())
		elif text.begins_with(REPLY+"|"):
			var fields := text.split("|")
			if fields.size()!=4: continue
			var record := {"ip":ip,"name":room.clean_name(fields[1]),"count":clampi(fields[2].to_int(),1,4),"stage":"Job" if fields[3]=="Job" else "Lobby"}
			var updated := false
			for i in results.size():
				if results[i].ip==ip:
					results[i] = record
					updated = true
			if not updated and results.size()<12: results.append(record)
