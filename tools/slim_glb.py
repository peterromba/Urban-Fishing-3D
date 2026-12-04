"""Rewrites a .glb with its textures scaled down to at most MAX px (PNG kept if it has alpha, else JPEG)."""
import json, struct, sys, io
from PIL import Image
MAX = int(sys.argv[3]) if len(sys.argv) > 3 else 512
src, dst = sys.argv[1], sys.argv[2]
data = open(src, 'rb').read()
jl = struct.unpack('<I', data[12:16])[0]
j = json.loads(data[20:20 + jl])
bo = 20 + jl
bl = struct.unpack('<I', data[bo:bo + 4])[0]
bin_ = data[bo + 8:bo + 8 + bl]
views = j['bufferViews']
img_views = {}
for im in j.get('images', []):
    if 'bufferView' in im:
        bv = views[im['bufferView']]
        raw = bin_[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
        img = Image.open(io.BytesIO(raw)); img.load()
        if max(img.size) > MAX:
            s = MAX / max(img.size)
            img = img.resize((max(1, round(img.size[0] * s)), max(1, round(img.size[1] * s))), Image.LANCZOS)
        out = io.BytesIO()
        alpha = img.mode in ('RGBA', 'LA', 'P') and img.convert('RGBA').getextrema()[3][0] < 255
        if alpha:
            img.convert('RGBA').save(out, 'PNG', optimize=True); im['mimeType'] = 'image/png'
        else:
            img.convert('RGB').save(out, 'JPEG', quality=88); im['mimeType'] = 'image/jpeg'
        img_views[im['bufferView']] = out.getvalue()
# rebuild the binary chunk
nb = bytearray()
for i, bv in enumerate(views):
    raw = img_views.get(i)
    if raw is None:
        raw = bin_[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
    while len(nb) % 4: nb.append(0)
    bv['byteOffset'] = len(nb); bv['byteLength'] = len(raw)
    nb += raw
while len(nb) % 4: nb.append(0)
j['buffers'][0]['byteLength'] = len(nb)
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
total = 12 + 8 + len(js) + 8 + len(nb)
with open(dst, 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, total))
    f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack('<II', len(nb), 0x004E4942)); f.write(nb)
