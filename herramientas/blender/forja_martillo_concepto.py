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
from mathutils import Vector

import kit_forja as K
import hadal_piezas as P
import forja_piezas as F
from calco import Camara
from kit_forja import TAU
from forja_piezas import aro, baranda, bloque, canon_costado, chimenea, lampara, linea, octo, pega, piel, remaches, respiradero, torreta
from hadal_piezas import Mat, caja, cil, interpola, malla, principal, rejilla, tubo

# El dibujo casi no tiene perspectiva: el punto de fuga sale muy lejos
CAM = Camara(1344, 756, (5500, -576), 52, (680, 480), 350)

# y, radio, altura del centro
VIENTRE = [(-58, 0.5, 3.4), (-52, 3.2, 2.8), (-46, 5.8, 2.2), (-40, 7.5, 1.8), (-33, 8.6, 1.5), (-26, 8.8, 1.4), (14, 8.8, 1.4), (19, 8.5, 1.4), (24, 7.6, 1.5), (28, 6.2, 1.5), (31, 4.4, 1.5), (32.5, 2.0, 1.5)]
# y, semiancho arriba, semiancho abajo, cubierta, fondo
OBRA = [(-69.2, 1.2, 0.5, 10.6, 8.4), (-66, 3.4, 0.7, 10.4, 5.4), (-61, 5.2, 1.0, 10.0, 3.0), (-55, 6.6, 1.5, 9.5, 0.0), (-47, 7.6, 3.0, 9.0, -1.8), (-43, 7.8, 5.0, 8.7, -1.5), (-33, 7.8, 7.0, 8.6, 0.5), (14, 7.8, 7.0, 8.4, 0.5),
        (20, 7.8, 4.8, 8.4, -6.6), (28, 7.6, 4.2, 8.4, -7.3), (36, 7.2, 3.4, 8.4, -7.0), (44, 6.6, 2.8, 8.4, -6.4)]
POPA_ALTA = -45.0   # desde aquí hacia popa el costado sube
PROA_ALTA = 24.0    # y desde aquí hacia proa
CASAMATAS = (-2.3, -19.6)
DY = 1.6            # la torre, desde su sitio en el eje


def cubierta(y):
    return interpola(OBRA, y)[2]


def manga(y):
    return interpola(OBRA, y)[0]


def amurada(y):
    """Lo que sube el costado por encima de la cubierta."""
    return 1.1 * max(min(1.0, max(0.0, (y - PROA_ALTA) / 1.6)), min(1.0, max(0.0, (POPA_ALTA - y) / 1.8)))


def en_casco(px, py):
    return F.en_casco(CAM, cubierta, px, py, -7.8, 43.0, -6.4)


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
        arco = [(8.6 - 4.0 * math.sin(math.pi * i / na), 1.2 + 4.2 * math.cos(math.pi * i / na)) for i in range(na + 1)]
        hueco = [(13.0, 7.6), (10.4, 6.4)] + arco + [(10.4, -4.1), (13.0, -5.3)]
        F.restar(o, rejilla("hueco", [[(s * x, y, z) for x, z in hueco] for y in (36, 60)], Mat.PLACA, True, True))
    o.data.shade_smooth()
    o.data.set_sharp_from_angle(angle=math.radians(32))
    for s in (1, -1):  # cartelas: los brazos nacen del casco, no quedan en el aire
        for z0, z1, dentro, y in ((6.45, 8.86, 6.7, 37.0), (-6.45, -4.15, 2.5, 35.4)):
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
    """Dos lanzatorpedos por banda, uno sobre otro, medio hundidos en una cuna que sale del casco dentro del hueco del ariete."""
    n = 12 if P.LIGERO else 28
    for s in (1, -1):
        cuna = [(3.0, 5.0), (5.5, 4.2), (6.5, 2.9), (6.5, -0.6), (5.5, -1.9), (3.0, -2.6)]
        rejilla("cuna_tubos", [[(s * x * q, y, z) for x, z in cuna] for y, q in ((30.6, 0.7), (35.0, 1.0), (BOCA_TUBO - 1.2, 1.0))], Mat.PLACA, True, True)
        for x, z in TUBOS:
            x *= s
            cil(1.3, (x, 34.6, z), (x, BOCA_TUBO - 0.2, z), Mat.PLACA, n, nombre="tubo_lanza")
            cil(1.3, (x, 34.8, z), (x - s * 0.5, 30.4, z), Mat.PLACA, n, 0.15, "tubo_cono")
            for y in (36.2, 40.6):
                cil(1.42, (x, y, z), (x, y + 0.6, z), Mat.HIERRO, n, nombre="zuncho")
            cil(1.42, (x, BOCA_TUBO - 0.7, z), (x, BOCA_TUBO, z), Mat.PLACA, n, nombre="brocal")
            cil(1.0, (x, BOCA_TUBO - 0.4, z), (x, BOCA_TUBO + 0.05, z), Mat.NEGRO, n, nombre="tubo_boca")


