#!/usr/bin/env python3
"""Ricava la grafica del gioco dal modulo TTS di Survive the Island (cartella Mods estratta dal .ttsmod).

Uso: python3 tools/prepara_grafica.py <cartella Mods> <copertina.png>
Produce in assets/img: tabellone, fronti e retri delle tessere, sagome degli esploratori, icone del dado,
ritratti delle creature, uovo, cielo per la vista 3D, aiuti di gioco (quello base tradotto in italiano),
copertina e icona.
"""
import glob, math, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MODS = sys.argv[1]
COPERTINA = sys.argv[2]
IMG = R + '/assets/img'
os.makedirs(IMG + '/tessere', exist_ok=True)
os.makedirs(IMG + '/ritratti', exist_ok=True)

def trova(code):
    l = [f for f in glob.glob(MODS + '/Images/*') if code in f]
    assert l, code
    return l[0]

# --- tabellone
Image.open(trova('C12C136CDECB1E4')).convert('RGB').resize((2048, 2048), Image.LANCZOS).save(IMG + '/tabellone.jpg', quality=88)

# --- tessere: fronte (in alto) e retro (in basso) di ogni immagine
def esagono(w, h):
    m = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(w / 2 + w / 2 * math.cos(math.radians(a)), h / 2 + w / 2 * math.sin(math.radians(a))) for a in range(0, 360, 60)], fill=255)
    return m

def ritaglia(f, box, out, larg=512):
    im = Image.open(f).convert('RGB').crop(box)
    w = im.size[0]
    h = int(round(w * math.sqrt(3) / 2))
    im = im.resize((w, h)).convert('RGBA')
    im.putalpha(esagono(w, h))
    im.resize((larg, int(larg * math.sqrt(3) / 2)), Image.LANCZOS).save(out)

# indici delle immagini del modulo (in ordine alfabetico dei nomi dei file)
IMMAGINI = sorted(glob.glob(MODS + '/Images/*'))
RETRI = {3: 'delfino', 4: 'verde', 5: 'dado', 9: 'vortice', 11: 'blu', 13: 'repellente', 21: 'piranha_verde', 24: 'remi',
         25: 'tuffo', 28: 'vulcano', 34: 'uovo', 36: 'zattera', 37: 'piranha'}
FRONTI = {5: 'spiaggia', 3: 'foresta', 9: 'montagna'}
for idx, nome in RETRI.items():
    ritaglia(IMMAGINI[idx - 1], (398, 990, 1444, 1896), f'{IMG}/tessere/retro_{nome}.png')
for idx, nome in FRONTI.items():
    ritaglia(IMMAGINI[idx - 1], (398, 56, 1444, 962), f'{IMG}/tessere/fronte_{nome}.png')

# --- sagome degli esploratori (fondo bianco -> trasparente)
SAGOME = {'0190F8771447E47E3DFD6': 'giallo', '578C468E13FD670196399': 'viola', 'AE8F00C18371E4B0110AD': 'arancio',
          'B6191F75E615BEE3CE922': 'blu', 'A46168A43B287FE1587D2': 'rosso'}
for code, col in SAGOME.items():
    im = Image.open(trova(code)).convert('RGBA')
    a = np.array(im).astype(int)
    bianco = (a[:, :, 0] > 235) & (a[:, :, 1] > 235) & (a[:, :, 2] > 235)
    a[bianco, 3] = 0
    Image.fromarray(a.astype('uint8')).resize((168, 200), Image.LANCZOS).save(f'{IMG}/esploratore_{col}.png')
# sagoma bianca da colorare (per il telefono e i cuori)
im = Image.open(f'{IMG}/esploratore_rosso.png')
a = np.array(im)
a[:, :, 0:3] = 255
Image.fromarray(a).save(f'{IMG}/esploratore_bianco.png')

# --- icone del dado (cerchi colorati con l'occhio della creatura)
dado = Image.open(trova('664F29980D69D237C9D95')).convert('RGBA')
W = dado.size[0]
for nome, (x, y) in {'blu': (0.172, 0.172), 'verde': (0.172, 0.5), 'rosso': (0.5, 0.5)}.items():
    c = dado.crop((int((x - 0.14) * W), int((y - 0.14) * W), int((x + 0.14) * W), int((y + 0.14) * W))).resize((128, 128), Image.LANCZOS)
    m = Image.new('L', (128, 128), 0)
    ImageDraw.Draw(m).ellipse((2, 2, 125, 125), fill=255)
    c.putalpha(m)
    c.save(f'{IMG}/dado_{nome}.png')

# --- ritratti delle creature (dagli aiuti di gioco)
base = Image.open(trova('F794F558C2555FA4A0B5E')).convert('RGB')
mostri = Image.open(trova('2F6CA6A6489F89682B33D')).convert('RGB')
for nome, im, box in [('serpente', base, (497, 163, 743, 399)), ('squalo', base, (790, 163, 1034, 399)), ('kaiju', base, (1078, 163, 1330, 399)),
                      ('kraken', mostri, (470, 72, 698, 298)), ('pterodattilo', mostri, (742, 72, 968, 298)), ('balena', mostri, (1012, 72, 1248, 298))]:
    c = im.crop(box).resize((256, 256), Image.LANCZOS)
    c.save(f'{IMG}/ritratti/{nome}.jpg', quality=90)
    # gettone rotondo con bordo del colore del dado
    col = {'serpente': (179, 34, 46), 'kraken': (179, 34, 46), 'squalo': (47, 154, 58), 'pterodattilo': (47, 154, 58), 'kaiju': (45, 95, 168), 'balena': (45, 95, 168)}[nome]
    g = Image.new('RGBA', (256, 256), (0, 0, 0, 0))
    m = Image.new('L', (256, 256), 0)
    ImageDraw.Draw(m).ellipse((10, 10, 245, 245), fill=255)
    g.paste(c.resize((256, 256)), (0, 0), m)
    d = ImageDraw.Draw(g)
    d.ellipse((6, 6, 249, 249), outline=col + (255,), width=16)
    d.ellipse((4, 4, 251, 251), outline=(30, 20, 10, 255), width=4)
    g.save(f'{IMG}/ritratti/gettone_{nome}.png')

