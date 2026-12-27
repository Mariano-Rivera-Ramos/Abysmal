"""Martillo de la Forja de Batis, copiado de su arte conceptual (el de la proa de martillo) con la misma cámara.

Referencia: biblia/referencias/forja-martillo-concepto.jpg. Maqueta de concepto; la versión del juego la saca forja_juego.py.
Uso: blender --background --factory-startup --python forja_martillo_concepto.py -- <carpeta> [muestras] [porcentaje] [vistas]
Vistas: concepto, bloques (en gris, sin efectos), proa, popa, arriba. Ejes: proa +Y, estribor +X, Z arriba; unas 2 u = 1 m.
"""
import math
import os
import random
import sys

_AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [_AQUI, os.path.join(_AQUI, "concepto")]
import bpy
from mathutils import Vector

import kit_forja as K
import hadal_piezas as P
import forja_piezas as F
from calco import Camara
from kit_forja import TAU
from forja_piezas import aro, lampara, piel, remaches
from hadal_piezas import Mat, caja, cil, interpola, malla, movil, principal, rejilla, tubo

# El dibujo casi no tiene perspectiva: el punto de fuga sale muy lejos
CAM = Camara(1344, 756, (5500, -576), 52, (680, 480), 350)

# y, semiancho y altura de la cubierta, semiancho y altura del codo, semiancho y altura del fondo
OBRA = [(-68.5, 0.9, 11.2, 0.6, 9.2, 0.3, 7.6), (-67, 1.8, 11.1, 1.3, 8.6, 0.3, 6.7), (-64, 2.9, 11.0, 2.1, 7.6, 0.4, 5.1), (-60, 4.0, 10.8, 3.1, 6.4, 0.4, 3.4), (-55, 5.2, 10.6, 4.3, 5.0, 0.5, 1.4),
        (-51, 6.2, 10.55, 5.4, 3.8, 0.7, -0.7), (-46.8, 7.25, 10.5, 6.5, 3.0, 1.1, -2.5), (-45.0, 7.55, 10.0, 6.9, 2.8, 1.3, -2.7), (-43, 7.8, 9.9, 7.2, 2.6, 1.5, -2.9), (-34, 7.8, 9.4, 7.5, 1.6, 2.2, -4.2), (-23, 7.8, 8.7, 7.6, -0.6, 3.0, -5.7),
        (-17, 7.8, 8.4, 7.4, -2.0, 3.2, -6.6), (24, 7.8, 8.4, 7.4, -2.4, 3.2, -6.6), (30, 7.6, 8.4, 6.9, -2.5, 3.2, -6.6), (36, 7.4, 8.4, 6.0, -2.5, 3.0, -6.6), (44, 6.6, 8.4, 4.6, -2.5, 2.6, -6.4)]
# El vientre: un lomo por banda que nace del costado. y, arranque dentro del casco, semiancho, junta de arriba, junta de abajo
LOMO = [(-57, 2.6, 3.4, 6.2, 5.0), (-52, 4.2, 5.2, 6.3, 4.0), (-49, 5.0, 6.4, 6.3, 2.9), (-46, 5.8, 7.7, 6.4, 1.3), (-41, 6.8, 9.0, 7.2, -0.7), (-34, 7.0, 9.5, 7.1, -2.0), (-27, 7.0, 9.6, 6.7, -2.9), (-17, 7.0, 9.6, 6.0, -3.5),
        (-8, 7.0, 9.6, 5.7, -3.7), (8, 7.0, 9.6, 5.5, -3.9), (15, 7.0, 9.35, 5.4, -4.1), (19, 7.0, 8.8, 5.3, -3.9), (23, 7.0, 8.1, 4.9, -2.6), (28, 6.6, 7.25, 4.2, 0.6)]
POPA_ALTA = -45.0   # desde aquí hacia popa el costado sube
PROA_ALTA = 24.0    # y desde aquí hacia proa
CASAMATAS = (-4.0, -21.1)


def cubierta(y):
    return interpola(OBRA, y)[1]


def manga(y):
    return interpola(OBRA, y)[0]


def amurada(y):
    """Lo que sube el costado por encima de la cubierta."""
    return max(1.1 * min(1.0, max(0.0, (y - PROA_ALTA) / 1.6)) * (1 - 0.5 * max(0.0, (y - 34) / 9)), 0.35 * min(1.0, max(0.0, (POPA_ALTA - y) / 1.8)))


def en_dibujo(px, py):
    """Punto y normal del costado de babor bajo un píxel del concepto, o None si ahí no hay casco."""
    p, n, *_ = F._PIEL.ray_cast(Vector(CAM.pos), Vector(CAM.rayo(px, py)))
    return p and (p, n)


def trazo(pixeles, paso=5.0):
    """Los (punto, normal) del costado bajo una línea quebrada del concepto, con los codos redondeados."""
    for _ in range(2 if len(pixeles) > 3 else 0):
        pixeles = [pixeles[0]] + [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(pixeles, pixeles[1:]) for t in (0.25, 0.75)] + [pixeles[-1]]
    sale = []
    for a, b in zip(pixeles, pixeles[1:]):
        n = max(1, round(math.dist(a, b) / (paso * (3 if P.LIGERO else 1))))
        sale += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    return [q for q in (en_dibujo(*p) for p in sale + [pixeles[-1]]) if q]


def bandas(puntos):
    """Los mismos puntos en babor y en estribor."""
    return [[Vector((s * p[0], p[1], p[2])) for p in puntos] for s in (1, -1)]