def costuras():
    if P.LIGERO:
        return
    puntos = []
    for y in (24, 5.6, -8.5, -19.2, -25, -41.5):
        r, z = interpola(VIENTRE, y)
        anillo = [(r + 0.03, k * TAU / 72) for k in range(72)]
        tubo([(q * math.sin(a), y, z + q * math.cos(a)) for q, a in anillo], 0.1, Mat.NEGRO, "costura", True)
        puntos += [(q * math.sin(a), y + s * 0.5, z + q * math.cos(a)) for q, a in anillo[::2] for s in (1, -1)]
    for s in (1, -1):
        linea([(24, 1.6), (-44, 1.6)], 0.08, Mat.NEGRO, "costura", s)
        puntos += [pega(s, 23 - 1.6 * k, 1.6 + d)[0] for k in range(41) for d in (0.45, -0.45)]
        for y in (29.8, 22.7):
            linea([(y, 8.0), (y, 2.0), (y + 2.2, -4.8)], 0.09, Mat.NEGRO, "costura", s)
            puntos += [pega(s, y + d, 7.6 - 1.3 * k)[0] for k in range(8) for d in (0.5, -0.5)]
        linea([(43, 5.6), (22.7, 5.6)], 0.08, Mat.NEGRO, "costura", s)
        puntos += [pega(s, 37.5 - 1.1 * k, 7.6)[0] for k in range(4)] + [pega(s, -47 - 2.2 * k, 7.8)[0] for k in range(6)]
        for y in (3, -12, -30, -44.5):
            linea([(y, 8.2), (y, 7.0)], 0.08, Mat.NEGRO, "costura", s)
    remaches(puntos)


def cubiertas():
    ys = sorted({-69 + 113 * i / (20 if P.LIGERO else 60) for i in range((20 if P.LIGERO else 60) + 1)} | {PROA_ALTA, PROA_ALTA + 1.6, POPA_ALTA, POPA_ALTA - 1.8})
    rejilla("cubierta", [[(s * max(0.05, manga(y) - 0.35), y, cubierta(y) + 0.05) for s in (1, 0, -1)] for y in ys], Mat.CUBIERTA)
    for s in (1, -1):
        for a, b in ((-69.3, POPA_ALTA), (PROA_ALTA, 41.6)):
            rejilla("amurada", [[(s * manga(y), y, cubierta(y) + h) for h in (-0.1, amurada(y))] for y in ys if a <= y <= b], Mat.PLACA, grosor=0.3)
        tubo([(s * manga(y), y, cubierta(y) + amurada(y) + 0.1) for y in ys if y <= 41.6], 0.18, Mat.PLACA, "borde")
        baranda([(s * (manga(y) - 0.1), y, cubierta(y) + amurada(y) + 0.1) for y in ys if y < PROA_ALTA])
    if not P.LIGERO:
        for x in (-6, -4.5, -3, -1.5, 0, 1.5, 3, 4.5, 6):
            tubo([(x, y, cubierta(y) + 0.05) for y in range(-54, 42, 4)], 0.035, Mat.NEGRO, "tabla")


