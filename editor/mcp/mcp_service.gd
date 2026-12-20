@tool
class_name McpService
extends Node

## Claude's way into the editor (SPEC.md section 8, "Claude in the editor"; owner, 2026-12: "add the capability").
##
## Claude Desktop starts a small bridge (tools/mcp_bridge.py) and speaks MCP to it. The bridge answers what it can
## itself (the tool list, from editor/mcp/tools.json) and passes each tool call here, over a connection on this
## computer only (127.0.0.1), as one line of JSON: {"id", "tool", "arguments"}. The answer goes back as one line:
## {"id", "content", "isError"}, an MCP tool result. McpTools does the work; this only listens, reads and answers, one
## call at a time, in the order they came. Nothing is secured beyond listening on this computer alone (owner, 2026-12:
## "I'm not really concerned about security for it right now, so let the connections be simple").
##
## A picture (the look tool) takes a frame or two to draw: calls that come meanwhile wait their turn.

## The port to listen on, instead of the one in tools.json.
const PORT_ENV := "CHARACTER_MAKER_PORT"
## A picture is this many pixels square.
const PICTURE_PX := 640
const NEWLINE := 10

var editor: CharacterEditor = null
var tools: McpTools = null
## The port asked for: -1 the usual one (usual_port), 0 any free one.
var wanted_port := -1
## The port it listens on (0: it is not listening), and why not.
var port := 0
var why_not := ""
var _server: TCPServer = null
var _peers: Array = []            ## each {"peer": StreamPeerTCP, "buffer": PackedByteArray}
var _queue: Array = []            ## each [peer entry, line], waiting
var _drawing := false             ## a picture is being drawn: the queue waits for it


static func make(p_editor: CharacterEditor, p_port: int = -1) -> McpService:
	var s := McpService.new()
	s.name = "McpService"
	s.editor = p_editor
	s.wanted_port = p_port
	return s


## The port the editor and the bridge meet on: CHARACTER_MAKER_PORT if it is set, otherwise tools.json's.
static func usual_port() -> int:
	var env := OS.get_environment(PORT_ENV)
	if env.is_valid_int():
		return int(env)
	return int(McpTools.spec().get("port", 47391))


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	tools = McpTools.make(editor)
	listen()


func listen() -> void:
	stop()
	_server = TCPServer.new()
	var p := usual_port() if wanted_port < 0 else wanted_port
	var err := _server.listen(p, "127.0.0.1")
	if err != OK:
		_server = null
		why_not = "port %d is taken (is another Character Maker open?)" % p
		push_warning("Claude cannot reach this editor: %s" % why_not)
		if editor != null:
			editor.set_status_hint("Claude cannot reach this editor: %s" % why_not)
		return
	port = _server.get_local_port()
	why_not = ""


func stop() -> void:
	for entry in _peers:
		(entry["peer"] as StreamPeerTCP).disconnect_from_host()
	_peers.clear()
	_queue.clear()
	if _server != null:
		_server.stop()
	_server = null
	port = 0


func _exit_tree() -> void:
	stop()


func _process(_delta: float) -> void:
	poll()


## Take connections, read what came, and answer: once a frame, or as often as a test calls it.
func poll() -> void:
	if _server == null:
		return
	while _server.is_connection_available():
		_peers.append({"peer": _server.take_connection(), "buffer": PackedByteArray()})
		if editor != null:
			editor.set_status_hint("Claude is connected")
	for entry in _peers.duplicate():
		var peer: StreamPeerTCP = entry["peer"]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.erase(entry)
			continue
		var n := peer.get_available_bytes()
		if n <= 0:
			continue
		var got := peer.get_partial_data(n)
		if int(got[0]) != OK:
			continue
		var buffer: PackedByteArray = entry["buffer"]
		buffer.append_array(got[1] as PackedByteArray)
		var at := buffer.find(NEWLINE)
		while at >= 0:
			_queue.append([entry, buffer.slice(0, at).get_string_from_utf8()])
			buffer = buffer.slice(at + 1)
			at = buffer.find(NEWLINE)
		entry["buffer"] = buffer
	_work()


func _work() -> void:
	while not _queue.is_empty() and not _drawing:
		var next: Array = _queue.pop_front()
		var peer: StreamPeerTCP = (next[0] as Dictionary)["peer"]
		var json := JSON.new()                           # (not JSON.parse_string: a bad line is answered, not logged as an error)
		var request: Variant = json.data if json.parse(String(next[1])) == OK else null
		if not (request is Dictionary):
			_send(peer, null, McpTools.answer("Not a request: one line of JSON, {\"id\", \"tool\", \"arguments\"}.", true))
			continue
		var id: Variant = (request as Dictionary).get("id", null)
		var result := respond(request)
		if result.has("picture"):
			_drawing = true
			_draw(peer, id, result)                      # answers when it is drawn, and lets the queue go on
			return
		_send(peer, id, result)


## The answer to one request ({"tool", "arguments"}), or, for a picture, what to draw ({"picture", "caption"}). Where
## nothing can be drawn (the editor runs without a screen) that is the answer, at once.
func respond(request: Dictionary) -> Dictionary:
	var args: Variant = request.get("arguments", {})
	var result := tools.call_tool(String(request.get("tool", "")), args if args is Dictionary else {})
	if result.has("picture") and not can_draw():
		return McpTools.answer("No picture: the editor is running without a screen, so nothing is drawn. It shows %s"
			% String(result["caption"]), true)
	return result


## Whether pictures can be drawn: not when the editor runs without a screen (the tests).
static func can_draw() -> bool:
	return DisplayServer.get_name() != "headless"


func _draw(peer: StreamPeerTCP, id: Variant, job: Dictionary) -> void:
	var pic: Dictionary = job["picture"]
	var image: Image = null
	if pic.has("portrait"):
		image = await tools.paint_portrait(pic)
	else:
		var ws: Workspace = pic["workspace"]
		image = await ws.view.picture(String(pic["view"]), bool(pic["close_up"]), PICTURE_PX)
	var result: Dictionary
	if image == null and pic.has("refused"):
		result = McpTools.answer(String(pic["refused"]), true)
	elif image == null or image.is_empty():
		result = McpTools.answer("No picture could be drawn. It shows %s" % String(job["caption"]), true)
	else:
		result = {"content": [
			{"type": "image", "data": Marshalls.raw_to_base64(image.save_png_to_buffer()), "mimeType": "image/png"},
			{"type": "text", "text": String(job["caption"])}], "isError": false}
	_send(peer, id, result)
	_drawing = false
	_work()


func _send(peer: StreamPeerTCP, id: Variant, result: Dictionary) -> void:
	var reply := {"id": id, "content": result.get("content", []), "isError": bool(result.get("isError", false))}
	peer.poll()
	if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		peer.put_data((JSON.stringify(reply) + "\n").to_utf8_buffer())
