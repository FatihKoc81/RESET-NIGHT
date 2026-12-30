extends MultiplayerPeerExtension
## Private room WebSocket transport. All payload is existing Godot multiplayer
## data; the relay never interprets game state. A public deployment must use TLS.
signal room_ready(code:String)
signal room_status(message:String)
const MAX_PACKET:=65530
const RECONNECT_MS:=25000
var room_code:=""
var _endpoint:=""
var _initial:={}
var _wire:WebSocketPeer
var _uid:=1
var _hosting:=false
var _status:ConnectionStatus=MultiplayerPeer.CONNECTION_DISCONNECTED
var _target:=0
var _channel:=0
var _mode:TransferMode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refuse:=false
var _incoming:Array[Dictionary]=[]
var _last:={}
var _members:Array[int]=[]
var _token:=""
var _sent_hello:=false
var _closed:=false
var _reconnect_until:=0
var _retry_at:=0
var _connect_deadline:=0
var _reliable_pending:Array[PackedByteArray]=[]

func open(endpoint:String,host:bool,code:="")->Error:
	if not _valid_endpoint(endpoint): return ERR_INVALID_PARAMETER
	_endpoint=endpoint
	_hosting=host
	_initial={"type":"create" if host else "join","protocol":1,"code":code}
	_status=MultiplayerPeer.CONNECTION_CONNECTING
	_connect_deadline=Time.get_ticks_msec()+12000
	return _new_wire()

func _valid_endpoint(url:String)->bool:
	if url.begins_with("wss://") and url.ends_with("/reset-night"): return true
	# Loopback plain WS is restricted to explicit developer QA, not product UI.
	return OS.get_environment("RN_TEST")=="1" and (url.begins_with("ws://127.0.0.1:") or url.begins_with("ws://localhost:")) and url.ends_with("/reset-night")

func _new_wire()->Error:
	_wire=WebSocketPeer.new()
	_wire.inbound_buffer_size=1024*1024
	_wire.outbound_buffer_size=1024*1024
	_wire.max_queued_packets=128
	_sent_hello=false
	return _wire.connect_to_url(_endpoint)

func _control(data:Dictionary)->void:
	if _wire!=null and _wire.get_ready_state()==WebSocketPeer.STATE_OPEN:
		_wire.send_text(JSON.stringify(data))

func _terminal(message:String)->void:
	room_status.emit(message)
	_closed=true
	_status=MultiplayerPeer.CONNECTION_DISCONNECTED
	if _wire!=null: _wire.close()
	_reliable_pending.clear()

func _poll()->void:
	if _closed or _wire==null: return
	var now:=Time.get_ticks_msec()
	_wire.poll()
	var state:=_wire.get_ready_state()
	if _token.is_empty() and now>=_connect_deadline:
		_terminal("İnternet sunucusuna bağlanılamadı.")
		return
	if _reconnect_until>0 and now>=_reconnect_until:
		_terminal("Oda bağlantısı yeniden kurulamadı.")
		return
	if state==WebSocketPeer.STATE_OPEN:
		if not _sent_hello:
			_sent_hello=true
			var hello:=_initial if _token.is_empty() else {"type":"resume","protocol":1,"code":room_code,"id":_uid,"token":_token}
			_control(hello)
		while _wire.get_available_packet_count()>0:
			var packet:=_wire.get_packet()
			if _wire.was_string_packet():
				_handle_control(packet.get_string_from_utf8())
			elif packet.size()>=6 and packet.size()<=MAX_PACKET+6:
				var sender:=packet.decode_s32(0)
				if _members.has(sender) and _incoming.size()<128:
					_incoming.append({"id":sender,"channel":packet.decode_u8(4),"mode":packet.decode_u8(5),"data":packet.slice(6)})
		return
	if _token.is_empty():
		if state==WebSocketPeer.STATE_CLOSED or now>=_connect_deadline:
			_terminal("İnternet sunucusuna bağlanılamadı.")
		return
	if _reconnect_until==0:
		_reconnect_until=now+RECONNECT_MS
		_retry_at=now
		room_status.emit("Bağlantı kesildi, oda tekrar bağlanıyor…")
	if now>=_reconnect_until:
		_terminal("Oda bağlantısı yeniden kurulamadı.")
		return
	if state==WebSocketPeer.STATE_CLOSED and now>=_retry_at:
		_retry_at=now+1000
		_new_wire()

