"""Vigilia del Coro de Hadal, copiada de su arte conceptual con la misma cámara.

Referencia: PF facciones/referencias/hadal-vigilia-concepto.webp. Maqueta de concepto, no modelo de producción.
Uso: blender --background --factory-startup --python hadal_vigilia.py -- <carpeta> [muestras] [porcentaje] [vistas]
Vistas: concepto, bloques (en gris, sin efectos), proa, popa, arriba. Ejes: proa +Y, estribor +X, Z arriba; unas 94 u de eslora.
En el dibujo se ve estribor (+X). Las posiciones salen de sus píxeles: CAM.en(px, py, x=plano).
"""
import math
import os
import random
import sys

_AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [_AQUI, os.path.join(_AQUI, "concepto")]
import kit_forja as K  # carga bpy, y sin él no hay mathutils
import bmesh
from mathutils import Vector

from kit_forja import TAU
from calco import Camara
import hadal_piezas as P
from hadal_piezas import (Mat, caja, carambanos, cil, farolillo, interpola, luces, malla, materiales, movil, nieve_marina,
                          ojo, principal, rejilla, tubo)

CAM = Camara(1344, 756, (-2432, -440), 52, (650, 392), 190)

# y, semiancho, lomo, quilla, altura del punto más ancho
CASCO = [(-52, 0.8, 3.4, 1.8, 2.6), (-47, 1.9, 4.8, 0.2, 2.5), (-41, 3.7, 6.4, -2.8, 1.9), (-31, 6.3, 7.4, -7.4, 0.6), (-20, 7.2, 7.7, -9.4, 0.0), (-6, 7.6, 7.7, -10.0, -0.4), (9.6, 7.6, 7.7, -10.2, -0.6),
         (11, 8.7, 8.4, -10.6, -0.6), (24, 8.9, 8.4, -10.7, -0.4), (31, 8.4, 7.9, -10.3, 0.0), (35.5, 7.0, 6.9, -9.0, 0.4), (39, 4.8, 5.1, -6.6, 0.6), (41.5, 2.3, 2.9, -3.2, 0.6), (43, 0.25, 0.9, 0.3, 0.6)]
LADOS = 32


def punto(y, a, fuera=0.0):
    """Punto del casco en y: a = 0 en el lomo, TAU/4 en el costado de estribor, TAU/2 en la quilla."""
    w, arriba, abajo, medio = interpola(CASCO, y)
    s, c = math.sin(a), math.cos(a)
    e = 0.86  # un poco más cuadrado que una elipse
    x = math.copysign(abs(s) ** e, s) * (w + fuera)
    z = medio + (arriba - medio + fuera if c > 0 else medio - abajo + fuera) * math.copysign(abs(c) ** e, c)
    return x, y, z


def altura(y, z):
    """Ángulo del costado de estribor que cae a esa altura."""
    return min((i * TAU / 400 for i in range(10, 191)), key=lambda a: abs(punto(y, a)[2] - z))


def costado(y, z, s=1, fuera=0.0):
    x, _, h = punto(y, altura(y, z), fuera)
    return s * x, y, h


def normal(y, z, s=1):
    """Hacia fuera del casco en ese punto del costado."""
    a = altura(y, z)
    p = Vector(punto(y, a))
    n = (Vector(punto(y, a + 0.05)) - p).cross(Vector(punto(y + 0.1, a)) - p).normalized()
    if n.x < 0:
        n = -n
    return Vector((s * n.x, n.y, n.z))


def remaches(puntos, r=0.17):
    if P.LIGERO:  # los pinta el sombreador de casco
        return
    bm = bmesh.new()
    for p in puntos:
        for v in bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)["verts"]:
            v.co += Vector(p)
    K.objeto("remaches", bm, Mat.PIEDRA, liso=True)


def chapa(y0, y1, a0, a1, s, mat, fuera=0.22, n=8, nombre="chapa"):
    """Plancha curva pegada al casco, con remaches en el borde."""
    filas = [[(s * x, y, z) for x, y, z in (punto(y, a0 + (a1 - a0) * i / n, fuera) for i in range(n + 1))] for y in (y0 + (y1 - y0) * k / 4 for k in range(5))]
    rejilla(nombre, filas, mat, grosor=0.4)
    borde = [punto(y, a, fuera + 0.24) for a in (a0 + 0.07, a1 - 0.07) for y in (y0 + 0.7 + (y1 - y0 - 1.4) * k / 5 for k in range(6))]
    borde += [punto(y, a0 + (a1 - a0) * k / 5, fuera + 0.24) for y in (y0 + 0.6, y1 - 0.6) for k in range(1, 5)]
    remaches([(s * x, y, z) for x, y, z in borde])


