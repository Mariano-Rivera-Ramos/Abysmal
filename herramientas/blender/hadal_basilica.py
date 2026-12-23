"""Concepto elegido para el Coro de Hadal: acorazados con una basílica en el lomo.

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


# ---------------------------------------------------------------- casco

def casco(p, est, n=40, placas=0.0014):
    """est: (y, semiancho, cubierta, quilla). Cubierta plana y panza redonda."""
    cen, sec = [], []
    for i in range(n + 1):
        y = est[0][0] + (est[-1][0] - est[0][0]) * i / n
        a, b = next((a, b) for a, b in zip(est, est[1:]) if y <= b[0] + 1e-9)
        u = (y - a[0]) / (b[0] - a[0])
        w, t, q = (a[k] + (b[k] - a[k]) * u for k in (1, 2, 3))
        d = [(w * 0.9, t), (w, t - 0.12 * (t - q)), (w * 0.97, t - 0.42 * (t - q))]
        d += [(w * math.cos(g), t - 0.5 * (t - q) - 0.5 * (t - q) * math.sin(g)) for g in (0.35, 0.75, 1.15)]
        cen.append((0, y, 0))
        sec.append(d + [(-x, z) for x, z in reversed(d)])
    return loft("casco", cen, sec, M.ACERO, p, placas)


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


# ---------------------------------------------------------------- basílica

def farol(p, pos, r, alto_aguja):
    """Gema en una jaula de seis barrotes con una aguja encima."""
    x, y, z = pos
    cil("farol_base", r * 1.25, r * 0.4, (x, y, z), M.BRONCE, p, seg=8)
    K.gema("gema_farol", r * 0.62, (x, y, z + r * 1.0), p)
    for k in range(6):
        a = k * TAU / 6
        viga("farol_barra", (x + math.cos(a) * r, y + math.sin(a) * r, z), (x + math.cos(a) * r, y + math.sin(a) * r, z + r * 2.2), r * 0.11, M.BRONCE, p, 4)
    cil("farol_tapa", r * 1.3, r * 0.7, (x, y, z + r * 2.5), M.BRONCE, p, seg=6, r2=r * 0.6)
    cil("farol_aguja", r * 0.6, alto_aguja, (x, y, z + r * 2.8 + alto_aguja / 2), M.ACERO, p, seg=6, r2=r * 0.05)


def tejado(p, w, y0, y1, z, h, mat):
    """Tejado a dos aguas a lo largo de la eslora."""
    bm = bmesh.new()
    a = [bm.verts.new(v) for v in ((-w, y0, z), (w, y0, z), (0, y0, z + h))]
    b = [bm.verts.new(v) for v in ((-w, y1, z), (w, y1, z), (0, y1, z + h))]
    for c in ((a[0], a[1], a[2]), (b[0], b[2], b[1]), (a[0], b[0], b[1], a[1]), (a[1], b[1], b[2], a[2]), (a[2], b[2], b[0], a[0])):
        bm.faces.new(c)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K.objeto("tejado", bm, mat, p)


def ojiva(p, x, y, z, w, h, lado, mat, grosor=0.002):
    """Ventana en arco apuntado, en un muro que mira a babor o estribor."""
    pts = [(-w, 0), (w, 0), (w, h * 0.6), (w * 0.62, h * 0.82), (0, h), (-w * 0.62, h * 0.82), (-w, h * 0.6)]
    bm = bmesh.new()
    a = [bm.verts.new((x, y + u, z + v)) for u, v in pts]
    b = [bm.verts.new((x + lado * grosor, y + u, z + v)) for u, v in pts]
    n = len(a)
    for k in range(n):
        bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K.objeto("luz_ojiva" if mat is M.LUZ else "ojiva", bm, mat, p)


def ventana(p, x, y, z, w, h, lado):
    ojiva(p, x, y, z - w * 0.25, w * 1.35, h * 1.12, lado, M.BRONCE, 0.0012)
    ojiva(p, x, y, z, w, h, lado, M.HOLLIN, 0.0018)
    ojiva(p, x, y, z, w * 0.24, h * 0.72, lado, M.LUZ, 0.0022)


def arbotante(p, x0, z0, x1, z1, y, r):
    """Arco que apoya el muro alto en el contrafuerte."""
    pts = []
    for i in range(7):
        g = i / 6 * math.pi / 2
        pts.append((x1 + (x0 - x1) * math.cos(g), y, z0 + (z1 - z0) * math.sin(g)))
    for a, b in zip(pts, pts[1:]):
        viga("arbotante", a, b, r, M.PLACA, p, 4)
    viga("arbotante_lomo", (x0, y, z0 + (z1 - z0) * 0.62), (x1, y, z1 + r * 1.5), r * 0.8, M.ACERO, p, 4)


def basilica(p, y0, y1, z, w, tramos, alto, faroles=True, torres=True):
    """Nave central con tejado, naves laterales, contrafuertes con farol, fachada de dos torres a proa y ábside a popa.
    w: semiancho hasta los contrafuertes; alto: altura del muro de la nave central."""
    nave, lat = w * 0.42, w * 0.78
    largo, paso = y1 - y0, (y1 - y0) / tramos
    ym = (y0 + y1) / 2
    K.caja("nave_central", (nave * 2, largo, alto), (0, ym, z + alto / 2), M.ACERO, p, alto * 0.02)
    tejado(p, nave * 1.12, y0, y1, z + alto, alto * 0.42, M.PLACA)
    viga("cumbrera", (0, y0, z + alto * 1.42), (0, y1, z + alto * 1.42), alto * 0.025, M.BRONCE, p, 6)
    for lado in (1, -1):
        K.caja("nave_lateral", (lat - nave * 0.9, largo * 0.98, alto * 0.5), (lado * (lat + nave * 0.9) / 2, ym, z + alto * 0.25), M.PLACA, p, alto * 0.02)
        viga("cornisa", (lado * lat, y0, z + alto * 0.5), (lado * lat, y1, z + alto * 0.5), alto * 0.03, M.BRONCE, p, 4)
        viga("cornisa", (lado * nave * 1.08, y0, z + alto), (lado * nave * 1.08, y1, z + alto), alto * 0.03, M.BRONCE, p, 4)
        for i in range(tramos):
            y = y0 + paso * (i + 0.5)
            ventana(p, lado * nave, y, z + alto * 0.58, paso * 0.15, alto * 0.33, lado)
            ventana(p, lado * lat, y, z + alto * 0.08, paso * 0.18, alto * 0.33, lado)
        for i in range(tramos):
            y = y0 + paso * i + paso * 0.04
            x = lado * w
            h = alto * (0.98 + 0.12 * math.sin(math.pi * (i + 0.5) / tramos))
            K.caja("contrafuerte_pie", (w * 0.2, paso * 0.26, alto * 0.62), (x, y, z + alto * 0.2), M.ACERO, p, alto * 0.015)
            K.caja("contrafuerte", (w * 0.13, paso * 0.18, h), (x - lado * w * 0.02, y, z + h / 2), M.PLACA, p, alto * 0.012)
            arbotante(p, x, z + alto * 0.45, lado * nave, z + alto * 0.92, y, alto * 0.028)
            if faroles:
                farol(p, (x - lado * w * 0.02, y, z + h), w * 0.075, alto * 0.34)
            else:
                cil("pinaculo", w * 0.08, alto * 0.45, (x - lado * w * 0.02, y, z + h + alto * 0.22), M.ACERO, p, seg=4, r2=0.0003)
    # Ábside a popa: medio octógono con su cubierta en pico.
    cil("abside", nave, alto * 0.86, (0, y0, z + alto * 0.43), M.ACERO, p, seg=10)
    cil("abside_techo", nave * 1.1, alto * 0.45, (0, y0, z + alto * 1.08), M.PLACA, p, seg=10, r2=0.0005)
    if torres:
        t = nave * 0.72
        for lado in (1, -1):
            x = lado * (nave + t * 0.35)
            K.caja("torre", (t, t, alto * 1.45), (x, y1, z + alto * 0.725), M.PLACA, p, t * 0.05)
            for f in (0.5, 1.0, 1.45):
                K.caja("torre_cornisa", (t * 1.14, t * 1.14, alto * 0.04), (x, y1, z + alto * f), M.BRONCE, p)
            ventana(p, x + lado * t / 2, y1, z + alto * 1.08, t * 0.15, alto * 0.3, lado)
            cil("torre_aguja", t * 0.56, alto * 0.95, (x, y1, z + alto * 1.93), M.ACERO, p, seg=8, r2=0.0004)
            for a in range(4):
                g = a * TAU / 4 + TAU / 8
                cil("torre_pinaculo", t * 0.09, alto * 0.3, (x + math.cos(g) * t * 0.62, y1 + math.sin(g) * t * 0.62, z + alto * 1.6), M.BRONCE, p, seg=4, r2=0.0002)
        # Rosetón en la fachada, mirando a proa.
        yf = y1 + t * 0.3
        K.caja("fachada", (nave * 1.5, t * 0.5, alto * 1.12), (0, y1 + t * 0.05, z + alto * 0.56), M.ACERO, p, t * 0.03)
        c = (0, yf + 0.0006, z + alto * 0.72)
        cil("roseton_fondo", nave * 0.52, 0.001, c, M.HOLLIN, p, rot=HACIA_PROA, seg=24)
        aro("roseton", nave * 0.55, nave * 0.05, 0.0015, c, M.BRONCE, p, 32)
        aro("gema_roseton", nave * 0.24, nave * 0.018, 0.0012, c, M.GEMA, p, 24)
        for a in range(12):
            g = a * TAU / 12
            d = Vector((math.cos(g), 0, math.sin(g))) * nave
            viga("roseton_radio", Vector(c) + d * 0.24, Vector(c) + d * 0.54, nave * 0.02, M.BRONCE, p, 4)


def cimborrio(p, y, z, r, alto):
    """Torre del crucero: la más alta, con el farol número quince."""
    cil("cimborrio", r, alto * 0.36, (0, y, z + alto * 0.18), M.PLACA, p, seg=8, r2=r * 0.86)
    cil("cimborrio_aro", r * 0.98, alto * 0.025, (0, y, z + alto * 0.36), M.BRONCE, p, seg=8)
    cil("cimborrio_alto", r * 0.68, alto * 0.2, (0, y, z + alto * 0.46), M.ACERO, p, seg=8, r2=r * 0.55)
    for k in range(8):
        g = (k + 0.5) * TAU / 8
        cil("cimborrio_pinaculo", r * 0.09, alto * 0.2, (math.cos(g) * r * 0.85, y + math.sin(g) * r * 0.85, z + alto * 0.45), M.BRONCE, p, seg=4, r2=0.0002)
        g = k * TAU / 8
        K.caja("luz_cimborrio", (r * 0.06, r * 0.06, alto * 0.13), (math.cos(g) * r * 0.86, y + math.sin(g) * r * 0.86, z + alto * 0.2), M.LUZ, p, rot=(0, 0, g))
    farol(p, (0, y, z + alto * 0.56), r * 0.42, alto * 0.42)


# ---------------------------------------------------------------- naves

def timones(p, y, x, z, s):
    for lado in (1, -1):
        prisma("timon", [(lado * x * 0.6, y), (lado * (x + s), y - s * 0.4), (lado * (x + s), y + s * 0.1), (lado * x * 0.6, y + s * 0.8)], z - 0.002, z + 0.002, M.PLACA, p, 1.0)
    K.caja("timon_vertical", (0.005, s * 0.9, s * 1.1), (0, y, z - s * 0.5), M.PLACA, p)


def tenebrario(p):
    est = [(-0.5, 0.022, 0.03, -0.02), (-0.44, 0.055, 0.034, -0.05), (-0.3, 0.082, 0.036, -0.078), (0.12, 0.085, 0.036, -0.08), (0.3, 0.066, 0.04, -0.07), (0.44, 0.034, 0.048, -0.05), (0.47, 0.028, 0.05, -0.046)]
    casco(p, est, 44)
    x = lambda y: next(a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0]) for a, b in zip(est, est[1:]) if y <= b[0] + 1e-9)
    # Zócalo escalonado sobre el que se levanta la basílica.
    prisma("zocalo", [(-0.074, -0.31), (0.074, -0.31), (0.074, 0.13), (0.05, 0.2), (-0.05, 0.2), (-0.074, 0.13)], 0.034, 0.048, M.PLACA, p, 0.96)
    basilica(p, -0.27, 0.1, 0.048, 0.068, 7, 0.074)
    cimborrio(p, -0.09, 0.048 + 0.09, 0.026, 0.14)
    H.costados("T", p, -0.36, 0.26, lambda y: x(y) * 1.0, 0.012)
    armas("T", p, (0.245, 0.038), (-0.385, 0.036), (-0.32, 0.24), x, 0.026)
    # Apagavelas: cañón de proa rodeado de garras, con faldón de blindaje.
    cil("apagavelas_collar", 0.036, 0.05, (0, 0.462, 0), M.PLACA, p, rot=HACIA_PROA, seg=16)
    cil("apagavelas_canon", 0.026, 0.06, (0, 0.505, 0), M.ACERO, p, rot=HACIA_PROA, seg=16)
    for yy in (0.49, 0.51, 0.53):
        aro("apagavelas_aro", 0.027, 0.0035, 0.003, (0, yy, 0), M.BRONCE, p, 24)
    H.devoradora((0, 0.535, 0), 0.018, p)
    for k in range(6):
        g = k * TAU / 6 + TAU / 12
        d = Vector((math.cos(g), 0, math.sin(g)))
        viga("garra", d * 0.036 + Vector((0, 0.45, 0)), d * 0.046 + Vector((0, 0.53, 0)), 0.006, M.ACERO, p, 4, 0.004)
        viga("garra_punta", d * 0.046 + Vector((0, 0.53, 0)), d * 0.028 + Vector((0, 0.568, 0)), 0.004, M.BRONCE, p, 4, 0.001)
    prisma("espolon", [(-0.012, 0.36), (0.012, 0.36), (0.004, 0.55), (-0.004, 0.55)], -0.05, -0.078, M.PLACA, p, 0.75)
    carambanos(p, x, -0.42, 0.42, 0.028, 60, 0.018)
    timones(p, -0.44, 0.05, -0.01, 0.05)
    motores(p, [(s * 0.03, -0.49, -0.004) for s in (-1, 1)], 0.02)


def sepulcro(p):
    est = [(-0.5, 0.03, 0.03, -0.03), (-0.42, 0.075, 0.035, -0.07), (-0.2, 0.095, 0.038, -0.09), (0.15, 0.095, 0.038, -0.09), (0.36, 0.06, 0.042, -0.07), (0.44, 0.045, 0.045, -0.06)]
    casco(p, est, 24, 0.002)
    x = lambda y: next(a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0]) for a, b in zip(est, est[1:]) if y <= b[0] + 1e-9)
    prisma("zocalo", [(-0.08, -0.22), (0.08, -0.22), (0.08, 0.06), (0.05, 0.12), (-0.05, 0.12), (-0.08, 0.06)], 0.036, 0.05, M.PLACA, p, 0.95)
    basilica(p, -0.17, 0.05, 0.05, 0.074, 3, 0.07, torres=False)
    cimborrio(p, 0.045, 0.05 + 0.06, 0.032, 0.15)
    H.costados("S", p, -0.34, 0.26, x, 0.012)
    armas("S", p, (0.21, 0.04), (-0.34, 0.036), (-0.28, 0.22), x, 0.026)
    # Proa de lápida: losa vertical que se ensancha arriba y abajo.
    perfil = [(-0.108, 0.062), (-0.066, 0.052), (0.02, 0.05), (0.06, 0.066), (0.082, 0.07)]
    bm = bmesh.new()
    ani = [[bm.verts.new((sx * w, yy, z)) for sx, yy in ((-1, 0.42), (1, 0.42), (1, 0.48 + 0.1 * (w - 0.05)), (-1, 0.48 + 0.1 * (w - 0.05)))] for z, w in perfil]
    for a, b in zip(ani, ani[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(ani[0]); bm.faces.new(ani[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    K.objeto("lapida", bm, M.PLACA, p)
    K.caja("lapida_marco", (0.07, 0.006, 0.105), (0, 0.478, -0.02), M.ACERO, p, 0.002)
    viga("lapida_ranura", (0, 0.4825, -0.055), (0, 0.4825, 0.022), 0.0022, M.GEMA, p, 4)
    for s in (1, -1):
        cil("tubo_boca", 0.0135, 0.012, (s * 0.021, 0.482, -0.045), M.BRONCE, p, rot=HACIA_PROA, seg=16)
        cil("tubo_anima", 0.0095, 0.001, (s * 0.021, 0.4886, -0.045), M.HOLLIN, p, rot=HACIA_PROA, seg=16)
    carambanos(p, x, -0.4, 0.4, 0.028, 34, 0.028)
    carambanos(p, lambda y: 0.066, 0.42, 0.48, 0.058, 6, 0.04, 8)
    timones(p, -0.43, 0.06, -0.015, 0.07)
    motores(p, [(s * 0.04, -0.49, -0.004) for s in (-1, 1)], 0.028)


def vigilia(p):
    est = [(-0.5, 0.03, 0.03, -0.03), (-0.38, 0.085, 0.045, -0.08), (0.1, 0.1, 0.05, -0.095), (0.36, 0.07, 0.04, -0.07), (0.48, 0.022, 0.01, -0.03)]
    casco(p, est, 14, 0.003)
    x = lambda y: next(a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0]) for a, b in zip(est, est[1:]) if y <= b[0] + 1e-9)
    prisma("zocalo", [(-0.07, -0.25), (0.07, -0.25), (0.05, 0.08), (-0.05, 0.08)], 0.045, 0.066, M.PLACA, p, 0.92)
    basilica(p, -0.2, 0.0, 0.066, 0.066, 2, 0.075, faroles=False, torres=False)
    cimborrio(p, -0.02, 0.066 + 0.05, 0.036, 0.22)
    H.costados("V", p, -0.32, 0.28, x, 0.01, 1)
    armas("V", p, (0.18, 0.046), None, (-0.2, 0.2), x, 0.03, (0.045, 0.45, -0.05))
    carambanos(p, x, -0.35, 0.35, 0.034, 16, 0.045)
    timones(p, -0.42, 0.06, -0.015, 0.09)
    motores(p, [(0, -0.5, 0)], 0.035)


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
    "flota_escarcha": ((150, 105, 46), (24, 15, 1), 47, None, "escarcha", TODAS, False),
    "flota_indigo": ((150, 105, 46), (24, 15, 1), 47, None, "indigo", TODAS, False),
    "basilica": ((66, 42, 34), (0, -7, 14), 46, None, "escarcha", ("tenebrario",), False),
    "perfil": ((300, 0, 6), (0, 0, 6), 50, 118, "escarcha", ("tenebrario",), False),
    "arriba": ((22, 0, 400), (22, 0, 0), 50, 190, "escarcha", TODAS, False),
    "sepulcro": ((56 + 42, 10 + 55, 10), (56, 13, -8), 54, None, "escarcha", ("sepulcro",), False),
    "vigilia": ((64 + 17, 52 + 15, 8), (64, 52, 1), 55, None, "escarcha", ("vigilia",), False),
    "apagavelas": ((105, 170, 34), (0, 26, 1), 47, None, "escarcha", ("tenebrario",), True),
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
