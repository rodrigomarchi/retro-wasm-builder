#!/usr/bin/env python3
"""
Local static server for priv/static/arcade.

Sends Cross-Origin-Opener-Policy and Cross-Origin-Embedder-Policy headers
so browsers grant cross-origin isolation, which the DOOM and Quake builds
need (their Emscripten glue uses SharedArrayBuffer / pthreads), and answers
a single byte range (`Range: bytes=a-b`) with 206, as the static host's
nginx does: v86 reads the DSL PC's CD in ranges.

Usage:
    python3 scripts/serve.py [port]

Default port is 4001. Then open e.g. http://localhost:4001/doom_shareware/.
"""

import http.server
import os
import re
import socketserver
import sys


class CrossOriginIsolatedHandler(http.server.SimpleHTTPRequestHandler):
    def send_head(self):
        match = re.fullmatch(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
        path = self.translate_path(self.path)
        if not match or not os.path.isfile(path):
            return super().send_head()
        size = os.path.getsize(path)
        start = int(match.group(1))
        end = min(int(match.group(2) or size - 1), size - 1)
        if start >= size or start > end:
            self.send_error(416)
            return None
        handle = open(path, "rb")
        handle.seek(start)
        self.send_response(206)
        self.send_header("Content-Type", self.guess_type(path))
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(end - start + 1))
        self.send_header("Accept-Ranges", "bytes")
        self.end_headers()
        self._range_left = end - start + 1
        return handle

    def copyfile(self, source, outputfile):
        left = getattr(self, "_range_left", None)
        if left is None:
            return super().copyfile(source, outputfile)
        self._range_left = None
        while left > 0:
            chunk = source.read(min(65536, left))
            if not chunk:
                break
            outputfile.write(chunk)
            left -= len(chunk)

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

    # A restart right after a stop finds the port in TIME_WAIT.
    socketserver.ThreadingTCPServer.allow_reuse_address = True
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
