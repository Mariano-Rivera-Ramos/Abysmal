"""Sepulcro del Coro de Hadal, copiado de su arte conceptual con la misma cámara.

Referencia: PF facciones/referencias/hadal-sepulcro-concepto.jpg. Maqueta de concepto, no modelo de producción.
Uso: blender --background --factory-startup --python hadal_sepulcro.py -- <carpeta> [muestras] [porcentaje] [vistas]
Vistas: concepto, bloques (en gris, sin efectos), proa, popa, arriba. Ejes: proa +Y, estribor +X, Z arriba; unas 100 u de eslora.
En el dibujo se ve babor (-X). Las posiciones salen de sus píxeles: CAM.en(px, py, x=plano).
"""
import math
import os
import random
import sys

_AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [_AQUI, os.path.join(_AQUI, "concepto")]
import kit_forja as K  # carga bpy, y sin él no hay mathutils
from mathutils import Vector

from kit_forja import TAU
from calco import Camara
from hadal_piezas import (Mat, caja, carambanos, cil, farolillo, interpola, lamina, luces, malla, materiales, movil, nieve_marina,
                          principal, rejilla, torreta, tubo)

# Los dos puntos de fuga del dibujo (eslora y manga) dan unos 75 mm y 48 grados.
CAM = Camara(1344, 756, (3900, -330), 48, (640, 440), 234)

# y, semiancho de cubierta, cubierta, semiancho del hombro, hombro, semiancho del costado, canto bajo, semiancho del fondo, fondo
CASCO = [(-58, 5.6, 8.6, 7.2, 6.4, 7.2, 0.5, 3.0, -4.5), (-50, 6.4, 8.9, 8.6, 6.0, 8.8, -1.0, 4.0, -7.6), (-36, 6.7, 9.1, 9.6, 5.6, 9.9, -2.0, 4.8, -9.2),
         (0, 6.8, 9.2, 9.8, 5.8, 10.2, -2.0, 5.2, -9.4), (20, 6.6, 9.0, 9.2, 5.6, 9.5, -2.2, 4.8, -9.2), (25, 6.0, 9.0, 8.0, 5.4, 8.0, -2.4, 4.4, -9.0), (28, 3.6, 8.8, 4.0, 5.0, 3.9, -2.4, 3.2, -9.0), (35, 2.6, 8.8, 3.0, 5.0, 3.0, -2.4, 2.6, -9.0)]


def seccion(y, fuera=0.0):
    a, za, b, zb, c, zc, d, zd = interpola(CASCO, y)
    medio = [(a + fuera, za), (a + fuera, za - 1.9), (b + fuera, zb), (c + fuera, zc), (d + fuera, zd - fuera)]
    return medio + [(-x, z) for x, z in reversed(medio)]


def cubierta(y):
    return interpola(CASCO, y)[1]



def prisma(contorno, z0, z1, mat, merma=1.0, nombre="bloque", centro=None):
    """Bloque a partir de su planta (x, y); arriba se encoge con merma hacia su centro."""
    n = len(contorno)
    cx, cy = centro or (sum(p[0] for p in contorno) / n, sum(p[1] for p in contorno) / n)
    return rejilla(nombre, [[(x, y, z0) for x, y in contorno], [(cx + (x - cx) * merma, cy + (y - cy) * merma, z1) for x, y in contorno]], mat, True, True)


def rect(x0, x1, y0, y1, chaflan=0.0):
    k = chaflan
    if not k:
        return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    return [(x0 + k, y0), (x1 - k, y0), (x1, y0 + k), (x1, y1 - k), (x1 - k, y1), (x0 + k, y1), (x0, y1 - k), (x0, y0 + k)]


# ---------------------------------------------------------------- casco

