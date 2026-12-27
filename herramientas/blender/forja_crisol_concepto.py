"""Crisol de la Forja de Batis, copiado de su arte conceptual (el acorazado con boca de horno) con la misma cámara.

Referencia: biblia/referencias/forja-crisol-concepto.jpg. Maqueta de concepto; la versión del juego la saca forja_juego.py.
Uso: blender --background --factory-startup --python forja_crisol_concepto.py -- <carpeta> [muestras] [porcentaje] [vistas]
Vistas: concepto, bloques (en gris, sin efectos), proa, popa, arriba. Ejes: proa +Y, estribor +X, Z arriba; 1 u = 1 m, 181 de eslora.
Las posiciones salen de los píxeles del concepto con concepto/calco.py: CAM.en(px, py, x=plano).
"""
import math
import os
import random
import sys

_AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [_AQUI, os.path.join(_AQUI, "concepto")]
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import kit_forja as K
import hadal_piezas as P
from kit_forja import TAU
from calco import Camara, punto_de_fuga
from hadal_piezas import Mat, caja, cil, interpola, lamina, luces, malla, movil, principal, rejilla, tubo

CAM = Camara(1344, 756, punto_de_fuga((440, 329), (1000, 240), (653, 458), (1060, 357)), 54, (650, 380), 142.64)
FUEGO = (1.0, 0.19, 0.002)


def materiales():
    P.materiales()
    Mat.CASCO = P._metal("forja_casco", (0.125, 0.105, 0.09), (0.035, 0.03, 0.028), 0.85, 0.0)
    Mat.PLACA = P._metal("forja_placa", (0.2, 0.185, 0.165), (0.07, 0.064, 0.058), 0.4, 0.0)
    Mat.CUBIERTA = P._metal("forja_cubierta", (0.38, 0.285, 0.185), (0.17, 0.125, 0.085), 0.35, 0.0)
    Mat.COBRE = P._metal("forja_tubo", (0.36, 0.19, 0.095), (0.12, 0.065, 0.04), 0.3, 0.0)
    Mat.CHIMENEA = P._metal("forja_chimenea", (0.24, 0.15, 0.1), (0.07, 0.05, 0.042), 1.0, 0.0)
    Mat.BRASA = K._material("forja_brasa", (0.1, 0.01, 0.0), 0.0, 0.6, FUEGO, 1.0)
    Mat.GEMA = K._material("forja_gema", (0.3, 0.0, 0.02), 0.0, 0.15, (1.0, 0.012, 0.018), 0.75)
    Mat.LUZ = K._material("forja_luz", (0.1, 0.08, 0.05), 0.0, 0.5, (1.0, 0.42, 0.07), 1.9)
    Mat.NUCLEO = K._material("forja_nucleo", (0, 0, 0), 0.0, 1.0, (1.0, 0.42, 0.03), 1.6)
    Mat.CHISPA = K._material("forja_chispa", (0, 0, 0), 0.0, 1.0, (1.0, 0.16, 0.012), 4.0)
    Mat.LLAMA = _llama()


def _llama():
    """Pared del horno: lenguas verticales de rojo a amarillo, más claras cuanto más adentro."""
    m = K._material("forja_llama", (0, 0, 0), 0.0, 1.0, FUEGO, 1.25)
    nt = m.node_tree
    n = lambda t: nt.nodes.new("ShaderNode" + t)
    geo, estira, ruido, rampa, sep, hondo, suma = n("NewGeometry"), n("Mapping"), n("TexNoise"), n("ValToRGB"), n("SeparateXYZ"), n("MapRange"), n("Math")
    estira.inputs["Scale"].default_value = (0.5, 0.35, 0.16)
    ruido.inputs["Scale"].default_value, ruido.inputs["Detail"].default_value, ruido.inputs["Distortion"].default_value = 1.6, 5.0, 1.4
    for a, b in ((geo.outputs["Position"], estira.inputs[0]), (estira.outputs[0], ruido.inputs["Vector"]), (geo.outputs["Position"], sep.inputs[0]),
                 (sep.outputs["Y"], hondo.inputs["Value"]), (ruido.outputs[0], suma.inputs[0]), (hondo.outputs[0], suma.inputs[1]), (suma.outputs[0], rampa.inputs[0]),
                 (rampa.outputs[0], nt.nodes["Principled BSDF"].inputs["Emission Color"])):
        nt.links.new(a, b)
    for k, v in (("From Min", 56), ("From Max", 45), ("To Min", -0.22), ("To Max", 0.22)):
        hondo.inputs[k].default_value = v
    e = rampa.color_ramp.elements
    e[0].position, e[0].color, e[1].position, e[1].color = 0.25, (0.3, 0.012, 0.0, 1), 0.78, (1.0, 0.62, 0.09, 1)
    e.new(0.45).color, e.new(0.62).color = (0.9, 0.09, 0.0, 1), (1.0, 0.3, 0.008, 1)
    return m


# ---------------------------------------------------------------- casco

# y, radio, altura del centro
VIENTRE = [(-106, 0.5, 2.0), (-98, 3.4, 1.2), (-89, 6.6, 0.5), (-80, 8.7, 0.1), (-70, 9.6, 0), (22, 9.6, 0), (28, 9.2, 0), (34, 7.6, 0), (38, 5.0, 0), (39.5, 2.0, 0)]
# y, semiancho arriba, semiancho abajo, cubierta, fondo
OBRA = [(-121.6, 0.8, 0.4, 8.9, 6.6), (-120.4, 2.6, 1.0, 9.0, 4.0), (-117, 4.2, 1.3, 9.2, 1.8), (-110, 5.6, 1.5, 9.6, -0.6), (-100, 6.7, 2.2, 10.0, -3.0), (-89, 7.4, 3.8, 10.3, -5.4), (-79, 7.8, 6.4, 10.5, -4.0), (-70, 8.0, 8.0, 10.6, 1.0), (-57.5, 8.0, 8.0, 10.7, 2.0),
        (-54, 8.0, 8.0, 12.0, 2.0), (22, 8.0, 8.0, 12.0, 2.0)]
RODA = [(-6.9, 58.5), (-3.5, 56.6), (-0.5, 55.4), (3.0, 54.6), (6.7, 55.0), (13.8, 57.3)]  # altura, y del filo de proa
PROA0 = 20.0
BOCA = Vector((0, 53.4, 3.5))
BOCA_R = (6.3, 5.4)  # a lo largo y en alto
_PIEL = None


def cubierta(y):
    return interpola(OBRA, y)[2] if y < PROA0 else 12.0 + 1.8 * max(0.0, (y - 30) / 27.3) ** 1.6