# --- uovo (dal retro della tessera Uovo)
uovo = Image.open(f'{IMG}/tessere/retro_uovo.png').convert('RGBA')
c = uovo.crop((150, 70, 362, 330)).resize((160, 196), Image.LANCZOS)
a = np.array(c).astype(int)
m = Image.new('L', c.size, 0)
ImageDraw.Draw(m).ellipse((20, 6, 140, 190), fill=255)
c.putalpha(m)
c.save(f'{IMG}/uovo.png')

# --- cielo della vista 3D (panorama del modulo)
Image.open(trova('11F9A897C1BF4FD11E1CE')).convert('RGB').resize((2048, 1012), Image.LANCZOS).save(IMG + '/cielo.jpg', quality=82)

# --- copertina, logo e icona
cop = Image.open(COPERTINA).convert('RGB')
cop.resize((1200, 1200), Image.LANCZOS).save(IMG + '/copertina.jpg', quality=88)
cop.resize((560, 560), Image.LANCZOS).save(R + '/ludoteca/copertina.webp', quality=88)
cop.resize((256, 256), Image.LANCZOS).save(R + '/web/img/icona.png')
# logo: la parte alta della copertina con il titolo
W = cop.size[0]
logo = cop.crop((int(W * 0.197), int(W * 0.072), int(W * 0.808), int(W * 0.335)))
logo.save(IMG + '/logo_copertina.jpg', quality=90)
print('grafica pronta')

# --- aiuto di gioco base tradotto in italiano (testi cancellati e riscritti con un pennarello simile)
import cv2
aiuto = cv2.cvtColor(np.array(Image.open(trova('F794F558C2555FA4A0B5E')).convert('RGB')), cv2.COLOR_RGB2BGR)
maschera = np.zeros(aiuto.shape[:2], np.uint8)
VIOLA = (91, 52, 134)
# scritte scure sulla pergamena: si cancellano con l'inpainting
for box in [(80, 138, 192, 180), (340, 138, 415, 180), (170, 452, 325, 494), (250, 618, 322, 650), (360, 618, 422, 650), (198, 764, 290, 805)]:
    x0, y0, x1, y1 = box
    zona = aiuto[y0:y1, x0:x1]
    scuro = (zona.sum(axis=2) < 330).astype(np.uint8) * 255
    scuro = cv2.dilate(scuro, np.ones((5, 5), np.uint8))
    maschera[y0:y1, x0:x1] = np.maximum(maschera[y0:y1, x0:x1], scuro)
aiuto = cv2.inpaint(aiuto, maschera, 6, cv2.INPAINT_TELEA)
# scritte bianche sulle fasce viola: si ridipinge la fascia
for box in [(108, 62, 372, 118), (52, 378, 432, 430), (92, 690, 395, 745)]:
    x0, y0, x1, y1 = box
    zona = aiuto[y0:y1, x0:x1]
    chiaro = (zona.min(axis=2) > 150).astype(np.uint8) * 255
    chiaro = cv2.dilate(chiaro, np.ones((5, 5), np.uint8))
    m = np.zeros(aiuto.shape[:2], np.uint8)
    m[y0:y1, x0:x1] = chiaro
    aiuto = cv2.inpaint(aiuto, m, 5, cv2.INPAINT_TELEA)
im = Image.fromarray(cv2.cvtColor(aiuto, cv2.COLOR_BGR2RGB))
d = ImageDraw.Draw(im)
F = R + '/assets/font/PermanentMarker-Regular.ttf'
def scrivi(testo, cx, cy, size, colore, larg_max=None):
    f = ImageFont.truetype(F, size)
    while larg_max and d.textlength(testo, font=f) > larg_max and size > 12:
        size -= 1
        f = ImageFont.truetype(F, size)
    w = d.textlength(testo, font=f)
    d.text((cx - w / 2, cy), testo, font=f, fill=colore, anchor='lm')
SCURO = (40, 28, 22)
scrivi('1. AZIONI', 245, 90, 40, (255, 255, 255), 270)
scrivi('MUOVI', 135, 158, 30, SCURO, 120)
scrivi('USA', 378, 158, 30, SCURO, 80)
scrivi('2. MAREA', 240, 404, 40, (255, 255, 255), 370)
scrivi('TOGLI', 248, 472, 30, SCURO, 160)
scrivi('SENZA', 290, 634, 22, SCURO, 70)
scrivi('3. CREATURE', 245, 718, 40, (255, 255, 255), 300)
scrivi('TIRA', 245, 785, 30, SCURO, 100)
im.save(IMG + '/aiuto_base.png')
Image.open(trova('2F6CA6A6489F89682B33D')).convert('RGB').save(IMG + '/aiuto_mostri.png')
print('aiuti pronti')