def casco(rng):
    ys = [-58 + 93 * i / 46 for i in range(47)]
    rejilla("casco", [[(x, y, z) for x, z in seccion(y)] for y in ys], Mat.CASCO, True, True)
    # Chapas gruesas atornilladas al casco: cada una sobresale distinto, y las juntas quedan en sombra
    cortes = [-57.5, -50.5, -44, -37, -3, 6.5, 14.5, 24.0]
    for a, b in zip(cortes, cortes[1:]):
        if a == -37:
            continue
        for s in (1, -1):
            for i, j in ((1, 2), (2, 3), (3, 4)):
                v = rng.uniform(0.18, 0.5)
                filas = []
                for y in (a + 0.18, b - 0.18):
                    p, q = seccion(y, v)[i], seccion(y, v)[j]
                    filas.append([(s * (p[0] + (q[0] - p[0]) * f), y, p[1] + (q[1] - p[1]) * f) for f in (0.04, 0.96)])
                malla("chapa", [*filas[0], *filas[1]], [(0, 1, 3, 2)], Mat.BLINDAJE if rng.random() < 0.3 else Mat.CASCO, grosor=0.4)
    for a, b in ((8, 24), (-57, -36)):
        borde = [a + (b - a) * i / 8 for i in range(9)]
        rejilla("cubierta", [[(s * (interpola(CASCO, y)[0] - 0.5), y, cubierta(y) + 0.1) for s in (1, 0, -1)] for y in borde], Mat.TERRAZA)
    for y, x, w, l in ((21, -3.6, 1.9, 3.0), (21, 1, 2.0, 2.6), (16.5, -3.4, 2.2, 2.4), (16, 2.6, 2.4, 3.2), (11.5, -4.6, 1.2, 2.8), (12, 4.6, 1.2, 2.0)):
        caja((x - w, y - l / 2, cubierta(y)), (x + w, y + l / 2, cubierta(y) + 0.38), Mat.PIEDRA if x > 0 else Mat.TERRAZA, "escotilla")
    for s in (1, -1):
        cil_y = [0.4 + 1.35 * k for k in range(5)]
        caja((s * 6.2, -0.8, 7.2), (s * 7.15, 7.0, 9.35), Mat.MURO, "cajon")
        for y in cil_y:
            cil(0.46, (s * 7.05, y, 8.2), (s * 7.2, y, 8.2), Mat.NEGRO, 14, nombre="porta")
        linea = [(s * interpola(CASCO, y)[0], y, cubierta(y) + 0.05) for y in (24, 20, 16, 12, 8)]
        carambanos(linea, 9, 2.4, rng, 0.2)
        carambanos([(s * seccion(y, 0.4)[3][0], y, seccion(y)[3][1] - 1.2) for y in (24, 16, 8, 0)], 5, 2.6, rng, 0.2)
        carambanos([(s * seccion(y, 0.3)[2][0], y, seccion(y)[2][1]) for y in (-56, -50, -44, -38)], 9, 2.2, rng, 0.2)
        baranda_recta([(s * 6.0, y, cubierta(y)) for y in (25, 21, 17, 13)])
        baranda_recta([(s * 6.0, y, cubierta(y)) for y in (-38, -42, -46, -50, -54)])
        for y in (-39.5, -44.5, -49.5, -54):
            # Tornapuntas inclinadas del hombro de popa
            p, q = seccion(y)[1], seccion(y, 0.5)[2]
            tubo([(s * (p[0] - 0.2), y - 0.6, p[1] + 1.9), (s * (p[0] + 0.6), y - 0.4, p[1] - 0.2), (s * q[0], y + 0.8, q[1])], 0.34, Mat.PIEDRA)
    # Quilla y pie de proa
    prisma([(-1.2, -50), (1.2, -50), (2.0, -30), (2.0, 20), (-2.0, 20), (-2.0, -30)], -10.6, -9.0, Mat.CASCO)
    rejilla("pie_de_proa", [[(s * w, y, z) for s, z in ((1, -4), (1, zb), (-1, zb), (-1, -4))] for y, w, zb in ((13, 4.6, -9.8), (15.5, 5.3, -11.0), (28, 4.8, -11.2), (34, 2.6, -10.9))], Mat.BLINDAJE, True, True)
    carambanos([(-2.6, 35, -10.8), (-4.6, 28, -11), (-5.2, 20, -10.9)], 8, 3.0, rng, 0.22)
    carambanos([(0, y, -10.4) for y in (8, -20)], 5, 2.6, rng, 0.22)


def baranda_recta(ps):
    for h in (0.6, 1.2):
        tubo([(x, y, z + h) for x, y, z in ps], 0.07, Mat.PIEDRA)
    for x, y, z in ps:
        tubo([(x, y, z), (x, y, z + 1.2)], 0.08, Mat.PIEDRA)


