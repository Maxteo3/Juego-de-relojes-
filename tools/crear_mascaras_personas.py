"""Hornea assets/models/persona_*_zonas.png a partir de los modelos: R abrigo, G pantalón,
B pelo, A piel. Lo que no es ninguna (zapatos, gorra, camiseta, ojos) queda en 0.
Uso (desde la carpeta game): python ../tools/crear_mascaras_personas.py   (necesita Pillow)"""
import array, json, struct
from PIL import Image, ImageFilter
N = 1024


def load(n):
    d = open(f'assets/models/persona_{n}.glb', 'rb').read()
    size = struct.unpack('<I', d[12:16])[0]
    j = json.loads(d[20:20 + size])
    base = 20 + size + 8
    pr = j['meshes'][0]['primitives'][0]
    out = []
    for a, c in ((pr['attributes']['POSITION'], 3), (pr['attributes']['TEXCOORD_0'], 2), (pr['indices'], 1)):
        ac = j['accessors'][a]
        bv = j['bufferViews'][ac['bufferView']]
        o = base + bv.get('byteOffset', 0) + ac.get('byteOffset', 0)
        ar = array.array('I' if c == 1 else 'f')
        ar.frombytes(d[o:o + ac['count'] * c * 4])
        out.append(ar)
    return out


def raster(n):
    """Posición del cuerpo (en alturas: y de 0 a 1) de cada punto de la textura."""
    p, t, ix = load(n)
    y0, y1 = min(p[1::3]), max(p[1::3])
    h = y1 - y0
    pos = [None] * (N * N)
    for k in range(0, len(ix), 3):
        tri = ix[k:k + 3]
        (ax, ay), (bx, by), (cx, cy) = [(t[2 * q] * N - .5, t[2 * q + 1] * N - .5) for q in tri]
        area = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(area) < 1e-9:
            continue
        v3 = [(p[3 * q] / h, (p[3 * q + 1] - y0) / h, p[3 * q + 2] / h) for q in tri]
        for y in range(max(0, int(min(ay, by, cy))), min(N - 1, int(max(ay, by, cy)) + 1) + 1):
            for x in range(max(0, int(min(ax, bx, cx))), min(N - 1, int(max(ax, bx, cx)) + 1) + 1):
                u = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / area
                v = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / area
                w = 1 - u - v
                e = -.32 if pos[y * N + x] is None else 0
                if u >= e and v >= e and w >= e:
                    pos[y * N + x] = tuple(u * v3[0][i] + v * v3[1][i] + w * v3[2][i] for i in range(3))
    return pos


def ss(a, b, x):
    t = max(0., min(1., (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def is_skin(r, g, b):
    return r > 85 and r > g >= b - 6 and r - b > 28 and (r - b) / r < .66


NONE = (0, 0, 0, 0)
TOP, PANTS, HAIR, SKIN = (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)


def skin_or(k, c):
    """k = cuánto es pelo; los blancos de los ojos no son piel."""
    r, g, b = c
    s = (1 - k) * ss(.06, .16, (max(c) - min(c)) / max(max(c), 1))
    return (0, 0, k, s)


def cliente(q, c):
    x, y, z = q
    r, g, b = c
    lum = .3 * r + .59 * g + .11 * b
    blue = b > r * 1.45 and b > g * 1.2
    if y > .82 and not blue:
        if y < .862 and lum < 40:
            return TOP
        if z > .02 and y < .935 and abs(x - .014) < .045:  # cara: ojos, boca y nariz no son pelo
            return NONE if lum < 70 else SKIN if y < .91 or y > .93 else skin_or(0, c)
        if y < .885:
            return SKIN
        return skin_or(1 - ss(95, 135, lum), c)
    if y > .55:
        return TOP
    if y > .40 and abs(x) > .07 and is_skin(r, g, b):
        return SKIN
    if y > .435:
        return TOP if blue or (lum < 34 and y > .47) else PANTS
    if y > .07:
        return PANTS
    return PANTS if y > .035 and abs(r - b) < 22 and lum > 55 else NONE


def vendedor(q, c):
    x, y, z = q
    r, g, b = c
    lum = .3 * r + .59 * g + .11 * b
    sat = (max(c) - min(c)) / max(max(c), 1)
    skin = is_skin(r, g, b) and lum > 88
    if y > .945 or (y > .925 and (sat < .17 or z > .062)):
        return NONE  # gorra
    if y > .83 and abs(x - .006) < .062 and z > -.055 and (skin or y > .885 or (z > .035 and y > .842)):
        if y > .905 and z > .035:
            return NONE if lum < 60 else SKIN
        k = 1 - ss(100, 132, lum)
        if y > .897 and z > .03:
            k = 0
        if y < .842:
            k = 0
        return skin_or(k, c)
    if y > .385 and y < .47 and abs(x) > .09 and skin and r - b > 50 and r > 125:
        return SKIN
    if y > .27:
        brown = r > b * 1.22 and r - b > 7
        inner = abs(x) < .05 and z > .0
        if brown:
            return TOP
        if inner and y > .518:
            return NONE  # camiseta
        if y < .52 and (inner or y < .36) and b >= r * .9:
            return PANTS
        return TOP
    return PANTS if y > .062 and not (r > b * 1.5 and r > 45) else NONE


def lin(v):
    v /= 255
    return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4


for name, rule in (('cliente', cliente), ('vendedor', vendedor)):
    pos = raster(name)
    im = Image.open(f'assets/models/persona_{name}_albedo.webp').convert('RGB').resize((N, N), Image.BOX)
    raw = im.tobytes()
    px = [tuple(raw[i:i + 3]) for i in range(0, len(raw), 3)]
    out = [rule(q, c) if q else None for q, c in zip(pos, px)]
    sums = [[0, 0, 0, 0] for _ in range(4)]
    for o, c in zip(out, px):
        if o:
            for z in range(4):
                if o[z] > .9:
                    for i in range(3):
                        sums[z][i] += lin(c[i])
                    sums[z][3] += 1
    for z, t in zip(('abrigo', 'pantalon', 'pelo', 'piel'), sums):
        print(name, z, int(t[3]), [round(t[i] / max(t[3], 1), 4) for i in range(3)])
    # Rellena unos puntos alrededor de cada isla para que no asomen bordes.
    for _ in range(6):
        add = []
        for i, o in enumerate(out):
            if o is None:
                for j in (i - 1, i + 1, i - N, i + N):
                    if 0 <= j < N * N and out[j] is not None:
                        add.append((i, out[j]))
                        break
        for i, o in add:
            out[i] = o
    img = [Image.frombytes('L', (N, N), bytes(int(255 * (o[z] if o else 0)) for o in out)) for z in range(4)]
    # La mediana quita motas sueltas; el desenfoque suaviza los bordes.
    img = [m.filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.GaussianBlur(.6)) for m in img]
    Image.merge('RGBA', img).save(f'assets/models/persona_{name}_zonas.png')
