"""Ascua de la Forja de Batis, copiada de su arte conceptual (la de los dos tubos a proa) con la misma cámara.

Referencia: biblia/referencias/forja-ascua-concepto.jpg. Maqueta de concepto; la versión del juego la saca forja_juego.py.
Uso: blender --background --factory-startup --python forja_ascua_concepto.py -- <carpeta> [muestras] [porcentaje] [vistas]
Vistas: concepto, bloques (en gris, sin efectos), proa, popa, arriba. Ejes: proa +Y, estribor +X, Z arriba; unas 6,4 u = 1 m.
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
from forja_piezas import lampara, linea, pega, piel, remaches
from hadal_piezas import Mat, caja, cil, interpola, malla, movil, principal, rejilla, tubo

CAM = Camara(1344, 756, (4500, -964), 48, (668, 399), 635)

# y, semiancho, altura del centro, semialto
CASCO = [(-41, 3.7, -0.2, 3.7), (-36, 4.6, -0.7, 4.5), (-31, 6.0, -1.4, 5.7), (-22, 8.0, -2.4, 7.0), (-10, 9.4, -3.1, 7.7), (4, 9.8, -3.3, 7.8), (18, 9.5, -2.8, 7.3), (30, 8.9, -1.8, 6.1), (38, 8.0, -0.9, 4.8), (43, 6.4, -0.4, 3.6)]
CUBIERTA = 7.4
# y, semiancho de la cubierta alta
CASETA = [(-30, 2.6), (-19, 5.4), (-6, 6.2), (8, 6.4), (18, 6.3), (30, 5.3), (39, 4.0)]


def semiancho(y):
    return interpola(CASETA, y)[0]


def casco():
    seg = 28 if P.LIGERO else 72
    ys = [e[0] for e in CASCO] if P.LIGERO else sorted({-41 + 84 * i / 60 for i in range(61)} | {e[0] for e in CASCO})
    filas = []
    for y in ys:
        w, z, h = interpola(CASCO, y)
        filas.append([(w * math.sin(a), y, z + h * math.cos(a)) for a in ((k + 0.5) * TAU / seg for k in range(seg))])
    return rejilla("casco", filas, Mat.PLACA, True, True, True)


def tubos():
    """Los dos lanzatorpedos: salen a proa como dos hocicos y se funden con el casco."""
    n = 16 if P.LIGERO else 48
    for s in (1, -1):
        x = s * 5.2
        cil(3.3, (s * 5.6, 20, -1.0), (x, 37, 0.2), Mat.PLACA, n, 3.75, "tubo_lanza")
        cil(3.75, (x, 37, 0.2), (x, 43.6, 0.3), Mat.PLACA, n, 3.5, "tubo_lanza")
        cil(3.75, (x, 43.4, 0.3), (x, 45.0, 0.3), Mat.PLACA, n, nombre="brocal")
        cil(3.75, (x, 45.0, 0.3), (x, 46.0, 0.3), Mat.PLACA, n, 3.2, "brocal")
        cil(2.5, (x, 45.6, 0.3), (x, 46.06, 0.3), Mat.NEGRO, n, nombre="tubo_boca")
        cil(1.5, (x, 45.8, 0.3), (x, 46.2, 0.3), Mat.HIERRO, n, 0.8, "torpedo")


def caseta():
    """Cubierta alta de lados casi rectos, con el frente tumbado entre los dos tubos."""
    ys = [y for y, _ in CASETA]
    filas = [[(s * (semiancho(y) + d), y, z) for s, d, z in ((-1, 1.0, 1.0), (-1, 0.0, CUBIERTA), (1, 0.0, CUBIERTA), (1, 1.0, 1.0))] for y in ys]
    filas = [[(-1.6, -38, 1.0), (-1.0, -37, 3.4), (1.0, -37, 3.4), (1.6, -38, 1.0)]] + filas + [[(-3.4, 45.2, 0.0), (-2.3, 45.4, 3.0), (2.3, 45.4, 3.0), (3.4, 45.2, 0.0)]]
    o = rejilla("caseta", filas, Mat.PLACA, False, True)
    return o


def tapas():
    """Costados más oscuros, cúpulas y rejillas de la cubierta alta."""
    ys = [y for y, _ in CASETA]
    for s in (1, -1):
        rejilla("costado", [[(s * (semiancho(y) + 0.1 + 1.0 * k), y, CUBIERTA - 0.35 - 5.6 * k) for k in (0.0, 0.82)] for y in ys], Mat.CASCO)
    for y, r, h in ((23.7, 3.0, 0.9), (-19.3, 3.6, 2.1)):
        n = 16 if P.LIGERO else 40
        cil(r, (0, y, CUBIERTA - 0.1), (0, y, CUBIERTA + 0.7), Mat.CHIMENEA, n, nombre="aro_cupula")
        filas = [[(r * 0.86 * math.cos(b) * math.sin(a), y + r * 0.86 * math.cos(b) * math.cos(a), CUBIERTA + 0.6 + h * math.sin(b)) for a in (k * TAU / n for k in range(n))] for b in (0, 0.5, 1.0, 1.4)]
        rejilla("cupula", filas, Mat.PLACA, True, True, True)
    if P.LIGERO:
        return
    for y in (31, 18.5, 5, -9):
        w = semiancho(y)
        tubo([(-w, y, CUBIERTA + 0.03), (w, y, CUBIERTA + 0.03)], 0.09, Mat.NEGRO, "costura")
        for s in (1, -1):
            tubo([(s * (w + 0.1), y, CUBIERTA), (s * (w + 0.95), y, 2.4)], 0.1, Mat.NEGRO, "costura")
    for s in (1, -1):
        tubo([(s * w, y, CUBIERTA + 0.02) for y, w in CASETA], 0.1, Mat.PLACA, "borde")
        for k in range(3):
            caja((s * 1.4 - 0.15 + 0.7 * k, 19.5, CUBIERTA), (s * 1.4 + 0.15 + 0.7 * k, 21.0 + k * 0.4, CUBIERTA + 0.08), Mat.NEGRO, "rejilla")


def costado_en(s, y, z, fuera=0.0):
    """Punto del costado de la cubierta alta."""
    return Vector((s * (semiancho(y) + (CUBIERTA - z) / 6.4 + 0.12 + fuera), y, z))


def ranura(p, q, alto, mat, nombre, fondo=0.16, s=1):
    """Ventana alargada de p a q, tumbada sobre el costado."""
    h = Vector((-s * alto * 0.15, 0, alto))
    malla(nombre, [p - h, q - h, q + h, p + h], [(0, 1, 2, 3)], mat, grosor=fondo)


def luces_del_casco():
    for s in (1, -1):
        for y in (36.0, 31.4, 23.8):
            ranura(costado_en(s, y + 1.3, 5.6), costado_en(s, y - 1.3, 5.6), 0.45, Mat.NEGRO, "marco", s=s)
            ranura(costado_en(s, y + 0.95, 5.6, 0.1), costado_en(s, y - 0.95, 5.6, 0.1), 0.2, Mat.LUZ, "luz", s=s)
        for y, z, largo in ((1.6, 5.4, 2.2), (0.9, 4.5, 2.2), (-10, 5.6, 1.6), (-20.4, 5.6, 0.5), (-22.4, 5.6, 0.5)):
            ranura(costado_en(s, y + largo, z), costado_en(s, y - largo, z), 0.28 if largo > 1 else 0.7, Mat.NEGRO, "rejilla", s=s)
        # Las calderas, a la vista por una fila de rejas en mitad del costado
        reja = lambda a, b, h, fuera, mat, nombre: malla(nombre, [pega(s, y, z, fuera)[0] for y, z in ((a, -2.6 - h), (b, -2.6 - h), (b, -2.6 + h), (a, -2.6 + h))], [(0, 1, 2, 3)], mat, grosor=0.16)
        for a, b in ((1.0, -5.4), (-5.4, -12.6)):
            reja(a, b, 0.95, 0.03, Mat.NEGRO, "marco")
        for a, b in ((0.2, -1.6), (-2.2, -4.6), (-6.0, -8.4), (-9.4, -11.6)):
            reja(a, b, 0.5, 0.14, Mat.BRASA, "brasa")
        reja(-15.6, -21.0, 0.6, 0.03, Mat.NEGRO, "marco")
        reja(-16.4, -20.2, 0.28, 0.14, Mat.BRASA, "brasa")
        for y in (5.4, 3.0):
            reja(y + 0.5, y - 0.5, 0.35, 0.08, Mat.BRASA, "brasa")


def torre():
    """Torreón de caras tumbadas que lleva la torreta."""
    base = [(-3.7, 9.6), (3.7, 9.6), (5.5, 5.0), (5.6, -5.0), (4.2, -11.4), (-4.2, -11.4), (-5.6, -5.0), (-5.5, 5.0)]
    alto = [(-2.8, 6.6), (2.8, 6.6), (4.5, 3.4), (4.6, -4.4), (3.3, -9.4), (-3.3, -9.4), (-4.6, -4.4), (-4.5, 3.4)]
    rejilla("torre", [[(x, y, z) for x, y in q] for q, z in ((base, CUBIERTA - 0.1), (alto, 12.0))], Mat.PLACA, True, True)
    cara = lambda a, b, u, h, fuera: Vector((*(Vector(base[a]).lerp(Vector(base[b]), u).lerp(Vector(alto[a]).lerp(Vector(alto[b]), u), h)), CUBIERTA + 4.6 * h)) + fuera
    for a, b, n in ((0, 1, (0, 0.72, 0.68)), (1, 2, (0.75, 0.42, 0.3)), (7, 0, (-0.75, 0.42, 0.3))):
        n = Vector(n).normalized()
        tramos = ((0.3, 0.7),) if a == 0 else ((0.3, 0.72),)
        for u, v in tramos:
            for m, h, fuera, mat, nombre in ((0.04, 0.13, 0.04, Mat.NEGRO, "marco"), (0.0, 0.075, 0.14, Mat.LUZ, "luz")):
                malla(nombre, [cara(a, b, q, 0.6 + g, n * fuera) for q, g in ((u - m, -h), (v + m, -h), (v + m, h), (u - m, h))], [(0, 1, 2, 3)], mat, grosor=0.12)
    if not P.LIGERO:
        for q, z in ((alto, 12.04),):
            tubo([(x, y, z) for x, y in q], 0.1, Mat.PLACA, "borde", True)
    cil(0.22, (0.0, -8.2, 11.8), (0.0, -8.2, 20.4), Mat.HIERRO, 8, 0.14, "mastil")
    cil(0.34, (0.0, -8.2, 20.3), (0.0, -8.2, 21.0), Mat.HIERRO, 8, nombre="mastil")
    cil(0.4, (-1.8, -8.8, 11.8), (-1.8, -8.8, 15.0), Mat.HIERRO, 8, 0.12, "mastil")


def torreta():
    """La mediana: un cañón en una torre de caras redondeadas."""
    y, z, n = -1.4, 12.0, 20 if P.LIGERO else 48
    cil(4.7, (0, y, z - 0.1), (0, y, z + 0.5), Mat.NEGRO, n)
    antes = set(K._COL.objects)
    planta = [(-2.2, 4.0), (2.2, 4.0), (3.9, 2.0), (4.1, -1.8), (2.6, -4.2), (-2.6, -4.2), (-4.1, -1.8), (-3.9, 2.0)]
    rejilla("torreta", [[(a * q, y + b * q, z + h) for a, b in planta] for q, h in ((1.0, 0.4), (0.99, 1.6), (0.84, 4.3), (0.6, 5.0))], Mat.PLACA, True, True)
    cil(1.5, (0, y - 0.3, z + 4.9), (0, y - 0.3, z + 5.4), Mat.PLACA, 12, 1.3, "escotilla")
    for s in (1, -1):
        cil(1.0, (s * 3.2, y, z + 2.3), (s * 4.15, y, z + 2.3), Mat.HIERRO, 12, nombre="rotula")
        cil(0.6, (s * 4.0, y, z + 2.3), (s * 4.25, y, z + 2.3), Mat.NEGRO, 10, nombre="rotula")
    malla("ranura", [(s * 1.05, y + v, z + h) for s in (1, -1) for v, h in ((4.08, 1.4), (3.5, 4.2), (2.4, 4.3), (2.4, 1.4))], [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], Mat.NEGRO)
    d = Vector((0, math.cos(0.05), math.sin(0.05)))
    a, m = Vector((0, y + 2.6, z + 3.0)), 10 if P.LIGERO else 20
    cil(0.95, a, a + d * 4.4, Mat.PLACA, m, 0.85, "canon")
    cil(0.62, a + d * 4.2, a + d * 11.6, Mat.PLACA, m, 0.55, "canon")
    cil(0.76, a + d * 11.2, a + d * 12.4, Mat.PLACA, m, nombre="canon")
    cil(0.42, a + d * 12.35, a + d * 12.45, Mat.NEGRO, m, nombre="canon")
    movil("torreta", (0, y, z + 0.4), 1, antes)


def aletas():
    for s in (1, -1):
        malla("aleta_proa", [(s * 6.8, 31.4, -1.4), (s * 6.8, 17.0, -1.4), (s * 18.0, 19.6, -1.7), (s * 18.4, 26.0, -1.7)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
        malla("aleta_popa", [(s * 4.4, -32.0, -0.5), (s * 3.4, -43.8, -0.5), (s * 12.4, -44.2, -0.5), (s * 13.4, -37.2, -0.5)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
    malla("deriva", [(0, -34.6, 2.4), (0, -45.0, 2.8), (0, -44.8, 12.6), (0, -39.8, 12.8)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
    malla("timon", [(0, -36.8, -3.6), (0, -45.2, -3.2), (0, -45.2, -11.4), (0, -41.0, -11.8)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
    malla("quilla", [(0, 32, -5.6), (0, 26, -9.6), (0, 15, -11.2), (0, 8, -10.4)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.8)


def tobera():
    n = 20 if P.LIGERO else 48
    for a, b, r, q in ((-40.8, -43.2, 3.9, 3.9), (-43.2, -45.6, 3.85, 3.85), (-45.6, -48.0, 3.9, 3.6)):
        cil(r, (0, a, -0.2), (0, b, -0.2), Mat.COBRE, n, q, "tobera")
        cil(3.95, (0, b + 0.15, -0.2), (0, b - 0.05, -0.2), Mat.NEGRO, n, nombre="tobera") if b > -48 else None
    cil(2.9, (0, -47.8, -0.2), (0, -48.06, -0.2), Mat.NUCLEO, n, nombre="nucleo_tobera")


def costuras():
    if P.LIGERO:
        return
    puntos = []
    for y in (36.6, 27, 13.5, 3.8, -4.0, -13.2, -23.0, -33.5):
        w, z, h = interpola(CASCO, y)
        tubo([((w + 0.03) * math.sin(a), y, z + (h + 0.03) * math.cos(a)) for a in (k * TAU / 72 for k in range(72))], 0.11, Mat.NEGRO, "costura", True)
        puntos += [((w + 0.02) * math.sin(a), y - 0.55, z + (h + 0.02) * math.cos(a)) for a in (k * TAU / 30 for k in range(30))]
    for s in (1, -1):
        for a, b in ((36, 4.2), (-12, -15), (-21.6, -39.5)):
            linea([(a, interpola(CASCO, a)[1] - 0.5), (b, interpola(CASCO, b)[1] - 0.5)], 0.1, Mat.NEGRO, "costura", s)
        for y in (24.5, 21, 40):
            tubo([(s * (6.8 + 11.4 * t), y if y < 30 else 31.2 - 5.0 * t, -0.93 - 0.3 * t) for t in (0.05, 0.95)] if y != 21 else [(s * 12, 28.4, -1.06), (s * 12, 18.4, -1.06)], 0.07, Mat.NEGRO, "costura")
    remaches(puntos, 0.12)


def nave():
    K.usar_coleccion(K.escena_nueva("Ascua"))
    F.materiales(((0.165, 0.118, 0.087), (0.088, 0.062, 0.046), 0.35))
    F._mate(Mat.PLACA, 0.42, 0.48)
    Mat.LUZ.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.09, 0.012, 1)
    piel(casco())
    tubos()
    caseta()
    tapas()
    luces_del_casco()
    torre()
    torreta()
    aletas()
    tobera()
    costuras()
    F.cantos()


def ambiente(rng):
    F.llamarada((0, -47.9, -0.2), 26, 3.4)
    lampara((0, -52, 0), 2600, 2.5)
    for s in (1, -1):
        lampara((s * 13, -3, -2.6), 160, 1.0)
    chispas = [(CAM.en(rng.gauss(290, 110), rng.uniform(210, 620), x=-10), rng.uniform(0.15, 0.4)) for _ in range(34)]
    burbujas = []
    for _ in range(80):
        k = rng.random() ** 1.4
        burbujas.append(((rng.gauss(0, 0.5 + 1.6 * k), -20 - 4 * k + rng.gauss(0, 0.5 + 1.6 * k), 10 + 20 * k), rng.uniform(0.1, 0.5)))
    F.chispas_y_burbujas(chispas, burbujas)


def construir():
    nave()
    rng = random.Random(9)
    ambiente(rng)
    F.fondo(CAM, rng)


VISTAS = {"proa": ((-52, 98, 32), (0, 6, 3), 40), "popa": ((-66, -112, 44), (0, -6, 2), 42), "arriba": ((0, -2, 165), (0, -2, 0), 48)}


if __name__ == "__main__":
    principal(CAM, "ascua", VISTAS, construir)