def rejas(y0, y1, z0, z1, s, n):
    """Respiradero: hueco negro con lamas inclinadas."""
    esquinas = [costado(y, z, s, 0.5) for y, z in ((y0, z0), (y1, z0), (y1, z1), (y0, z1))]
    malla("hueco", esquinas, [(0, 1, 2, 3)], Mat.NEGRO, grosor=0.2)
    tubo(esquinas, 0.14, Mat.PIEDRA, ciclico=True)
    for k in range(n):
        y = y0 + (y1 - y0) * (k + 0.7) / (n + 0.4)
        tubo([costado(y - 0.2, z0, s, 0.68), costado(y + 0.2, z1, s, 0.68)], 0.13, Mat.PIEDRA)


# ---------------------------------------------------------------- casco

def casco(rng):
    n = 34 if P.LIGERO else 76
    ys = sorted({-52 + 95 * i / n for i in range(n + 1)} | {9.6, 11, 41.5, 42.4})
    lados = 20 if P.LIGERO else LADOS
    rejilla("casco", [[punto(y, k * TAU / lados) for k in range(lados)] for y in ys], Mat.CASCO, True, True, liso=True)
    q = TAU / 4
    for s in (1, -1):
        # Planchas claras de proa y las del costado de popa
        for a, b in ((11.6, 20.4), (20.9, 32.0)):
            chapa(a, b, altura(20, 5.9), altura(20, -0.5), s, Mat.CASCO)
            chapa(a, b, altura(20, -0.9), altura(20, -6.4), s, Mat.CASCO, 0.1)
        for a, b in ((-9.0, 9.4), (-20.5, -9.4), (-31.0, -21.0), (-39.5, -31.5)):
            chapa(a, b, 0.62, q * 1.02, s, Mat.CASCO, 0.16 + 0.1 * rng.random())
        rejas(-20.2, -15.6, 2.0, 4.6, s, 6)
        rejas(-4.0, -0.2, 3.2, 4.9, s, 5)
        rejas(1.6, 6.8, 0.9, 2.3, s, 8)
        rejas(-27.0, -22.8, 5.7, 6.7, s, 5)
        for y in (0.6, 8.6):
            tubo([costado(y, z, s, 0.55) for z in (5.0, 3.4, 1.8, 0.4)], 0.42, Mat.PIEDRA)
        # Ojos de buey y farol enjaulado
        for y, z in ((14.6, 2.5), (22.4, 2.5)):
            x = costado(y, z, s, 0.75)[0]
            ojo((x, y, z), s, 0.95)
        farol_costado(28.0, 2.5, s)
        # Arista de la proa, ventana de observación y boca del tubo
        tubo([costado(y, 0.6 + 0.02 * (43 - y), s, 0.12) for y in (32.5, 35, 37.5, 39.5, 41.2, 42.6)], [0.1, 0.42, 0.5, 0.5, 0.45, 0.3], Mat.PIEDRA, "arista")
        mirador(s)
        boca = Vector(costado(36.2, -3.6, s, 0.1))
        frente = normal(36.2, -3.6, s)
        cil(1.75, boca - frente * 0.5, boca + frente * 0.25, Mat.CASCO, 20, 1.6, "tubo_marco")
        cil(1.35, boca, boca + frente * 0.32, Mat.NEGRO, 20, nombre="tubo_boca")
        cil(0.6, boca, boca + frente * 0.45, Mat.PIEDRA, 12, 0.35, "torpedo")
        carambanos([(s * punto(y, 2.5)[0], y, punto(y, 2.5)[2]) for y in (40.5, 38, 35, 31, 27)], 9, 3.0, rng, 0.22)
        carambanos([punto(y, TAU / 2 - s * 0.6) for y in (-36, -30, -24, -18)], 8, 3.2, rng, 0.2)
    carambanos([punto(y, TAU / 2) for y in (40.5, 37, 33)], 6, 2.8, rng, 0.24)
    if not P.LIGERO:
        for y in (11.2, 20.65, 32.4):
            tubo([punto(y, k * TAU / 40, 0.05) for k in range(40)], 0.16, Mat.NEGRO, "junta", ciclico=True)
        remaches([punto(33.1, k * TAU / 40, 0.05) for k in range(40)])
    # Lomo de proa: tapa redonda y dos costuras hasta la torreta
    aro = [(math.cos(a) * 2.9, 34.2 + math.sin(a) * 3.0) for a in (k * TAU / 24 for k in range(24))]
    en_lomo = lambda x, y: (x, y, max(punto(y, a)[2] for a in (i * 0.02 for i in range(60)) if punto(y, a)[0] >= abs(x) - 0.12) + 0.06)
    tubo([en_lomo(x, y) for x, y in aro], 0.15, Mat.NEGRO, "tapa", ciclico=True)
    for x in (-1.7, 1.7):
        tubo([en_lomo(x, y) for y in (24, 27, 31)], 0.1, Mat.NEGRO, "costura")


