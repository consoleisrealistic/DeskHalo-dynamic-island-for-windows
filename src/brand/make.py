import os, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1] if len(sys.argv) > 1 else 'out'
os.makedirs(out, exist_ok=True)
C1, C2, C3 = np.array([108, 99, 255]), np.array([236, 72, 190]), np.array([34, 211, 238])


def squircle(n, s, pad=0.0):
    y, x = np.mgrid[0:s, 0:s].astype(np.float32)
    c = (s - 1) / 2
    r = s / 2 * (1 - pad)
    d = np.abs((x - c) / r) ** 5 + np.abs((y - c) / r) ** 5
    a = np.clip((1 - d) * s / 6, 0, 1)
    return a


def ramp(w, h, ang=0.0):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    t = (x / w * np.cos(ang) + y / h * np.sin(ang))
    t = (t - t.min()) / (t.max() - t.min())
    a = np.where(t < .5, t * 2, 0)[..., None]
    b = np.where(t >= .5, (t - .5) * 2, 0)[..., None]
    col = np.where(t[..., None] < .5, C1 * (1 - a) + C2 * a, C2 * (1 - b) + C3 * b)
    return col


def pillmask(s, x0, y0, x1, y1):
    m = Image.new('L', (s, s), 0)
    ImageDraw.Draw(m).rounded_rectangle((x0, y0, x1, y1), radius=(y1 - y0) / 2, fill=255)
    return np.asarray(m).astype(np.float32) / 255


def icon(size, small=False, tile=True, light=False):
    S = 1024
    img = np.zeros((S, S, 4), np.float32)
    if tile:
        sq = squircle(1, S, 0.02)
        y = np.linspace(0, 1, S)[:, None]
        top, bot = (np.array([30, 30, 40]), np.array([6, 6, 10])) if not light else (np.array([250, 250, 252]), np.array([226, 228, 236]))
        bg = top * (1 - y[..., None]) + bot * y[..., None]
        bg = np.broadcast_to(bg, (S, S, 3)).copy()
        yy, xx = np.mgrid[0:S, 0:S]
        if not light:
            g = np.exp(-(((xx - 512) / 420) ** 2 + ((yy - 470) / 260) ** 2))[..., None]
            bg += g * np.array([60, 44, 120]) * .55
        img[..., :3] = bg
        img[..., 3] = sq
        inner = squircle(1, S, 0.035)
        edge = np.clip(sq - inner, 0, 1)
        hl = np.clip(1 - yy / S * 1.6, 0, 1)
        img[..., :3] += (edge * hl * (80 if not light else -20))[..., None]
    w = 640 if not small else 760
    h = 196 if not small else 270
    x0, y0 = (S - w) / 2, (S - h) / 2 - (40 if not small else 0)
    ring = 22 if not small else 54
    outer = pillmask(S, x0, y0, x0 + w, y0 + h)
    inn = pillmask(S, x0 + ring, y0 + ring, x0 + w - ring, y0 + h - ring)
    col = ramp(S, S, 0.25)
    if not tile:
        img[..., :3] = col
    if not small:
        glow = Image.fromarray((outer * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(70))
        gl = np.asarray(glow).astype(np.float32) / 255
        gl = np.clip(gl * 1.25 - outer, 0, 1) * .9
        a = gl[..., None]
        img[..., :3] = img[..., :3] * (1 - a) + col * a
        img[..., 3] = np.maximum(img[..., 3], gl * (0 if tile else 1))
    rim = np.clip(outer - inn, 0, 1)[..., None]
    img[..., :3] = img[..., :3] * (1 - rim) + col * rim
    body = inn[..., None]
    fill = np.array([4, 4, 7]) if not light else np.array([12, 12, 18])
    img[..., :3] = img[..., :3] * (1 - body) + fill * body
    img[..., 3] = np.maximum(img[..., 3], outer)
    dot_r = 30 if not small else 62
    cx, cy = x0 + w - h / 2, y0 + h / 2
    yy, xx = np.mgrid[0:S, 0:S]
    dd = np.clip(dot_r - np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) + .5, 0, 1)[..., None]
    img[..., :3] = img[..., :3] * (1 - dd) + C3 * dd
    if not small:
        bx0, bx1, by = x0 + h * .45, x0 + w - h * 1.0, y0 + h / 2
        bar = pillmask(S, bx0, by - 9, bx1, by + 9)[..., None] * .9
        img[..., :3] = img[..., :3] * (1 - bar) + np.array([235, 235, 245]) * bar
    a = np.clip(img[..., 3], 0, 1)
    rgb = np.clip(img[..., :3], 0, 255)
    im = Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), 'RGBA')
    return im.resize((size, size), Image.LANCZOS)


