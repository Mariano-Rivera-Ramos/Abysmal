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
CASCO = [(-41, 3.7, -0.2, 3.7), (-36, 4.8, -1.2, 5.2), (-31, 6.2, -2.0, 6.5), (-22, 8.1, -3.0, 7.8), (-10, 9.4, -3.3, 8.1), (4, 9.9, -3.6, 8.2), (18, 9.7, -3.3, 8.0), (30, 9.4, -2.5, 6.9), (38, 8.8, -1.7, 5.6), (43, 7.6, -1.2, 4.4), (45, 6.0, -1.0, 3.4)]
TECHO = 12.3  # del torreón
# y, semiancho y altura de la cubierta alta, que cae hacia popa
CASETA = [(-31, 4.6, 4.4), (-28, 5.4, 5.3), (-22, 6.3, 7.0), (-15, 7.0, 7.9), (-4, 7.4, 8.1), (8, 7.3, 8.0), (18, 6.8, 7.8), (27, 5.8, 7.5), (33, 4.9, 7.3), (37.4, 4.1, 7.2)]

MORRO = CASETA[-1]


def semiancho(y):
    return interpola(CASETA, y)[0]


def alto(y):
    return interpola(CASETA, y)[1]


def seccion(w, y, z, h, a):
    """Punto de la cuaderna: redonda por abajo y de hombros llenos por arriba."""
    s, c = math.sin(a), math.cos(a)
    p = 2 + 0.7 * min(1, max(0, (y + 30) / 14))
    r = (abs(s) ** p + c ** p) ** (-1 / p) if c > 0 else 1
    return (w * r * s, y, z + h * r * c)


def casco():
    seg = 28 if P.LIGERO else 72
    ys = [e[0] for e in CASCO] if P.LIGERO else sorted({-41 + 86 * i / 60 for i in range(61)} | {e[0] for e in CASCO})
    filas = []
    for y in ys:
        w, z, h = interpola(CASCO, y)
        filas.append([seccion(w, y, z, h, (k + 0.5) * TAU / seg) for k in range(seg)])
    return rejilla("casco", filas, Mat.PLACA, True, True, True)


def tubos():
    """Los dos lanzatorpedos: nacen del casco, salen a proa como dos hocicos y son huecos."""
    n = 18 if P.LIGERO else 56
    for s in (1, -1):
        pasos = [(14, 5.0, -2.6, 2.6), (22, 5.3, -1.4, 3.4), (30, 5.4, -0.4, 3.75), (37, 5.3, 0.1, 3.9), (42.6, 5.2, 0.3, 3.75), (42.9, 5.2, 0.3, 3.95), (44.9, 5.2, 0.3, 3.95), (46.0, 5.2, 0.3, 3.4), (46.0, 5.2, 0.3, 2.7), (45.3, 5.2, 0.3, 2.45), (43.0, 5.2, 0.3, 2.4)]
        rejilla("tubo_lanza", [[(s * x + r * math.sin(a), y, z + r * math.cos(a)) for a in (k * TAU / n for k in range(n))] for y, x, z, r in pasos[:9]], Mat.PLACA, True, False, True)
        rejilla("tubo_boca", [[(s * x + r * math.sin(a), y, z + r * math.cos(a)) for a in (k * TAU / n for k in range(n))] for y, x, z, r in pasos[8:]], Mat.NEGRO, True, False, True)
        cil(2.4, (s * 5.2, 42.6, 0.3), (s * 5.2, 43.2, 0.3), Mat.NEGRO, n, nombre="tubo_boca")
        cil(1.5, (s * 5.2, 43.0, 0.3), (s * 5.2, 45.3, 0.3), Mat.HIERRO, n, 0.7, "torpedo")
        if not P.LIGERO:
            for y, z, r in ((41.6, 0.27, 3.8), (35.8, 0.04, 3.9)):
                tubo([(s * 5.24 + r * math.sin(a), y, z + r * math.cos(a)) for a in (k * TAU / 48 for k in range(48))], 0.09, Mat.NEGRO, "costura", True)