def farol_costado(y, z, s):
    x = costado(y, z, s, 0.2)[0]
    globo_plano = (x + s * 0.1, y, z)
    tubo([(x + s * 0.35, y + math.cos(a) * 1.45, z + math.sin(a) * 1.6) for a in (k * TAU / 20 for k in range(20))], 0.26, Mat.PIEDRA, ciclico=True)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=8 if P.LIGERO else 20, v_segments=6 if P.LIGERO else 12, radius=1.3)
    o = K.objeto("farol", bm, Mat.FAROL, liso=not P.LIGERO, pos=globo_plano)
    o.scale = (0.6, 1.0, 1.1)
    o.visible_shadow = False
    for d in (-0.5, 0.5):
        tubo([(x + s * (0.12 + 0.86 * math.cos(t)), y + d, z + 1.35 * math.sin(t)) for t in (i * math.pi / 8 - math.pi / 2 for i in range(9))], 0.1, Mat.HIERRO)
        tubo([(x + s * (0.12 + 0.86 * math.cos(t)), y + 1.3 * math.sin(t), z + d) for t in (i * math.pi / 8 - math.pi / 2 for i in range(9))], 0.1, Mat.HIERRO)
    P.lampara((x + s * 1.6, y, z), 260, 0.8)


def mirador(s):
    """Ventana triangular de proa, partida en dos."""
    marco = [(35.6, 3.2), (37.6, 4.6), (40.0, 2.2), (37.9, 1.9)]
    tubo([costado(y, z, s, 0.18) for y, z in marco], 0.2, Mat.PIEDRA, ciclico=True)
    malla("mirador_fondo", [costado(y, z, s, 0.08) for y, z in marco], [(0, 1, 2, 3)], Mat.NEGRO)
    malla("ventana", [costado(y, z, s, 0.2) for y, z in ((35.95, 3.2), (37.3, 4.15), (37.95, 3.3), (36.75, 2.55))], [(0, 1, 2, 3)], Mat.VENTANA)


# ---------------------------------------------------------------- costados