# ---------------------------------------------------------------- proa en cruz

def proa(rng):
    # Brazos: una losa recortada, con el arco de abajo que muere en el tronco
    arco_bajo = [(9.4 - 6.2 * math.sin(t), 3.0 - 5.0 * (1 - math.cos(t))) for t in (i * math.pi / 2 / 7 for i in range(8))]
    medio = [(12.8, 9.4), (13.5, 8.7), (13.5, 3.7), (12.9, 3.1)] + arco_bajo
    contorno = medio + [(-x, z) for x, z in reversed(medio)]
    lamina(contorno, 29.9, 7.4, Mat.CASCO, "brazos")
    lamina([(x * 0.93, 6.2 + (z - 6.2) * 0.86) for x, z in medio[:4]] + [(-x * 0.93, 6.2 + (z - 6.2) * 0.86) for x, z in reversed(medio[:4])], 29.9, 8.0, Mat.CASCO, "frente")
    for s in (1, -1):
        caja((s * 4.4, 26.6, 9.3), (s * 8.0, 33.2, 9.75), Mat.PIEDRA, "tapa")
        caja((s * 8.3, 26.6, 9.3), (s * 12.0, 33.2, 9.65), Mat.PIEDRA, "tapa")
        caja((s * 13.3, 27.2, 4.3), (s * 13.8, 32.6, 8.5), Mat.CASCO, "costado")
        caja((s * 5.0, 33.6, 6.2), (s * 5.5, 34.05, 7.9), Mat.NEGRO, "ranura")
    # Tronco: roda estrecha con las caras achaflanadas, que abajo se adelanta en espolón
    tronco = [(9.7, 1.9, 3.7, 37.4, 33.0), (4.0, 1.7, 3.5, 37.0, 33.0), (-1.0, 1.5, 3.2, 37.3, 32.5), (-3.2, 1.6, 3.3, 37.9, 32.0), (-6.4, 2.1, 3.7, 40.2, 34.0), (-7.4, 2.0, 3.7, 40.0, 34.0), (-10.8, 0.9, 3.3, 36.8, 31.0)]
    rejilla("roda", [[(-a, yf, z), (a, yf, z), (b, yl, z), (b, 24, z), (-b, 24, z), (-b, yl, z)] for z, a, b, yf, yl in tronco], Mat.PIEDRA, True, True)
    tubo([(-1.8, 37.95, -3.2), (1.8, 37.95, -3.2), (3.5, 32.0, -3.2)], 0.12, Mat.NEGRO)
    tubo([(-1.8, 37.95, -3.2), (-3.5, 32.0, -3.2)], 0.12, Mat.NEGRO)
    # Cabeza de la cruz: bloque alto con la cara delantera en cuña
    rejilla("cabeza", [[(-x, y, z) for y, z in p] for x, p in ((-4.0, ((23, 9.0), (23, 10.8), (33.4, 11.0), (35.2, 9.2))), (-2.2, ((23, 9.0), (23, 11.6), (34.6, 11.8), (38.0, 9.4))), (2.2, ((23, 9.0), (23, 11.6), (34.6, 11.8), (38.0, 9.4))), (4.0, ((23, 9.0), (23, 10.8), (33.4, 11.0), (35.2, 9.2))))], Mat.PIEDRA, True, True)
    for s in (1, -1):
        esquina = [(s * 4.6, 33.7, 9.5), (s * 8.5, 33.7, 9.4), (s * 13.4, 33.6, 9.2), (s * 13.6, 30, 9.2), (s * 13.6, 26.6, 9.2)]
        carambanos(esquina, 24, 3.4, rng, 0.36)
        carambanos([(s * 12.6, 33.4, 3.4), (s * 12.7, 29, 3.2), (s * 9.5, 33.5, 3.1)], 10, 5.2, rng, 0.32)
        carambanos([(s * 6.5, 33.5, 3.0), (s * 9, 33.5, 3.1)], 3, 2.0, rng, 0.2)


# ---------------------------------------------------------------- costados

