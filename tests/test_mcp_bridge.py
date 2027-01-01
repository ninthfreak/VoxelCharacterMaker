#!/usr/bin/env python3
"""Checks for tools/mcp_bridge.py, the bridge Claude Desktop starts (SPEC.md section 8, "Claude in the editor").

The bridge runs as Claude Desktop runs it, a program speaking MCP on stdin and stdout, with a stand-in for the editor
on a port of its own: what the bridge answers itself, what it passes on, and what it says with the editor closed.
The editor's own side is checked in Godot (tests/test_mcp.gd). Python 3.8 or newer, nothing to install.

Usage:  python3 tests/test_mcp_bridge.py
"""

import json
import os
import socket
import subprocess
import sys
import tempfile
import threading

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRIDGE = os.path.join(ROOT, "tools", "mcp_bridge.py")
SPEC = json.load(open(os.path.join(ROOT, "editor", "mcp", "tools.json"), encoding="utf-8"))

passed = 0
failed = 0


def check(what, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
    else:
        failed += 1
        print("FAIL: %s%s" % (what, (" -- " + detail) if detail else ""))


class FakeEditor:
    """Stands in for the editor: answers each call with its tool's name and arguments, the way the editor answers."""

    def __init__(self):
        self.server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.server.bind(("127.0.0.1", 0))
        self.server.listen(4)
        self.port = self.server.getsockname()[1]
        self.calls = []
        self.connections = 0
        threading.Thread(target=self._serve, daemon=True).start()

    def _serve(self):
        while True:
            try:
                conn, _ = self.server.accept()
            except OSError:
                return
            self.connections += 1
            threading.Thread(target=self._talk, args=(conn,), daemon=True).start()

    def _talk(self, conn):
        with conn, conn.makefile("rb") as reader:
            for raw in reader:
                call = json.loads(raw.decode("utf-8"))
                self.calls.append(call)
                if call["tool"] == "undo" and call["arguments"].get("hang_up"):
                    return                                  # as the editor does when it is closed mid-call
                # A stray line with another id first: the bridge waits for the answer to its own call.
                conn.sendall((json.dumps({"id": -1, "content": [], "isError": False}) + "\n").encode())
                reply = {"id": call["id"], "isError": call["tool"] == "delete",
                         "content": [{"type": "text", "text": "%s %s" % (call["tool"], json.dumps(call["arguments"],
                                                                                                    sort_keys=True))}]}
                conn.sendall((json.dumps(reply) + "\n").encode())

    def close(self):
        self.server.close()


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
    s.close()
    return port


class Bridge:
    def __init__(self, port):
        env = dict(os.environ, CHARACTER_MAKER_PORT=str(port))
        self.proc = subprocess.Popen([sys.executable, BRIDGE], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.PIPE, env=env)

    def send(self, message):
        self.proc.stdin.write((json.dumps(message) + "\n").encode("utf-8"))
        self.proc.stdin.flush()

    def ask(self, message):
        self.send(message)
        line = self.proc.stdout.readline()
        return json.loads(line.decode("utf-8")) if line else None

    def finish(self):
        self.proc.stdin.close()
        out = self.proc.stdout.read()
        err = self.proc.stderr.read().decode("utf-8", "replace")
        code = self.proc.wait(timeout=10)
        return out, err, code


def text_of(result):
    return " ".join(c.get("text", "") for c in result.get("content", []))


def check_setup():
    """--setup, on made-up configs in a folder of their own, never the person's."""
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, APPDATA=home, XDG_CONFIG_HOME=home)
        folder = os.path.join(home, "Library", "Application Support", "Claude") if sys.platform == "darwin" \
            else os.path.join(home, "Claude")
        path = os.path.join(folder, "claude_desktop_config.json")

        def setup():
            return subprocess.run([sys.executable, BRIDGE, "--setup"], env=env, capture_output=True, text=True, timeout=30)

        def read(p=path):
            with open(p, encoding="utf-8") as f:
                return f.read()

        def write(text):
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)

        ours = {"command": sys.executable, "args": [BRIDGE]}
        done = setup()
        check("setup with no config yet makes one, and wonders whether Claude Desktop is there", done.returncode == 0
              and json.loads(read()) == {"mcpServers": {"character-maker": ours}} and "Is Claude Desktop installed" in done.stdout,
              done.stdout + done.stderr)
        had = {"theme": "dark Ó", "mcpServers": {"voxel-map": {"command": "python3", "args": ["/game/map_mcp.py"]},
                                                 "character-maker": {"command": "old", "args": [], "env": {"CHARACTER_MAKER_PORT": "47400"}}}}
        write("\ufeff" + json.dumps(had))
        done = setup()
        now = json.loads(read())
        check("setup keeps the game's entry, the other settings and a port set by hand", done.returncode == 0
              and now["theme"] == had["theme"] and now["mcpServers"]["voxel-map"] == had["mcpServers"]["voxel-map"]
              and now["mcpServers"]["character-maker"] == dict(ours, env={"CHARACTER_MAKER_PORT": "47400"}), str(now))
        backup = path + ".before-character-maker"
        check("and keeps the file as it was beside it", json.loads(read(backup).lstrip("\ufeff")) == had)
        done = setup()
        check("a second time changes nothing, the kept file neither", "Nothing was changed" in done.stdout
              and json.loads(read()) == now and json.loads(read(backup).lstrip("\ufeff")) == had, done.stdout)
        for bad in ["{ not json", "[1, 2]", '{"mcpServers": []}']:
            write(bad)
            done = setup()
            check("a config that is not in order is left alone: %s" % bad, done.returncode != 0 and read() == bad
                  and "Nothing was changed" in done.stderr, done.stdout + done.stderr)