def gondola(rng):
    """Motor auxiliar en cada costado: barril con cinchos y ventilador a proa."""
    X, Z = 11.6, -1.0
    seg = 14 if P.LIGERO else 28
    for s in (1, -1):
        c = Vector((s * X, 0, Z))
        aro = lambda y, r, cuadrado=1.0: [(c.x + math.copysign(abs(math.sin(a)) ** cuadrado, math.sin(a)) * r, y, Z + math.copysign(abs(math.cos(a)) ** cuadrado, math.cos(a)) * r) for a in (k * TAU / seg for k in range(seg))]
        rejilla("gondola", [aro(y, r) for y, r in ((-13.4, 2.6), (-12.0, 3.7), (-10.8, 4.1), (-10.2, 4.2), (-6, 4.2), (-1, 4.2), (4.4, 4.2))], Mat.CASCO, True, True, liso=True)
        rejilla("gondola_frente", [aro(y, r, e) for y, r, e in ((4.2, 4.35, 1.0), (7.4, 4.2, 0.8), (9.4, 3.6, 0.7), (9.6, 3.1, 0.75), (8.6, 2.9, 0.9), (7.8, 2.8, 1.0))], Mat.PIEDRA, True, liso=True)
        cil(2.95, c + Vector((0, 7.4, 0)), c + Vector((0, 8.0, 0)), Mat.NEGRO, seg)
        cil(0.8, c + Vector((0, 7.9, 0)), c + Vector((0, 9.2, 0)), Mat.PIEDRA, 12, 0.45, "buje")
        aspas = 9 if P.LIGERO else 15
        for k in range(aspas):
            a = k * TAU / aspas
            u, v = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a)))
            malla("aspa", [c + Vector((0, 8.5, 0)) + u * 0.6, c + Vector((0, 8.7, 0)) + u * 2.7 - v * 0.22, c + Vector((0, 8.3, 0)) + u * 2.7 + v * 0.3], [(0, 1, 2)], Mat.HIERRO, grosor=0.08)
        for y in (-10.2, -3.4, 4.0):
            rejilla("cincho", [aro(y - 0.55, 4.25), aro(y - 0.5, 4.5), aro(y + 0.5, 4.5), aro(y + 0.55, 4.25)], Mat.PIEDRA, True)
            remaches([(p[0], y, p[2]) for p in aro(y, 4.55)], 0.15)
        # Raíl de tubos por fuera
        for a in (1.05, 1.22):
            tubo([(s * (X + 4.5 * math.sin(a)), y, Z + 4.5 * math.cos(a)) for y in (-9.6, 3.4)], 0.2, Mat.HIERRO)
        for y in (-7, 0.8):
            caja((s * (X + 3.6), y - 0.4, Z + 1.3), (s * (X + 4.75), y + 0.4, Z + 2.6), Mat.PIEDRA, "abrazadera")
        caja((s * 6.0, -9.5, -2.6), (s * 9.0, 4.0, 0.8), Mat.CASCO, "soporte")
        carambanos([(s * (X + 1.2), y, Z - 4.0) for y in (-11, -6, -1, 4, 7)], 13, 3.4, rng, 0.2)
        # Aletas de proa
        ala("aleta", [(8.0, 23.6), (18.0, 22.6), (18.2, 18.6), (17.0, 17.9), (7.6, 16.4)], -3.0, s)
        tubo([(s * 9.6, 17.6, -2.5), (s * 16.4, 19.6, -2.55), (s * 17.4, 18.6, -2.55)], 0.1, Mat.NEGRO)
        caja((s * 7.6, 15.6, -3.7), (s * 9.0, 24.4, -2.3), Mat.NEGRO, "ranura")
        carambanos([(s * 9.4, 23.4, -3.4), (s * 12, 23.2, -3.4)], 2, 1.8, rng, 0.16)


def ala(nombre, contorno, z, s, grosor=0.9):
    """Aleta horizontal: gruesa en la raíz (primer y último punto) y fina en la punta."""
    n = len(contorno)
    x0 = min(x for x, _ in contorno)
    x1 = max(x for x, _ in contorno)
    g = lambda x: grosor * (1 - 0.55 * (x - x0) / (x1 - x0)) / 2
    vs = [(s * x, y, z + k * g(x)) for k in (-1, 1) for x, y in contorno]
    malla(nombre, vs, [tuple(range(n)), tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], Mat.PIEDRA)


# ---------------------------------------------------------------- superestructura

def contorno_caseta(x, tras, codo_tras, codo_del, frente, x_frente):
    medio = [(x * 0.55, tras), (x, codo_tras), (x, codo_del), (x_frente, frente)]
    return medio + [(-a, b) for a, b in reversed(medio)]


def tronco(nombre, abajo, arriba, z0, z1, mat):
    return rejilla(nombre, [[(x, y, z0) for x, y in abajo], [(x, y, z1) for x, y in arriba]], mat, True, True)