def bulbo(rng):
    """Cajón ancho del centro: nicho con escala a proa, puertas y las barbetas de las torretas pequeñas."""
    for s in (1, -1):
        for a, b, x, extra in ((-14.5, -3.5, 11.9, 0.0), (-25.2, -14.7, 11.6, 0.25), (-35, -25.4, 11.9, 0.1)):
            perfil = [(6.0, 6.6), (7.6, 6.4 + extra), (x, 3.2 + extra), (x, -3.8), (x - 3.4, -8.8), (4.5, -9.9), (4.5, 0)]
            lamina([(s * p, z) for p, z in perfil], (a + b) / 2, b - a, Mat.CASCO, "bulbo")
            caja((s * (x - 0.3), a + 0.6, 2.7 + extra), (s * (x + 0.18), b - 0.6, 2.3 + extra), Mat.PIEDRA, "cornisa")
            carambanos([(s * (x + 0.1), a, 3.1), (s * (x + 0.1), b, 3.1)], 5, 1.9, rng, 0.2)
            carambanos([(s * (x - 3.0), a, -8.4), (s * (x - 3.0), b, -8.4)], 3, 3.4, rng, 0.24)
        # Nicho de la escala: marco, fondo negro y peldaños
        marco = [(7.9, 6.0), (11.7, 3.0), (11.7, -3.6), (8.6, -8.2), (7.9, -8.2)]
        for p, q in zip(marco, marco[1:] + marco[:1]):
            tubo([(s * p[0], -3.2, p[1]), (s * q[0], -3.2, q[1])], 0.36, Mat.PIEDRA)
        lamina([(s * x, z) for x, z in marco], -3.44, 0.1, Mat.NEGRO, "nicho")
        for k in range(5):
            tubo([(s * 8.1, -2.9, 1.9 - 1.45 * k), (s * 11.5, -2.9, 1.9 - 1.45 * k)], 0.17, Mat.TERRAZA)
        # Puertas, registros y el ojo de babor
        for y, w, z0, z1, x in ((-9.3, 1.9, -2.2, 1.4, 11.9), (-19.6, 3.0, -2.6, 2.2, 11.6), (-23.6, 0.7, -2.2, 0.2, 11.6)):
            caja((s * (x - 0.1), y - w, z0), (s * (x + 0.3), y + w, z1), Mat.PIEDRA, "marco")
            caja((s * x, y - w * 0.84, z0 + 0.35), (s * (x + 0.42), y + w * 0.84, z1 - 0.35), Mat.CASCO, "puerta")
        tubo([(s * 12.05, -30.2 + math.cos(a) * 1.05, 0.7 + math.sin(a) * 1.05) for a in (k * TAU / 20 for k in range(20))], 0.27, Mat.PIEDRA, ciclico=True)
        cil(0.9, (s * 11.85, -30.2, 0.7), (s * 12.0, -30.2, 0.7), Mat.NEGRO, 18)
        for y, z in ((-11.0, 7.6), (-24.6, 7.9)):
            prisma(rect(s * 7.9 - 2.8, s * 7.9 + 2.8, y - 3.0, y + 3.0, 0.8), 3.6, z, Mat.CASCO, 0.97, "barbeta")
            carambanos([(s * 10.6, y - 2.6, z), (s * 10.6, y + 2.6, z), (s * 8, y + 3, z)], 4, 1.7, rng, 0.18)
            torreta_chica((s * 7.9, y, z))
        # Farol colgado del costado
        p = Vector((s * 11.9, 7.3, 2.7))
        farolillo(p, 1.15, 3.0, 1300)
        cil(1.45, p + Vector((0, 0, 1.5)), p + Vector((0, 0, 2.6)), Mat.HIERRO, 6, 0.3)
        cil(0.25, p - Vector((0, 0, 2.6)), p - Vector((0, 0, 1.5)), Mat.HIERRO, 6, 1.2)
        tubo([p + Vector((0, math.sin(a) * 0.5, 3.1 + math.cos(a) * 0.5)) for a in (k * TAU / 12 for k in range(12))], 0.13, Mat.HIERRO, ciclico=True)
        tubo([p + Vector((0, 0, 3.6)), p + Vector((-s * 1.0, 0, 4.0)), p + Vector((-s * 2.6, 0, 3.4))], 0.2, Mat.PIEDRA)


