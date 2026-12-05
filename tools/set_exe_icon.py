#!/usr/bin/env python3
"""Puts the game's icon into the exported Windows .exe, in place of Godot's.

Godot only changes the .exe's icon through rcedit, a Windows program, so a Linux export keeps the
Godot logo. The template's icon group has six images (16, 32, 48, 64 and 128 px as bitmaps, 256 px
as a PNG); this overwrites each one in place with the same size picture from icon.png. A bitmap of a
given size always takes the same number of bytes, and the 256 px PNG is squeezed until it fits the
template's slot, so nothing in the .exe has to move.

Usage: python3 tools/set_exe_icon.py "export/Urban Fishing 3D.exe" icon.png
"""
import io, struct, sys
import pefile
from PIL import Image

RT_ICON, RT_GROUP_ICON = 3, 14

def dib(img: Image.Image) -> bytes:
    w, h = img.size
    rgba = img.convert("RGBA")
    px = rgba.load()
    rows = []
    for y in range(h - 1, -1, -1):          # bottom-up
        r = bytearray()
        for x in range(w):
            R, G, B, A = px[x, y]
            r += bytes((B, G, R, A))
        rows.append(bytes(r))
    mask_row = ((w + 31) // 32) * 4
    head = struct.pack("<IiiHHIIiiII", 40, w, h * 2, 1, 32, 0, w * h * 4 + h * mask_row, 0, 0, 0, 0)
    return head + b"".join(rows) + b"\0" * (mask_row * h)

def png_fit(img: Image.Image, limit: int) -> bytes:
    for colors in (None, 256, 128, 64):
        b = io.BytesIO()
        im = img if colors is None else img.quantize(colors=colors, method=Image.Quantize.FASTOCTREE)
        im.save(b, "PNG", optimize=True)
        if len(b.getvalue()) <= limit: return b.getvalue()
    raise SystemExit("couldn't fit the 256 px icon in %d bytes" % limit)

def main(exe: str, png: str) -> None:
    src = Image.open(png).convert("RGBA")
    pe = pefile.PE(exe, fast_load=True)
    pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY["IMAGE_DIRECTORY_ENTRY_RESOURCE"]])
    data = bytearray(pe.__data__)
    icons, group = {}, None
    for e in pe.DIRECTORY_ENTRY_RESOURCE.entries:
        if e.id == RT_ICON:
            for d in e.directory.entries:
                icons[d.id] = d.directory.entries[0].data.struct
        elif e.id == RT_GROUP_ICON:
            group = e.directory.entries[0].directory.entries[0].data.struct
    gofs = pe.get_offset_from_rva(group.OffsetToData)
    count = struct.unpack_from("<H", data, gofs + 4)[0]
    for i in range(count):
        ent = gofs + 6 + 14 * i
        w = data[ent] or 256
        nid = struct.unpack_from("<H", data, ent + 12)[0]
        st = icons[nid]
        off = pe.get_offset_from_rva(st.OffsetToData)
        img = src.resize((w, w), Image.LANCZOS)
        if w >= 256:
            new = png_fit(img, st.Size)
        else:
            new = dib(img)
            if len(new) != st.Size: raise SystemExit("bitmap size mismatch at %d px" % w)
        data[off:off + len(new)] = new
        data[off + len(new):off + st.Size] = b"\0" * (st.Size - len(new))
        struct.pack_into("<I", data, st.get_file_offset() + 4, len(new))   # the resource's size
        struct.pack_into("<I", data, ent + 8, len(new))                    # and the group's note of it
        print("%d px: %d bytes" % (w, len(new)))
    pe.close()
    with open(exe, "wb") as f: f.write(data)

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