def caseta(rng):
    # Base larga remachada, con nieve en el techo
    abajo, arriba = contorno_caseta(5.3, -16.6, -13.4, 7.6, 13.2, 2.6), contorno_caseta(4.9, -15.6, -13.0, 7.2, 11.4, 2.4)
    tronco("caseta", abajo, arriba, 5.0, 10.1, Mat.CASCO)
    tronco("caseta_techo", [(x * 1.05, y + 0.1) for x, y in arriba], [(x * 0.98, y) for x, y in arriba], 10.0, 10.5, Mat.PIEDRA)
    for s in (1, -1):
        for y in (-11.6, -6.6, -2.8, 4.0):
            tubo([(s * 5.4, y, 5.4), (s * 5.0, y, 10.0)], 0.13, Mat.NEGRO)
        remaches([(s * 5.08, y, 9.4) for y in (-12 + 1.5 * k for k in range(13))])
        # Puerta con luz, ojo cerrado y respiradero de proa
        caja((s * 5.0, -1.9, 6.4), (s * 5.45, 0.1, 9.2), Mat.PIEDRA, "marco")
        caja((s * 5.1, -1.5, 6.6), (s * 5.55, -0.3, 8.9), Mat.NEGRO, "puerta")
        cil(0.36, (s * 5.5, -0.9, 7.9), (s * 5.62, -0.9, 7.9), Mat.VENTANA, 10, nombre="ventana")
        for y, r in ((6.0, 0.85), (-12.2, 0.55)):
            tubo([(s * 5.25, y + math.cos(a) * r, 7.7 + math.sin(a) * r) for a in (k * TAU / 16 for k in range(16))], 0.2, Mat.PIEDRA, ciclico=True)
            cil(r * 0.85, (s * 5.0, y, 7.7), (s * 5.24, y, 7.7), Mat.NEGRO, 14)
        a, b = Vector((s * 5.2, 8.2, 0)), Vector((s * 2.9, 12.8, 0))
        for k in range(6):
            z = 6.6 + 0.55 * k
            m = Vector((-s * 0.12 * k, -0.25 * k, z))
            tubo([a.lerp(b, 0.3) + m, a.lerp(b, 0.75) + m], 0.17, Mat.NEGRO)
        for f in (0.22, 0.84):
            p = a.lerp(b, f)
            tubo([p + Vector((0, 0.1, 5.8)), p + Vector((-s * 0.6, -1.5, 10.1))], 0.36, Mat.PIEDRA)
        carambanos([(s * 5.0, y, 10.0) for y in (-13, -6, 0, 7)] + [(s * 2.4, 11.5, 10.0)], 14, 1.3, rng, 0.14)
    # Torre inclinada con ventanas
    pie = contorno_caseta(3.9, -11.6, -10.0, 4.6, 7.9, 2.3)
    alto = contorno_caseta(3.1, -7.9, -7.2, 3.6, 6.0, 1.7)
    rejilla("torre", [[(x, y, z) for x, y in c] for c, z in ((pie, 10.3), (alto, 15.0))], Mat.CASCO, True, True)
    rejilla("torre_zocalo", [[(x * k, y * 1.0 + (k - 1) * 4 * (1 if y > 0 else -1), z) for x, y in pie] for k, z in ((1.16, 10.4), (1.14, 11.1), (1.02, 11.3))], Mat.PIEDRA, True, True)
    rejilla("torre_techo", [[(x * k, y * 1.0, z) for x, y in alto] for k, z in ((1.05, 14.9), (1.0, 15.35))], Mat.PIEDRA, True, True)
    remaches([(s * 3.35, y, 14.3) for s in (1, -1) for y in (-6 + 1.4 * k for k in range(7))])
    cara = lambda y, z, s: (s * (3.9 - 0.8 * (z - 10.3) / 4.7), y, z)
    for s in (1, -1):
        ventanal([cara(y, z, s) for y, z in ((-0.7, 12.1), (1.9, 12.1), (1.9, 13.3), (-0.7, 13.3))], Vector((s, 0, 0.17)))
        # Ventana larga del chaflán, que sigue hasta el frente
        f = lambda u, z: Vector((s * (3.9 + (2.3 - 3.9) * u - (0.8 - 0.2 * u) * (z - 10.3) / 4.7), 4.6 + 3.3 * u - (1.0 + 0.9 * u) * (z - 10.3) / 4.7, z))
        ventanal([f(u, z) for u, z in ((0.02, 12.0), (0.92, 12.0), (0.92, 13.2), (0.02, 13.2))], Vector((s * 0.85, 0.45, 0.2)))
        for k in range(4):
            tubo([cara(-6.6 + 0.3 * k, 11.6 + 0.8 * k, s), cara(-5.2 + 0.3 * k, 11.5 + 0.8 * k, s)], 0.14, Mat.PIEDRA)
        tubo([cara(-4.0, 10.5, s), cara(-3.4, 14.9, s)], 0.1, Mat.NEGRO)
        carambanos([(s * 3.2, y, 14.9) for y in (-7, -2, 3)] + [(s * 1.7, 6.1, 14.9)], 8, 0.9, rng, 0.12)
    g = lambda x, z: Vector((x, 7.9 - 1.9 * (z - 10.3) / 4.7, z))
    ventanal([g(x, z) for x, z in ((-1.7, 12.0), (1.7, 12.0), (1.7, 13.2), (-1.7, 13.2))], Vector((0, 1, 0.3)))
    # Respiradero redondo, palos y cables
    cil(1.5, (0, 1.1, 15.2), (0, 1.1, 17.0), Mat.CASCO, 18)
    cil(1.6, (0, 1.1, 17.0), (0, 1.1, 17.7), Mat.PIEDRA, 18, 1.1, "tapa_bidon")
    cil(0.62, (0, -5.0, 15.0), (0, -5.0, 19.4), Mat.CASCO, 10, 0.5)
    cil(0.34, (0, -5.0, 19.2), (0, -5.0, 25.0), Mat.PIEDRA, 8, 0.26)
    cil(0.55, (0, -5.0, 24.9), (0, -5.0, 25.7), Mat.PIEDRA, 10, 0.4, "perilla")
    for x, y, h in ((0.3, -7.1, 20.4), (-0.4, -6.4, 18.9), (0.0, -2.5, 20.2)):
        cil(0.3, (x, y, 15.0), (x, y, 15 + (h - 15) * 0.5), Mat.HIERRO, 8)
        cil(0.2, (x, y, 15 + (h - 15) * 0.5), (x, y, h), Mat.PIEDRA, 8, 0.14)
    for a, b, caida in (((0, -5, 24.4), (0.2, -40, 13.8), 2.0), ((0, -5, 24.1), (-0.2, -40, 13.6), 2.3), ((0, -5, 24.4), (2.4, 4.6, 15.3), 0.0), ((0, -5, 24.4), (-2.0, 5.4, 15.3), 0.0)):
        a, b = Vector(a), Vector(b)
        tubo([a.lerp(b, i / 10) - Vector((0, 0, caida * 4 * i / 10 * (1 - i / 10))) for i in range(11)], 0.045, Mat.HIERRO, "cable")