master = icon(1024)
master.save(f'{out}/icon-1024.png')
icon(1024, tile=False).save(f'{out}/mark-1024.png')
icon(1024, light=True).save(f'{out}/icon-light-1024.png')
sizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
imgs = {}
for s in sizes:
    imgs[s] = icon(s, small=s <= 32) if s <= 32 else master.resize((s, s), Image.LANCZOS)
    if s in (16, 32, 48, 64, 128, 256):
        imgs[s].save(f'{out}/icon-{s}.png')
master.resize((512, 512), Image.LANCZOS).save(f'{out}/icon-512.png')
imgs[256].save(f'{out}/island.ico', sizes=[(s, s) for s in sizes], append_images=[imgs[s] for s in sizes if s != 256])
un = master.copy()
d = ImageDraw.Draw(un)
d.ellipse((640, 640, 1000, 1000), fill=(220, 50, 70, 255), outline=(10, 10, 14, 255), width=28)
d.rounded_rectangle((720, 800, 920, 840), radius=20, fill=(255, 255, 255, 255))
u = {s: un.resize((s, s), Image.LANCZOS) for s in sizes}
u[256].save(f'{out}/uninstall.ico', sizes=[(s, s) for s in sizes], append_images=[u[s] for s in sizes if s != 256])
imgs[32].save(f'{out}/favicon-32.png')
master.resize((180, 180), Image.LANCZOS).save(f'{out}/apple-touch-icon.png')
imgs[48].save(f'{out}/favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)], append_images=[imgs[16], imgs[32]])


def canvas(w, h, scale_icon, bg=(10, 10, 16)):
    c = Image.new('RGBA', (w, h), (*bg, 255))
    yy, xx = np.mgrid[0:h, 0:w]
    g = np.exp(-(((xx - w / 2) / (w * .6)) ** 2 + ((yy - h * .5) / (h * .7)) ** 2))
    arr = np.asarray(c).astype(np.float32)
    arr[..., :3] += g[..., None] * np.array([70, 50, 140]) * .6
    c = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    m = icon(1024, tile=False).resize((scale_icon, scale_icon), Image.LANCZOS)
    c.alpha_composite(m, ((w - scale_icon) // 2, (h - scale_icon) // 2))
    return c


os.makedirs(f'{out}/msix', exist_ok=True)
mark = icon(1024, tile=False)
for name, (w, h), sc in [('Square44x44Logo', (44, 44), 1.0), ('Square71x71Logo', (71, 71), .9), ('Square150x150Logo', (150, 150), .75), ('Square310x310Logo', (310, 310), .7),
                         ('StoreLogo', (50, 50), 1.0), ('Wide310x150Logo', (310, 150), .9)]:
    for k in (100, 200, 400):
        W, H = w * k // 100, h * k // 100
        c = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        side = int(min(W, H) * sc)
        src = icon(side, small=side <= 40)
        c.alpha_composite(src, ((W - side) // 2, (H - side) // 2))
        c.save(f'{out}/msix/{name}.scale-{k}.png')
for t in (16, 24, 32, 48, 256):
    icon(t, small=t <= 32).save(f'{out}/msix/Square44x44Logo.targetsize-{t}.png')
    icon(t, small=t <= 32).save(f'{out}/msix/Square44x44Logo.targetsize-{t}_altform-unplated.png')
for k in (100, 200):
    canvas(620 * k // 100, 300 * k // 100, 220 * k // 100).save(f'{out}/msix/SplashScreen.scale-{k}.png')
os.makedirs(f'{out}/setup', exist_ok=True)
for k, (w, h) in {100: (164, 314), 125: (192, 386), 150: (246, 459), 175: (273, 556), 200: (328, 628), 250: (410, 797)}.items():
    c = canvas(w, h, int(w * .78))
    c.convert('RGB').save(f'{out}/setup/wizard-{k}.bmp')
for k, s in {100: 55, 125: 64, 150: 83, 175: 92, 200: 110, 250: 138}.items():
    c = Image.new('RGB', (s, int(s * 58 / 55)), (255, 255, 255))
    i = master.resize((int(s * .9), int(s * .9)), Image.LANCZOS)
    c.paste(i, ((c.width - i.width) // 2, (c.height - i.height) // 2), i)
    c.save(f'{out}/setup/small-{k}.bmp')
print('ok')


def svg():
    import math
    pts = []
    c, r = 511.5, 512 * 0.98
    for i in range(240):
        t = 2 * math.pi * i / 240
        ct, st = math.cos(t), math.sin(t)
        x = c + r * math.copysign(abs(ct) ** 0.4, ct)
        y = c + r * math.copysign(abs(st) ** 0.4, st)
        pts.append(f'{x:.1f},{y:.1f}')
    sq = 'M' + ' L'.join(pts) + 'Z'

    def pill(x0, y0, w, h):
        rr = h / 2
        return f'M{x0 + rr},{y0} H{x0 + w - rr} A{rr},{rr} 0 0 1 {x0 + w - rr},{y0 + h} H{x0 + rr} A{rr},{rr} 0 0 1 {x0 + rr},{y0}Z'
    x0, y0, w, h = 192, 374, 640, 196
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
  <title>Island</title>
  <defs>
    <linearGradient id="tile" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1e1e28"/><stop offset="1" stop-color="#06060a"/></linearGradient>
    <radialGradient id="haze" cx="0.5" cy="0.46" r="0.42"><stop offset="0" stop-color="#3c2c78" stop-opacity="0.6"/><stop offset="1" stop-color="#3c2c78" stop-opacity="0"/></radialGradient>
    <linearGradient id="rim" x1="0" y1="0.3" x2="1" y2="0.7"><stop offset="0" stop-color="#6c63ff"/><stop offset="0.5" stop-color="#ec48be"/><stop offset="1" stop-color="#22d3ee"/></linearGradient>
    <linearGradient id="edge" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.3"/><stop offset="0.6" stop-color="#fff" stop-opacity="0"/></linearGradient>
    <filter id="glow" x="-40%" y="-120%" width="180%" height="340%"><feGaussianBlur stdDeviation="46"/></filter>
  </defs>
  <path d="{sq}" fill="url(#tile)"/>
  <path d="{sq}" fill="url(#haze)"/>
  <path d="{sq}" fill="none" stroke="url(#edge)" stroke-width="8"/>
  <path d="{pill(x0, y0, w, h)}" fill="url(#rim)" opacity="0.8" filter="url(#glow)"/>
  <path d="{pill(x0, y0, w, h)}" fill="url(#rim)"/>
  <path d="{pill(x0 + 22, y0 + 22, w - 44, h - 44)}" fill="#040407"/>
  <path d="{pill(280, 463, 356, 18)}" fill="#ebebf5" fill-opacity="0.9"/>
  <circle cx="{x0 + w - h / 2}" cy="{y0 + h / 2}" r="30" fill="#22d3ee"/>
</svg>
'''


open(f'{out}/island.svg', 'w').write(svg())