def brasas():
    """Juntas del vientre al rojo: el calor de las calderas."""
    n = 8 if P.LIGERO else 24
    for y in (14.6, 2.4, -32.4):
        r, z = interpola(VIENTRE, y)
        for s in (1, -1):
            angulos = [math.radians(48 + 68 * i / n) for i in range(n + 1)]
            for q, grueso, mat, nombre in ((r - 0.4, 0.75, Mat.NEGRO, "junta"), (r + 0.06, 0.44, Mat.BRASA, "brasa")):
                tubo([(s * q * math.sin(a), y - 1.6 * math.sin(math.pi * i / n), z + q * math.cos(a)) for i, a in enumerate(angulos)],
                     [0.06 + grueso * math.sin(math.pi * i / n) for i in range(n + 1)], mat, nombre)


def ojos_de_buey():
    for s in (1, -1):
        for q in ((628, 453), (648, 447), (668, 443), (1015, 356), (1030, 352), (1045, 348)):
            p, n = pega(s, *en_casco(*q))
            cil(0.42, p - n * 0.2, p + n * 0.14, Mat.LUZ, 8 if P.LIGERO else 16, nombre="luz")
            aro(p + n * 0.08, n, 0.52, 0.13, Mat.COBRE)


def popa():
    for s in (1, -1):
        malla("quilla_balance", [(s * 6.6, 9, -4.6), (s * 9.6, 4, -5.2), (s * 9.6, -26, -5.0), (s * 6.6, -31, -4.4)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.6)
        malla("aleta_popa", [(s * 1.8, -41, -3.8), (s * 5.0, -45, -3.4), (s * 4.8, -53.5, -1.2), (s * 1.6, -54.5, 0.2)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.5)
        cil(0.42, (s * 3.6, -46, 0.6), (s * 3.6, -59, 1.6), Mat.PLACA, 8)
        cil(0.8, (s * 3.6, -56.8, 1.45), (s * 3.6, -59.6, 1.65), Mat.PLACA, 10, 0.5)
        tubo([(s * 3.6, -57.4, 1.6), (s * 2.0, -56.4, 5.0)], 0.42, Mat.PLACA, "arbotante")
        c = Vector((s * 3.6, -59.6, 1.65))
        for k in range(3):
            a = k * TAU / 3 + 0.3
            u, v = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            pala = [c + u * (1.5 + 1.25 * math.cos(b)) + v * 0.95 * math.sin(b) + Vector((0, 0.45 * math.sin(b), 0)) for b in (j * TAU / 8 for j in range(8))]
            malla("pala", pala, [tuple(range(8))], Mat.COBRE, grosor=0.2)
        cil(0.3, (s * 3.6, -59.4, 1.65), (s * 3.6, -60.8, 1.65), Mat.COBRE, 8, 0.1)
    malla("timon", [(0, -63.2, 5.6), (0, -67.6, 6.2), (0, -67.2, -1.4), (0, -63.8, -1.4)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.7)
    malla("deriva", [(0, -59.4, 9.8), (0, -66.8, 10.3), (0, -66.4, 17.2), (0, -63.4, 16.8)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.7)


# ---------------------------------------------------------------- cubierta

def torre():
    """Base de ocho lados, puente acristalado encima y una caseta a cada banda."""
    centro = lambda dy, tramos, mat, x, largo, nombre="torre": rejilla(nombre, [[(sx * x * q, dy + sy * largo * q, z) for sx, sy in ((1, 0.45), (0.45, 1), (-0.45, 1), (-1, 0.45), (-1, -0.8), (-0.8, -1), (0.8, -1), (1, -0.8))] for q, z in tramos], mat, True, True)
    centro(DY - 1.2, ((1.0, 8.3), (0.86, 13.5)), Mat.PLACA, 5.6, 7.0)
    centro(DY - 1.0, ((1.0, 13.5), (0.96, 15.9)), Mat.PLACA, 3.9, 4.6)
    centro(DY - 1.0, ((0.93, 15.8), (0.93, 16.9)), Mat.NEGRO, 3.9, 4.6)
    centro(DY - 1.0, ((1.0, 16.85), (1.0, 17.8), (0.94, 18.3)), Mat.PLACA, 3.9, 4.6)
    frente = [(s, y) for s, y in ((1, -0.4), (1, 0.45), (0.45, 1), (-0.45, 1), (-1, 0.45), (-1, -0.4))]
    for (a, b), (c, d) in zip(frente, frente[1:]):
        p, q = (Vector((x * 3.72, DY - 1.0 + y * 4.33, 16.36)) for x, y in ((a, b), (c, d)))
        for i in range(3):
            u, v = p.lerp(q, (i + 0.12) / 3), p.lerp(q, (i + 0.88) / 3)
            malla("luz_puente", [u - Vector((0, 0, 0.36)), v - Vector((0, 0, 0.36)), v + Vector((0, 0, 0.36)), u + Vector((0, 0, 0.36))], [(0, 1, 2, 3)], Mat.LUZ, grosor=0.14)
    octo(DY + 1.0, ((1.3, 18.2), (1.15, 20.2), (0.9, 20.6)), Mat.PLACA, "director")
    for s in (1, -1):
        caja((s * 3.0, DY - 5.6, 13.4), (s * 5.2, DY - 1.0, 16.9), Mat.PLACA, "caseta_senales")
        caja((s * 1.2 - 0.9, DY + 5.1, 8.4), (s * 1.2 + 0.9, DY + 5.6, 11.6), Mat.PLACA, "puerta") if s < 0 else None
        for k in range(3):
            caja((s * 5.15, DY - 4.8 + 0.9 * k, 14.2), (s * 5.3, DY - 4.4 + 0.9 * k, 15.4), Mat.NEGRO, "rejilla")
            cil(0.24, (s * 4.9, DY + 0.6 - 1.4 * k, 12.4), (s * 5.25, DY + 0.6 - 1.4 * k, 12.4), Mat.NEGRO, 8, nombre="ojo")
        cil(0.2, (s * 3.6, DY + 0.6, 14.0), (s * 5.6, DY + 5.4, 14.7), Mat.HIERRO, 6)
    y = -2.2
    cil(0.32, (0, y, 18), (0, y, 28.4), Mat.PLACA, 8, 0.12)
    tubo([(-1.7, y, 25.6), (1.7, y, 25.9)], 0.12, Mat.PLACA, "verga")
    for s in (1, -1):
        cil(0.14, (s * 1.6, y - 1.2, 18), (s * 1.4, y - 0.9, 21.4), Mat.PLACA, 6)
        tubo([(s * 1.4, y - 0.9, 21.4), (0, y, 26.8)], 0.045, Mat.HIERRO, "cable")


def calderas():
    """Caseta larga de paredes tumbadas con las dos chimeneas y sus rendijas al rojo."""
    malla("caseta", [(s * x, y, z) for z, x, a, b in ((8.4, 6.0, -26.6, -7.0), (13.4, 4.6, -25.6, -7.0)) for s, y in ((1, a), (1, b), (-1, b), (-1, a))],
          [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], Mat.CHIMENEA)
    costado = lambda s, y, z, fuera: Vector((s * (6.0 - 1.4 * (z - 8.4) / 5.0 + fuera), y, z))
    for s in (1, -1):
        for a, b in ((-9.4, -16.4), (-18.4, -23.0)):
            for q, h, mat, nombre in ((0.4, 0.05, Mat.NEGRO, "marco"), (0.24, 0.12, Mat.BRASA, "brasa")):
                malla(nombre, [costado(s, y, 12.0 + z, h) for y, z in ((a, q), (b, q), (b, -q), (a, -q))], [(0, 1, 2, 3)], mat, grosor=0.1)
        for k, y in enumerate((-10.2, -13.6, -15.4)):
            respiradero((s * 5.3, y, 9.0), s, 0.5, 2.2)
    for num, y in ((1, -8.8), (2, -20.1)):
        cil(3.3, (0, y, 13.3), (0, y, 13.8), Mat.PLACA, 20 if P.LIGERO else 40)
        chimenea(num, y, 13.4, 21.3, 2.6, 0.2, (4.0, -4.0, 0.0), False, False)
    cil(0.45, (0, -14.2, 13.4), (0, -14.2, 16.4), Mat.PLACA, 10)
    cil(0.7, (0, -14.2, 16.2), (0, -14.2, 17.0), Mat.PLACA, 10, 0.5)
    cil(0.5, (0, -25.0, 13.3), (0, -25.0, 15.4), Mat.PLACA, 10)


def casamata(s, y):
    """Barbeta de seis lados que cuelga del costado, con una pieza ligera encima."""
    z = 8.5
    planta = [(6.8, 3.3), (10.6, 3.3), (12.0, 1.6), (12.0, -1.6), (10.6, -3.3), (6.8, -3.3)]
    rejilla("repisa", [[(s * (6.8 + (x - 6.8) * q), y + v * q, h) for x, v in planta] for q, h in ((0.72, 4.9), (0.86, 5.4), (0.9, 7.7))], Mat.CHIMENEA, True, True)
    rejilla("repisa", [[(s * x, y + v, h) for x, v in planta] for h in (7.7, z)], Mat.CUBIERTA, True, True)
    p = Vector((s * 9.6, y, z))
    cil(2.2, p, p + Vector((0, 0, 0.4)), Mat.HIERRO, 20)
    canon_costado(p, s)


def trastos():
    for s in (1, -1):
        for y in (39.0, 34.5):
            for d in (-0.7, 0.7):
                cil(0.32, (s * 5.4, y + d, 8.4), (s * 5.4, y + d, 9.3), Mat.PLACA, 8)
    caja((-3.0, 32.6, 8.4), (-1.2, 35.4, 9.8), Mat.PLACA, "cabrestante")
    cil(0.7, (-3.4, 34, 9.2), (-0.8, 34, 9.2), Mat.HIERRO, 10)
    for k in range(5):
        cil(0.3, (2.4, 33.2 + k, 8.4), (2.4, 33.2 + k, 8.9), Mat.HIERRO, 6)
    for x, y, a, b, mat in ((3.6, 27.0, 2.6, 2.8, Mat.CHIMENEA), (-2.4, 26.2, 3.0, 4.2, Mat.PLACA), (0.5, -55.0, 3.6, 4.4, Mat.PLACA)):
        caja((x - a / 2, y - b / 2, cubierta(y)), (x + a / 2, y + b / 2, cubierta(y) + 0.45), mat, "escotilla")


# ---------------------------------------------------------------- escena

def nave():
    K.usar_coleccion(K.escena_nueva("Martillo"))
    F.materiales()
    piel(F.vientre(VIENTRE), F.obra(OBRA))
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
    torreta(14.8, 8.4, 1, 2, 7, 1.0, 0.82)
    torreta(-38.5, 8.7, -1, 2, 11, 1.0, 0.9)
    for s in (1, -1):
        for y in CASAMATAS:
            casamata(s, y)
    F.cantos()


def ambiente(rng):
    for y in (-9, -20.3):
        F.humo((0, y, 21.4), 18, 4.0, y, 0.85)
    for s in (1, -1):
        for y in (13, 1, -34):
            lampara((s * 11.4, y, 1.0), 110, 0.8)
        lampara((s * 7.6, -15, 12), 60, 0.6)
    lampara((-52, 62, 26), 95000, 9.0, (1.0, 0.86, 0.72))
    chispas = [((rng.gauss(2, 4), 42 + rng.gauss(0, 5), 12 + rng.expovariate(0.25)), rng.uniform(0.05, 0.14)) for _ in range(26)]
    burbujas = []
    for x, y, z, alto in ((1.5, 36, 9, 17), (0, -25, 15.6, 10), (0, -14, 17, 7), (0, -70, 6, 3)):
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