def manga(y, z=None):
    """Semiancho del casco alto en y; en la proa depende también de la altura, porque el filo está inclinado."""
    if y < PROA0:
        return interpola(OBRA, y)[0]
    filo = interpola(RODA, 13.8 if z is None else z)[0]
    return max(0.12, 8.0 * (1 - max(0.0, (y - 29) / (filo - 29)) ** 2.4))


def casco_proa():
    """La cabeza: cuña alta con la boca cortada de lado a lado y la garganta del Aliento en su fondo."""
    perfil = [(0, 1.0), (0.12, 0.99), (0.3, 0.96), (0.5, 0.95), (0.68, 0.92), (0.82, 0.82), (0.93, 0.62), (1.0, 0.3)]
    filas, pasos = [], 10 if P.LIGERO else 26
    for i in range(pasos + 1):
        t = i / pasos
        lado = []
        for h, q in perfil:
            y = PROA0 + t * 38
            z = (cubierta(min(y, 57.3)) * (1 - h) + (-9.0 + 2.1 * t) * h)
            filo = interpola(RODA, max(-6.9, min(13.8, z)))[0]
            y = PROA0 + t * (filo - PROA0)
            lado.append((manga(y, max(-6.9, min(13.8, z))) * q, y, z))
        filas.append(lado + [(-x, y, z) for x, y, z in reversed(lado)])
    o = rejilla("proa", filas, Mat.CASCO, True, True)
    seg = 20 if P.LIGERO else 56
    bm = bmesh.new()
    aros = [[bm.verts.new((x, BOCA.y + math.cos(a) * BOCA_R[0], BOCA.z + math.sin(a) * BOCA_R[1])) for a in (k * TAU / seg for k in range(seg))] for x in (-20, 20)]
    for k in range(seg):
        bm.faces.new((aros[0][k], aros[0][(k + 1) % seg], aros[1][(k + 1) % seg], aros[1][k]))
    bm.faces.new(aros[0])
    bm.faces.new(aros[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    restar(o, K.objeto("corte", bm, Mat.LLAMA))
    restar(o, cil(3.3, (0, 40, BOCA.z), (0, 50, BOCA.z), Mat.LLAMA, 16 if P.LIGERO else 32))
    cil(3.25, (0, 40.1, BOCA.z), (0, 40.6, BOCA.z), Mat.NUCLEO, 16 if P.LIGERO else 32, nombre="nucleo")
    # La masa de fuego que llena el fondo de la boca
    n, m = (16, 8) if P.LIGERO else (40, 20)
    rejilla("fuego", [[(5.6 * math.sin(b) * math.sin(a), 47.0 + 6.6 * math.cos(b), BOCA.z + 5.2 * math.sin(b) * math.cos(a)) for a in (k * TAU / n for k in range(n))] for b in (0.02 + 1.6 * i / m for i in range(m + 1))], Mat.LLAMA, True, True, True)
    return o


def restar(o, corte):
    m = o.modifiers.new("corte", "BOOLEAN")
    m.object, m.operation, m.solver, m.material_mode = corte, "DIFFERENCE", "EXACT", "TRANSFER"
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    o.data = me
    bpy.data.objects.remove(corte)


def vientre():
    seg, pasos = (40, 22) if P.LIGERO else (64, 90)
    ys = sorted({-106 + 145.5 * i / pasos for i in range(pasos + 1)} | {e[0] for e in VIENTRE}) if not P.LIGERO else [e[0] for e in VIENTRE]
    filas = []
    for y in ys:
        r, z = interpola(VIENTRE, y)
        filas.append([(r * math.sin(a), y, z + r * math.cos(a)) for a in ((k + 0.5) * TAU / seg for k in range(seg))])
    return rejilla("vientre", filas, Mat.CASCO, True, True, True)


def obra():
    ys = [e[0] for e in OBRA] if P.LIGERO else sorted({-121.6 + 143.6 * i / 50 for i in range(51)} | {e[0] for e in OBRA})
    filas = []
    for y in ys:
        w, wb, t, b = interpola(OBRA, y)
        lado = [(w, y, t), (w * 0.985, y, t - 1.4), (w * 0.6 + wb * 0.4, y, (t + b) / 2), (wb, y, b)]
        filas.append(lado + [(-x, y, z) for x, y, z in reversed(lado)])
    return rejilla("obra_muerta", filas, Mat.CASCO, True, True)


def piel(*objs):
    """Superficie del casco, para pegarle cosas."""
    global _PIEL
    bm = bmesh.new()
    for o in objs:
        bm.from_mesh(o.data)
    _PIEL = BVHTree.FromBMesh(bm)
    bm.free()


def pega(lado, y, z, fuera=0.0):
    """Punto del costado en (y, z) y su normal."""
    p, n, *_ = _PIEL.ray_cast(Vector((lado * 40, y, z)), Vector((-lado, 0, 0)))
    if p is None:
        raise ValueError(f"no hay casco en y={y}, z={z}")
    n = n if n.x * lado > 0 else -n
    return p + n * fuera, n


def en_casco(px, py, x=-8.0):
    """(y, z) del casco bajo un píxel del concepto."""
    for _ in range(4):
        _, y, z = CAM.en(px, py, x=x)
        y = min(y, 56.0)
        z = max(-6.4, min(cubierta(y) - 0.3, z))
        x = pega(-1, y, z)[0].x
    return y, z


def linea(puntos, r, mat, nombre, lado, fuera=0.02, paso=0.8):
    """Hilo pegado al casco que pasa por los (y, z)."""
    sale = []
    for a, b in zip(puntos, puntos[1:]):
        n = max(1, round(math.dist(a, b) / (paso * (3 if P.LIGERO else 1))))
        sale += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    return tubo([pega(lado, *p, fuera)[0] for p in sale + [puntos[-1]]], r, mat, nombre)


def bolas(nombre, lista, mat):
    """Muchas bolitas en una sola malla. lista: (centro, radio)."""
    molde = bmesh.new()
    bmesh.ops.create_icosphere(molde, subdivisions=1, radius=1)
    vs, cs = [v.co.copy() for v in molde.verts], [[v.index for v in f.verts] for f in molde.faces]
    molde.free()
    me = bpy.data.meshes.new(nombre)
    me.from_pydata([Vector(p) + v * r for p, r in lista for v in vs], [], [[i + k * len(vs) for i in c] for k in range(len(lista)) for c in cs])
    me.materials.append(mat)
    o = bpy.data.objects.new(nombre, me)
    K._COL.objects.link(o)
    return o


def remaches(puntos, r=0.13):
    if P.LIGERO or not puntos:
        return
    bolas("remache", [(p, r) for p in puntos], Mat.PLACA)


def costuras():
    """Chapas del casco: aros y listones oscuros con su fila de remaches. En el juego las pinta el sombreador."""
    if P.LIGERO:
        return
    puntos = []
    for y in (32, 21.7, -2.8, -18, -31, -45.8, -55, -69, -81):
        r, z = interpola(VIENTRE, y)
        aro = [(r + 0.03, a) for a in (k * TAU / 72 for k in range(72))]
        tubo([(q * math.sin(a), y, z + q * math.cos(a)) for q, a in aro], 0.11, Mat.NEGRO, "costura", True)
        puntos += [(q * math.sin(a), y + s * 0.5, z + q * math.cos(a)) for q, a in aro for s in (1, -1)]
    for s in (1, -1):
        for z in (2.0, -4.0):
            linea([(31, z), (-80, z)], 0.09, Mat.NEGRO, "costura", s)
            puntos += [pega(s, 31 - 1.1 * k, z + d)[0] for k in range(100) for d in (0.45, -0.45)]
        # Chapas de la cabeza
        for px in ([(212, 341), (200, 365), (201, 382)], [(287, 350), (285, 379)], [(345, 341), (342, 400)], [(287, 361), (340, 355)], [(345, 372), (404, 364)], [(280, 437), (300, 465), (335, 463)],
                   [(300, 480), (340, 474), (405, 467)], [(195, 530), (194, 555)], [(225, 515), (226, 547)], [(268, 515), (264, 535)], [(300, 402), (342, 400)]):
            linea([en_casco(*p) for p in px], 0.09, Mat.NEGRO, "costura", s)
        for y0, y1 in ((41, 30), (30, 20)):
            puntos += [pega(s, y0 + (y1 - y0) * k / 12, z)[0] for k in range(12) for z in (10.7, -2.2)]
        linea([(20, 9.6), (-54, 9.6)], 0.07, Mat.NEGRO, "costura", s)
        puntos += [pega(s, 19 - 1.4 * k, 11.2)[0] for k in range(52)]
    remaches(puntos)


def cubiertas():
    n = 14 if P.LIGERO else 60
    for a, b in ((-121.3, -57.5), (-54, 56.6)):
        ys = [a + (b - a) * i / n for i in range(n + 1)]
        rejilla("cubierta", [[(s * max(0.05, manga(y) - 0.35), y, cubierta(y) + 0.05) for s in (1, 0, -1)] for y in ys], Mat.CUBIERTA)
        for s in (1, -1):
            tubo([(s * manga(y), y, cubierta(y) + 0.1) for y in ys], 0.2, Mat.PLACA, "borde")
            baranda([(s * (manga(y) - 0.1), y, cubierta(y) + 0.1) for y in ys if y < 38])
    for s in (1, -1):  # amurada de la proa
        rejilla("amurada", [[(s * manga(y), y, cubierta(y)), (s * manga(y), y, cubierta(y) + h)] for y, h in ((41, 0.1), (43, 0.9), (48, 1.0), (53, 1.0), (57.2, 1.0))], Mat.PLACA, grosor=0.2)
    if not P.LIGERO:
        for x in (-6, -4.5, -3, -1.5, 0, 1.5, 3, 4.5, 6):
            tubo([(x, y, cubierta(y) + 0.05) for y in range(12, 47 - int(abs(x) * 1.6), 2)], 0.035, Mat.NEGRO, "tabla")


def baranda(borde):
    if P.LIGERO:
        return
    for h in (0.6, 1.15):
        tubo([(x, y, z + h) for x, y, z in borde], 0.045, Mat.PLACA, "baranda")
    largo = 0.0
    for a, b in zip(borde, borde[1:]):
        largo += math.dist(a, b)
        if largo > 2.2:
            largo = 0.0
            tubo([b, (b[0], b[1], b[2] + 1.15)], 0.05, Mat.PLACA, "baranda")


# ---------------------------------------------------------------- la boca

def dientes():
    """Púas de blindaje que montan sobre el borde de la boca, en los dos costados, y las dos del filo."""
    for s in (1, -1):
        for grados, largo in ((91, 1.7), (113, 1.9), (136, 1.8), (159, 1.1), (207, 1.2), (230, 1.9), (253, 2.1), (275, 2.0)):
            a = math.radians(grados)
            borde = Vector((0, BOCA.y + math.cos(a) * BOCA_R[0], BOCA.z + math.sin(a) * BOCA_R[1]))
            dentro = Vector((0, -math.cos(a) / BOCA_R[0], -math.sin(a) / BOCA_R[1])).normalized()
            atras = borde - dentro * largo * 0.6
            try:
                p, n = pega(s, atras.y, atras.z, 0.12)
                m, n = pega(s, *(borde - dentro * 0.15).yz, 0.0)
            except ValueError:
                continue
            eje = Vector((0, dentro.y, dentro.z))
            t = n.cross(eje).normalized()
            ancho = 0.8
            punta = m + eje * largo
            # Rombo en cuña: raíz sobre la chapa, panza en el borde y punta hacia dentro
            malla("diente", [p, m + t * ancho, punta, m - t * ancho, m + n * 0.42, m - n * 0.5],
                  [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)], Mat.PLACA)
    for z0, z1, y0, y1 in ((9.4, 6.2, 56.1, 54.9), (-2.4, 0.6, 56.4, 55.3)):
        malla("diente", [(0.8, y0 - 1.6, z0), (-0.8, y0 - 1.6, z0), (0.0, y0 + 0.15, z0), (0, y1, z1)], [(0, 1, 2), (0, 2, 3), (2, 1, 3), (1, 0, 3)], Mat.PLACA)


def grietas():
    """Costuras al rojo alrededor de la boca y del vientre."""
    trazos = [[(242, 407), (265, 385), (285, 381), (300, 402)], [(259, 441), (280, 437)], [(250, 487), (269, 501), (273, 513)], [(407, 342), (405, 365), (421, 380)]]
    for s in (1, -1):
        for t in trazos:
            linea([en_casco(*p) for p in t], 0.16, Mat.BRASA, "brasa", s)
        r, z = interpola(VIENTRE, 10.6)
        n = 8 if P.LIGERO else 24
        arco = [math.radians(48 + 92 * i / n) for i in range(n + 1)]
        tubo([(s * math.sin(a) * (r + 0.02), 10.6 - 0.6 * math.sin(i / n * math.pi), z + math.cos(a) * (r + 0.02)) for i, a in enumerate(arco)],
             [0.08 + 0.14 * math.sin(i / n * math.pi) for i in range(n + 1)], Mat.BRASA, "brasa")
        # Resplandor en el borde de la boca
        borde = []
        for k in range(20):
            a = math.radians(98 + 164 * k / 19)
            try:
                borde.append(pega(s, BOCA.y + math.cos(a) * (BOCA_R[0] + 0.25), BOCA.z + math.sin(a) * (BOCA_R[1] + 0.25), 0.0)[0])
            except ValueError:
                pass
        tubo(borde, 0.2, Mat.NEGRO, "labio")


def conductos():
    """Los dos tubos de cada costado que purgan el calor del Aliento desde la boca hasta la torre."""
    for s in (1, -1):
        placa = [en_casco(*p) for p in ((280, 437), (300, 402), (343, 400), (352, 420), (338, 463), (300, 465))]
        c = pega(s, 42.0, 4.7, 0)[0]
        cara = [pega(s, y, z, 0.32)[0] for y, z in placa]
        malla("placa_conducto", cara + [p - Vector((s * 1.0, 0, 0)) for p in cara], [tuple(range(6)), tuple(range(6, 12))] + [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)], Mat.PLACA)
        remaches([p.lerp(c + Vector((s * 0.35, 0, 0)), 0.14) for p in cara], 0.2)
        cil(2.1, c - Vector((s * 0.5, 0, 0)), c + Vector((s * 0.6, 0, 0)), Mat.NEGRO, 20)
        cil(1.25, c + Vector((s * 0.55, 0, 0)), c + Vector((s * 0.7, 0, 0)), Mat.NUCLEO, 16, nombre="nucleo")
        for dz, dx in ((0.95, 0.0), (-0.95, 0.35)):
            eje = [(8.0, 42.4, 4.6 + dz * 0.8), (9.0, 41.2, 4.6 + dz), (9.2, 34.2, 4.5 + dz), (9.6, 26.0, 9.4 + dz), (9.8, -0.6, 9.9 + dz), (9.0, -5.0 - dz * 0.6, 13.4 + dz * 0.8), (6.6, -5.6 - dz * 1.2, 15.0 + dz * 0.6), (3.8, -5.6 - dz * 1.2, 14.6 + dz * 0.4)]
            eje = curva([Vector((s * (x + dx), y, z)) for x, y, z in eje], 6 if P.LIGERO else 7)
            o = tubo(eje, 0.72, Mat.COBRE, "conducto")
            o.data.bevel_resolution = o["redondo"] = 3
            for y in (38.5, 34, 24.5, 17, 8.5, 0.6):
                i = min(range(1, len(eje) - 1), key=lambda k: abs(eje[k].y - y) + (9 if eje[k].z > 12 else 0))
                a, b = max(((eje[k], eje[k + 1]) for k in (i - 1, i)), key=lambda q: (q[1] - q[0]).length)
                p = a.lerp(b, max(0.05, min(0.95, (y - a.y) / (b.y - a.y)))) if abs(b.y - a.y) > 0.01 else a
                d = (b - a).normalized()
                cil(0.92, p - d * 0.28, p + d * 0.28, Mat.PLACA, 12, nombre="abrazadera")
        tubo(curva([Vector((s * x, y, z)) for x, y, z in ((8.6, 41.5, 4.7), (8.9, 34.2, 4.5), (9.3, 26.0, 9.4), (9.5, -0.6, 9.9), (9.0, -3.6, 12))], 6), 0.5, Mat.BRASA, "brasa")


