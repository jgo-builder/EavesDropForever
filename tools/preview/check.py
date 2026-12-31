#!/usr/bin/env python3
"""Check that every preview PNG contains the full corner note inside the image."""
import json
import os
import struct
import sys
import zlib

NOTE = "Preview render, not an in-game screenshot"


def png_size(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit("not a png: " + path)
    w, h = struct.unpack(">II", data[16:24])
    return w, h, data


def decode_rgba(data):
    i = 8
    width = height = None
    idat = b""
    color = 6
    while i < len(data):
        n = struct.unpack(">I", data[i : i + 4])[0]
        kind = data[i + 4 : i + 8]
        body = data[i + 8 : i + 8 + n]
        if kind == b"IHDR":
            width, height, bit, color = struct.unpack(">IIBB", body[:10])
            if bit != 8:
                raise SystemExit("unsupported png bit depth")
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
        i += 12 + n
    raw = zlib.decompress(idat)
    bpp = {2: 3, 6: 4, 0: 1}.get(color)
    if not bpp:
        raise SystemExit("unsupported png color type")
    stride = width * bpp
    rows = []
    prev = bytearray(stride)
    p = 0
    for _ in range(height):
        filt = raw[p]
        p += 1
        row = bytearray(raw[p : p + stride])
        p += stride
        if filt == 1:
            for x in range(stride):
                left = row[x - bpp] if x >= bpp else 0
                row[x] = (row[x] + left) & 255
        elif filt == 2:
            for x in range(stride):
                row[x] = (row[x] + prev[x]) & 255
        elif filt == 3:
            for x in range(stride):
                left = row[x - bpp] if x >= bpp else 0
                row[x] = (row[x] + ((left + prev[x]) // 2)) & 255
        elif filt == 4:
            for x in range(stride):
                a = row[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                pval = a + b - c
                pa, pb, pc = abs(pval - a), abs(pval - b), abs(pval - c)
                pr = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                row[x] = (row[x] + pr) & 255
        elif filt != 0:
            raise SystemExit("unsupported png filter")
        rows.append(row)
        prev = row
    return width, height, bpp, rows


def region_has_note(rows, bpp, box):
    x0, y0, x1, y1 = box
    ink = 0
    total = 0
    for y in range(y0, y1):
        row = rows[y]
        for x in range(x0, x1):
            i = x * bpp
            r, g, b = row[i], row[i + 1], row[i + 2]
            total += 1
            # The tag uses a dark plate and light text.
            if r + g + b < 220 or r + g + b > 520:
                ink += 1
    return total > 0 and ink > total * 0.15


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../docs/screenshots")
    meta_path = os.path.join(folder, "preview-notes.json")
    meta = json.loads(open(meta_path, encoding="utf-8").read())
    failed = 0
    for item in meta.get("notes") or []:
        path = os.path.join(folder, item["file"])
        w, h, data = png_size(path)
        note = item["note"]
        x, y, nw, nh = note["x"], note["y"], note["w"], note["h"]
        inside = x >= 0 and y >= 0 and x + nw <= w and y + nh <= h
        _, _, bpp, rows = decode_rgba(data)
        painted = inside and region_has_note(
            rows, bpp, (int(x), int(y), int(min(w, x + nw)), int(min(h, y + nh)))
        )
        ok = inside and painted and note.get("text") == NOTE
        status = "PASS" if ok else "FAIL"
        print(f"{status}  {item['file']}  image {w}x{h}  note {x:.0f},{y:.0f} {nw:.0f}x{nh:.0f}")
        if not ok:
            failed += 1
    if failed:
        raise SystemExit(f"{failed} preview corner-note checks failed")
    print(f"{len(meta.get('notes') or [])} preview corner notes inside their PNGs")


if __name__ == "__main__":
    main()
