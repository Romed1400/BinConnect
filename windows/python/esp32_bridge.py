import argparse
import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


class Esp32Bridge:
    def __init__(self, esp32_address: str) -> None:
        address = esp32_address.strip()
        if not address.startswith(("http://", "https://")):
            address = f"http://{address}"
        self.base_url = address.rstrip("/")

    def get_status(self) -> tuple[int, dict]:
        request = Request(f"{self.base_url}/status", method="GET")
        return self._send(request)

    def set_lid(self, action: str) -> tuple[int, dict]:
        if action not in ("open", "close"):
            return 400, {"error": "Action invalide"}
        request = Request(f"{self.base_url}/lid/{action}", method="POST")
        return self._send(request)

    @staticmethod
    def _send(request: Request) -> tuple[int, dict]:
        try:
            with urlopen(request, timeout=5) as response:
                body = response.read()
                status = response.status
        except HTTPError as error:
            body = error.read()
            status = error.code
        except URLError as error:
            return 502, {"error": f"ESP32 inaccessible: {error.reason}"}
        except TimeoutError:
            return 504, {"error": "ESP32 ne répond pas"}

        if not body:
            return status, {"ok": 200 <= status < 300}

        try:
            return status, json.loads(body.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            return status, {"ok": 200 <= status < 300, "message": body.decode("utf-8", "replace")}


class BridgeHandler(BaseHTTPRequestHandler):
    bridge: Esp32Bridge

    def log_message(self, format_string: str, *args: object) -> None:
        sys.stdout.write(
            "%s - - [%s] %s\n"
            % (self.address_string(), self.log_date_time_string(), format_string % args)
        )

    def _cors_headers(self) -> None:
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")

    def do_OPTIONS(self) -> None:
        self.send_response(204)
        self._cors_headers()
        self.end_headers()

    def do_GET(self) -> None:
        if self.path == "/status":
            status, payload = self.bridge.get_status()
        else:
            status, payload = 404, {"error": "Route inconnue"}
        self._send_json(status, payload)

    def do_POST(self) -> None:
        if self.path in ("/lid/open", "/lid/close"):
            action = self.path.rsplit("/", maxsplit=1)[-1]
            status, payload = self.bridge.set_lid(action)
        else:
            status, payload = 404, {"error": "Route inconnue"}
        self._send_json(status, payload)

    def _send_json(self, status: int, payload: dict) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self._cors_headers()
        self.end_headers()
        self.wfile.write(body)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Pont Python local entre BinConnect et la poubelle ESP32."
    )
    parser.add_argument("--esp32", required=True, help="Adresse IP ou URL de l'ESP32")
    parser.add_argument("--port", type=int, default=8088)
    args = parser.parse_args()

    BridgeHandler.bridge = Esp32Bridge(args.esp32)
    server = ThreadingHTTPServer(("127.0.0.1", args.port), BridgeHandler)
    print(f"BinConnect Python bridge: http://127.0.0.1:{args.port}")
    print(f"ESP32 cible: {BridgeHandler.bridge.base_url}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nArrêt du pont Python.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
