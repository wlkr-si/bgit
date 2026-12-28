#!/bin/bash
. "$(dirname "$0")/lib.sh"
S=$T/s; fresh "$S"; git -C "$S" update-server-info
cd "$T"
openssl req -x509 -newkey rsa:2048 -nodes -keyout k.pem -out c.pem -days 2 -subj /CN=localhost -addext subjectAltName=DNS:localhost,IP:127.0.0.1 2>/dev/null
cat > web.py <<'EOF'
import http.server, json, os, ssl, subprocess, sys, threading
repo, base = sys.argv[1], int(sys.argv[2])
log = open("log", "a")
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    def log_message(self, *a): pass
    def note(self, body=b""):
        log.write(json.dumps([self.server.name, self.command, self.path, self.headers.get("Authorization"), body[:60].decode("latin-1")]) + "\n"); log.flush()
    def git(self, path, body):
        env = dict(os.environ, GIT_PROJECT_ROOT=os.path.dirname(repo), GIT_HTTP_EXPORT_ALL="1", REQUEST_METHOD=self.command, PATH_INFO=path.split("?")[0], QUERY_STRING=(path + "?").split("?")[1], CONTENT_TYPE=self.headers.get("Content-Type", ""), CONTENT_LENGTH=str(len(body)))
        env.pop("GIT_PROTOCOL", None)
        out = subprocess.run(["git", "http-backend"], input=body, env=env, capture_output=True).stdout
        h, _, b = out.partition(b"\r\n\r\n")
        self.send_response(200)
        for l in h.decode().split("\r\n"):
            k, _, v = l.partition(": ")
            if k and k != "Status": self.send_header(k, v)
        self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def go(self):
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n)
        self.note(body)
        if self.path.startswith("/moved/") or (self.path.startswith("/post/") and self.command == "POST"):
            self.send_response(307); self.send_header("Location", "http://127.0.0.1:%d/s/%s" % (base + 1, self.path.split("/", 2)[2])); self.end_headers(); return
        self.git("/s/.git/" + self.path.split("/", 2)[2], body)
    do_GET = do_POST = go
def serve(port, name, tls):
    s = http.server.ThreadingHTTPServer(("127.0.0.1", port), H); s.name = name
    if tls:
        c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain("c.pem", "k.pem"); s.socket = c.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, daemon=True).start()
serve(base, "https", True); serve(base + 1, "other", False)
open("up", "w").close()
threading.Event().wait()
EOF
port=$((20000 + $$ % 9000))
python3 -I web.py "$S" $port 2>/dev/null & web=$!
trap 'kill $web 2>/dev/null; rm -rf "$T"' EXIT
while [ ! -e up ]; do sleep 0.1; done
export GIT_SSL_CAINFO=$T/c.pem CURL_CA_BUNDLE=$T/c.pem GIT_TERMINAL_PROMPT=0 GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.version GIT_CONFIG_VALUE_0=0
for path in plain moved post; do
    for c in git "$BGIT"; do
        n=$(basename "$c"); : > log; rc=0
        limited 30 "$c" clone -q "https://me:hush@localhost:$port/$path" "$n-$path" > out 2>&1 || rc=$?
        echo "$path $n: exit $rc $(head -1 out | cut -c1-120)"; sed 's/^/        /' log
        [ $path != plain ] || [ "$(cat "$n-plain/a.txt" 2>/dev/null)" = hello ] || fail "$n: the ordinary clone (exit $rc)"
        if [ $path = post ] && grep -q '"other", "POST"' log; then fail "$n sent its request on to another server when the POST was redirected"; fi
        if grep '"other"' log | grep -q Basic; then fail "$n gave the password to another server"; fi
        [ $path = plain ] && [ $rc = 0 ] && { mine "$T/$n-$path"; (cd "$n-$path" && limited 30 "$c" fetch -q > /dev/null 2>&1 || true); grep -q hush "$n-$path/.git/FETCH_HEAD" && fail "$n wrote the password into FETCH_HEAD: $(cat "$n-$path/.git/FETCH_HEAD")" || ok "$n FETCH_HEAD: $(cat "$n-$path/.git/FETCH_HEAD")"; grep -rq hush "$n-$path/.git/logs" && fail "$n wrote the password into the reflog" || true; }
    done
done
done_