def contorno(q, fuera, proa, ancho, dz=0.0):
    """Una planta de la cubierta alta: q estrecha los lados, proa es donde acaba el morro y ancho lo que mide allí."""
    lado = [(semiancho(y) * q + fuera, y, alto(y)) for y, _, _ in CASETA]
    z = MORRO[2]
    morro = [(ancho + (lado[-1][0] - ancho) * 0.75, MORRO[0] + (proa - MORRO[0]) * 0.45, z), (ancho, proa - 0.9, z), (ancho * 0.55, proa - 0.2, z), (0, proa, z)]
    medio = [(1.4 * q, -33.5, alto(-31) - 1.0)] + lado + morro
    return [(x, y, h + dz) for x, y, h in medio] + [(-x, y, h + dz) for x, y, h in medio[-2::-1]]


def caseta():
    """Cubierta alta de costados tumbados, techo algo abombado y un parabrisas curvo que baja entre los dos tubos."""
    pie = lambda fuera, proa, ancho, z: [(x, y, z) for x, y, _ in contorno(1, fuera, proa, ancho)]
    filas = [pie(1.5, 45.6, 3.0, -0.6), pie(1.0, 45.2, 3.1, 2.0)]
    filas += [[(x, y, z + (h - z) * u) for (x, y, z), (_, _, h) in zip(pie(fuera, proa, ancho, 2.0), contorno(1, 0, 40, 3))] for u, fuera, proa, ancho in ((0.4, 0.62, 44.2, 3.3), (0.75, 0.25, 42.4, 3.4))]
    filas += [contorno(1, 0.0, 40.2, 3.4), contorno(0.9, 0.0, 39.7, 3.1, 0.35), contorno(0.5, 0.0, 39.0, 1.8, 0.8)]
    rejilla("caseta", filas, Mat.PLACA, True)
    # El techo va por tiras de banda a banda: una sola cara enorme se hunde por el medio
    cima = filas[-1][:len(filas[-1]) // 2 + 1]
    rejilla("techo", [[(max(x, 0.01), y, z), (-max(x, 0.01), y, z)] for x, y, z in cima], Mat.PLACA)


def tapas():
    """Costados más oscuros, cúpulas y rejillas de la cubierta alta."""
    ys = [y for y, _, _ in CASETA if y > -30]
    for s in (1, -1):
        rejilla("costado", [[(s * (semiancho(y) + 0.16 + 1.0 * k), y, alto(y) - 0.35 - (alto(y) - 2.0) * k) for k in (0.0, 0.25, 0.6, 0.8)] for y in ys], Mat.CASCO)
    for y, r, h in ((23.2, 3.2, 0.7), (-20.0, 3.6, 2.0)):
        n = 16 if P.LIGERO else 40
        cil(r, (0, y, alto(y) - 1.4), (0, y, alto(y) + 1.25), Mat.CHIMENEA, n, nombre="aro_cupula")
        filas = [[(r * 0.86 * math.cos(b) * math.sin(a), y + r * 0.86 * math.cos(b) * math.cos(a), alto(y) + 1.15 + h * math.sin(b)) for a in (k * TAU / n for k in range(n))] for b in (0, 0.5, 1.0, 1.4)]
        rejilla("cupula", filas, Mat.PLACA, True, True, True)
    if P.LIGERO:
        return
    for y in (32, 13.5, 3.8, -13.2, -24.0):
        w, h = semiancho(y), alto(y)
        tubo([(q * w, y, h + d) for q, d in ((-1, 0.03), (-0.9, 0.38), (-0.5, 0.83), (0.5, 0.83), (0.9, 0.38), (1, 0.03))], 0.09, Mat.NEGRO, "costura")
        for s in (1, -1):
            tubo([(s * (w + 0.12), y, h), (s * (w + 0.9), y, 3.0)], 0.1, Mat.NEGRO, "costura")
    for s in (1, -1):
        tubo([(s * w, y, z + 0.02) for y, w, z in CASETA], 0.1, Mat.PLACA, "borde")
        for k in range(3):
            caja((s * 1.4 - 0.15 + 0.7 * k, 14.6, alto(16)), (s * 1.4 + 0.15 + 0.7 * k, 16.4 + k * 0.4, alto(16) + 0.9), Mat.NEGRO, "rejilla")


def costado_en(s, y, z, fuera=0.0):
    """Punto del costado de la cubierta alta."""
    return Vector((s * (semiancho(y) + (alto(y) - z) / (alto(y) - 2.0) + 0.12 + fuera), y, z))


def ranura(p, q, alto, mat, nombre, fondo=0.16, s=1):
    """Ventana alargada de p a q, tumbada sobre el costado."""
    h = Vector((-s * alto * 0.15, 0, alto))
    malla(nombre, [p - h, q - h, q + h, p + h], [(0, 1, 2, 3)], mat, grosor=fondo)


def luces_del_casco():
    for s in (1, -1):
        for y in (35.2, 31.2, 24.4):
            ranura(costado_en(s, y + 1.3, 5.6), costado_en(s, y - 1.3, 5.6), 0.45, Mat.NEGRO, "marco", s=s)
            ranura(costado_en(s, y + 0.95, 5.6, 0.1), costado_en(s, y - 0.95, 5.6, 0.1), 0.2, Mat.LUZ, "luz", s=s)
        for y, z, largo in ((1.6, 5.4, 2.2), (0.9, 4.5, 2.2), (-10, 5.6, 1.6), (-20.6, 5.0, 0.5), (-22.6, 4.8, 0.5)):
            ranura(costado_en(s, y + largo, z), costado_en(s, y - largo, z), 0.28 if largo > 1 else 0.7, Mat.NEGRO, "rejilla", s=s)
        # Las calderas, a la vista por una fila de rejas en mitad del costado
        reja = lambda a, b, h, fuera, mat, nombre: malla(nombre, [pega(s, y, z, fuera)[0] for y, z in ((a, -2.6 - h), (b, -2.6 - h), (b, -2.6 + h), (a, -2.6 + h))], [(0, 1, 2, 3)], mat, grosor=0.16)
        for a, b in ((1.0, -5.4), (-5.4, -10.0), (-10.0, -12.6)):
            reja(a, b, 0.95, 0.07, Mat.NEGRO, "marco")
        for a, b in ((0.2, -1.6), (-2.2, -4.6), (-6.0, -8.4), (-9.4, -11.6)):
            reja(a, b, 0.42, 0.22, Mat.BRASA, "brasa")
        reja(-15.6, -21.0, 0.6, 0.03, Mat.NEGRO, "marco")
        reja(-16.4, -20.2, 0.28, 0.14, Mat.BRASA, "brasa")
        for y in (5.4, 3.0):
            reja(y + 0.5, y - 0.5, 0.35, 0.08, Mat.BRASA, "brasa")


def ovalo(ancho, proa, popa, z, n):
    """Planta redondeada del torreón: más chata a los lados que una elipse."""
    fila = []
    for a in ((k + 0.5) * TAU / n for k in range(n)):
        c, s = math.cos(a), math.sin(a)
        r = (abs(c) ** 2.6 + abs(s) ** 2.6) ** (-1 / 2.6)
        fila.append((ancho * r * s, (proa + popa) / 2 + (proa - popa) / 2 * r * c, z))
    return fila


def torre():
    """Torreón de base ancha y redondeada, con paredes tumbadas, que lleva la torreta."""
    n, z = 16 if P.LIGERO else 64, alto(0) - 0.2
    medidas = lambda h: (6.6 - 1.7 * h, 9.2 - 2.6 * h, -13.0 + 3.2 * h, z + (TECHO - z) * h)
    rejilla("torre", [ovalo(*medidas(h), n) for h in (0.0, 1.0)] + [ovalo(4.6, 6.3, -9.5, TECHO + 0.15, n)], Mat.PLACA, True, True, not P.LIGERO)

    def cara(giro, h, fuera):
        ancho, proa, popa, q = medidas(h)
        c, s = math.cos(giro), math.sin(giro)
        r = (abs(c) ** 2.6 + abs(s) ** 2.6) ** (-1 / 2.6) * (1 if not P.LIGERO else 0.985)
        d = Vector((s, c * 0.8, 0.35)).normalized()
        return Vector((ancho * r * s, (proa + popa) / 2 + (proa - popa) / 2 * r * c, q)) + d * fuera

    for giro in (0.0, 0.76, -0.76):
        for ancho, h, fuera, mat, nombre in ((0.19, 0.125, 0.05, Mat.NEGRO, "marco"), (0.15, 0.065, 0.16, Mat.LUZ, "luz")):
            malla(nombre, [cara(giro + a, 0.55 + g, fuera) for a, g in ((-ancho, -h), (ancho, -h), (ancho, h), (-ancho, h))], [(0, 1, 2, 3)], mat, grosor=0.14)
    if not P.LIGERO:
        tubo(ovalo(*medidas(1.0), n), 0.1, Mat.PLACA, "borde", True)
        for giro in (0.33, 0.95, 1.6, 2.3):
            for s in (1, -1):
                tubo([cara(s * giro, 0.02, 0.02), cara(s * giro, 0.98, 0.02)], 0.09, Mat.NEGRO, "costura")
    cil(0.24, (0.0, -8.6, TECHO - 0.2), (0.0, -8.6, 21.0), Mat.HIERRO, 8, 0.16, "mastil")
    cil(0.38, (0.0, -8.6, 20.8), (0.0, -8.6, 21.6), Mat.HIERRO, 8, nombre="mastil")
    cil(0.42, (0.0, -10.4, alto(0)), (0.0, -10.4, 15.8), Mat.HIERRO, 8, 0.12, "mastil")


def torreta():
    """La mediana: un cañón en una torre de caras redondeadas."""
    y, z, n = -0.4, TECHO + 0.1, 20 if P.LIGERO else 48
    cil(4.75, (0, y, z - 0.2), (0, y, z + 0.5), Mat.NEGRO, n)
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
    cil(0.62, a + d * 4.2, a + d * 12.2, Mat.PLACA, m, 0.55, "canon")
    cil(0.76, a + d * 11.8, a + d * 13.0, Mat.PLACA, m, nombre="canon")
    cil(0.42, a + d * 12.95, a + d * 13.05, Mat.NEGRO, m, nombre="canon")
    movil("torreta", (0, y, z + 0.4), 1, antes)


def aletas():
    for s in (1, -1):
        malla("aleta_proa", [(s * 7.4, 33.0, -1.5), (s * 7.4, 17.4, -1.5), (s * 20.6, 22.0, 0.2), (s * 20.9, 29.0, 0.2)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
        malla("aleta_popa", [(s * 4.4, -32.0, -0.5), (s * 3.4, -43.8, -0.5), (s * 12.4, -44.2, -0.5), (s * 13.4, -37.2, -0.5)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
    malla("deriva", [(0, -32.6, 2.4), (0, -45.0, 2.8), (0, -44.9, 12.5), (0, -39.7, 13.0)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
    malla("timon", [(0, -35.4, -3.6), (0, -45.5, -3.2), (0, -45.6, -11.9), (0, -41.0, -11.8)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.9)
    malla("quilla", [(0, 32, -7.5), (0, 27, -11.0), (0, 21, -12.7), (0, 14, -12.6), (0, 7, -10.8)], [(0, 1, 2, 3, 4)], Mat.PLACA, grosor=0.8)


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
        tubo([seccion(w + 0.03, y, z, h + 0.03, k * TAU / 72) for k in range(72)], 0.11, Mat.NEGRO, "costura", True)
        puntos += [seccion(w + 0.02, y - 0.55, z, h + 0.02, k * TAU / 30) for k in range(30)]
    for s in (1, -1):
        for a, b in ((36, 4.2), (-12, -15), (-21.6, -39.5)):
            linea([(a, interpola(CASCO, a)[1] - 0.5), (b, interpola(CASCO, b)[1] - 0.5)], 0.1, Mat.NEGRO, "costura", s)
        for y in (24.5, 21, 40):
            tubo([(s * (7.4 + 13.3 * t), y if y < 30 else 32.6 - 4.0 * t, -1.02 + 1.7 * t) for t in (0.2, 0.95)] if y != 21 else [(s * 13.6, 30.2, -0.2), (s * 13.6, 20.6, -0.2)], 0.07, Mat.NEGRO, "costura")
    remaches(puntos, 0.12)


def nave():
    K.usar_coleccion(K.escena_nueva("Ascua"))
    F.materiales(((0.165, 0.118, 0.087), (0.088, 0.062, 0.046), 0.25), ((0.062, 0.05, 0.042), (0.026, 0.021, 0.018), 0.25))
    F._mate(Mat.PLACA, 0.42, 0.48)
    Mat.LUZ.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.09, 0.012, 1)
    Mat.BRASA.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.17, 0.02, 1)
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
