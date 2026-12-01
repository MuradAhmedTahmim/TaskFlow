"""Serves the built Flutter web app (frontend/build/web) on http://127.0.0.1:8080.

Unlike `python -m http.server`, it tells the browser not to cache files, so a
new `flutter build web` shows up on a normal reload instead of an old copy.
"""

import functools
import http.server
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent / "frontend" / "build" / "web"
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8080


class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-cache, must-revalidate")
        super().end_headers()


class Server(http.server.ThreadingHTTPServer):
    # Fail loudly if the port is taken instead of silently sharing it.
    allow_reuse_address = False


def main():
    if not (ROOT / "index.html").exists():
        sys.exit(f"{ROOT} has no index.html. Run `flutter build web` in the frontend folder first.")
    handler = functools.partial(NoCacheHandler, directory=str(ROOT))
    try:
        server = Server(("127.0.0.1", PORT), handler)
    except OSError:
        sys.exit(f"Port {PORT} is already in use. Close the other TaskFlow frontend window first.")
    print(f"TaskFlow frontend: http://localhost:{PORT}  (Ctrl+C to stop)")
    server.serve_forever()


if __name__ == "__main__":
    main()