def curva(p, n):
    """Redondea los codos de una línea quebrada."""
    sale = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        r = min(2.2, (b - a).length * 0.45, (c - b).length * 0.45)
        u, v = b + (a - b).normalized() * r, b + (c - b).normalized() * r
        sale += [u * (1 - t) ** 2 + b * 2 * t * (1 - t) + v * t * t for t in (i / n for i in range(n + 1))]
    return sale + [p[-1]]


def aletas():
    for s in (1, -1):
        malla("aleta", [(s * x, y, z + d) for d in (0.55, -0.55) for x, y, z in ((5.2, 45.6, -1.8), (14.4, 42.0, -2.9), (14.4, 38.8, -2.8), (9.0, 38.6, -1.8), (6.4, 35.0, -1.0))],
              [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(k, k + 5, (k + 1) % 5 + 5, (k + 1) % 5) for k in range(5)], Mat.PLACA)
        malla("quilla_balance", [(s * 7.2, -3, -5.4), (s * 10.2, -8, -6.6), (s * 10.2, -54, -6.6), (s * 7.2, -59, -5.4)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.6)
        malla("aleta_popa", [(s * 3, -80, -5.6), (s * 8.4, -88, -5.2), (s * 8.0, -94, -4.2), (s * 2.5, -96, -2.4)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.5)
        # Eje, arbotante y hélice
        cil(0.4, (s * 3.6, -92, -2.2), (s * 3.6, -106, -2.6), Mat.PLACA, 8)
        cil(0.35, (s * 3.6, -103, -2.5), (s * 2.2, -102, 2.5), Mat.PLACA, 6)
        cil(0.75, (s * 3.6, -105, -2.6), (s * 3.6, -107.4, -2.65), Mat.COBRE, 10, 0.15)
        for k in range(4):
            a = k * TAU / 4 + 0.5
            u, v = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            c = Vector((s * 3.6, -105.8, -2.6))
            malla("pala", [c + u * 0.5 - v * 0.4 + Vector((0, 0.4, 0)), c + u * 0.5 + v * 0.4 - Vector((0, 0.4, 0)), c + u * 2.7 + v * 1.1 - Vector((0, 0.6, 0)), c + u * 2.9, c + u * 2.6 - v * 0.8 + Vector((0, 0.6, 0))], [(0, 1, 2, 3, 4)], Mat.COBRE, grosor=0.16)
    malla("timon", [(0, -111.5, 2.4), (0, -119.2, 3.2), (0, -119.4, -6.6), (0, -112.6, -6.8)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.8)


# ---------------------------------------------------------------- luces y gemas

def ojos_y_gemas():
    vistas = [[(554, 383), (589, 377), (629, 370), (662, 364), (694, 358)], [(739, 352), (769, 346), (797, 340), (1046, 290), (1069, 285), (1090, 280), (1111, 276)]]
    chicos = [(8.4, -92.5), (8.2, -98), (8.2, -63), (8.2, -66), (8.2, -69), (8.3, -78), (8.3, -81), (8.3, -84)]
    for s in (1, -1):
        for q in vistas[0]:
            p, n = pega(s, *en_casco(*q))
            cil(0.62, p - n * 0.2, p + n * 0.16, Mat.LUZ, 8 if P.LIGERO else 16, nombre="luz")
            aro(p + n * 0.1, n, 0.75, 0.17, Mat.COBRE)
        for q in vistas[1]:
            conductora(*pega(s, *en_casco(*q)))
        for k, (z, y) in enumerate(chicos):
            p, n = pega(s, y, z)
            cil(0.3, p - n * 0.1, p + n * 0.05, Mat.LUZ if k < 2 else Mat.NEGRO, 6 if P.LIGERO else 10, nombre="luz" if k < 2 else "ojo")


def aro(p, n, r, grueso, mat, lados=20):
    u = n.cross(Vector((0, 0, 1))).normalized()
    v = n.cross(u)
    lados = 8 if P.LIGERO else lados
    tubo([p + (u * math.cos(a) + v * math.sin(a)) * r for a in (k * TAU / lados for k in range(lados))], grueso, mat, "aro", True)


def conductora(p, n):
    """Gema facetada y alargada, engastada en un marco de seis lados."""
    u = Vector((0, 1, 0))
    v = n.cross(u).normalized()
    v = v if v.z > 0 else -v
    seis = lambda a, b, h: [p + n * h + u * x * a + v * y * b for x, y in ((0, 1), (1, 0.5), (1, -0.5), (0, -1), (-1, -0.5), (-1, 0.5))]
    malla("marco", seis(1.4, 2.0, -0.4) + seis(1.3, 1.9, 0.35) + seis(1.0, 1.55, 0.35), [tuple((i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i)) for i in range(6)] + [(6 + i, 6 + (i + 1) % 6, 12 + (i + 1) % 6, 12 + i) for i in range(6)], Mat.PLACA)
    g = malla("gema", [q - p for q in seis(1.02, 1.6, 0.0) + seis(0.5, 0.85, 0.75)], [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)] + [(6, 7, 8, 9, 10, 11), (5, 4, 3, 2, 1, 0)], Mat.GEMA)
    g.location = p
    if not P.LIGERO:
        for a, b in zip(seis(1.0, 1.55, 0.06), seis(0.5, 0.85, 0.77)):
            tubo([a, b], 0.045, Mat.NEGRO, "reja")
        tubo(seis(0.5, 0.85, 0.77), 0.045, Mat.NEGRO, "reja", True)


# ---------------------------------------------------------------- superestructura

def bloque(y0, y1, x, z0, z1, mat=None, merma=0.5, ventanas=0, luz=True):
    """Caseta de paredes inclinadas. ventanas: cuántas por costado."""
    mat = mat or Mat.PLACA
    malla("caseta", [(s * (x - m), y, z) for z, m in ((z0, 0), (z1, merma)) for s, y in ((1, y0 + m), (1, y1 - m), (-1, y1 - m), (-1, y0 + m))],
          [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat)
    x -= merma
    caja((-x - 0.15, y0 + merma - 0.15, z1 - 0.12), (x + 0.15, y1 - merma + 0.15, z1 + 0.12), Mat.PLACA, "cornisa")
    for k in range(ventanas):
        y = y0 + (y1 - y0) * (k + 0.5) / ventanas
        for s in (1, -1):
            caja((s * (x + merma * 0.4), y - 0.24, z0 + (z1 - z0) * 0.5 - 0.35), (s * (x + merma * 0.55 + 0.12), y + 0.24, z0 + (z1 - z0) * 0.5 + 0.35), Mat.LUZ if luz else Mat.NEGRO, "luz" if luz else "hueco")


def octo(y, tramos, mat, nombre="torre", alarga=1.0):
    return rejilla(nombre, [[(r * math.sin(a), y + alarga * r * math.cos(a), z) for a in ((k + 0.5) * TAU / 8 for k in range(8))] for r, z in tramos], mat, True, True)


def torre():
    bloque(-21, 1.5, 6.0, 11.9, 16.2, merma=0.7)
    bloque(-25, -9, 5.0, 16.2, 18.8, merma=0.6)
    y = -9.6
    octo(y, ((5.4, 11.9), (5.0, 16.2)), Mat.PLACA)
    octo(y, ((4.5, 16.2), (3.7, 20.0), (3.8, 20.6), (4.7, 21.7), (4.7, 22.7)), Mat.PLACA)
    octo(y, ((4.5, 22.7), (4.5, 23.6)), Mat.NEGRO)
    octo(y, ((4.75, 23.6), (4.7, 24.0), (4.4, 25.5)), Mat.PLACA)
    bloque(-19.0, -10.5, 3.3, 18.8, 24.6, merma=0.3)
    for k in range(8):  # puente acristalado
        if k in (3, 4):
            continue
        a, b = ((j + 0.5) * TAU / 8 for j in (k, k + 1))
        p, q = (Vector((4.56 * math.sin(t), y + 4.56 * math.cos(t), 23.15)) for t in (a, b))
        for i in range(1 if P.LIGERO else 4):
            f = (0.04, 0.96) if P.LIGERO else ((i + 0.12) / 4, (i + 0.88) / 4)
            u, v = p.lerp(q, f[0]), p.lerp(q, f[1])
            malla("luz_puente", [u - Vector((0, 0, 0.33)), v - Vector((0, 0, 0.33)), v + Vector((0, 0, 0.33)), u + Vector((0, 0, 0.33))], [(0, 1, 2, 3)], Mat.LUZ, grosor=0.12)
        m = (a + b) / 2
        d = Vector((math.sin(m), math.cos(m), 0))
        for t in (-0.9, 0.9):
            c = Vector((0, y, 19.0)) + d * 3.62 + Vector((d.y, -d.x, 0)) * t
            cil(0.24, c - d * 0.1, c + d * 0.14, Mat.LUZ, 8, nombre="luz")
    for z, r in ((16.2, 5.5), (25.5, 4.3)):
        baranda([(r * math.sin(a), y + r * math.cos(a), z) for a in (k * TAU / 24 for k in range(-9, 10))])
    # Director de tiro con su telémetro
    octo(y - 0.8, ((2.4, 25.4), (1.9, 26.8)), Mat.PLACA)
    caja((-1.5, y - 2.4, 26.8), (1.5, y + 0.8, 28.9), Mat.PLACA, "director")
    cil(0.42, (-2.9, y - 0.8, 28.0), (2.9, y - 0.8, 28.0), Mat.PLACA, 10)
    for s in (1, -1):
        cil(0.4, (s * 3.6, y + 2.6, 25.5), (s * 3.6, y + 2.6, 26.9), Mat.PLACA, 8)
        # Alerones
        for yb, zb, x in ((-17.5, 21.6, 7.6), (-15.5, 17.4, 8.0)):
            malla("aleron", [(s * a, yb + b, zb + c) for a, b, c in ((3, 2.6, 0), (x, 1.8, 0), (x, -1.8, 0), (3, -2.6, 0), (3, 1.6, -2.4), (x - 1.6, 1.0, -0.9), (x - 1.6, -1.0, -0.9), (3, -1.6, -2.4))],
                  [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], Mat.PLACA)
            rejilla("antepecho", [[(s * a, yb + b, zb + h) for a, b in ((3, 2.6), (x, 1.8), (x, -1.8), (3, -2.6))] for h in (0, 1.4)], Mat.PLACA, grosor=0.2)
        for k in range(3):
            respiradero((s * 5.6, -8.6 - 3.2 * k, 12.0), s, 0.5, 2.6)
    mastil()
    for s in (1, -1):  # panel inclinado entre los conductos y las casamatas
        malla("panel", [(s * x, y, z) for x, y, z in ((7.6, -8.4, 11.9), (7.6, -14.6, 11.9), (9.9, -15.4, 6.6), (9.9, -9.6, 6.6), (7.6, -15.4, 6.6), (7.6, -9.6, 6.6))], [(0, 1, 2, 3), (1, 4, 2), (0, 3, 5), (2, 4, 5, 3), (0, 5, 4, 1)], Mat.PLACA)
        for k in range(3):
            tubo([(s * 9.7, -10.9 - 1.3 * k, 7.6), (s * 8.4, -10.7 - 1.3 * k, 10.8)], 0.22, Mat.NEGRO, "nervio")


def mastil():
    y = -15.2
    cil(0.42, (0, y, 25), (0, y, 38.2), Mat.PLACA, 8, 0.12)
    for s in (1, -1):
        cil(0.2, (s * 1.8, y - 3.0, 25), (0, y, 32), Mat.PLACA, 6)
        tubo([(0, y, 34.5), (s * 6.4, y, 31.3)], 0.045, Mat.HIERRO, "cable")
        for x in (3.4, 5, 6.3):
            tubo([(s * x, y, 31.2), (s * x * 0.55, y - 0.4, 25)], 0.035, Mat.HIERRO, "cable")
    caja((-6.6, y - 0.18, 31.0), (6.6, y + 0.18, 31.4), Mat.PLACA, "verga")
    cil(1.15, (0, y + 1.0, 31.4), (0, y + 1.0, 32.8), Mat.PLACA, 10, 1.35)
    caja((-0.25, y, 28.6), (0.25, y + 2.2, 28.9), Mat.PLACA, "soporte")
    cil(0.55, (0, y + 2.0, 28.8), (0, y + 2.0, 29.9), Mat.PLACA, 8)


def respiradero(p, s, r, alto):
    """Tubo de ventilación con la boca doblada hacia fuera."""
    x, y, z = p
    tubo(curva([Vector((x, y, z)), Vector((x, y, z + alto)), Vector((x + s * r * 3.6, y, z + alto - r))], 2 if P.LIGERO else 6), r, Mat.PLACA if r < 0.55 else Mat.COBRE, "respiradero").data.bevel_resolution = 2


def chimenea(y, z0, z1, r, rake):
    a, b = Vector((0, y, z0)), Vector((0, y - rake, z1))
    d = (b - a).normalized()
    lados = 32 if P.LIGERO else 40
    cil(r, a, b, Mat.CHIMENEA, lados, r * 1.0, "chimenea")
    cil(r * 1.12, a, a + d * 1.6, Mat.CHIMENEA, lados, nombre="chimenea")
    for f in (0.35, 0.58, 0.8):
        cil(r * 1.03, a.lerp(b, f) - d * 0.12, a.lerp(b, f) + d * 0.12, Mat.HIERRO, lados, nombre="zuncho")
    cil(r * 1.08, b - d * 0.5, b, Mat.PLACA, lados, nombre="corona")
    cil(r * 0.9, b - d * 0.1, b + d * 0.04, Mat.NEGRO, lados, nombre="hollin")
    cil(r * 0.7, b, b + d * 0.1, Mat.BRASA, lados, nombre="brasa_chimenea")
    for s in (1, -1):
        cil(0.36, a + Vector((s * r * 0.72, r * 0.72, 0)), a.lerp(b, 0.82) + Vector((s * r * 0.75, r * 0.75, 0)), Mat.PLACA, 6)
        tubo([a.lerp(b, 0.75) + Vector((s * r, 0, 0)), (s * 6.0, y - 7.0, z0 - 1.0)], 0.045, Mat.HIERRO, "cable")
        for k in (0, 1):
            respiradero((s * (r + 0.7), y - 1.2 - 1.9 * k, z0 - 0.6), s, 0.62, 4.4)
    K.vacio(f"anc_purga_{1 if y > -40 else 2:02d}", b + d * 0.3, rot=(math.pi / 2, 0, 0))


def cuerpo_central():
    bloque(-57.5, -21, 6.4, 11.9, 14.4, merma=0.4)
    bloque(-36.5, -24.5, 5.8, 14.4, 16.6, Mat.CHIMENEA, ventanas=4)
    chimenea(-29.5, 16.4, 29.0, 4.0, 1.4)
    bloque(-44.0, -36.5, 5.4, 14.4, 17.2, merma=0.9)
    bloque(-43.2, -37.3, 4.7, 17.2, 19.4, merma=0.7)
    for s in (1, -1):
        for k in range(7):
            y = -42.0 + 0.78 * k
            malla("luz_rejilla", [(s * 4.62, y, 17.75), (s * 4.62, y + 0.4, 17.75), (s * 4.2, y + 0.4, 19.0), (s * 4.2, y, 19.0)], [(0, 1, 2, 3)], Mat.LUZ, grosor=0.12)
        for k in range(5):
            respiradero((s * 5.5, -43.0 + 1.35 * k, 14.4), s, 0.32, 1.8)
    bloque(-55.0, -44.0, 5.6, 14.4, 16.4, Mat.CHIMENEA, ventanas=4)
    chimenea(-48.5, 16.2, 27.6, 3.75, 1.3)
    # Caseta de popa con su pieza ligera
    malla("caseta", [(s * x, y, z) for z, x, a, b in ((10.6, 6.0, -66.5, -55), (15.2, 4.4, -64.0, -55)) for s, y in ((1, a), (1, b), (-1, b), (-1, a))],
          [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], Mat.PLACA)
    for s in (1, -1):
        for k in range(4):
            respiradero((s * 5.3, -64.0 + 1.9 * k, 10.8), s, 0.4, 2.4)
    cil(1.9, (0, -60, 15.2), (0, -60, 16.0), Mat.PLACA, 12)
    caja((-1.5, -61.6, 16.0), (1.5, -58.2, 17.7), Mat.PLACA, "afuste")
    for s in (1, -1):
        cil(0.18, (s * 0.7, -61, 17.2), (s * 0.7, -66.2, 20.2), Mat.HIERRO, 6)


def trastos():
    """Lo que hay sobre la cubierta: rompeolas, escotillas, cabrestantes, guías y astas."""
    for s in (1, -1):
        malla("rompeolas", [(0, 21.5, 12), (s * 6.6, 16.5, 12), (s * 6.6, 16.2, 13.0), (0, 21.0, 14.2)], [(0, 1, 2, 3)], Mat.PLACA, grosor=0.35)
        for y in (43.5, 35.5):
            for d in (-0.8, 0.8):
                cil(0.32, (s * (manga(y) - 0.7), y + d, cubierta(y)), (s * (manga(y) - 0.7), y + d, cubierta(y) + 1.0), Mat.PLACA, 8)
            caja((s * (manga(y) - 1.0), y - 1.6, cubierta(y)), (s * (manga(y) - 0.4), y + 1.6, cubierta(y) + 0.35), Mat.PLACA, "guia")
        cil(0.7, (s * 1.8, 45, 12.4), (s * 1.8, 45, 14.0), Mat.PLACA, 10)
        caja((s * manga(50, 11.0) - 0.15, 48.6, 10.9), (s * manga(50, 11.0) + 0.15, 51.4, 11.5), Mat.NEGRO, "escoben")
    for x, y, a, b in ((-1.5, 29, 3.4, 4.4), (2.5, 37, 2.4, 2.4), (0, -96, 3.2, 5), (0, -110, 2.6, 4)):
        caja((x - a / 2, y - b / 2, cubierta(y)), (x + a / 2, y + b / 2, cubierta(y) + 0.4), Mat.PLACA, "escotilla")
    cil(1.5, (0, 41, 12.2), (0, 41, 13.3), Mat.HIERRO, 10, 0.8)
    for y, h in ((56.4, 5.4), (-121, 6.4)):
        cil(0.14, (0, y, cubierta(min(y, 57))), (0, y, cubierta(min(y, 57)) + h), Mat.PLACA, 6, 0.05)
        for s in (1, -1):
            tubo([(0, y, cubierta(y) + h * 0.55), (s * 0.8, y - 3.0 if y > 0 else y + 3.0, cubierta(y))], 0.045, Mat.HIERRO, "cable")


# ---------------------------------------------------------------- armas

def torreta(y, sentido, tubos, elevacion):
    """Torreta grande de caras planas, con el frente tumbado y los cañones en sus ranuras."""
    z = cubierta(y)
    f = lambda x, v, h: (x, y + sentido * v, z + h)
    lados = 20 if P.LIGERO else 48
    cil(6.0, (0, y, z - 0.1), (0, y, z + 0.6), Mat.PLACA, lados)
    cil(5.4, (0, y, z + 0.5), (0, y, z + 1.0), Mat.NEGRO, lados)
    antes = set(K._COL.objects)
    bajo = [(-4.0, 5.2), (4.0, 5.2), (4.9, 3.6), (4.9, -4.8), (3.4, -7.0), (-3.4, -7.0), (-4.9, -4.8), (-4.9, 3.6)]
    tapa = [(-3.4, 1.9), (3.4, 1.9), (4.1, 0.9), (4.1, -4.6), (2.9, -6.3), (-2.9, -6.3), (-4.1, -4.6), (-4.1, 0.9)]
    rejilla("torreta", [[f(*p, 0.95) for p in bajo], [f(*p, 2.2) for p in ((a * 1.02, b) for a, b in bajo)], [f(*p, 4.7) for p in tapa]], Mat.PLACA, True, True)
    for a, b in ((-1.8, -1.2), (1.6, -3.6)):
        caja(f(a - 0.9, b - 0.8, 4.6), f(a + 0.9, b + 0.8, 5.15), Mat.PLACA, "escotilla")
    g = math.radians(elevacion)
    d = Vector((0, sentido * math.cos(g), math.sin(g)))
    for s in (1, -1):
        caja(f(s * 3.8, -6.0, 2.6), f(s * 6.0, -4.4, 4.0), Mat.PLACA, "telemetro")
        caja(f(s * 4.3, 0.2, 2.6), f(s * 5.0, 1.0, 3.3), Mat.PLACA, "visor")
    for k in range(tubos):
        x = (k - (tubos - 1) / 2) * 2.6
        a = Vector(f(x, 3.2, 2.7))
        malla("ranura", [f(x + s * 0.62, v, h) for s in (1, -1) for v, h in ((5.24, 1.5), (4.6, 2.3), (2.3, 4.5), (2.0, 4.2), (4.0, 1.5))], [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)], Mat.NEGRO)
        n = 8 if P.LIGERO else 16
        cil(0.72, a, a + d * 4.6, Mat.PLACA, n, 0.6, "canon")
        cil(0.5, a + d * 4.4, a + d * 13.6, Mat.PLACA, n, 0.42, "canon")
        cil(0.56, a + d * 13.2, a + d * 14.2, Mat.PLACA, n, nombre="canon")
        cil(0.34, a + d * 14.15, a + d * 14.24, Mat.NEGRO, n, nombre="canon")
    movil("torreta", (0, y, z + 0.95), sentido, antes)


def casamata(s, y):
    """Pieza del costado: repisa de seis lados, nicho oscuro y torreta pequeña de dos cañones."""
    z = 8.1
    planta = [(6.5, 3.0), (10.4, 3.0), (12.6, 1.4), (12.6, -1.4), (10.4, -3.0), (6.5, -3.0)]
    rejilla("repisa", [[(s * (6.5 + (x - 6.5) * q), y + v * (0.6 + 0.4 * q), h) for x, v in planta] for q, h in ((0.62, 4.6), (0.92, 6.6), (0.95, 7.6))], Mat.PLACA, True, True)
    rejilla("repisa", [[(s * x, y + v, h) for x, v in planta] for h in (7.6, z)], Mat.CUBIERTA, True, True)
    malla("nicho", [(s * x, y + v, h) for x in (7.5, 8.16) for v, h in ((-2.5, z), (-2.5, 10.4), (-1.6, 11.4), (1.6, 11.4), (2.5, 10.4), (2.5, z))], [tuple(range(6)), tuple(range(6, 12))] + [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)], Mat.NEGRO)
    p = Vector((s * 9.9, y, z))
    cil(1.75, p, p + Vector((0, 0, 0.35)), Mat.HIERRO, 14)
    antes = set(K._COL.objects)
    perfil = [(-1.7, 0.35), (1.7, 0.35), (1.7, 1.9), (0.9, 2.95), (-1.1, 3.05), (-1.7, 2.5)]
    malla("casamata", [(p.x + s * a, y + v, z + h) for v in (-1.55, 1.55) for a, h in perfil], [tuple(range(6)), tuple(range(6, 12))] + [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)], Mat.PLACA)
    for v in (-0.5, 0.5):
        cil(0.42, p + Vector((s * 1.4, v, 1.55)), p + Vector((s * 2.0, v, 1.55)), Mat.NEGRO, 8)
        cil(0.2, p + Vector((s * 1.6, v, 1.55)), p + Vector((s * 5.0, v, 1.6)), Mat.PLACA, 6 if P.LIGERO else 10)
    movil("antiprox", p + Vector((0, 0, 1.55)), 1, antes, -s * math.pi / 2)