def ventanal(ps, fuera):
    fuera = fuera.normalized()
    c = sum((Vector(p) for p in ps), Vector()) / 4
    malla("ventana", [c + (Vector(p) - c) * 0.9 + fuera * 0.14 for p in ps], [(0, 1, 2, 3)], Mat.VENTANA)
    tubo([Vector(p) + fuera * 0.1 for p in ps], 0.22, Mat.PIEDRA, ciclico=True)


# ---------------------------------------------------------------- armas

def torreta_mediana(y, z):
    """Torreta de proa: caja de chapas con un cañón."""
    cil(5.0, (0, y, z - 2.6), (0, y, z + 0.3), Mat.CASCO, 28, 4.6, "barbeta")
    cil(4.3, (0, y, z + 0.2), (0, y, z + 0.9), Mat.PIEDRA, 28, 4.0, "anillo")
    remaches([(math.sin(a) * 4.25, y + math.cos(a) * 4.25, z + 0.75) for a in (k * TAU / 22 for k in range(22))])
    antes = set(K._COL.objects)
    cil(3.4, (0, y, z + 0.8), (0, y, z + 1.2), Mat.NEGRO, 24)
    bajo = [(-1.7, -3.2), (1.7, -3.2), (3.2, -1.6), (3.2, 1.2), (1.7, 3.2), (-1.7, 3.2), (-3.2, 1.2), (-3.2, -1.6)]
    alto = [(-1.3, -2.4), (1.3, -2.4), (2.3, -1.3), (2.3, 0.7), (1.3, 2.0), (-1.3, 2.0), (-2.3, 0.7), (-2.3, -1.3)]
    rejilla("torreta", [[(a, y + b, z + h) for a, b in c] for c, h in ((bajo, 1.0), (bajo, 1.6), (alto, 3.6), ([(a * 0.8, b * 0.8) for a, b in alto], 3.85))], Mat.CASCO, True, True)
    cil(0.95, (0.2, y - 0.4, z + 3.75), (0.2, y - 0.4, z + 4.05), Mat.PIEDRA, 14)
    caja((-0.9, y + 1.2, z + 1.4), (0.9, y + 2.8, z + 3.2), Mat.NEGRO, "tronera")
    d = Vector((0, math.cos(0.05), math.sin(0.05)))
    a = Vector((0, y + 1.9, z + 2.3))
    for s in (1, -1):
        malla("mejilla", [(s * 0.95, y + 1.7, z + 3.4), (s * 0.95, y + 3.1, z + 2.5), (s * 0.95, y + 3.3, z + 1.3), (s * 0.95, y + 1.7, z + 1.3)], [(0, 1, 2, 3)], Mat.PIEDRA, grosor=0.3)
    cil(0.62, a, a + d * 3.2, Mat.CASCO, 14, 0.56, "canon")
    cil(0.7, a + d * 2.9, a + d * 3.3, Mat.PIEDRA, 14)
    cil(0.42, a + d * 3.2, a + d * 7.0, Mat.CASCO, 14, 0.4, "canon")
    cil(0.52, a + d * 6.6, a + d * 7.1, Mat.PIEDRA, 14)
    cil(0.3, a + d * 7.0, a + d * 7.13, Mat.NEGRO, 12)
    movil("torreta", (0, y, z + 1.0), 1, antes)