def torreta_chica(p):
    """Torreta redonda de un cañón, mirando a popa."""
    p = Vector(p)
    cil(2.4, p, p + Vector((0, 0, 0.5)), Mat.NEGRO, 24)
    antes = set(K._COL.objects)
    rejilla("torreta_chica", [[p + Vector((math.sin(a) * r, math.cos(a) * r, z)) for a in (k * TAU / 12 for k in range(12))] for r, z in ((2.0, 0.45), (2.15, 1.5), (1.7, 2.6), (0.9, 3.0))], Mat.PIEDRA, True, True)
    d = Vector((0, -1, 0.05)).normalized()
    caja(p + Vector((-0.6, -2.4, 0.9)), p + Vector((0.6, -1.2, 2.3)), Mat.NEGRO, "tronera")
    cil(0.42, p + Vector((0, -1.8, 1.6)), p + Vector((0, -1.8, 1.6)) + d * 2.0, Mat.CASCO, 12)
    cil(0.27, p + Vector((0, -1.8, 1.6)), p + Vector((0, -1.8, 1.6)) + d * 4.6, Mat.CASCO, 12)
    movil("antiprox", p, -1, antes)


# ---------------------------------------------------------------- superestructura

def castillo(rng):
    # Pirámide de la base
    prisma([(-3.4, -1.5), (3.4, -1.5), (6.2, -4.6), (6.2, -17.5), (-6.2, -17.5), (-6.2, -4.6)], 8.9, 14.2, Mat.CASCO, 0.8, "base", (0, -10.5))
    for s in (1, -1):
        tubo([(s * 3.4, -1.5, 9.1), (s * 2.75, -3.3, 14.2)], 0.34, Mat.PIEDRA)
        tubo([(s * 6.2, -4.6, 9.1), (s * 5.0, -5.8, 14.2)], 0.34, Mat.PIEDRA)
        caja((s * 5.4, -14.2, 10.8), (s * 6.2, -9.0, 13.2), Mat.PIEDRA, "panel")
        for k in range(3):
            cil(0.32, (s * 6.1, -10.2 - 1.3 * k, 12), (s * 6.3, -10.2 - 1.3 * k, 12), Mat.NEGRO, 12)
        cil(0.55, (s * 1.7, -2.6, 13.4), (s * 1.75, -1.9, 13.6), Mat.NEGRO, 14)
        for k in range(3):
            malla("contrafuerte", [(s * 0.9 * k, -0.6, 9), (s * 0.9 * k, -2.6, 13.6), (s * 0.9 * k, -2.9, 9)], [(0, 1, 2)], Mat.PIEDRA, grosor=0.3)
    # Puente: pasarela con aberturas, banda de ventanas y visera nevada
    planta_puente = rect(-5.4, 5.4, -14.2, -5.2, 1.0)
    prisma(planta_puente, 13.8, 15.7, Mat.CASCO, 1.0, "pasarela")
    prisma(rect(-5.75, 5.75, -14.4, -4.85, 1.0), 15.6, 16.0, Mat.PIEDRA)
    prisma(rect(-5.1, 5.1, -14.0, -5.5, 1.0), 15.9, 17.8, Mat.MURO, 1.0, "puente")
    prisma(rect(-5.8, 5.8, -14.6, -4.8, 1.0), 17.7, 18.7, Mat.PIEDRA, 0.95, "visera")
    for k in range(7):
        x = -3.7 + 7.4 * k / 6
        caja((x - 0.42, -5.6, 16.2), (x + 0.42, -5.4, 18.25), Mat.VENTANA, "ventana")
        caja((x - 0.4, -5.3, 14.3), (x + 0.4, -5.1, 15.2), Mat.NEGRO, "abertura")
    for s in (1, -1):
        for k in range(6):
            y = -6.9 - 1.25 * k
            caja((s * 5.0, y - 0.42, 16.2), (s * 5.2, y + 0.42, 18.25), Mat.VENTANA, "ventana")
            caja((s * 5.3, y - 0.35, 14.3), (s * 5.5, y + 0.35, 15.2), Mat.NEGRO, "abertura")
        caja((s * 5.2, -17.6, 14.4), (s * 6.5, -14.4, 17.4), Mat.PIEDRA, "cofa")
        caja((s * 6.4, -17.0, 15.2), (s * 6.65, -15.0, 16.8), Mat.NEGRO, "cofa_hueco")
        carambanos([(s * 5.7, -14, 17.9), (s * 5.7, -5.8, 17.9), (s * 4.7, -4.9, 17.9), (0, -4.9, 17.9)], 8, 0.9, rng, 0.13)
    prisma(rect(-2.8, 2.8, -12.6, -7.0, 0.6), 18.6, 20.4, Mat.CASCO, 0.9, "caseta")
    prisma(rect(-1.3, 1.3, -10.8, -8.2, 0.5), 20.3, 21.6, Mat.PIEDRA, 0.9)
    prisma(rect(-1.8, 1.8, -11.2, -7.8, 0.5), 21.5, 22.0, Mat.PIEDRA, 0.9)
    cil(0.35, (4.0, -5.8, 18.6), (4.0, -5.8, 20.4), Mat.PIEDRA, 8, 0.15)
    prisma(rect(-4.6, 4.6, -21.0, -14.4, 0.6), 13.8, 18.4, Mat.CASCO, 0.95, "trasera")
    palo()
    # Escalones hasta la chimenea y la torreta de popa
    for x, a, b, z in ((6.0, -21.5, -17.0, 12.0), (5.0, -25.5, -17.5, 13.4), (6.3, -36.0, -21.0, 10.6), (5.0, -35.0, -23.0, 12.4)):
        prisma(rect(-x, x, a, b, 0.5), 8.9, z, Mat.CASCO, 0.95, "escalon")
        prisma(rect(-x * 0.93, x * 0.93, a + 0.3, b - 0.3, 0.5), z, z + 0.3, Mat.TERRAZA)
    for s in (1, -1):
        for y in (-19, -22, -28.5, -31.5):
            tubo([(s * 6.2, y, 9.0), (s * 6.0, y, 10.9), (s * 4.9, y, 12.2)], 0.4, Mat.PIEDRA)
        caja((s * 4.6, -20.6, 12.3), (s * 5.4, -18.6, 13.8), Mat.PIEDRA, "respiradero")
    chimenea()


