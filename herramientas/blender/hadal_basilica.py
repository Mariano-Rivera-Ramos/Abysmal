"""Concepto para el Coro de Hadal: naves que son una basílica, con el casco y la iglesia en una sola pieza.

Referencia: PF facciones/referencias/hadal-armada-catedral.jpg. Maqueta de concepto, no modelo de producción.
Uso: blender --background --python hadal_basilica.py -- <carpeta> [muestras] [porcentaje] [vistas separadas por comas]
Ejes como en kit_forja.py: Z arriba, proa hacia +Y; cada nave se construye con eslora 1 y se escala.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Vector

import kit_forja as K
from kit_forja import M, TAU, HACIA_PROA
import hadal_conceptos as H
from hadal_conceptos import viga, aro, loft, armas, motores, prisma

COLORES = {"escarcha": (0.55, 0.8, 1.0), "indigo": (0.1, 0.08, 1.0)}


def cil(nombre, r, h, pos, mat, padre, rot=(0, 0, 0), seg=16, r2=None):
    """Como K.cilindro, pero con las caras planas cuando tiene pocos lados: agujas y torres se leen talladas."""
    o = K.cilindro(nombre, r, h, pos, mat, padre, rot=rot, seg=seg, r2=r2)
    if seg <= 10:
        for c in o.data.polygons:
            c.use_smooth = False
    return o


def poner_color(nombre):
    c = COLORES[nombre]
    for m, f in ((M.GEMA, 3.0 if nombre == "escarcha" else 6.0), (M.LUZ, 1.3 if nombre == "escarcha" else 3.0), (M.TOBERA, 0.7)):
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Emission Color"].default_value = (*c, 1)
        b.inputs["Emission Strength"].default_value = f


# ---------------------------------------------------------------- piezas sueltas

def carambanos(p, x, y0, y1, z, n, largo, semilla=3):
    """Hielo colgando del borde de la cubierta, en grupos irregulares."""
    for i in range(n):
        h = math.sin(i * 12.9898 + semilla) * 43758.5453
        h -= math.floor(h)
        if h < 0.35:
            continue
        y = y0 + (y1 - y0) * (i + h) / n
        for lado in (1, -1):
            cil("hielo", largo * 0.13, largo * h, (lado * x(y), y, z - largo * h / 2), HIELO(), p, rot=(math.pi, 0, 0), seg=5, r2=0.0002)


def HIELO():
    return K._material("hadal_hielo", (0.42, 0.52, 0.57), 0.0, 0.25)


def timones(p, y, x, z, s):
    for lado in (1, -1):
        prisma("timon", [(lado * x * 0.6, y), (lado * (x + s), y - s * 0.4), (lado * (x + s), y + s * 0.1), (lado * x * 0.6, y + s * 0.8)], z - 0.002, z + 0.002, M.PLACA, p, 1.0)
    K.caja("timon_vertical", (0.005, s * 0.9, s * 1.1), (0, y, z - s * 0.5), M.PLACA, p)


# ---------------------------------------------------------------- casco-basílica
# El casco y la basílica son una sola malla: la sección de la nave es la de la iglesia (cumbrera, muro alto, nave
# lateral) y sigue sin corte por el costado hasta la quilla. Las cuadernas son los contrafuertes.

CLAVES = ("a", "b", "c", "h", "h1", "h2", "h3", "d")


def medidas(est, y):
    """Medidas de la sección en y. a: muro alto, b: alero lateral, c: costado, h: cumbrera, h1/h2: muro alto
    por arriba y por abajo, h3: alero lateral, d: quilla."""
    a, b = next(((a, b) for a, b in zip(est, est[1:]) if y <= b[0] + 1e-9), (est[-2], est[-1]))
    u = max(0.0, min(1.0, (y - a[0]) / (b[0] - a[0])))
    u = u * u * (3 - 2 * u)
    return {k: a[i + 1] + (b[i + 1] - a[i + 1]) * u for i, k in enumerate(CLAVES)}


def seccion(m, f=1.0):
    d = [(0.0008, m["h"]), (m["a"], m["h1"]), (m["a"], m["h2"]), (m["b"], m["h3"]), (m["c"], -0.012),
         (m["c"] * 0.95, -m["d"] * 0.45), (m["c"] * 0.55, -m["d"] * 0.84), (0.0008, -m["d"])]
    d = [(x * f, z * f) for x, z in d]
    return d + [(-x, z) for x, z in reversed(d)]


def casco_basilica(p, est, n, placas):
    y0, y1 = est[0][0], est[-1][0]
    ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
    return loft("casco", [(0, y, 0) for y in ys], [seccion(medidas(est, y)) for y in ys], M.ACERO, p, placas)


def lamina(nombre, pares, y, grosor, mat, p):
    """Pieza plana entre un contorno exterior y otro interior, con grosor a lo largo de la eslora."""
    bm = bmesh.new()
    v = [[[bm.verts.new((x, y + s * grosor / 2, z)) for s in (-1, 1)] for x, z in par] for par in pares]
    for a, b in zip(v, v[1:]):
        (ao, ai), (bo, bi) = a, b
        for c in ((ao[0], ao[1], bo[1], bo[0]), (ai[0], bi[0], bi[1], ai[1]), (ao[0], bo[0], bi[0], ai[0]), (ao[1], ai[1], bi[1], bo[1])):
            bm.faces.new(c)
    for e in (v[0], v[-1]):
        bm.faces.new((e[0][0], e[0][1], e[1][1], e[1][0]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K.objeto(nombre, bm, mat, p)


def cuaderna(p, est, y, grosor, vuelo, farol_r=0.0):
    """Costilla de una pieza: nace en la quilla, sube por el costado, se despega como arbotante y muere en el muro alto."""
    m = medidas(est, y)
    c, d, a = m["c"], m["d"], m["a"]
    alto = m["h2"] + (m["h1"] - m["h2"]) * 0.55
    for s in (1, -1):
        base = [((0, -d - vuelo * 1.5), (0, -d * 0.9)), ((c * 0.55 + vuelo * 0.6, -d * 0.84 - vuelo), (c * 0.5, -d * 0.8)),
                ((c * 0.95 + vuelo, -d * 0.45 - vuelo * 0.4), (c * 0.9, -d * 0.42)), ((c + vuelo * 1.2, -0.012), (c * 0.95, -0.012)),
                ((c + vuelo * 1.1, m["h3"]), (m["b"] * 0.98, m["h3"] * 0.9)), ((c + vuelo * 0.9, alto * 0.98), (c - vuelo * 0.5, m["h3"] * 1.15))]
        for i in range(1, 6):
            g = i / 5
            xi = (c - vuelo * 0.5) + (a * 0.96 - (c - vuelo * 0.5)) * (1 - math.cos(g * math.pi / 2))
            zi = m["h3"] * 1.15 + (alto * 0.94 - m["h3"] * 1.15) * math.sin(g * math.pi / 2)
            base.append(((c + vuelo * 0.4 + (a * 0.96 - c - vuelo * 0.4) * g, alto * 0.98 + (m["h1"] * 1.06 - alto * 0.98) * g), (xi, zi)))
        lamina("cuaderna", [((s * o[0], o[1]), (s * i[0], i[1])) for o, i in base], y, grosor, M.PLACA, p)
        # Nervio del tejado: la costilla sigue hasta la cumbrera.
        viga("nervio", (s * a, y, m["h1"]), (0, y, m["h"]), grosor * 0.4, M.PLACA, p, 4)
        if farol_r:
            farol_abierto(p, (s * (c + vuelo * 0.75), y, alto), farol_r)
        else:
            cil("pinaculo", grosor * 0.55, alto * 0.42, (s * (c + vuelo * 0.5), y, alto * 1.18), M.ACERO, p, seg=4, r2=0.0003)


def farol_abierto(p, pos, r):
    """Farol sin tapa: la gema se ve también desde la cámara estratégica."""
    x, y, z = pos
    cil("farol_base", r * 0.9, r * 1.2, (x, y, z), M.BRONCE, p, seg=8, r2=r * 1.4)
    K.gema("gema_farol", r * 0.85, (x, y, z + r * 1.3), p)
    for k in range(4):
        g = k * TAU / 4 + TAU / 8
        viga("farol_barra", (x + math.cos(g) * r * 1.3, y + math.sin(g) * r * 1.3, z + r * 0.5), (x + math.cos(g) * r * 0.9, y + math.sin(g) * r * 0.9, z + r * 4.2), r * 0.16, M.BRONCE, p, 4, r * 0.03)


def ojiva(p, x, y, z, w, h, lado, mat, grosor, incl):
    """Ventana en arco apuntado. incl: cuánto se mete el muro hacia dentro de abajo arriba."""
    pts = [(-w, 0), (w, 0), (w, h * 0.6), (w * 0.62, h * 0.82), (0, h), (-w * 0.62, h * 0.82), (-w, h * 0.6)]
    bm = bmesh.new()
    a = [bm.verts.new((lado * (x - incl * v / h - 0.002), y + u, z + v)) for u, v in pts]
    b = [bm.verts.new((lado * (x - incl * v / h + grosor), y + u, z + v)) for u, v in pts]
    n = len(a)
    for k in range(n):
        bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K.objeto("luz_ojiva" if mat is M.LUZ else "ojiva", bm, mat, p)


def ventana(p, x, y, z, w, h, lado, incl=0.0):
    ojiva(p, x, y, z - w * 0.3, w * 1.35, h * 1.12, lado, M.BRONCE, 0.0012, incl)
    ojiva(p, x, y, z, w, h, lado, M.HOLLIN, 0.0018, incl)
    ojiva(p, x, y, z, w * 0.22, h * 0.75, lado, M.LUZ, 0.0022, incl * 0.75)


def tramos(p, est, y0, y1, n, grosor, vuelo, farol_r):
    """Cuadernas con farol y, entre ellas, ventanas en el muro alto y en el costado."""
    paso = (y1 - y0) / (n - 1)
    for i in range(n):
        cuaderna(p, est, y0 + paso * i, grosor, vuelo, farol_r)
        if i == n - 1:
            break
        y = y0 + paso * (i + 0.5)
        m = medidas(est, y)
        for s in (1, -1):
            alto = m["h1"] - m["h2"]
            for q in (-0.17, 0.17):
                ventana(p, m["a"], y + paso * q, m["h2"] + alto * 0.12, paso * 0.095, alto * 0.72, s)
            muro = m["h3"] + 0.012
            ventana(p, m["c"], y, -0.012 + muro * 0.12, paso * 0.15, muro * 0.72, s, (m["c"] - m["b"]) * 0.78)
    ys = [y0 - paso * 0.5 + (y1 - y0 + paso) * i / 40 for i in range(41)]
    for ya, yb in zip(ys, ys[1:]):
        ma, mb = medidas(est, ya), medidas(est, yb)
        for s in (1, -1):
            viga("cornisa", (s * ma["a"], ya, ma["h1"]), (s * mb["a"], yb, mb["h1"]), grosor * 0.22, M.BRONCE, p, 4)
            viga("cornisa", (s * ma["b"], ya, ma["h3"]), (s * mb["b"], yb, mb["h3"]), grosor * 0.25, M.BRONCE, p, 4)
            viga("cintura", (s * ma["c"], ya, -0.012), (s * mb["c"], yb, -0.012), grosor * 0.25, M.BRONCE, p, 4)
        viga("cumbrera", (0, ya, ma["h"]), (0, yb, mb["h"]), grosor * 0.25, M.BRONCE, p, 4)
        cil("cresta", grosor * 0.2, grosor * 1.3, (0, ya, ma["h"] + grosor * 0.6), M.ACERO, p, seg=4, r2=0.0002)


def cimborrio(p, est, y, r, alto, farol_r):
    """La torre nace del tejado: una falda ancha que recoge la cumbrera y se estrecha hasta el farol."""
    z = medidas(est, y)["h1"]
    h = medidas(est, y)["h"]
    niveles = ((z * 0.9, r * 2.1), (h, r * 1.25), (h + alto * 0.12, r), (h + alto * 0.36, r * 0.86))
    for (za, ra), (zb, rb) in zip(niveles, niveles[1:]):
        cil("cimborrio", ra, zb - za, (0, y, (za + zb) / 2), M.PLACA, p, seg=8, r2=rb)
    top = h + alto * 0.36
    cil("cimborrio_aro", r * 1.02, alto * 0.025, (0, y, top), M.BRONCE, p, seg=8)
    for k in range(8):
        g = k * TAU / 8
        d = Vector((math.cos(g), math.sin(g), 0))
        viga("cimborrio_nervio", Vector((0, y, z)) + d * r * 1.9, Vector((0, y, h + alto * 0.1)) + d * r * 1.02, r * 0.1, M.ACERO, p, 4)
        cil("cimborrio_pinaculo", r * 0.1, alto * 0.24, Vector((0, y, h + alto * 0.24)) + d * r * 1.0, M.ACERO, p, seg=4, r2=0.0002)
        g += TAU / 16
        d = Vector((math.cos(g), math.sin(g), 0))
        K.caja("luz_cimborrio", (r * 0.04, r * 0.09, alto * 0.14), Vector((0, y, h + alto * 0.23)) + d * r * 0.88, M.LUZ, p, rot=(0, 0, g))
    K.gema("gema_farol_mayor", farol_r, (0, y, top + farol_r * 1.0), p)
    for k in range(6):
        g = k * TAU / 6
        viga("farol_barra", (math.cos(g) * r * 0.7, y + math.sin(g) * r * 0.7, top), (math.cos(g) * r * 0.45, y + math.sin(g) * r * 0.45, top + farol_r * 3), r * 0.07, M.BRONCE, p, 4)
    cil("aguja", r * 0.6, alto * 0.62, (0, y, top + farol_r * 3 + alto * 0.31), M.ACERO, p, seg=8, r2=0.0003)


def torre(p, x, y, z0, z1, w, aguja, colgante):
    """Torre que atraviesa el casco de arriba abajo: aguja por encima y aguja colgante por debajo de la quilla."""
    cil("torre", w * 1.12, z1 - z0, (x, y, (z0 + z1) / 2), M.PLACA, p, seg=8, r2=w)
    for f in (0.0, 0.42, 0.7, 1.0):
        cil("torre_cornisa", w * 1.2, w * 0.16, (x, y, z0 + (z1 - z0) * f), M.BRONCE, p, seg=8)
    for k in range(8):
        g = k * TAU / 8
        d = Vector((math.cos(g), math.sin(g), 0))
        viga("torre_nervio", Vector((x, y, z0)) + d * w * 1.14, Vector((x, y, z1)) + d * w * 1.02, w * 0.1, M.ACERO, p, 4)
        cil("torre_pinaculo", w * 0.12, aguja * 0.4, Vector((x, y, z1 + aguja * 0.18)) + d * w * 0.98, M.ACERO, p, seg=4, r2=0.0002)
        g += TAU / 16
        d = Vector((math.cos(g), math.sin(g), 0))
        K.caja("luz_torre", (w * 0.05, w * 0.1, (z1 - z0) * 0.16), Vector((x, y, z0 + (z1 - z0) * 0.85)) + d * w * 0.96, M.LUZ, p, rot=(0, 0, g))
    cil("torre_aguja", w * 0.92, aguja, (x, y, z1 + aguja / 2), M.ACERO, p, seg=8, r2=0.0003)
    cil("torre_colgante", 0.0003, colgante, (x, y, z0 - colgante / 2), M.ACERO, p, seg=8, r2=w * 1.1)


def barbeta(p, y, z0, z1, r):
    cil("barbeta", r * 1.35, z1 - z0, (0, y, (z0 + z1) / 2), M.PLACA, p, seg=12, r2=r)
    cil("barbeta_aro", r * 1.04, (z1 - z0) * 0.1, (0, y, z1), M.BRONCE, p, seg=24)


# ---------------------------------------------------------------- naves

def tenebrario(p):
    est = [(-0.5, 0.008, 0.02, 0.026, 0.036, 0.026, 0.02, 0.014, 0.026),
           (-0.4, 0.026, 0.056, 0.064, 0.088, 0.064, 0.044, 0.03, 0.06),
           (-0.22, 0.035, 0.074, 0.084, 0.15, 0.104, 0.056, 0.036, 0.086),
           (0.14, 0.037, 0.078, 0.088, 0.152, 0.106, 0.058, 0.038, 0.092),
           (0.26, 0.046, 0.08, 0.09, 0.098, 0.092, 0.058, 0.04, 0.09),
           (0.4, 0.046, 0.068, 0.076, 0.092, 0.086, 0.055, 0.04, 0.078),
           (0.44, 0.03, 0.046, 0.05, 0.084, 0.074, 0.05, 0.038, 0.05)]
    casco_basilica(p, est, 54, 0.0013)
    tramos(p, est, -0.35, 0.18, 7, 0.012, 0.012, 0.0062)
    cimborrio(p, est, -0.085, 0.026, 0.15, 0.011)
    for s in (1, -1):
        torre(p, s * 0.08, 0.245, -0.07, 0.135, 0.027, 0.12, 0.085)
    # El castillo de proa sigue las mismas cuadernas y ventanas, más bajas para dejar tirar a la torreta.
    for y in (0.3, 0.39):
        cuaderna(p, est, y, 0.012, 0.009)
    for s in (1, -1):
        for y in (0.33, 0.36):
            ventana(p, medidas(est, y)["c"], y, -0.006, 0.0075, 0.037, s, (medidas(est, y)["c"] - medidas(est, y)["b"]) * 0.78)
    for ya, yb in ((0.29, 0.345), (0.345, 0.4), (0.4, 0.438)):
        ma, mb = medidas(est, ya), medidas(est, yb)
        for s in (1, -1):
            for k, z in (("b", "h3"), ("a", "h1")):
                viga("cornisa", (s * ma[k], ya, ma[z]), (s * mb[k], yb, mb[z]), 0.003, M.BRONCE, p, 4)
    # La fachada es la proa y el rosetón es la boca de la Apagavelas: arquivoltas que se hunden hasta el vacío.
    c = (0, 0.0, 0.03)
    for k, (R, y) in enumerate(((0.056, 0.425), (0.05, 0.438), (0.044, 0.451), (0.0385, 0.464))):
        aro("arquivolta", R, 0.0065, 0.009, (0, y, c[2]), M.PLACA if k % 2 else M.BRONCE, p, 48)
    cil("roseton_fondo", 0.05, 0.004, (0, 0.442, c[2]), M.HOLLIN, p, rot=HACIA_PROA, seg=32)
    aro("gema_roseton", 0.031, 0.0011, 0.0011, (0, 0.466, c[2]), M.GEMA, p, 48)
    for k in range(12):
        g = k * TAU / 12
        d = Vector((math.cos(g), 0, math.sin(g)))
        viga("roseton_radio", Vector((0, 0.45, c[2])) + d * 0.013, Vector((0, 0.46, c[2])) + d * 0.036, 0.0016, M.BRONCE, p, 4)
    H.devoradora((0, 0.452, c[2]), 0.0125, p)
    # Tajamar: la quilla sigue bajo el rosetón y acaba en espolón.
    cen = [(0, y, 0) for y in (0.36, 0.42, 0.47, 0.52)]
    loft("tajamar", cen, [[(w, a), (w * 0.8, b), (0.0006, b - 0.012), (-0.0006, b - 0.012), (-w * 0.8, b), (-w, a)] for w, a, b in ((0.05, -0.02, -0.07), (0.034, -0.026, -0.072), (0.016, -0.036, -0.07), (0.001, -0.052, -0.06))], M.PLACA, p, 0.0012)
    barbeta(p, 0.345, 0.075, 0.106, 0.046)
    barbeta(p, -0.415, 0.045, 0.094, 0.036)
    x = lambda y: medidas(est, y)["c"] + 0.002
    armas("T", p, (0.345, 0.106), (-0.415, 0.094), (-0.306, 0.047), x, -0.018, torreta=0.088)
    carambanos(p, lambda y: medidas(est, y)["b"], -0.4, 0.33, medidas(est, 0)["h3"] - 0.002, 60, 0.02)
    timones(p, -0.45, 0.045, -0.01, 0.05)
    motores(p, [(s * 0.022, -0.5, z) for s in (-1, 1) for z in (0.008, -0.022)], 0.0125)


def sepulcro(p):
    est = [(-0.5, 0.012, 0.03, 0.036, 0.046, 0.034, 0.026, 0.018, 0.034),
           (-0.38, 0.034, 0.074, 0.084, 0.092, 0.07, 0.05, 0.036, 0.078),
           (-0.2, 0.042, 0.09, 0.102, 0.165, 0.112, 0.06, 0.04, 0.104),
           (0.1, 0.042, 0.09, 0.102, 0.165, 0.112, 0.06, 0.04, 0.106),
           (0.24, 0.044, 0.08, 0.09, 0.088, 0.08, 0.055, 0.038, 0.1),
           (0.43, 0.04, 0.062, 0.07, 0.076, 0.07, 0.05, 0.036, 0.09)]
    casco_basilica(p, est, 34, 0.0022)
    tramos(p, est, -0.29, 0.13, 4, 0.018, 0.016, 0.0095)
    cimborrio(p, est, -0.08, 0.032, 0.17, 0.0155)
    # Lápida: losa de proa con remate ojival; el casco entero acaba en ella.
    borde = [(0.06, -0.15), (0.074, -0.12), (0.074, 0.055), (0.062, 0.078), (0.036, 0.098), (0.0, 0.112)]
    borde += [(-a, b) for a, b in reversed(borde[:-1])]
    for f, ya, yb, mat in ((1.0, 0.4, 0.47, M.PLACA), (0.82, 0.465, 0.476, M.ACERO)):
        loft("lapida", [(0, ya, 0), (0, yb, 0)], [[(a * f, (b + 0.02) * f - 0.02) for a, b in borde]] * 2, mat, p)
    viga("gema_lapida", (0, 0.4775, -0.05), (0, 0.4775, 0.05), 0.0026, M.GEMA, p, 4)
    for s in (1, -1):
        viga("lapida_nervio", (s * 0.066, 0.472, -0.135), (s * 0.066, 0.472, 0.055), 0.004, M.BRONCE, p, 4)
        cil("tubo_boca", 0.0165, 0.02, (s * 0.031, 0.478, -0.085), M.BRONCE, p, rot=HACIA_PROA, seg=16)
        cil("tubo_anima", 0.012, 0.001, (s * 0.031, 0.4886, -0.085), M.HOLLIN, p, rot=HACIA_PROA, seg=16)
    barbeta(p, 0.28, 0.06, 0.106, 0.042)
    barbeta(p, -0.4, 0.05, 0.09, 0.036)
    x = lambda y: medidas(est, y)["c"] + 0.003
    armas("S", p, (0.28, 0.106), (-0.4, 0.09), (-0.22, 0.06), x, -0.022, torreta=0.1)
    carambanos(p, lambda y: medidas(est, y)["b"], -0.36, 0.38, 0.036, 34, 0.03)
    carambanos(p, lambda y: 0.076, 0.4, 0.47, 0.055, 5, 0.04, 8)
    timones(p, -0.45, 0.055, -0.012, 0.07)
    motores(p, [(s * 0.028, -0.5, 0) for s in (-1, 1)], 0.02)


def vigilia(p):
    est = [(-0.5, 0.016, 0.04, 0.048, 0.06, 0.044, 0.034, 0.024, 0.044),
           (-0.34, 0.04, 0.09, 0.104, 0.13, 0.09, 0.06, 0.042, 0.1),
           (-0.02, 0.044, 0.1, 0.116, 0.175, 0.118, 0.066, 0.046, 0.118),
           (0.14, 0.04, 0.088, 0.104, 0.09, 0.08, 0.058, 0.042, 0.108),
           (0.5, 0.004, 0.012, 0.016, 0.02, 0.016, 0.01, 0.006, 0.03)]
    casco_basilica(p, est, 20, 0.0035)
    tramos(p, est, -0.3, 0.08, 3, 0.026, 0.02, 0.0)
    cimborrio(p, est, -0.11, 0.04, 0.22, 0.021)
    barbeta(p, 0.2, 0.05, 0.1, 0.06)
    x = lambda y: medidas(est, y)["c"] + 0.004
    armas("V", p, (0.2, 0.1), None, (-0.2, -0.02), x, -0.026, (0.052, 0.4, -0.05))
    carambanos(p, lambda y: medidas(est, y)["b"], -0.32, 0.25, 0.04, 14, 0.045)
    timones(p, -0.45, 0.06, -0.015, 0.09)
    motores(p, [(0, -0.51, 0)], 0.032)


def pulso(y, R):
    """El anillo de la Apagavelas: oscuridad con un borde fino de luz."""
    grupo = K.vacio("pulso", (0, 0, 0))
    aro("pulso_sombra", R, R * 0.07, R * 0.05, (0, y, 0), M.HOLLIN, grupo, 96)
    aro("gema_pulso", R * 0.92, R * 0.008, R * 0.02, (0, y, 0), M.GEMA, grupo, 96)
    aro("gema_pulso_borde", R * 1.075, R * 0.006, R * 0.02, (0, y, 0), M.GEMA, grupo, 96)
    return grupo


# ---------------------------------------------------------------- escena

PUESTOS = (("tenebrario", tenebrario, 100.0, (0, 0, 0)), ("sepulcro", sepulcro, 40.0, (56, 10, -9)), ("vigilia", vigilia, 15.0, (64, 52, 0)))
# nombre: (posición, punto al que mira, lente, escala ortográfica o None, color, naves visibles, con pulso)
TODAS = ("tenebrario", "sepulcro", "vigilia")
VISTAS = {
    "flota_escarcha": ((150, 105, 46), (24, 15, 3.5), 46, None, "escarcha", TODAS, False),
    "flota_indigo": ((150, 105, 46), (24, 15, 3.5), 46, None, "indigo", TODAS, False),
    "basilica": ((76, 50, 36), (0, 3, 10), 38, None, "indigo", ("tenebrario",), False),
    "perfil": ((300, 0, 6), (0, 0, 6), 50, 118, "indigo", ("tenebrario",), False),
    "arriba": ((22, 0, 400), (22, 0, 0), 50, 190, "indigo", TODAS, False),
    "sepulcro": ((56 + 42, 10 + 55, 10), (56, 12, -7), 46, None, "indigo", ("sepulcro",), False),
    "vigilia": ((64 + 17, 52 + 15, 8), (64, 51.5, 1.6), 47, None, "indigo", ("vigilia",), False),
    "proa": ((46, 118, 16), (0, 36, 4), 62, None, "indigo", ("tenebrario",), False),
    "apagavelas": ((105, 170, 34), (0, 26, 1), 47, None, "indigo", ("tenebrario",), True),
}

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    carpeta = os.path.abspath(args[0])
    os.makedirs(carpeta, exist_ok=True)
    K.usar_coleccion(K.escena_nueva("hadal_basilica"))
    H.materiales()
    raices = {}
    for nombre, hacer, eslora, pos in PUESTOS:
        raices[nombre] = K.vacio("nave_" + nombre, pos)
        raices[nombre].scale = (eslora,) * 3
        hacer(raices[nombre])
    onda = pulso(76, 19)
    H.luces_y_mundo()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    print("HADAL", H.usar_gpu(), len(bpy.data.objects), "objetos", flush=True)
    sc.cycles.samples = int(args[1]) if len(args) > 1 else 128
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1920, 1080
    sc.render.resolution_percentage = int(args[2]) if len(args) > 2 else 100
    sc.view_settings.view_transform = "AgX"
    d = bpy.data.cameras.new("cam")
    d.clip_end = 2000
    cam = bpy.data.objects.new("cam", d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for v in args[3].split(",") if len(args) > 3 else VISTAS:
        pos, mira, lente, orto, color, naves, con_pulso = VISTAS[v]
        poner_color(color)
        for nombre, raiz in raices.items():
            for o in raiz.children_recursive:
                o.hide_render = nombre not in naves
        for o in onda.children:
            o.hide_render = not con_pulso
        cam.location = pos
        d.lens = lente
        d.type = "ORTHO" if orto else "PERSP"
        d.ortho_scale = orto or 1
        cam.rotation_euler = (0, 0, math.radians(90)) if v == "arriba" else (Vector(mira) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(carpeta, f"{v}.png")
        bpy.ops.render.render(write_still=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(carpeta, "hadal_basilica.blend"))