# ---------------------------------------------------------------- escena

def nave():
    K.usar_coleccion(K.escena_nueva("Crisol"))
    materiales()
    p, v, o = casco_proa(), vientre(), obra()
    piel(p, v, o)
    costuras()
    cubiertas()
    dientes()
    grietas()
    conductos()
    aletas()
    ojos_y_gemas()
    torre()
    cuerpo_central()
    trastos()
    torreta(4.0, 1, 3, 3)
    torreta(-79.0, -1, 2, 13)
    for s in (1, -1):
        for y in (-18.5, -27.6, -36.7, -45.8):
            casamata(s, y)
    for o in K._COL.objects:  # cilindros lisos con sus tapas en arista viva
        if o.type == "MESH" and o.data.polygons and o.data.polygons[0].use_smooth:
            o.data.set_sharp_from_angle(angle=math.radians(35))


def _humo(a, alto, r, semilla):
    """Columna de vapor que sale de la chimenea y se abre."""
    m = bpy.data.materials.new("humo")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    n = lambda t: nt.nodes.new("ShaderNode" + t)
    coord, ruido, rango, borde, caida, por, por2, vol, sale = n("TexCoord"), n("TexNoise"), n("MapRange"), n("TexGradient"), n("MapRange"), n("Math"), n("Math"), n("VolumePrincipled"), n("OutputMaterial")
    ruido.noise_dimensions = "4D"
    borde.gradient_type = "SPHERICAL"
    for k, v in (("Scale", 2.6), ("Detail", 6.0), ("Distortion", 0.8), ("W", semilla)):
        ruido.inputs[k].default_value = v
    for k, v in (("From Min", 0.5), ("From Max", 0.7)):
        rango.inputs[k].default_value = v
    for k, v in (("From Min", 0.0), ("From Max", 0.45)):
        caida.inputs[k].default_value = v
    por.operation = por2.operation = "MULTIPLY"
    por2.inputs[1].default_value = 0.8
    vol.inputs["Color"].default_value = (0.5, 0.55, 0.58, 1)
    for x, z in ((coord.outputs["Object"], ruido.inputs["Vector"]), (coord.outputs["Object"], borde.inputs[0]), (ruido.outputs[0], rango.inputs["Value"]), (borde.outputs[1], caida.inputs["Value"]), (rango.outputs[0], por.inputs[0]),
                 (caida.outputs[0], por.inputs[1]), (por.outputs[0], por2.inputs[0]), (por2.outputs[0], vol.inputs["Density"]), (vol.outputs[0], sale.inputs["Volume"])):
        nt.links.new(x, z)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
    o = K.objeto("humo", bm, m, pos=Vector(a) + Vector((0, -alto * 0.25, alto * 0.62)), rot=(0.42, 0, 0))
    o.scale, o["efecto"] = (r, r, alto * 0.8), 1