def chimenea():
    y = -28.6
    perfil = [(3.2, 12.0), (2.95, 14.9), (3.15, 15.0), (3.15, 15.4), (2.8, 15.5), (2.6, 17.6), (2.9, 17.7), (2.9, 18.2), (2.4, 18.2), (2.3, 15.5)]
    rejilla("chimenea", [[(math.sin(a) * r, y + math.cos(a) * r, z) for a in (k * TAU / 14 for k in range(14))] for r, z in perfil], Mat.TERRAZA, True)
    cil(2.3, (0, y, 15.4), (0, y, 15.5), Mat.NEGRO, 14)
    caja((-2, y - 5.2, 12), (2, y - 2.8, 14.2), Mat.CASCO)


def palo():
    y = -17.6
    prisma(rect(-1.5, 1.5, y - 1.4, y + 1.4, 0.4), 17.5, 21.7, Mat.CASCO, 0.75, "cofa")
    cil(0.42, (0, y, 17.5), (0, y, 26.0), Mat.PIEDRA, 10, 0.3)
    cil(0.26, (0, y, 25.8), (0, y, 29.7), Mat.PIEDRA, 8, 0.08)
    for z, x in ((24.1, 4.6), (27.0, 2.3)):
        cil(0.2, (-x, y, z), (x, y, z), Mat.PIEDRA, 8)
    for z in (20.3, 21.9):
        tubo([(math.sin(a) * 1.5, y + math.cos(a) * 1.5, z) for a in (k * TAU / 14 for k in range(14))], 0.12, Mat.PIEDRA, ciclico=True)
    for s in (1, -1):
        for a, b in (((s * 4.5, y, 24.1), (s * 4.4, y - 1, 17.7)), ((s * 4.5, y, 24.1), (0, y, 27.0)), ((s * 2.2, y, 27.0), (s * 4.0, y + 5, 18.1)), ((s * 3.0, y, 24.1), (s * 1.2, y + 1, 19.5)), ((s * 1.0, y, 24.1), (s * 5.4, y - 7, 12.9))):
            tubo([a, b], 0.05, Mat.HIERRO)