def canuto(a, b, r, ri, fondo, mat, n, nombre="canuto"):
    """Tubo hueco de a hasta b, con la boca abierta en b y negro por dentro. fondo: lo que se ve hacia dentro."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    anillo = lambda p, q: [p + (u * math.cos(k * TAU / n) + v * math.sin(k * TAU / n)) * q for k in range(n)]
    rejilla(nombre, [anillo(a, r), anillo(b, r), anillo(b, ri), anillo(b - d * fondo * 0.12, ri)], mat, True, False, True)
    rejilla(nombre + "_negro", [anillo(b - d * fondo * 0.12, ri), anillo(b - d * fondo, ri), anillo(b - d * fondo, 0.01)], Mat.NEGRO, True, False, True)


def ranura(c, sube, r, alto, marco=0.1):
    """Ranura de cañón de cantos redondos sobre una chapa. c: su centro; sube: dirección de la chapa hacia arriba; r: medio ancho."""
    sube = sube.normalized()
    u = Vector((0, 0, 1)).cross(sube)
    u = (u if u.length > 1e-4 else Vector((1, 0, 0))).normalized()
    n = 3 if P.LIGERO else 8
    borde = [c + (u * math.cos(k) + sube * math.sin(k)) * r + sube * (alto if t else -alto) for t in (1, 0) for k in (math.pi * (i / n + (0 if t else 1)) for i in range(n + 1))]
    malla("ranura", borde, [tuple(range(len(borde)))], Mat.NEGRO, grosor=0.12)
    if not P.LIGERO:
        tubo(borde, marco, Mat.PLACA, "marco", True)


# ---------------------------------------------------------------- casco

# Plano de la proa de ariete, medido en el dibujo: |x| -> y del filo de arriba, y z -> lo que se hunde el pico entre sus dos puntas
FILO = [(0, 53.4), (1.5, 51.8), (2.8, 50.1), (4.8, 48.3), (6.6, 47.0), (8.5, 46.2), (10.4, 45.8)]
HUNDE = [(-6.5, 0.0), (-4.3, 1.2), (-2.2, 1.9), (0.3, 2.2), (3.8, 2.0), (6.6, 1.1), (8.9, 0.0)]
TUBOS = [(6.5, 2.9), (6.5, -0.6)]   # (x, z) de los de estribor
BOCA_TUBO = 46.4


def frente(x, z):
    """y de la cara del ariete: un pico en el centro, con los flancos y el filo curvados hacia dentro."""
    x = abs(x)
    return interpola(FILO, x)[0] - interpola(HUNDE, max(-6.5, min(8.9, z)))[0] * (1 - 0.85 * x / 10.4)


def martillo():
    """La cabeza que embiste: un pico de blindaje con un hueco redondo a cada lado, donde van los tubos."""
    nx, nz, na = (7, 6, 12) if P.LIGERO else (26, 24, 32)
    xs = sorted({s * 10.4 * (i / nx) ** 1.3 for i in range(nx + 1) for s in (1, -1)})
    alto = [-6.5 + 15.4 * i / nz for i in range(nz + 1)]
    fondo = lambda x: 40.6 + 1.6 * (1 - (x / 10.4) ** 2)
    o = rejilla("martillo", [[(x, frente(x, z), z) for z in alto] + [(x, fondo(x), z) for z in reversed(alto)] for x in xs], Mat.PLACA, True, True)
    for s in (1, -1):
        arco = [(8.6 - 5.5 * math.sin(math.pi * i / na), 1.2 + 4.2 * math.cos(math.pi * i / na)) for i in range(na + 1)]
        hueco = [(13.0, 7.6), (10.4, 6.4)] + arco + [(10.4, -4.1), (13.0, -5.3)]
        F.restar(o, rejilla("hueco", [[(s * x, y, z) for x, z in hueco] for y in (36, 60)], Mat.PLACA, True, True))
    o.data.shade_smooth()
    o.data.set_sharp_from_angle(angle=math.radians(32))
    for s in (1, -1):  # cartelas: los brazos nacen del casco, no quedan en el aire
        for z0, z1, dentro, y in ((6.45, 8.86, 6.4, 39.4), (-6.45, -4.15, 2.5, 35.4)):
            planta = [(10.36, 41.2), (10.36, 40.6), (dentro + 0.8, y), (dentro, y), (dentro, 41.2)]
            rejilla("cartela", [[(s * x, v, z) for x, v in planta] for z in (z0, z1)], Mat.PLACA, True, True)
    if P.LIGERO:
        return
    for z in (6.7, -4.5):  # juntas de las chapas del frente
        lado = [-9.8 + 19.6 * i / 40 for i in range(41)]
        tubo([(x, frente(x, z) + 0.02, z) for x in lado], 0.09, Mat.NEGRO, "costura")
        remaches([(x, frente(x, z + 0.5) + 0.05, z + 0.5) for x in lado[::3]])
    for linea_ in ([(0, 42.6), (0, 53.0)], [(-9.6, 43.4), (0, 47.0), (9.6, 43.4)]):
        tubo([(*p, 8.92) for p in linea_], 0.06, Mat.NEGRO, "costura")


def tubos():
    """Dos lanzatorpedos huecos por banda, uno sobre otro, medio hundidos en una cuna que sale del casco dentro del hueco del ariete."""
    n = 14 if P.LIGERO else 32
    ojiva = [(30.0, 0.05), (30.5, 0.42), (31.4, 0.78), (32.8, 1.1), (34.6, 1.3)] if not P.LIGERO else [(30.0, 0.05), (31.2, 0.72), (34.6, 1.3)]
    for s in (1, -1):
        cuna = [(3.0, 5.0), (5.5, 4.2), (6.4, 2.9), (6.4, -0.6), (5.5, -1.9), (3.0, -2.6)]
        rejilla("cuna_tubos", [[(s * x * q, y, z) for x, z in cuna] for y, q in ((30.6, 0.7), (35.0, 1.0), (BOCA_TUBO - 1.6, 1.0))], Mat.PLACA, True, True)
        for x, z in TUBOS:
            eje = lambda y: x + 0.35 * min(1.0, max(0.0, (34.6 - y) / 4.6))  # la ojiva se recuesta en el costado
            rejilla("tubo_cono", [[(s * (eje(y) + r * math.cos(k * TAU / n)), y, z + r * math.sin(k * TAU / n)) for k in range(n)] for y, r in ojiva], Mat.PLACA, True, True, True)
            canuto((s * x, 34.5, z), (s * x, BOCA_TUBO, z), 1.3, 1.02, 5.0, Mat.PLACA, n, "tubo_lanza")
            canuto((s * x, BOCA_TUBO - 0.7, z), (s * x, BOCA_TUBO + 0.05, z), 1.44, 1.02, 0.5, Mat.PLACA, n, "brocal")
            for y in (34.9, 39.6, 40.5):
                cil(1.42, (s * x, y, z), (s * x, y + 0.45, z), Mat.HIERRO, n, nombre="zuncho")


def casco():
    """Casco de costados rectos hasta el codo y fondo en cuña, con un lomo a cada banda."""
    ys = [e[0] for e in OBRA] if P.LIGERO else sorted({-68.5 + 112.5 * i / 60 for i in range(61)} | {e[0] for e in OBRA})
    filas = []
    for y in ys:
        w, t, wc, zc, wb, f = interpola(OBRA, y)
        lado = [(w, y, t), (w, y, t - 1.3), (wc, y, zc), (wc * 0.62 + wb * 0.5, y, zc * 0.45 + f * 0.55), (wb, y, f)]
        filas.append(lado + [(-x, y, z) for x, y, z in reversed(lado)])
    piezas = [rejilla("obra_muerta", filas, Mat.CASCO, True, True)]
    n = 10 if P.LIGERO else 28
    ys = [e[0] for e in LOMO] if P.LIGERO else sorted({-57 + 85 * i / 70 for i in range(71)} | {e[0] for e in LOMO})
    for s in (1, -1):
        filas = []
        for y in ys:
            x0, x1, a, b = interpola(LOMO, y)
            filas.append([(s * (x0 + (x1 - x0) * max(0.0, math.cos(k)) ** 0.7), y, (a + b) / 2 + (a - b) / 2 * math.sin(k)) for k in (math.pi * (0.5 - i / n) for i in range(n + 1))])
        piezas.append(rejilla("vientre", filas, Mat.CASCO, True, True, True))
    return piezas


# Juntas del casco, en píxeles del concepto
ANILLOS = [[(467, 470), (467, 520), (470, 540), (467, 570), (456, 595), (443, 612)], [(530, 458), (528, 503), (532, 525), (529, 548), (520, 573), (503, 598)], [(603, 455), (603, 472)], [(705, 424), (705, 443)],
           [(800, 425), (806, 440), (809, 462), (808, 485), (800, 512)], [(873, 407), (884, 421), (891, 445), (888, 470), (878, 488)], [(920, 398), (929, 413), (933, 435), (929, 455), (920, 473)],
           [(1042, 352), (1055, 366), (1060, 382), (1057, 400), (1048, 418)], [(1090, 318), (1091, 362)], [(1137, 318), (1137, 336)]]
LARGAS = [[(533, 525), (616, 510)], [(632, 516), (728, 491)], [(738, 471), (808, 453), (890, 432), (932, 422), (1003, 402)], [(1008, 400), (1060, 385)], [(464, 580), (520, 569), (597, 564)],
          [(386, 505), (467, 487)], [(468, 497), (527, 486)], [(1091, 334), (1185, 303)]]
QUEMAS = [[(603, 473), (612, 483), (621, 499), (626, 515), (624, 535), (615, 552), (604, 565)], [(706, 444), (718, 455), (729, 468), (735, 485), (733, 506), (727, 522), (717, 536)],
          [(985, 371), (997, 385), (1005, 400), (1008, 414), (1005, 428), (999, 441)]]


def costuras():
    if P.LIGERO:
        return
    clavos = []
    for linea_, largo in [(k, 1.5) for k in ANILLOS] + [(k, 1.9) for k in LARGAS] + [(k, 1.3) for k in QUEMAS]:
        t = trazo(linea_)
        if linea_ not in QUEMAS:
            for lado in bandas([p + n * 0.02 for p, n in t]):
                tubo(lado, 0.085, Mat.NEGRO, "costura")
        hueco, falta = 0.95 if linea_ in QUEMAS else 0.5, 0.0
        for (p, n), (q, _) in zip(t, t[1:]):
            falta -= (q - p).length
            if falta < 0 and (q - p).length > 1e-4:
                falta = largo
                fuera = n.cross((q - p).normalized())
                for d in (hueco, -hueco):
                    c, *_ = F._PIEL.ray_cast(p + fuera * d + n * 2, -n, 4)
                    if c:
                        clavos.append(c)
    remaches([p for lado in bandas(clavos) for p in lado], 0.12)
    gordos = [en_dibujo(*q)[0] for q in ((424, 478), (434, 476), (445, 474), (455, 472), (544, 466), (555, 463), (565, 461), (575, 458))]
    remaches([p for lado in bandas(gordos) for p in lado], 0.24)


def baranda(borde):
    """Un pasamanos con pies separados, como en el dibujo."""
    if P.LIGERO:
        return
    tubo([(x, y, z + 1.0) for x, y, z in borde], 0.075, Mat.PLACA, "baranda")
    largo = 0.0
    for a, b in zip(borde, borde[1:]):
        largo += math.dist(a, b)
        if largo > 3.2:
            largo = 0.0
            tubo([b, (b[0], b[1], b[2] + 1.0)], 0.075, Mat.PLACA, "baranda")


def cubiertas():
    n = 20 if P.LIGERO else 60
    ys = sorted({-68.5 + 111 * i / n for i in range(n + 1)} | {PROA_ALTA, PROA_ALTA + 1.6, POPA_ALTA, POPA_ALTA - 1.8})
    rejilla("cubierta", [[(s * max(0.05, manga(y) - 0.2), y, cubierta(y) + 0.05) for s in (1, 0, -1)] for y in ys], Mat.CUBIERTA)
    borde = lambda s, dentro=0.0: [(s * (manga(y) - dentro), y, cubierta(y) + amurada(y) + 0.05) for y in ys]
    for s in (1, -1):
        for a, b in ((-69, POPA_ALTA), (PROA_ALTA, 43)):
            rejilla("amurada", [[(s * manga(y), y, cubierta(y) + h) for h in (-0.1, amurada(y))] for y in ys if a <= y <= b], Mat.PLACA, grosor=0.3)
        tubo(borde(s), 0.18, Mat.PLACA, "borde")
    tubo([borde(s)[0] for s in (1, -1)], 0.18, Mat.PLACA, "borde")
    # Da la vuelta por la popa y se abre en cada casamata
    vuelta = [p for p in reversed(borde(-1, 0.15)) if p[1] < PROA_ALTA] + [p for p in borde(1, 0.15) if p[1] < PROA_ALTA]
    tramo = []
    for p in vuelta + [None]:
        if p and not any(abs(p[1] - y) < 3.2 for y in CASAMATAS):
            tramo.append(p)
        elif len(tramo) > 1:
            baranda(tramo)
            tramo = []
        else:
            tramo = []
    if not P.LIGERO:
        for x in (-6, -4.5, -3, -1.5, 0, 1.5, 3, 4.5, 6):
            tubo([(x, y, cubierta(y) + 0.05) for y in range(-54, 42, 2) if abs(x) < manga(y) - 0.4], 0.035, Mat.NEGRO, "tabla")


def brasas():
    """Juntas del vientre al rojo: el calor de las calderas, dentro de una grieta negra."""
    for quema in QUEMAS:
        t = trazo(quema, 5)
        for hunde, grueso, mat, nombre in ((-0.28, 0.62, Mat.NEGRO, "junta"), (0.06, 0.26, Mat.BRASA, "brasa")):
            for lado in bandas([p + n * hunde for p, n in t]):
                tubo(lado, [0.05 + grueso * math.sin(math.pi * i / (len(t) - 1)) ** 0.8 for i in range(len(t))], mat, nombre)


def ojos_de_buey():
    for s in (1, -1):
        for q in ((628, 453), (648, 447), (668, 443), (1015, 356), (1030, 352), (1045, 348)):
            p, n = en_dibujo(*q)
            p, n = Vector((-s * p.x, p.y, p.z)), Vector((-s * n.x, n.y, n.z))
            cil(0.3, p - n * 0.2, p + n * 0.1, Mat.LUZ, 8 if P.LIGERO else 16, nombre="luz")
            aro(p + n * 0.06, n, 0.38, 0.1, Mat.COBRE)


def popa():
    for s in (1, -1):
        malla("quilla_balance", [(s * 6.0, 9.5, -4.2), (s * 9.2, 4.4, -4.65), (s * 8.9, -7, -3.9), (s * 8.6, -27, -2.9), (s * 6.0, -30.5, -2.4), (s * 6.0, -7, -3.7)], [(0, 1, 2, 5), (5, 2, 3, 4)], Mat.PLACA, grosor=0.5)
        cil(0.42, (s * 3.6, -46, 1.2), (s * 3.6, -59, 1.95), Mat.PLACA, 8 if P.LIGERO else 14)
        cil(0.8, (s * 3.6, -56.6, 1.82), (s * 3.6, -59.6, 2.0), Mat.PLACA, 10 if P.LIGERO else 18, 0.5)
        for x, y in ((2.4, -55.6), (0.2, -57.6)):  # arbotante en uve, hasta dentro del casco
            tubo([(s * 3.6, -57.6, 1.9), (s * x, y, 5.6 if x > 1 else 3.2)], 0.4, Mat.PLACA, "arbotante")
        c = Vector((s * 3.6, -59.5, 2.0))
        m = 8 if P.LIGERO else 16
        for k in range(3):
            a = k * TAU / 3 + 0.3
            u, v = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            pala = [c + u * (1.45 + 1.35 * math.cos(b)) + v * 1.05 * math.sin(b) + Vector((0, 0.45 * math.sin(b), 0)) for b in (j * TAU / m for j in range(m))]
            malla("pala", pala, [tuple(range(m))], Mat.COBRE, grosor=0.2)
        cil(0.3, (s * 3.6, -59.4, 2.0), (s * 3.6, -60.8, 2.05), Mat.COBRE, 8, 0.1)
    malla("timon", [(0, -63.9, 6.4), (0, -66.3, 7.6), (0, -66.3, 4.4), (0, -67.3, 4.4), (0, -67.1, -1.2), (0, -63.5, -1.1), (0, -63.3, 4.1), (0, -63.9, 4.2)], [tuple(range(8))], Mat.PLACA, grosor=0.6)
    malla("quillote", [(0, -42, -2.2), (0, -48.2, -3.2), (0, -56.6, -2.5), (0, -56.8, -0.8), (0, -53.2, 1.4)], [tuple(range(5))], Mat.PLACA, grosor=0.6)
    malla("deriva", [(0, -60.4, 10.6), (0, -66.6, 10.8), (0, -66.3, 16.4), (0, -62.9, 16.0)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.5)
    caja((-0.55, -66.8, 10.8), (0.55, -65.0, 12.6), Mat.PLACA, "pie_deriva")


# ---------------------------------------------------------------- cubierta

def chapa(a, b, c, d, u, v):
    """Punto (u, v) de una cara de cuatro esquinas: u de a hacia b, v de a hacia d."""
    return a.lerp(b, u).lerp(d.lerp(c, u), v)


def panel(cara, u0, u1, v0, v1, sale, mat, nombre="panel"):
    """Placa pegada a una cara de cuatro esquinas (de babor), y su gemela de estribor."""
    n = (cara[1] - cara[0]).cross(cara[3] - cara[0]).normalized()
    n = n if n.x < 0 else -n
    p = [chapa(*cara, u, v) for u, v in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))]
    for s in (1, -1):
        malla(nombre, [Vector((s * q.x, q.y, q.z)) for h in (-0.1, sale) for q in (k + n * h for k in p)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat)


# Plantas de la torre, solo babor de proa a popa: (x, y)
BASE = ([(-3.7, 6.3), (-6.1, 2.7), (-6.1, -8.4)], [(-3.6, 5.8), (-5.5, 2.6), (-5.3, -7.2)])
PUENTE = [(-2.5, 4.5), (-3.8, 2.9), (-3.8, -1.8), (-2.6, -3.2)]


def torre():
    """Base de frente achaflanado, puente acristalado encima y una caseta a cada banda."""
    vuelta = lambda planta, z, q=0.0: [(x - q, y + (q if y > 0 else -q), z) for x, y in planta] + [(-x + q, y + (q if y > 0 else -q), z) for x, y in reversed(planta)]
    rejilla("torre", [vuelta(BASE[0], 8.3), vuelta(BASE[1], 13.85), vuelta(BASE[1], 14.1, -0.15)], Mat.PLACA, True, True)
    rejilla("torre", [vuelta(PUENTE, 13.6), vuelta(PUENTE, 16.85)], Mat.PLACA, True, True)
    rejilla("torre", [vuelta(PUENTE, 16.8, -0.12), vuelta(PUENTE, 17.5, -0.12)], Mat.NEGRO, True, True)
    rejilla("torre", [vuelta(PUENTE, 17.45, 0.1), vuelta(PUENTE, 18.35, 0.1), vuelta(PUENTE, 18.55, -0.1)], Mat.PLACA, True, True)
    ventanal = [Vector((x, y, 17.15)) for x, y in ((-3.72, 0.0), (-3.72, 2.9), (-2.5, 4.42), (2.5, 4.42), (3.72, 2.9), (3.72, 0.0))]
    for a, b in zip(ventanal, ventanal[1:]):
        n = round((b - a).length / 1.0)
        for i in range(n):
            u, v = a.lerp(b, (i + 0.14) / n), a.lerp(b, (i + 0.86) / n)
            malla("luz_puente", [p + Vector((0, 0, h)) for p, h in ((u, -0.24), (v, -0.24), (v, 0.24), (u, 0.24))], [(0, 1, 2, 3)], Mat.LUZ, grosor=0.14)
    seis = lambda q, z: [(q * math.sin(k * TAU / 6), 1.9 + q * math.cos(k * TAU / 6), z) for k in range(6)]
    rejilla("director", [seis(1.62, 18.4), seis(1.4, 20.2), seis(1.15, 20.5)], Mat.PLACA, True, True)
    de_3d = lambda p, z: Vector((*p, z))
    chaflan = [de_3d(BASE[0][0], 8.3), de_3d(BASE[0][1], 8.3), de_3d(BASE[1][1], 13.85), de_3d(BASE[1][0], 13.85)]
    lado = [de_3d(BASE[0][1], 8.3), de_3d(BASE[0][2], 8.3), de_3d(BASE[1][2], 13.85), de_3d(BASE[1][1], 13.85)]
    panel(chaflan, 0.28, 0.78, 0.04, 0.56, 0.16, Mat.PLACA, "puerta")
    panel(lado, 0.1, 0.24, 0.02, 0.6, 0.04, Mat.NEGRO, "arco")
    panel(lado, 0.115, 0.225, 0.02, 0.575, 0.08, Mat.PLACA, "arco")
    panel(lado, 0.27, 0.38, 0.02, 0.68, 0.04, Mat.NEGRO, "arco")
    panel(lado, 0.285, 0.365, 0.02, 0.655, 0.08, Mat.PLACA, "arco")
    for x in (-2.7, -0.9, 0.9, 2.7):
        cil(0.2, (x, 5.6, 12.9), (x, 6.02, 12.95), Mat.NEGRO, 8, nombre="ojo")
    if not P.LIGERO:
        clavos = [chapa(*chaflan, u, v) + Vector((-0.12, 0.12, 0)) for u, v in [(u, 0.08 + 0.088 * k) for u in (0.32, 0.74) for k in range(6)] + [(0.46, 0.52), (0.6, 0.52)]]
        remaches([p for l in bandas(clavos) for p in l], 0.07)
    for s in (1, -1):  # casetas de señales, con sus rejillas
        malla("caseta_senales", [(s * x, y, z) for x in (2.2, 5.25) for y, z in ((-1.4, 13.6), (-5.3, 13.6), (-5.3, 16.2), (-4.9, 16.7), (-1.4, 16.6))], [tuple(range(5)), tuple(range(5, 10))] + [(k, (k + 1) % 5, 5 + (k + 1) % 5, 5 + k) for k in range(5)], Mat.PLACA)
        for y, z, alto, n in ((-2.7, 15.4, 0.42, 5), (-2.7, 14.25, 0.36, 4)):
            for k in range(n):
                caja((s * 5.2, y - 2.0 * k / n, z - alto), (s * 5.3, y - 2.0 * k / n - 0.22, z + alto), Mat.NEGRO, "rejilla")
    for d in (-0.4, 0.4):  # la pieza que asoma por detrás de la torre
        cil(0.3, (4.2, 3.0 + d, 13.2), (7.2, 3.0 + d, 13.6), Mat.PLACA, 6 if P.LIGERO else 12)
        cil(0.19, (6.5, 3.0 + d, 13.5), (10.4, 3.0 + d, 14.05), Mat.PLACA, 6 if P.LIGERO else 12)
    y = -2.0
    cil(0.32, (0, y, 18), (0, y, 28.5), Mat.PLACA, 8, 0.14)
    tubo([(-1.9, y, 25.8), (1.9, y, 25.8)], 0.12, Mat.PLACA, "verga")
    for s in (1, -1):
        cil(0.16, (s * 1.7, y - 0.2, 18.4), (s * 1.5, y - 0.1, 21.6), Mat.PLACA, 6)
        tubo([(s * 1.5, y - 0.1, 21.5), (s * 0.1, y, 27.0)], 0.045, Mat.HIERRO, "cable")
        tubo([(s * 1.8, y, 25.8), (0, y, 27.4)], 0.035, Mat.HIERRO, "cable")


def techo_calderas(y):
    return 13.5 + 0.95 * (-7.6 - y) / 18.2


def chimenea(num, y, r, z1):
    """Chimenea lisa y hueca: tres virolas, la de arriba ahumada, sobre una brida."""
    z0, n = techo_calderas(y), 32 if P.LIGERO else 56
    e = lambda t: Vector((0, y - 0.35 * t, z0 - 0.3 + (z1 - z0 + 0.3) * t))
    cil(r * 1.3, (0, y, z0 - 0.5), (0, y, z0 + 0.4), Mat.PLACA, n, r * 1.24, "brida")
    cil(r * 1.05, e(0), e(0.34), Mat.CHIMENEA, n, r * 1.03, "chimenea")
    cil(r * 1.02, e(0.33), e(0.7), Mat.CHIMENEA, n, r, "chimenea")
    canuto(e(0.69), e(1), r * 1.01, r * 0.88, 3.0, Mat.PLACA, n, "chimenea")
    for t in (0.34, 0.7):
        cil(r * 1.035, e(t) - Vector((0, 0, 0.05)), e(t) + Vector((0, 0, 0.05)), Mat.NEGRO, n, nombre="zuncho")
    if not P.LIGERO:
        for t in (0.345, 0.705):
            remaches([e(t) + Vector((math.sin(k * TAU / 30) * r * 1.03, math.cos(k * TAU / 30) * r * 1.03, 0.22)) for k in range(30)], 0.07)
        tubo([e(1) + Vector((math.sin(k * TAU / n) * r * 0.96, math.cos(k * TAU / n) * r * 0.96, 0)) for k in range(n)], 0.17, Mat.PLACA, "corona", True)
    K.vacio(f"anc_purga_{num:02d}", e(1) + Vector((0, 0, 0.3)), rot=(math.pi / 2, 0, 0))


def calderas():
    """Caseta larga de paredes tumbadas con las dos chimeneas y sus rendijas al rojo."""
    a, b = -7.8, -26.8
    malla("caseta", [(s * x, y, z) for x0, x1, q in ((6.0, 5.6, 0), (4.7, 4.5, 1)) for s, y, x, z in ((1, b + 0.4 * q, x1, techo_calderas(b)), (1, a + 1.2 * q, x0, techo_calderas(a)), (-1, a + 1.2 * q, x0, techo_calderas(a)), (-1, b + 0.4 * q, x1, techo_calderas(b))) for z in (z if q else 8.3,)],
          [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], Mat.CHIMENEA)
    cara = [Vector(p) for p in ((-6.0, a, 8.3), (-5.6, b, 8.3), (-4.5, b + 0.4, techo_calderas(b)), (-4.7, a + 1.2, techo_calderas(a)))]
    for u0, u1 in ((0.075, 0.485), (0.555, 0.79)):
        panel(cara, u0, u1, 0.775, 0.865, 0.05, Mat.NEGRO, "marco")
        panel(cara, u0 + 0.012, u1 - 0.012, 0.79, 0.85, 0.1, Mat.BRASA, "brasa")
    panel(cara, 0.88, 0.93, 0.35, 0.85, 0.08, Mat.PLACA, "panel")
    if not P.LIGERO:
        for lado in bandas([chapa(*cara, 0.53, v) for v in (0.0, 1.0)]):
            tubo(lado, 0.07, Mat.NEGRO, "costura")
        for u in (0.02, 0.51, 0.55, 0.98):
            remaches([p for l in bandas([chapa(*cara, u, 0.08 + 0.12 * k) for k in range(8)]) for p in l], 0.09)
    for s in (1, -1):
        for y, z, q in ((-9.3, 11.4, 0.45), (-12.7, 12.0, 0.55), (-15.0, 12.0, 0.55)):  # tomas de aire arrimadas a la pared
            tubo([(s * 6.3, y - 0.3, 8.2), (s * 6.0, y, z - 0.7), (s * 5.95, y + 0.08, z - 0.2), (s * 5.9, y + 0.15, z + 0.15), (s * 5.85, y + 0.2, z + 0.32)],
                 [q, q, q * 1.08, q * 0.8, q * 0.15], Mat.PLACA, "respiradero").data.bevel_resolution = 1 if P.LIGERO else 3
            if not P.LIGERO:
                aro(Vector((s * 6.08, y - 0.06, z - 0.95)), Vector((0, 0, 1)), q, 0.08, Mat.HIERRO)
    chimenea(1, -8.7, 2.6, 21.1)
    chimenea(2, -20.1, 2.45, 20.9)
    for x, y, q, z1, capa in ((0, -14.1, 0.5, 17.0, True), (-2.9, -24.3, 0.45, 16.6, False)):
        z = techo_calderas(y)
        cil(q * 2.2, (x, y, z - 0.2), (x, y, z + 0.25), Mat.PLACA, 12, q * 1.9)
        cil(q, (x, y, z), (x, y, z1 - 0.3), Mat.PLACA, 12)
        if capa:
            cil(q * 1.5, (x, y, z1 - 0.7), (x, y, z1), Mat.PLACA, 12, q * 1.2)
    tubo([(-2.6, -13.2, 13.6), (-2.6, -13.2, 14.6), (-3.3, -13.6, 14.7)], 0.4, Mat.PLACA, "respiradero")


def torreta(y, z, sentido, elevacion, largo, e=1.0):
    """Torreta doble: una caja de frente y costados tumbados sobre un aro oscuro. largo: de los cañones, desde el frente."""
    f = lambda x, v, h: Vector((x * e, y + sentido * v * e, z + h * e))
    lados = 24 if P.LIGERO else 56
    cil(5.7 * e, f(0, 0, -0.6), f(0, 0, 0.55), Mat.HIERRO, lados)
    cil(5.2 * e, f(0, 0, 0.5), f(0, 0, 1.5), Mat.NEGRO, lados)
    antes = set(K._COL.objects)
    pie, techo = [(4.3, 4.2), (4.3, -6.3), (-4.3, -6.3), (-4.3, 4.2)], [(3.6, 1.3, 4.7), (3.5, -5.5, 5.1), (-3.5, -5.5, 5.1), (-3.6, 1.3, 4.7)]
    rejilla("torreta", [[f(a * 0.97, b * 0.97, 1.4) for a, b in pie], [f(*p, 1.75) for p in pie], [f(*p) for p in techo]], Mat.PLACA, True, True)
    for s in (1, -1):
        cara = [f(s * 4.33, 4.2, 1.75), f(s * 4.33, -6.3, 1.75), f(s * 3.53, -5.5, 5.12), f(s * 3.63, 1.3, 4.72)]
        caja(f(s * 3.4, -3.0, 3.4), f(s * 5.4, -4.9, 4.45), Mat.PLACA, "telemetro")
        p = chapa(*cara, 0.2, 0.55)
        cil(0.34 * e, p, p + Vector((s * 0.22, 0, 0.05)), Mat.HIERRO, 8, nombre="visor")
        if not P.LIGERO:
            for u in (0.36, 0.56):
                tubo([chapa(*cara, u, 0.02), chapa(*cara, u, 0.98)], 0.06, Mat.NEGRO, "costura")
                remaches([chapa(*cara, u + d, k / 6) for k in range(1, 6) for d in (0.03, -0.03)], 0.09)
    caja(f(-1.9, -2.6, 4.8), f(-0.9, -3.4, 5.2), Mat.HIERRO, "escotilla")
    caja(f(0.6, -3.4, 4.8), f(1.6, -4.2, 5.25), Mat.HIERRO, "escotilla")
    if not P.LIGERO:
        tapa = [f(a, b, h + 0.02) for a, b, h in techo]
        for u, v, u2, v2 in ((0.32, 0, 0.32, 1), (0, 0.5, 0.32, 0.5), (0.72, 0, 0.72, 1)):
            a, b = chapa(*tapa, u, v), chapa(*tapa, u2, v2)
            tubo([a, b], 0.05, Mat.NEGRO, "costura")
            remaches([a.lerp(b, (k + 0.5) / 7) + Vector((0, 0.35 * d, 0)) for k in range(7) for d in (1, -1)], 0.09)
    g = math.radians(elevacion)
    d = Vector((0, sentido * math.cos(g), math.sin(g)))
    sube = f(0, 1.3, 4.7) - f(0, 4.2, 1.75)
    n = 8 if P.LIGERO else 18
    for s in (1, -1):
        c = f(s * 1.45, 4.2, 1.75) + sube * 0.52
        ranura(c + Vector((0, sentido * 0.02, 0.02)), sube, 0.8 * e, 0.95 * e, 0.08)
        a = c - d * 1.2
        cil(0.66 * e, a, c + d * largo * 0.1, Mat.PLACA, n, 0.6 * e, "canon")
        cil(0.56 * e, a, c + d * largo * 0.4, Mat.PLACA, n, 0.5 * e, "canon")
        cil(0.6 * e, c + d * largo * 0.36, c + d * largo * 0.4, Mat.PLACA, n, nombre="canon")
        cil(0.42 * e, a, c + d * largo * 0.94, Mat.PLACA, n, 0.37 * e, "canon")
        canuto(c + d * largo * 0.93, c + d * largo, 0.45 * e, 0.27 * e, 0.8 * e, Mat.PLACA, n, "canon")
    movil("torreta", f(0, 0, 1.1), sentido, antes)


def casamata(s, y):
    """Barbeta que sale del costado y se apoya en el vientre, con una pieza ligera encima."""
    z = cubierta(y)
    planta = [(6.8, 3.5), (8.3, 3.4), (11.3, 1.8), (11.3, -1.8), (8.3, -3.4), (6.8, -3.5)]
    plato = lambda q, h: [(s * (6.8 + (x - 6.8) * q), y + v * q, h) for x, v in planta]
    rejilla("repisa", [plato(0.42, z - 4.6), plato(0.84, z - 3.5), plato(0.93, z - 2.7), plato(0.95, z - 0.5)], Mat.CHIMENEA, True, True)
    rejilla("repisa", [plato(1.0, z - 0.6), plato(1.0, z + 0.05)], Mat.PLACA, True, True)
    rejilla("repisa", [plato(0.93, z), plato(0.93, z + 0.12)], Mat.CUBIERTA, True, True)
    p = Vector((s * 8.7, y + 0.6, z))
    n = 12 if P.LIGERO else 28
    cil(2.45, p, p + Vector((0, 0, 0.45)), Mat.HIERRO, n)
    cil(2.1, p, p + Vector((0, 0, 0.75)), Mat.NEGRO, n)
    antes = set(K._COL.objects)
    perfil = [(-1.9, 0.65), (1.95, 0.65), (2.0, 1.8), (1.75, 2.6), (1.1, 3.2), (-1.2, 3.45), (-1.9, 3.0)]
    k = len(perfil)
    malla("casamata", [p + Vector((s * a, v, h)) for v, m in ((-1.75, 1), (1.75, 1)) for a, h in perfil], [tuple(range(k)), tuple(range(k, 2 * k))] + [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)], Mat.PLACA)
    for v in (-0.62, 0.62):
        ranura(p + Vector((s * 1.96, v, 2.0)), Vector((-s * 0.25, 0, 1)), 0.36, 0.5, 0.06)
        a = p + Vector((s * 1.5, v, 1.95))
        cil(0.27, a, a + Vector((s * 1.5, 0, 0)), Mat.PLACA, 6 if P.LIGERO else 12, 0.24)
        cil(0.18, a, a + Vector((s * 4.6, 0, 0)), Mat.PLACA, 6 if P.LIGERO else 12, 0.16)
    movil("antiprox", p + Vector((0, 0, 1.95)), 1, antes, -s * math.pi / 2)


def trastos():
    """Molinete, cadena y escotillas, donde los pone el dibujo."""
    n = 8 if P.LIGERO else 18
    z = cubierta(35)
    rejilla("molinete", [[(0.2 + a * q, 35.4 + b * q, z + h) for a, b in ((1.2, 1.3), (-1.2, 1.3), (-1.2, -1.3), (1.2, -1.3))] for q, h in ((1.0, -0.1), (1.0, 1.4), (0.82, 1.7))], Mat.PLACA, True, True)
    for y in (37.3, 33.5):
        cil(0.75, (-0.9, y, z + 0.6), (1.2, y, z + 0.6), Mat.HIERRO, n)
        for x in (-1.1, 1.2):
            cil(0.95, (x, y, z + 0.65), (x + 0.2, y, z + 0.65), Mat.PLACA, n)
    if not P.LIGERO:
        for k in range(9):  # la cadena, del molinete al ariete y el resto amontonado
            aro(Vector((-0.4 - 0.12 * k, 38.2 + 0.42 * k, z + 0.16)), Vector((0.8 * (k % 2), 0, 1)).normalized(), 0.3, 0.1, Mat.HIERRO, 10)
        for k in range(14):
            aro(Vector((4.4 + 0.35 * math.sin(2.4 * k), 34.0 + 0.36 * k, z + 0.2 + 0.18 * (k % 3))), Vector((math.sin(k), math.cos(1.7 * k), 1.2)).normalized(), 0.42, 0.14, Mat.HIERRO, 12)
    for x, y, a, b, mat in ((4.0, 26.9, 2.5, 2.9, Mat.CHIMENEA), (-2.4, 27.0, 3.2, 3.9, Mat.PLACA), (1.2, -55.6, 4.2, 4.4, Mat.PLACA)):
        t = cubierta(y)
        rejilla("escotilla", [[(x + u * a / 2 * q, y + v * b / 2 * q, t + h) for u, v in ((1, 1), (-1, 1), (-1, -1), (1, -1))] for q, h in ((1.0, -0.2), (1.0, 0.32), (0.86, 0.5))], mat, True, True)


# ---------------------------------------------------------------- escena

def nave():
    K.usar_coleccion(K.escena_nueva("Martillo"))
    F.materiales()
    piel(*casco())
    martillo()
    tubos()
    costuras()
    cubiertas()
    brasas()
    ojos_de_buey()
    popa()
    torre()
    calderas()
    trastos()
    torreta(15.3, 8.65, 1, 5.0, 11.2)
    torreta(-38.3, 10.05, -1, 11, 9.8, 0.96)
    for s in (1, -1):
        for y in CASAMATAS:
            casamata(s, y)
    F.cantos()


def ambiente(rng):
    for y in (-9, -20.3):
        F.humo((0, y, 20.9), 18, 4.0, y, 0.85)
        nt = bpy.data.materials["humo" if y == -9 else "humo.001"].node_tree  # bocanadas redondas: el ruido, sin estirar con la columna
        ruido = next(n for n in nt.nodes if n.type == "TEX_NOISE")
        mapa = nt.nodes.new("ShaderNodeMapping")
        mapa.inputs["Scale"].default_value = (1, 1, 3.4)
        nt.links.new(ruido.inputs["Vector"].links[0].from_socket, mapa.inputs[0])
        nt.links.new(mapa.outputs[0], ruido.inputs["Vector"])
    for s in (1, -1):
        for y in (13, 1, -34):
            lampara((s * 11.4, y, 1.0), 110, 0.8)
        lampara((s * 7.6, -15, 12), 60, 0.6)
    lampara((-52, 62, 26), 95000, 9.0, (1.0, 0.86, 0.72))
    chispas = [((rng.gauss(2, 4), 42 + rng.gauss(0, 5), 12 + rng.expovariate(0.25)), rng.uniform(0.05, 0.14)) for _ in range(26)]
    burbujas = []
    for x, y, z, alto in ((4.6, 36.5, 9, 17), (-2.9, -24.3, 16.6, 10), (0, -14, 17, 7), (0, -70, 8, 3)):
        for _ in range(70):
            k = rng.random() ** 1.4
            burbujas.append(((x + rng.gauss(0, 0.3 + k), y - 2 * k + rng.gauss(0, 0.3 + k), z + alto * k), rng.uniform(0.05, 0.22)))
    F.chispas_y_burbujas(chispas, burbujas)


def construir():
    nave()
    rng = random.Random(7)
    ambiente(rng)
    F.fondo(CAM, rng)


VISTAS = {"proa": ((-46, 108, 20), (0, 14, 4), 40), "popa": ((-72, -132, 46), (0, -18, 5), 42), "arriba": ((0, -11, 190), (0, -11, 0), 48)}


if __name__ == "__main__":
    principal(CAM, "martillo", VISTAS, construir)
