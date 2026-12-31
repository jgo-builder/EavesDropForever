#!/usr/bin/env python3
"""Keep preview PNGs small enough for the repo and the report."""
import os
import sys
import struct
import zlib

LIMIT = 300 * 1024


def read_png(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit("not a png: " + path)
    return data


def recompress(path):
    data = read_png(path)
    # Re-pack IDAT with a stronger zlib level. Keeps pixels and the corner tag.
    chunks = []
    i = 8
    idat = b""
    while i < len(data):
        n = struct.unpack(">I", data[i : i + 4])[0]
        kind = data[i + 4 : i + 8]
        body = data[i + 8 : i + 8 + n]
        if kind == b"IDAT":
            idat += body
        else:
            chunks.append((kind, body))
        i += 12 + n
    raw = zlib.decompress(idat)
    packed = zlib.compress(raw, 9)
    out = bytearray(b"\x89PNG\r\n\x1a\n")
    wrote_idat = False
    for kind, body in chunks:
        if kind == b"IEND" and not wrote_idat:
            out += struct.pack(">I", len(packed)) + b"IDAT" + packed
            out += struct.pack(">I", zlib.crc32(b"IDAT" + packed) & 0xFFFFFFFF)
            wrote_idat = True
        out += struct.pack(">I", len(body)) + kind + body
        out += struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)
    with open(path, "wb") as f:
        f.write(out)
    return os.path.getsize(path)


def main():
    folder = sys.argv[1]
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".png"):
            continue
        path = os.path.join(folder, name)
        size = recompress(path)
        print(f"{name} {size} bytes")
        if size > LIMIT:
            print(f"warning: {name} is over {LIMIT} bytes", file=sys.stderr)
            raise SystemExit(f"{name} is over {LIMIT} bytes")


if __name__ == "__main__":
    main()
