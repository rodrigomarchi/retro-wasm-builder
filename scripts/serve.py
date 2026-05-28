#!/usr/bin/env python3
"""
Local static server for priv/static/arcade.

Sends Cross-Origin-Opener-Policy and Cross-Origin-Embedder-Policy headers
so browsers grant cross-origin isolation, which the DOOM and Quake builds
need (their Emscripten glue uses SharedArrayBuffer / pthreads).

Usage:
    python3 scripts/serve.py [port]

Default port is 4001. Then open e.g. http://localhost:4001/doom_shareware/.
"""

import http.server
import os
import socketserver
import sys


class CrossOriginIsolatedHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        super().end_headers()


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 4001
    root = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "priv",
        "static",
        "arcade",
    )

    if not os.path.isdir(root):
        print(f"error: {root} does not exist — run `mix arcade.build` first.")
        sys.exit(1)

    os.chdir(root)

    with socketserver.ThreadingTCPServer(("", port), CrossOriginIsolatedHandler) as httpd:
        print(f"Serving {root}")
        print(f"  → http://localhost:{port}/")
        print("  (Ctrl-C to stop)")
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nbye")


if __name__ == "__main__":
    main()