# ---------------------------------------------------------------- popa

def popa(rng):
    malla("deriva", [(0, -59, 7.0), (0, -61.6, 11.8), (0, -65.8, 12.2), (0, -66.2, 4.5), (0, -59, 4.5)], [(0, 1, 2, 3, 4)], Mat.CASCO, grosor=0.9)
    prisma(rect(-6.4, 6.4, -63.5, -57.6, 1.6), -2.5, 6.4, Mat.CASCO, 0.92, "espejo")
    cil(3.6, (0, -51.8, 8.9), (0, -51.8, 9.5), Mat.PIEDRA, 28)
    cil(3.0, (0, -51.8, 9.4), (0, -51.8, 9.56), Mat.NEGRO, 28)
    for s in (1, -1):
        malla("aleta", [(s * 7.5, -41, 1.7), (s * 17.0, -50.5, 1.6), (s * 15.8, -54.5, 1.6), (s * 7.0, -56, 1.7)], [(0, 1, 2, 3)], Mat.PIEDRA, grosor=0.7)
        carambanos([(s * 13, -46.8, 1.4), (s * 16.6, -50.2, 1.4)], 6, 2.4, rng, 0.2)
        malla("timon", [(s * 6.0, -50, -1), (s * 6.0, -58, -1), (s * 6.4, -57.2, -7.6), (s * 6.4, -53.6, -8.0)], [(0, 1, 2, 3)], Mat.CASCO, grosor=0.8)
        rejilla("tobera", [[(s * 2.9 + q * math.sin(a), -61.8 + h, -3.8 + q * math.cos(a)) for a in (k * TAU / 28 for k in range(28))] for h, q in ((-2.2, 2.5), (-2.0, 2.8), (2.0, 3.0), (2.2, 2.6), (-2.2, 2.5))], Mat.CASCO, True, liso=True)
        cil(0.8, (s * 2.9, -52, -3.6), (s * 2.9, -63.5, -3.8), Mat.PIEDRA, 12, 0.3)
        for k in range(5):
            a = k * TAU / 5
            u, v = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a)))
            c = Vector((s * 2.9, -62, -3.8))
            malla("pala", [c + u * 0.4, c + u * 2.4 + v * 0.9 - Vector((0, 0.5, 0)), c + u * 2.4 - v * 0.4 + Vector((0, 0.5, 0))], [(0, 1, 2)], Mat.PIEDRA, grosor=0.14)


def estela(rng):
    """Vaho de la chimenea y agua revuelta a popa."""
    for a, d, n in ((Vector((0, -28.6, 18)), Vector((1.0, -2.6, 5.5)), 9), (Vector((0, -64, 2)), Vector((0, -7, 0.6)), 12)):
        for _ in range(n):
            p = [a + Vector([rng.uniform(-1.2, 1.2) for _ in range(3)])]
            for i in range(7):
                p.append(p[-1] + d * 0.35 + Vector([rng.uniform(-0.9, 0.9) for _ in range(3)]))
            tubo(p, [(0.6 + 0.35 * i) * (1.05 - i / 7.5) for i in range(8)], Mat.VAHO, "vaho")["efecto"] = 1


def nave():
    K.usar_coleccion(K.escena_nueva("Sepulcro"))
    materiales()
    rng = random.Random(4)
    casco(rng)
    proa(rng)
    bulbo(rng)
    castillo(rng)
    popa(rng)
    torreta(4.2, 9.0, 1, 1.3, 1, 6.6, 0.82)
    torreta(-43.0, 9.0, -1, 1.12, 7, 8.0, 0.8)


def construir():
    nave()
    estela(random.Random(8))
    nieve_marina(CAM, random.Random(5))
    luces((0.45, 0.72), (-0.75, 0.35, 1.0), (0.7, -0.7, 0.12))


VISTAS = {"proa": ((-52, 118, 34), (0, 4, 4), 45), "popa": ((-78, -128, 44), (0, -12, 5), 45), "arriba": ((0, -12, 175), (0, -12, 0), 50)}

if __name__ == "__main__":
    principal(CAM, "sepulcro", VISTAS, construir)