def lampara(p, w, r, color=(1.0, 0.3, 0.06)):
    d = bpy.data.lights.new("fuego", "POINT")
    d.energy, d.color, d.shadow_soft_size = w, color, r
    o = bpy.data.objects.new("fuego", d)
    o.location, o["efecto"] = p, 1
    K._COL.objects.link(o)


def ambiente(rng):
    for y, z, r in ((-31, 29, 5.5), (-50, 27.8, 5.0)):
        _humo((0, y, z), 22, r * 1.25, y)
        lampara((0, y, z + 2.5), 1100, 2.0)
    lampara(BOCA + Vector((0, 1.5, 0)), 5000, 3.0)
    lampara(BOCA + Vector((0, 9, -1)), 3000, 3.0)
    for s in (1, -1):
        for y, z in ((40, 5), (30, 7.5), (18, 10), (6, 10)):
            lampara((s * 11.6, y, z), 170, 0.8)
        lampara((s * 12, 10.6, 0), 120, 1.0)
        for y in (-9.9, -65):
            lampara((s * 12.4, y, 4.6), 90, 1.2, (1.0, 0.03, 0.03))
    chispas, burbujas = [], []

    def bola(bm, p, r):
        bm.append((p, r))
    for _ in range(120):
        d = Vector((rng.gauss(0, 1), rng.gauss(0.5, 1), rng.gauss(0.1, 1)))
        bola(chispas, BOCA + Vector((0, 4, 0)) + d * rng.uniform(1.5, 7), rng.uniform(0.03, 0.1))
    for y, z in ((-31, 31), (-50, 30)):
        for _ in range(60):
            k = rng.random()
            bola(chispas, (rng.gauss(0, 1.5 + 5 * k), y - 9 * k + rng.gauss(0, 1.5 + 4 * k), z + 15 * k), rng.uniform(0.05, 0.15))
    for x, y, z, alto in ((0, 41, 13.6, 9), (-3, -21, 19, 12), (-5, -43, 19, 11), (2, -66, 16, 13)):
        for _ in range(60):
            k = rng.random() ** 1.4
            bola(burbujas, (x + rng.gauss(0, 0.3 + k), y - 2 * k + rng.gauss(0, 0.3 + k), z + alto * k), rng.uniform(0.04, 0.2))
    bolas("chispas", chispas, Mat.CHISPA)["efecto"] = 1
    bolas("burbujas", burbujas, K._material("burbuja", (0.4, 0.5, 0.52), 0.0, 0.2, (0.3, 0.42, 0.45), 0.06))["efecto"] = 1


def construir():
    nave()
    rng = random.Random(5)
    ambiente(rng)
    P.nieve_marina(CAM, rng, 120)
    luces((0.4, 0.75), (-0.7, 0.25, 1.0), (0.6, -0.5, 0.6))
    # El fondo de Hadal es añil; el de la Forja, verde azulado
    for n in bpy.context.scene.world.node_tree.nodes:
        if n.type == "VALTORGB":
            for e in n.color_ramp.elements:
                r, g, b, a = e.color
                e.color = (r * 0.45, (g + b) * 0.26, b * 0.4, a)
    bpy.data.objects["contra"].data.color = (0.35, 0.7, 0.85)
    bpy.data.objects["contra"].data.energy = 1.2
    bpy.data.objects["cenital"].data.color = (1.0, 0.95, 0.88)
    bpy.data.objects["cenital"].data.energy = 5.2


VISTAS = {"proa": ((-62, 138, 22), (0, 22, 6), 40), "popa": ((-105, -190, 62), (0, -42, 8), 42), "arriba": ((0, -32, 265), (0, -32, 0), 48)}


if __name__ == "__main__":
    principal(CAM, "crisol", VISTAS, construir)
