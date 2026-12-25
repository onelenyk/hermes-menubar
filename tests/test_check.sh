#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

./build.sh >/dev/null

BIN="dist/HermesMenuBar.app/Contents/MacOS/HermesMenuBar"
PORT="${HERMES_MENUBAR_TEST_PORT:-18089}"
OUT_FILE="$(mktemp)"
trap 'rm -f "$OUT_FILE"; [ -n "${SERVER_PID:-}" ] && kill "$SERVER_PID" 2>/dev/null || true' EXIT

python3 - "$PORT" <<'PY' &
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

port = int(sys.argv[1])


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            payload = {"status": "ok", "platform": "hermes-agent", "version": "test"}
        elif self.path == "/api/health":
            payload = {"ok": True, "version": "test"}
        else:
            self.send_response(404)
            self.end_headers()
            return
        body = json.dumps(payload).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", port), Handler).serve_forever()
PY
SERVER_PID=$!

i=0
until curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; do
    i=$((i + 1))
    if [ "$i" -gt 50 ]; then
        echo "mock server did not start" >&2
        exit 1
    fi
    sleep 0.1
done

BASE="http://127.0.0.1:$PORT"
LABEL="test.hermes.menubar.nonexistent"

# Healthy gateway/webapp, missing launchd job -> gateway exit 0, overall degraded.
HERMES_MENUBAR_API_URL="$BASE" HERMES_MENUBAR_WEBAPP_URL="$BASE" HERMES_MENUBAR_LAUNCHD_LABEL="$LABEL" \
    "$BIN" --check >"$OUT_FILE"
grep -q '^gateway: ok' "$OUT_FILE"
grep -q 'version=test' "$OUT_FILE"
grep -q '^webapp: ok' "$OUT_FILE"
grep -q '^launchd: not running' "$OUT_FILE"
grep -q '^overall: degraded$' "$OUT_FILE"

# JSON mode is machine-readable.
HERMES_MENUBAR_API_URL="$BASE" HERMES_MENUBAR_WEBAPP_URL="$BASE" HERMES_MENUBAR_LAUNCHD_LABEL="$LABEL" \
    "$BIN" --json >"$OUT_FILE"
python3 - "$OUT_FILE" <<'PY'
import json
import sys

with open(sys.argv[1]) as handle:
    data = json.load(handle)
assert data["gateway"]["ok"] is True, data
assert data["gateway"]["version"] == "test", data
assert data["webapp"]["ok"] is True, data
assert data["launchd"]["label"] == "test.hermes.menubar.nonexistent", data
assert data["launchd"]["running"] is False, data
assert data["overall"] == "degraded", data
PY

# Unreachable endpoints -> gateway exit non-zero, both probes down.
if HERMES_MENUBAR_API_URL="http://127.0.0.1:9" HERMES_MENUBAR_WEBAPP_URL="http://127.0.0.1:9" \
    HERMES_MENUBAR_LAUNCHD_LABEL="$LABEL" "$BIN" --check >"$OUT_FILE"; then
    echo "expected non-zero exit for unreachable gateway" >&2
    exit 1
fi
grep -q '^gateway: down' "$OUT_FILE"
grep -q '^webapp: down' "$OUT_FILE"

echo "tests passed"