def cupula(y, z):
    """Torreta de popa: cúpula con un cañón."""
    rejilla("barbeta", [[(math.sin(a) * r, y + math.cos(a) * r, h) for a in (k * TAU / 28 for k in range(28))] for r, h in ((5.6, z - 2.2), (4.7, z - 1.0), (3.6, z), (3.6, z + 1.3))], Mat.CASCO, True, True, liso=True)
    antes = set(K._COL.objects)
    seg = 16 if P.LIGERO else 28
    rejilla("cupula", [[(math.sin(a) * r, y + math.cos(a) * r, z + h) for a in (k * TAU / seg for k in range(seg))] for r, h in ((3.8, 1.3), (3.9, 1.6), (3.6, 1.8), (3.4, 2.6), (2.8, 3.6), (1.7, 4.3), (0.5, 4.55))], Mat.PIEDRA, True, True, liso=True)
    cil(0.6, (0.3, y + 1.0, z + 4.1), (0.3, y + 1.0, z + 4.75), Mat.PIEDRA, 10, 0.5)
    d = Vector((0, -math.cos(0.2), math.sin(0.2)))
    a = Vector((0, y - 2.6, z + 2.4))
    cil(0.55, a, a + d * 2.6, Mat.CASCO, 12)
    cil(0.36, a + d * 2.4, a + d * 5.6, Mat.PIEDRA, 12)
    cil(0.22, a + d * 5.6, a + d * 5.7, Mat.NEGRO, 10)
    movil("torreta", (0, y, z + 1.3), -1, antes)


# ---------------------------------------------------------------- popa

