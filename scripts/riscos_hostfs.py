#!/usr/bin/env python3
"""Unpack a RISC OS zip (RISC OS Open's HardDisc4) into a HostFS folder.

RISC OS keeps a file's type in the zip's Acorn extra field (0x4341, "ARC0":
load address 0xFFFtttxx = filetype ttt); RPCEmu's HostFS keeps it in the
name, as ",ttt". A file without a type keeps its name. Folders are made even
when empty, and their list is printed as JSON on stdout: Emscripten's file
packager drops empty folders, so the page makes them again before RPCEmu
starts (RISC OS's !Boot looks for some, such as RO530Hook.Res).

A path given with --exclude (relative to PREFIX: a file, or a folder and
everything in it) is left out.

Usage: riscos_hostfs.py ZIP DEST PREFIX [--exclude PATH]...   (PREFIX: the zip's top folder, e.g. HardDisc4/)
"""

import json
import os
import struct
import sys
import zipfile


def filetype(extra: bytes):
    i = 0
    while i + 4 <= len(extra):
        tag, size = struct.unpack("<HH", extra[i:i + 4])
        data = extra[i + 4:i + 4 + size]
        if tag == 0x4341 and data[:4] == b"ARC0" and len(data) >= 8:
            load = struct.unpack("<I", data[4:8])[0]
            if load & 0xFFF00000 == 0xFFF00000:
                return (load >> 8) & 0xFFF
        i += 4 + size
    return None


def main() -> None:
    src, dest, prefix = sys.argv[1:4]
    rest = sys.argv[4:]
    excluded = [rest[i + 1] for i in range(0, len(rest), 2) if rest[i] == "--exclude"]
    archive = zipfile.ZipFile(src)
    names = [info.filename for info in archive.infolist()]
    empty = []
    for info in archive.infolist():
        if not info.filename.startswith(prefix) or info.filename == prefix:
            continue
        rel = info.filename[len(prefix):].rstrip("/")
        if any(rel == path or rel.startswith(path + "/") for path in excluded):
            continue
        path = os.path.join(dest, rel)
        if info.is_dir():
            os.makedirs(path, exist_ok=True)
            if not any(n != info.filename and n.startswith(info.filename) for n in names):
                empty.append(rel)
            continue
        kind = filetype(info.extra)
        if kind is not None:
            path += ",%03x" % kind
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as out:
            out.write(archive.read(info))
    json.dump(sorted(empty), sys.stdout)


if __name__ == "__main__":
    main()
