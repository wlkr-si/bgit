#!/bin/bash
. "$(dirname "$0")/../untrusted/lib.sh"
S=$T/s; fresh "$S"
cd "$T"
openssl req -x509 -newkey rsa:2048 -nodes -keyout k.pem -out c.pem -days 2 -subj /CN=localhost -addext subjectAltName=DNS:localhost,IP:127.0.0.1 2>/dev/null
cat > web.py <<'EOF'
import http.server, json, os, ssl, subprocess, sys, threading
repo, base = sys.argv[1], int(sys.argv[2])
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    def log_message(self, *a): pass
    def go(self):
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n)
        with open("log", "a") as f:
            f.write(json.dumps([self.server.name, self.command, self.path, self.headers.get("Authorization")]) + "\n")
        def to(code, where):
            self.send_response(code); self.send_header("Location", where); self.end_headers()
        p = self.path
        if p.startswith("/renamed/"): return to(301, "/s/" + p[9:])
        if p.startswith("/postonly/") and self.command == "POST": return to(307, "http://127.0.0.1:%d/s/%s" % (base + 2, p[10:]))
        if p.startswith("/elsewhere/"): return to(302, "/nowhere")
        if p == "/nowhere": p = "/s/info/refs?service=git-upload-pack"
        path = "/s/.git/" + p.split("/", 2)[2]
        env = dict(os.environ, GIT_PROJECT_ROOT=os.path.dirname(repo), GIT_HTTP_EXPORT_ALL="1", REQUEST_METHOD=self.command, PATH_INFO=path.split("?")[0], QUERY_STRING=(path + "?").split("?")[1], CONTENT_TYPE=self.headers.get("Content-Type", ""), CONTENT_LENGTH=str(len(body)))
        env.pop("GIT_PROTOCOL", None)
        out = subprocess.run(["git", "http-backend"], input=body, env=env, capture_output=True).stdout
        h, _, b = out.partition(b"\r\n\r\n")
        self.send_response(200)
        for l in h.decode().split("\r\n"):
            k, _, v = l.partition(": ")
            if k and k != "Status": self.send_header(k, v)
        self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    do_GET = do_POST = go
def serve(port, name, tls):
    s = http.server.ThreadingHTTPServer(("127.0.0.1", port), H); s.name = name
    if tls:
        c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain("c.pem", "k.pem"); s.socket = c.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, daemon=True).start()
serve(base, "https", True); serve(base + 1, "http", False); serve(base + 2, "other", False)
open("up", "w").close()
threading.Event().wait()
EOF
port=$((21000 + $$ % 9000))
python3 -I web.py "$S" $port 2>/dev/null & web=$!
trap 'kill $web 2>/dev/null; rm -rf "$T"' EXIT
while [ ! -e up ]; do sleep 0.1; done
export GIT_SSL_CAINFO=$T/c.pem CURL_CA_BUNDLE=$T/c.pem GIT_TERMINAL_PROMPT=0 GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.version GIT_CONFIG_VALUE_0=0
https=https://me:hush@localhost:$port
http=http://127.0.0.1:$((port + 1))
for url in $https/renamed $https/postonly $https/elsewhere $http/s $http/renamed $http/postonly; do
    for c in git "$BGIT"; do
        n=$(basename "$c"); : > log; rc=0; rm -rf got
        limited 30 "$c" clone -q "$url" got > out 2>&1 || rc=$?
        echo "${url#*//} $n: exit $rc $( [ -d got ] && echo folder || echo 'no folder' ): $(head -1 out | cut -c1-100)"
        sed 's/^/        /' log | cut -c1-110
        [ "$url" != $http/s ] || [ "$(cat got/a.txt 2>/dev/null)" = hello ] || fail "$n: the ordinary clone (exit $rc)"
        if [ $n != git ]; then
            grep -q '"other", "POST"' log && fail "$n sent its POST on to another server"
            [ $rc != 0 ] && [ -d got ] && fail "$n refused and left a folder"
        fi
    done
done
done_