def main():
    editor = FakeEditor()
    bridge = Bridge(editor.port)

    # -- the handshake and the list, answered by the bridge itself --
    r = bridge.ask({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
        "protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "test", "version": "0"}}})
    check("initialize is answered", r is not None and r.get("id") == 1 and "result" in r, str(r))
    res = (r or {}).get("result", {})
    check("the version asked for is the version answered", res.get("protocolVersion") == "2025-06-18", str(res))
    check("it offers tools", "tools" in res.get("capabilities", {}), str(res.get("capabilities")))
    check("it names itself", res.get("serverInfo", {}).get("name") == "character-maker", str(res.get("serverInfo")))
    check("it gives the instructions", len(res.get("instructions", "")) > 100)
    check("nothing has reached the editor yet", editor.connections == 0)

    bridge.send({"jsonrpc": "2.0", "method": "notifications/initialized"})   # no answer to a notification
    r = bridge.ask({"jsonrpc": "2.0", "id": 2, "method": "ping"})
    check("ping is answered (and the notification was not)", r == {"jsonrpc": "2.0", "id": 2, "result": {}}, str(r))

    r = bridge.ask({"jsonrpc": "2.0", "id": "list", "method": "tools/list"})
    tools = (r or {}).get("result", {}).get("tools", [])
    check("tools/list gives every tool in tools.json", [t["name"] for t in tools] == [t["name"] for t in SPEC["tools"]],
          str([t.get("name") for t in tools]))
    check("every tool has a description and an object schema",
          all(t.get("description") and t.get("inputSchema", {}).get("type") == "object" for t in tools))

    # -- the newest version: no handshake, each request says its version --
    def new(mid, method, version="2026-07-28", **params):
        params["_meta"] = {"io.modelcontextprotocol/protocolVersion": version}
        return bridge.ask({"jsonrpc": "2.0", "id": mid, "method": method, "params": params})

    res = new(20, "server/discover").get("result", {})
    check("the newest version is offered, with the name and the instructions", res.get("supportedVersions") == ["2026-07-28"]
          and res.get("_meta", {}).get("io.modelcontextprotocol/serverInfo", {}).get("name") == "character-maker"
          and "tools" in res.get("capabilities", {}) and len(res.get("instructions", "")) > 100, str(res)[:300])
    res = new(21, "tools/list").get("result", {})
    check("it gets the same list, marked as it wants", res.get("tools") == SPEC["tools"] and res.get("resultType") == "complete"
          and res.get("ttlMs") == 0 and res.get("cacheScope") == "private")
    res = new(22, "tools/call", name="list_game").get("result", {})
    check("and its calls reach the editor", res.get("resultType") == "complete" and text_of(res) == "list_game {}", str(res))
    r = new(23, "tools/list", version="2031-01-01")
    check("a version nobody knows is refused, saying which will do", r.get("error", {}).get("code") == -32022
          and r["error"]["data"]["supported"] == ["2026-07-28"], str(r))
    r = bridge.ask({"jsonrpc": "2.0", "id": 24, "method": "initialize", "params": {"protocolVersion": "2031-01-01"}})
    check("a handshake in an unknown version is answered with the newest that has one",
          r["result"]["protocolVersion"] == "2025-11-25", str(r)[:200])

    # -- a tool call goes to the editor and its answer comes back --
    args = {"id": "farmer", "values": {"beard": 3, "name": "Óli"}}
    r = bridge.ask({"jsonrpc": "2.0", "id": 3, "method": "tools/call",
                    "params": {"name": "set_character", "arguments": args}})
    res = (r or {}).get("result", {})
    check("a call is passed to the editor", editor.calls and editor.calls[-1]["tool"] == "set_character"
          and editor.calls[-1]["arguments"] == args, str(editor.calls[-1:]))
    check("the editor's answer comes back (past a line for another call)",
          r.get("id") == 3 and text_of(res) == "set_character " + json.dumps(args, sort_keys=True)
          and res.get("isError") is False, str(r))
    r = bridge.ask({"jsonrpc": "2.0", "id": 4, "method": "tools/call", "params": {"name": "delete",
                                                                                  "arguments": {"what": "item"}}})
    check("an error from the editor stays an error", r["result"].get("isError") is True, str(r))
    r = bridge.ask({"jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "list_game"}})
    check("a call with no arguments sends empty ones", editor.calls[-1] == {"id": editor.calls[-1]["id"],
          "tool": "list_game", "arguments": {}} and not r["result"]["isError"], str(editor.calls[-1:]))
    check("one connection serves every call", editor.connections == 1, str(editor.connections))

    # -- the editor closed mid-call, then open again: the bridge connects again --
    r = bridge.ask({"jsonrpc": "2.0", "id": 6, "method": "tools/call", "params": {"name": "undo",
                                                                                  "arguments": {"hang_up": True}}})
    check("a call the editor hangs up on still gets an answer", r is not None and r.get("id") == 6, str(r))
    r = bridge.ask({"jsonrpc": "2.0", "id": 7, "method": "tools/call", "params": {"name": "save", "arguments": {}}})
    check("after that the bridge connects again", r["result"].get("isError") is False and editor.connections >= 2,
          str(r) + " connections %d" % editor.connections)

    # -- what is not for the editor --
    r = bridge.ask({"jsonrpc": "2.0", "id": 8, "method": "tools/call", "params": {"name": "launch_rocket"}})
    check("an unknown tool is refused by the bridge", r.get("error", {}).get("code") == -32602, str(r))
    calls_before = len(editor.calls)
    r = bridge.ask({"jsonrpc": "2.0", "id": 9, "method": "resources/list"})
    check("an unknown method is refused", r.get("error", {}).get("code") == -32601, str(r))
    check("neither reached the editor", len(editor.calls) == calls_before)
    bridge.proc.stdin.write(b"this is not json\n")
    bridge.proc.stdin.flush()
    r = json.loads(bridge.proc.stdout.readline())
    check("a line that is not JSON is a parse error", r.get("error", {}).get("code") == -32700, str(r))
    r = bridge.ask({"jsonrpc": "2.0", "id": 10, "method": "ping"})
    check("and the bridge carries on", r.get("result") == {}, str(r))

    out, err, code = bridge.finish()
    check("it ends when Claude closes it", code == 0, "exit %s: %s" % (code, err))
    check("nothing is left unanswered or stray on stdout", out == b"", repr(out[:200]))
    check("it logs to stderr only", "ready" in err, err)
    editor.close()

    # -- the editor not open at all --
    bridge = Bridge(free_port())
    r = bridge.ask({"jsonrpc": "2.0", "id": 1, "method": "tools/list"})
    check("with the editor closed the list still comes", len(r["result"]["tools"]) == len(SPEC["tools"]))
    r = bridge.ask({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "list_game"}})
    res = r.get("result", {})
    check("with the editor closed a call says so", res.get("isError") is True and "not open" in text_of(res), str(r))
    bridge.finish()

    check_setup()

    print("%d passed, %d failed" % (passed, failed))
    if failed == 0:
        print("every bridge check passed")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