def popa(rng):
    # Deriva alta con el timón marcado
    malla("deriva", [(0, -36.6, 6.4), (0, -39.8, 13.7), (0, -46.4, 13.9), (0, -47.2, 4.6)], [(0, 1, 2, 3)], Mat.CASCO, grosor=1.3)
    tubo([(0, -36.4, 6.8), (0, -39.7, 13.8), (0, -46.4, 14.0)], 0.7, Mat.PIEDRA, "canto_deriva")
    for s in (1, -1):
        tubo([(s * 0.68, -44.2, 5.5), (s * 0.68, -44.0, 11.4), (s * 0.68, -46.4, 11.6)], 0.1, Mat.NEGRO)
        carambanos([(s * 0.7, y, 13.6) for y in (-40, -43, -46)], 6, 1.8, rng, 0.16)
    # Timón inferior
    malla("timon", [(0, -36.0, -5.0), (0, -46.4, -2.6), (0, -48.2, -11.0), (0, -43.6, -12.2)], [(0, 1, 2, 3)], Mat.CASCO, grosor=1.0)
    carambanos([(0, -47.8, -10.8), (0, -44, -11.9)], 7, 2.6, rng, 0.2)
    X, Z = 6.6, 0.3
    seg = 18 if P.LIGERO else 36
    for s in (1, -1):
        c = Vector((s * X, -44.6, Z))
        perfil = ((-3.8, 3.9), (-4.0, 4.3), (-0.8, 4.9), (2.6, 4.9), (3.5, 4.7), (3.6, 4.4), (1.4, 4.0), (-3.8, 3.9))
        rejilla("tobera_casco", [[(c.x + math.sin(a) * r, c.y + h, Z + math.cos(a) * r) for a in (k * TAU / seg for k in range(seg))] for h, r in perfil], Mat.CASCO, True, liso=True)
        cil(1.3, c + Vector((0, 3.0, 0)), c - Vector((0, 5.4, 0)), Mat.PIEDRA, 14, 0.4, "eje")
        for k in range(5):
            a = k * TAU / 5 + 0.3
            u, v = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a)))
            malla("pala", [c + u * 0.8 - v * 0.5, c + u * 3.7 - v * 0.9 + Vector((0, 0.9, 0)), c + u * 3.8 + v * 0.8 - Vector((0, 0.7, 0)), c + u * 0.8 + v * 0.5], [(0, 1, 2, 3)], Mat.HIERRO, grosor=0.2)
        for a in (0.9, 2.3, 4.0, 5.4):  # radios que sujetan la tobera
            u = Vector((math.sin(a), 0, math.cos(a)))
            tubo([c + u * 1.0 + Vector((0, 2.2, 0)), c + u * 4.3 + Vector((0, 2.2, 0))], 0.3, Mat.CASCO)
        # Tubo acodado hasta el casco y aleta horizontal
        cil(2.0, (s * 3.6, -34, 2.6), (s * X, -43, 0.4), Mat.CASCO, 16, 1.4, "conducto")
        ala("aleta", [(4.4, -28.0), (11.2, -31.6), (11.4, -36.0), (10.2, -40.4), (4.4, -39.0)], 0.9, s, 1.1)
        carambanos([(s * X, -43.0, Z - 4.6), (s * (X + 1), -46, Z - 4.7)], 5, 2.8, rng, 0.2)


def farol_proa():
    """Farolillo sobre un pie, en el lomo de proa."""
    y, z = 34.0, 7.2
    cil(0.55, (0, y, z - 0.3), (0, y, z + 0.4), Mat.HIERRO, 8, 0.2)
    cil(0.16, (0, y, z), (0, y, z + 1.6), Mat.HIERRO, 6)
    farolillo((0, y, z + 2.6), 0.62, 1.7, 260)
    cil(0.7, (0, y, z + 3.45), (0, y, z + 4.0), Mat.HIERRO, 6, 0.1)


def estela(rng):
    """Agua revuelta a popa."""
    for s in (1, -1):
        for _ in range(9):
            p = [Vector((s * 6.6, -49, 0.3)) + Vector([rng.uniform(-2.5, 2.5) for _ in range(3)])]
            for i in range(7):
                p.append(p[-1] + Vector((0, -2.6, 0.25)) + Vector([rng.uniform(-1.0, 1.0) for _ in range(3)]))
            tubo(p, [(0.8 + 0.4 * i) * (1.05 - i / 7.5) for i in range(8)], Mat.VAHO, "vaho")["efecto"] = 1


def nave():
    K.usar_coleccion(K.escena_nueva("Vigilia"))
    materiales(limpio=True)
    rng = random.Random(6)
    casco(rng)
    gondola(rng)
    caseta(rng)
    popa(rng)
    farol_proa()
    torreta_mediana(17.0, 7.7)
    cupula(-18.6, 7.8)


def construir():
    nave()
    estela(random.Random(8))
    nieve_marina(CAM, random.Random(5))
    luces((0.8, 0.5), (0.75, 0.45, 1.0), (-0.7, -0.6, 0.15))


VISTAS = {"proa": ((52, 122, 34), (0, 2, 3), 45), "popa": ((74, -126, 44), (0, -6, 3), 45), "arriba": ((0, -4, 165), (0, -4, 0), 50)}

if __name__ == "__main__":
    principal(CAM, "vigilia", VISTAS, construir)
