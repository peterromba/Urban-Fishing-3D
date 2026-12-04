"""Rewrites a fish or junk .glb for the 3D game: textures scaled down to at most MAX px (skins get
SKIN px), and for fish, normal maps that give the skin overlapping scales and the fins raised rays.
The 2D repo's Blender fish only have colour textures, so the relief is made here:

    python3 tools/detail_glb.py in.glb out.glb [MAX] [SKIN]

Then gltfpack (-si 0.3 -noq -kn -km -ke) simplifies the meshes; Godot 4.4 can't read quantized meshes.
"""
import io, json, struct, sys
import numpy as np
from PIL import Image, ImageFilter

MAX = int(sys.argv[3]) if len(sys.argv) > 3 else 512
SKIN = int(sys.argv[4]) if len(sys.argv) > 4 else 1024
src, dst = sys.argv[1], sys.argv[2]
name = src.replace('\\', '/').split('/')[-1][:-4]
is_fish = '/fish/' in src.replace('\\', '/')
# smooth-skinned (or not-a-fish) catches: no scales, just the fin rays
NO_SCALES = {'catfish', 'two_headed_catfish', 'eel', 'baby_gator', 'burmese_python', 'blue_crab', 'glow_shrimp',
             'stingray', 'shark', 'sewer_rat', 'walking', 'key_to_the_city', 'mr_chairman', 'mayors_pet'}


def normals_from_height(h, strength):
    """A tangent-space normal map (as an RGB image) from a height field that wraps at its edges."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), 'RGB')


def scale_height(w, h, cols=44, rows=16):
    """Overlapping scales laid head (u = 1) to tail, each lifting toward its free back edge."""
    u = (np.arange(w) + 0.5) / w * cols
    v = (np.arange(h) + 0.5) / h * rows
    U, V = np.meshgrid(u, v)
    best_c = np.full(U.shape, -1e9)
    hgt = np.zeros(U.shape)
    R = 0.78
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1, 2):
            j = np.floor(V) + dj
            off = np.where(np.mod(j, 2) == 1, 0.5, 0.0)
            i = np.floor(U - off) + di
            cu, cv = i + off + 0.5, j + 0.5
            d = np.hypot(U - cu, (V - cv) * 1.15)
            cover = (d < R) & (cu > best_c)       # the scale nearest the head lies on top
            lift = np.clip((cu + R - U) / (2 * R), 0, 1)
            dome = np.sqrt(np.clip(1 - (d / R) ** 2, 0, 1))
            val = 0.55 * lift + 0.45 * dome
            hgt = np.where(cover, val, hgt)
            best_c = np.where(cover, cu, best_c)
    return hgt


data = open(src, 'rb').read()
jl = struct.unpack('<I', data[12:16])[0]
j = json.loads(data[20:20 + jl])
bo = 20 + jl
bl = struct.unpack('<I', data[bo:bo + 4])[0]
bin_ = data[bo + 8:bo + 8 + bl]
views = j['bufferViews']
images = j.get('images', [])
textures = j.get('textures', [])
mats = j.get('materials', [])


def tex_image_index(mat):
    t = mat.get('pbrMetallicRoughness', {}).get('baseColorTexture')
    return None if t is None else textures[t['index']]['source']


skin_imgs = {tex_image_index(m) for m in mats if m.get('name') == 'Skin'} - {None}
fin_imgs = {tex_image_index(m) for m in mats if m.get('name') == 'Fin'} - {None}
new_views = {}
decoded = {}
for idx, im in enumerate(images):
    if 'bufferView' not in im: continue
    bv = views[im['bufferView']]
    raw = bin_[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
    img = Image.open(io.BytesIO(raw)); img.load()
    lim = SKIN if idx in skin_imgs else MAX
    if max(img.size) > lim:
        s = lim / max(img.size)
        img = img.resize((max(1, round(img.size[0] * s)), max(1, round(img.size[1] * s))), Image.LANCZOS)
    decoded[idx] = img
    out = io.BytesIO()
    alpha = img.mode in ('RGBA', 'LA', 'P') and img.convert('RGBA').getextrema()[3][0] < 255
    if alpha:
        img.convert('RGBA').save(out, 'PNG', optimize=True); im['mimeType'] = 'image/png'
    else:
        img.convert('RGB').save(out, 'JPEG', quality=88); im['mimeType'] = 'image/jpeg'
    new_views[im['bufferView']] = out.getvalue()

extra = []   # (bytes) for new normal-map images, appended as new buffer views


def add_normal_image(img):
    out = io.BytesIO(); img.save(out, 'JPEG', quality=90)
    views.append({'buffer': 0, 'byteLength': 0})
    extra.append((len(views) - 1, out.getvalue()))
    images.append({'bufferView': len(views) - 1, 'mimeType': 'image/jpeg', 'name': 'normal_%d' % len(images)})
    textures.append({'sampler': textures[0].get('sampler', 0) if textures else 0, 'source': len(images) - 1})
    return len(textures) - 1


if is_fish:
    made = {}
    for m in mats:
        src_img = tex_image_index(m)
        if src_img is None or src_img not in decoded: continue
        kind = m.get('name')
        if kind == 'Skin' and name not in NO_SCALES:
            if ('skin', src_img) not in made:
                w, h = decoded[src_img].size
                w, h = max(256, w // 2), max(128, h // 2)
                hf = scale_height(w, h)
                made[('skin', src_img)] = add_normal_image(normals_from_height(hf, 2.2))
            m['normalTexture'] = {'index': made[('skin', src_img)], 'scale': 1.0}
        elif kind == 'Fin':
            if ('fin', src_img) not in made:
                g = decoded[src_img].convert('L').filter(ImageFilter.GaussianBlur(1.2))
                hf = np.asarray(g, dtype=np.float32) / 255.0
                made[('fin', src_img)] = add_normal_image(normals_from_height(hf, 6.0))
            m['normalTexture'] = {'index': made[('fin', src_img)], 'scale': 0.8}
        if kind in ('Skin', 'Fin'):
            # wet: a touch glossier than the Blender export
            pbr = m.setdefault('pbrMetallicRoughness', {})
            pbr['roughnessFactor'] = min(pbr.get('roughnessFactor', 0.5), 0.42 if kind == 'Skin' else 0.5)

# rebuild the binary chunk
nb = bytearray()
extra_d = dict(extra)
for i, bv in enumerate(views):
    raw = new_views.get(i)
    if raw is None: raw = extra_d.get(i)
    if raw is None:
        raw = bin_[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
    while len(nb) % 4: nb.append(0)
    bv['byteOffset'] = len(nb); bv['byteLength'] = len(raw)
    nb += raw
while len(nb) % 4: nb.append(0)
j['buffers'][0]['byteLength'] = len(nb)
if textures: j['textures'] = textures
if images: j['images'] = images
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
total = 12 + 8 + len(js) + 8 + len(nb)
with open(dst, 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, total))
    f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack('<II', len(nb), 0x004E4942)); f.write(nb)
