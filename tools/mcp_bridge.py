#!/usr/bin/env python3
"""Claude Desktop's way into the Character Maker editor (SPEC.md section 8, "Claude in the editor").

Claude Desktop starts this and speaks MCP to it over stdin and stdout, a message of JSON a line. It answers what it
can on its own -- the handshake, and the list of tools, from editor/mcp/tools.json (the one list; the editor reads it
too) -- and passes each tool call to the editor, which listens on this computer only (127.0.0.1), on the port in
tools.json or CHARACTER_MAKER_PORT. With the editor closed, a tool call says so, and Claude can tell the person.

Python 3.8 or newer, and nothing to install. In Claude Desktop's settings (Developer, Edit Config), add:

    {"mcpServers": {"character-maker": {"command": "python3",
                                        "args": ["/full/path/to/VoxelCharacterMaker/tools/mcp_bridge.py"]}}}

and restart Claude Desktop. Claude Code: claude mcp add character-maker -- python3 /full/path/to/tools/mcp_bridge.py
"""

import json
import os
import socket
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.join(HERE, "..", "editor", "mcp", "tools.json")
# How long a tool call may take in the editor (a picture is a frame or two; a big save, a moment).
TIMEOUT = 120.0
CLOSED = ("The Character Maker editor is not open (nothing is listening on port {port}). "
          "Start the editor, or ask the person to, then try again.")


def log(text):
    """Claude Desktop keeps what a server writes to stderr in its logs (mcp-server-character-maker.log)."""
    sys.stderr.write("character-maker bridge: %s\n" % text)
    sys.stderr.flush()


def load_spec():
    with open(TOOLS, encoding="utf-8") as f:
        return json.load(f)


def port_of(spec):
    env = os.environ.get("CHARACTER_MAKER_PORT", "")
    return int(env) if env.strip().isdigit() else int(spec.get("port", 47391))


class Editor:
    """The connection to the editor: made when a tool is first called, made again if the editor was restarted."""

    def __init__(self, port):
        self.port = port
        self.sock = None
        self.reader = None
        self.next_id = 0

    def close(self):
        for thing in (self.reader, self.sock):
            try:
                if thing is not None:
                    thing.close()
            except OSError:
                pass
        self.sock = None
        self.reader = None

    def _connect(self):
        self.close()
        self.sock = socket.create_connection(("127.0.0.1", self.port), timeout=5.0)
        self.sock.settimeout(TIMEOUT)
        self.reader = self.sock.makefile("rb")

    def call(self, name, arguments):
        """The editor's answer to one tool call: an MCP tool result."""
        for attempt in (1, 2):                      # once more on a fresh connection: the editor may have restarted
            try:
                if self.sock is None:
                    self._connect()
                self.next_id += 1
                wanted = self.next_id
                line = json.dumps({"id": wanted, "tool": name, "arguments": arguments}, ensure_ascii=False) + "\n"
                self.sock.sendall(line.encode("utf-8"))
                while True:
                    raw = self.reader.readline()
                    if not raw:
                        raise ConnectionError("the editor closed the connection")
                    reply = json.loads(raw.decode("utf-8"))
                    if reply.get("id") == wanted:
                        return {"content": reply.get("content", []), "isError": bool(reply.get("isError", False))}
            except ConnectionRefusedError:
                self.close()
                return error_result(CLOSED.format(port=self.port))
            except socket.timeout:
                self.close()
                return error_result("The editor did not answer within %d seconds." % TIMEOUT)
            except (OSError, ConnectionError, ValueError) as e:
                self.close()
                log("connection: %s (attempt %d)" % (e, attempt))
        return error_result(CLOSED.format(port=self.port))


def error_result(text):
    return {"content": [{"type": "text", "text": text}], "isError": True}


def handle(message, spec, editor):
    """The answer to one message (None for a notification, which has none)."""
    method = message.get("method")
    if "id" not in message or method is None:
        return None                                  # notifications/initialized, cancelled, ...; or a stray reply
    mid = message["id"]
    params = message.get("params") or {}
    if method == "initialize":
        # Only tools, with text and pictures in their results: unchanged in every version of MCP so far, so the
        # version the client asks for is answered as it is.
        server = dict(spec.get("server", {}))
        return {"jsonrpc": "2.0", "id": mid, "result": {
            "protocolVersion": params.get("protocolVersion", "2025-06-18"),
            "capabilities": {"tools": {"listChanged": False}},
            "serverInfo": server,
            "instructions": spec.get("instructions", ""),
        }}
    if method == "ping":
        return {"jsonrpc": "2.0", "id": mid, "result": {}}
    if method == "tools/list":
        return {"jsonrpc": "2.0", "id": mid, "result": {"tools": spec.get("tools", [])}}
    if method == "tools/call":
        name = params.get("name", "")
        arguments = params.get("arguments") or {}
        known = [t.get("name") for t in spec.get("tools", [])]
        if name not in known:
            return {"jsonrpc": "2.0", "id": mid, "error": {"code": -32602, "message": "Unknown tool: %s" % name}}
        return {"jsonrpc": "2.0", "id": mid, "result": editor.call(name, arguments)}
    return {"jsonrpc": "2.0", "id": mid, "error": {"code": -32601, "message": "Method not found: %s" % method}}


def main():
    spec = load_spec()
    editor = Editor(port_of(spec))
    log("ready; the editor is expected on 127.0.0.1:%d" % editor.port)
    out = sys.stdout.buffer
    for raw in sys.stdin.buffer:
        raw = raw.strip()
        if not raw:
            continue
        try:
            message = json.loads(raw.decode("utf-8"))
        except ValueError:
            reply = {"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": "Parse error"}}
        else:
            if isinstance(message, list):            # a batch (older versions of MCP)
                reply = [r for r in (handle(m, spec, editor) for m in message if isinstance(m, dict)) if r is not None]
                reply = reply or None
            elif isinstance(message, dict):
                reply = handle(message, spec, editor)
            else:
                reply = {"jsonrpc": "2.0", "id": None, "error": {"code": -32600, "message": "Invalid request"}}
        if reply is not None:
            out.write((json.dumps(reply, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8"))
            out.flush()
    editor.close()


if __name__ == "__main__":
    main()