func _handle_control(raw:String)->void:
	var obj:Variant=JSON.parse_string(raw)
	if not obj is Dictionary: return
	var data:Dictionary=obj
	match str(data.get("type","")):
		"welcome":
			var next_uid:=int(data.get("id",0))
			var next_code:=str(data.get("code",""))
			var next_token:=str(data.get("token",""))
			if next_uid<1 or next_code.length()!=10 or next_token.length()<24:
				_terminal("Sunucu geçersiz oda kimliği döndürdü.")
				return
			var resumed:=not _token.is_empty()
			if resumed and (next_uid!=_uid or next_token!=_token or next_code!=room_code):
				_terminal("Oda kimliği değişti.")
				return
			_uid=next_uid
			room_code=next_code
			_token=next_token
			_status=MultiplayerPeer.CONNECTION_CONNECTED
			_reconnect_until=0
			var next_members:Array[int]=[]
			for item in data.get("peers",[]):
				var pid:=int(item)
				if pid>0 and pid!=_uid and not next_members.has(pid): next_members.append(pid)
			for pid in _members.duplicate():
				if not next_members.has(pid): _members.erase(pid); peer_disconnected.emit(pid)
			for pid in next_members:
				if not _members.has(pid): _members.append(pid); peer_connected.emit(pid)
			if resumed:
				room_status.emit("Oda bağlantısı yeniden kuruldu.")
				for packet in _reliable_pending: _wire.put_packet(packet)
				_reliable_pending.clear()
			room_ready.emit(room_code)
		"join":
			var pid:=int(data.get("id",0))
			if pid>0 and pid!=_uid and not _members.has(pid):
				_members.append(pid)
				peer_connected.emit(pid)
		"leave":
			var pid:=int(data.get("id",0))
			if _members.has(pid):
				_members.erase(pid)
				peer_disconnected.emit(pid)
		"closed": _terminal("Oda sahibi odayı kapattı.")
		"error": _terminal(str(data.get("message","Oda bağlantısı başarısız.")))

func _get_available_packet_count()->int: return _incoming.size()
func _get_connection_status()->ConnectionStatus: return _status
func _get_max_packet_size()->int: return MAX_PACKET
func _get_packet_channel()->int: return int(_incoming[0].channel if not _incoming.is_empty() else _last.get("channel",0))
func _get_packet_mode()->TransferMode: return int(_incoming[0].mode if not _incoming.is_empty() else _last.get("mode",0)) as TransferMode
func _get_packet_peer()->int: return int(_incoming[0].id if not _incoming.is_empty() else _last.get("id",0))
func _get_packet_script()->PackedByteArray:
	if _incoming.is_empty(): return PackedByteArray()
	_last=_incoming.pop_front()
	return _last.data
func _get_transfer_channel()->int: return _channel
func _get_transfer_mode()->TransferMode: return _mode
func _get_unique_id()->int: return _uid
func _is_server()->bool: return _hosting
func _is_server_relay_supported()->bool: return false
func _set_target_peer(peer:int)->void: _target=peer
func _set_transfer_channel(channel:int)->void: _channel=clampi(channel,0,16)
func _set_transfer_mode(mode:TransferMode)->void: _mode=mode
func _is_refusing_new_connections()->bool: return _refuse
func _set_refuse_new_connections(value:bool)->void:
	_refuse=value
	if _hosting: _control({"type":"lock","locked":value})
func _disconnect_peer(peer:int,_force:bool)->void:
	if _hosting: _control({"type":"kick","id":peer})
func _put_packet_script(data:PackedByteArray)->Error:
	if _status!=MultiplayerPeer.CONNECTION_CONNECTED or data.size()>MAX_PACKET: return ERR_UNAVAILABLE
	var packet:=PackedByteArray()
	packet.resize(6)
	packet.encode_s32(0,_target)
	packet.encode_u8(4,_channel)
	packet.encode_u8(5,int(_mode))
	packet.append_array(data)
	if _wire!=null and _wire.get_ready_state()==WebSocketPeer.STATE_OPEN and _reconnect_until==0:
		return _wire.put_packet(packet)
	if _mode==MultiplayerPeer.TRANSFER_MODE_RELIABLE:
		if _reliable_pending.size()>=64: return ERR_BUSY
		_reliable_pending.append(packet)
	return OK
func _close()->void:
	_control({"type":"leave"})
	_closed=true
	_status=MultiplayerPeer.CONNECTION_DISCONNECTED
	if _wire!=null: _wire.close()
	_token=""
	_incoming.clear()
	_reliable_pending.clear()
