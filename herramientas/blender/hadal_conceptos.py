"""Conceptos de la armada del Coro de Hadal: seis estilos, tres naves por estilo.

Son maquetas para elegir estilo, no modelos de producción. Usa las piezas de kit_forja.py con materiales fríos.
Uso: blender --background --python hadal_conceptos.py -- <carpeta> [estilos separados por comas] [muestras] [porcentaje]
Ejes como en el kit: Z arriba, proa hacia +Y. Cada nave se construye en una caja de eslora 1 y se escala.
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

ESLORA = {"T": 100.0, "S": 36.0, "V": 14.0}


# ---------------------------------------------------------------- materiales

def _escarcha(mat, cantidad):
    """Escarcha pálida donde la superficie mira hacia arriba, rota con ruido."""
    nt = mat.node_tree
    b = nt.nodes["Principled BSDF"]
    base = tuple(b.inputs["Base Color"].default_value)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    ruido = nt.nodes.new("ShaderNodeTexNoise")
    ruido.inputs["Scale"].default_value = 0.35
    ruido.inputs["Detail"].default_value = 9.0
    ruido.inputs["Roughness"].default_value = 0.68
    nt.links.new(geo.outputs["Position"], ruido.inputs["Vector"])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY_ADD"
    nt.links.new(sep.outputs["Z"], mul.inputs[0])
    mul.inputs[1].default_value = 0.22
    nt.links.new(ruido.outputs["Fac"], mul.inputs[2])
    rampa = nt.nodes.new("ShaderNodeMapRange")
    rampa.inputs["From Min"].default_value = 0.62
    rampa.inputs["From Max"].default_value = 0.86
    rampa.inputs["To Max"].default_value = cantidad
    nt.links.new(mul.outputs[0], rampa.inputs["Value"])
    mezcla = nt.nodes.new("ShaderNodeMix")
    mezcla.data_type = "RGBA"
    mezcla.inputs[6].default_value = base
    mezcla.inputs[7].default_value = (0.42, 0.52, 0.56, 1)
    nt.links.new(rampa.outputs[0], mezcla.inputs[0])
    nt.links.new(mezcla.outputs[2], b.inputs["Base Color"])


def materiales():
    """Rellena las ranuras de M para que las piezas del kit salgan con la paleta de Hadal."""
    M.ACERO = K._material("hadal_acero_negro", (0.036, 0.042, 0.048), 0.8, 0.5)
    M.PLACA = K._material("hadal_placa", (0.052, 0.06, 0.067), 0.8, 0.42)
    M.BRONCE = K._material("hadal_plata_vieja", (0.17, 0.18, 0.18), 0.95, 0.36)
    M.COBRE = M.BRONCE
    M.HOLLIN = K._material("hadal_vacio", (0.002, 0.002, 0.003), 0.0, 1.0)
    M.TOBERA = K._material("hadal_tobera", (0.02, 0.02, 0.04), 0.0, 0.5, (0.25, 0.3, 1.0), 1.5)
    M.LUZ = K._material("hadal_luz", (0.05, 0.05, 0.08), 0.0, 0.5, (0.55, 0.66, 1.0), 5.0)
    M.BRASA = M.HOLLIN
    M.GEMA = K._material("gema_provisional", (0.03, 0.03, 0.1), 0.0, 0.08, (0.16, 0.18, 1.0), 7.0)
    _escarcha(M.ACERO, 0.16)
    _escarcha(M.PLACA, 0.28)


# ---------------------------------------------------------------- formas

def octo(w, arriba, abajo, chaflan=0.55):
    """Sección de ocho lados, de semiancho w."""
    d = [(w * chaflan, arriba), (w, arriba * 0.35), (w, abajo * 0.35), (w * chaflan, abajo)]
    return d + [(-x, z) for x, z in reversed(d)]


def loft(nombre, centros, secciones, material, padre, placas=0.0, ejes=None):
    """Cuerpo por secciones a lo largo de una línea. ejes: vector lateral de cada sección (X si no se da)."""
    bm = bmesh.new()
    anillos = []
    for i, (c, s) in enumerate(zip(centros, secciones)):
        lat = Vector(ejes[i]) if ejes else Vector((1, 0, 0))
        anillos.append([bm.verts.new(Vector(c) + lat * x + Vector((0, 0, z))) for x, z in s])
    n = len(anillos[0])
    for a, b in zip(anillos, anillos[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(list(reversed(anillos[0])))
    bm.faces.new(anillos[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if placas:
        caras = [f for f in bm.faces if len(f.verts) == 4]
        bmesh.ops.inset_individual(bm, faces=caras, thickness=placas, depth=placas * 0.5)
        for k, f in enumerate(caras):
            f.material_index = 1 if (k * 7919) % 5 < 2 else 0
    o = K.objeto(nombre, bm, material, padre)
    o.data.materials.append(M.PLACA if material is M.ACERO else M.ACERO)
    return o


def casco(nombre, puntos, material, padre, n=26, placas=0.0, x=0.0, z=0.0, chaflan=0.55):
    """puntos: (y, semiancho, arriba, abajo) de popa a proa; se interpolan."""
    cen, sec = [], []
    for i in range(n + 1):
        y = puntos[0][0] + (puntos[-1][0] - puntos[0][0]) * i / n
        for a, b in zip(puntos, puntos[1:]):
            if y <= b[0] + 1e-9:
                break
        u = (y - a[0]) / (b[0] - a[0])
        w, t, q = (a[k] + (b[k] - a[k]) * u for k in (1, 2, 3))
        cen.append((x, y, z))
        sec.append(octo(w, t, q, chaflan))
    return loft(nombre, cen, sec, material, padre, placas)


def aro(nombre, R, ancho, fondo, pos, material, padre, seg=64, eje="y", placas=0.0):
    """Anillo de sección rectangular. eje: dirección que atraviesa el hueco."""
    bm = bmesh.new()
    vs = []
    for k in range(seg):
        a = k * TAU / seg
        fila = []
        for r, h in ((R - ancho, -fondo * 0.6), (R + ancho * 0.7, -fondo), (R + ancho, 0), (R + ancho * 0.7, fondo), (R - ancho, fondo * 0.6)):
            u, v = math.cos(a) * r, math.sin(a) * r
            fila.append(bm.verts.new((u, h, v) if eje == "y" else (u, v, h)))
        vs.append(fila)
    for k in range(seg):
        a, b = vs[k], vs[(k + 1) % seg]
        for j in range(5):
            bm.faces.new((a[j], a[(j + 1) % 5], b[(j + 1) % 5], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if placas:
        bmesh.ops.inset_individual(bm, faces=list(bm.faces), thickness=placas, depth=placas * 0.5)
    return K.objeto(nombre, bm, material, padre, pos=pos)


def prisma(nombre, planta, z0, z1, material, padre, merma=0.9, pos=(0, 0, 0)):
    """Losa a partir de su planta; la cara de arriba se encoge con `merma`."""
    bm = bmesh.new()
    cy = sum(y for _, y in planta) / len(planta)
    a = [bm.verts.new((x, y, z0)) for x, y in planta]
    b = [bm.verts.new((x * merma, cy + (y - cy) * merma, z1)) for x, y in planta]
    n = len(a)
    for k in range(n):
        bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(a)
    bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return K.objeto(nombre, bm, material, padre, pos=pos)


def viga(nombre, a, b, r, material, padre, seg=6, r2=None):
    a, b = Vector(a), Vector(b)
    d = b - a
    return K.cilindro(nombre, r, d.length, (a + b) / 2, material, padre, rot=d.to_track_quat("Z", "Y").to_euler(), seg=seg, r2=r2)


# ---------------------------------------------------------------- piezas de Hadal

def flak(pos, s, canones, padre, popa=False):
    """Torreta de flak: tambor bajo de ocho lados con morteros cortos y gruesos. s = diámetro."""
    base = K.cilindro("mov_torreta_flak", s * 0.5, s * 0.34, Vector(pos) + Vector((0, 0, s * 0.17)), M.PLACA, padre, seg=8, r2=s * 0.36)
    base.rotation_euler = (0, 0, math.pi if popa else 0)
    K.cilindro("flak_corona", s * 0.58, s * 0.07, (0, 0, -s * 0.15), M.BRONCE, base, seg=24)
    for c in range(canones):
        x = (c - (canones - 1) / 2) * s * 0.25
        K.cilindro("flak_canon", s * 0.075, s * 0.75, (x, s * 0.62, s * 0.05), M.ACERO, base, rot=HACIA_PROA, seg=12)
        K.cilindro("flak_boca", s * 0.115, s * 0.2, (x, s * 0.95, s * 0.05), M.BRONCE, base, rot=HACIA_PROA, seg=12)
        K.cilindro("flak_anima", s * 0.075, s * 0.02, (x, s * 1.05, s * 0.05), M.HOLLIN, base, rot=HACIA_PROA, seg=12)
    K.gema("gema_flak", s * 0.07, (0, -s * 0.12, s * 0.17), base)


def armas(kind, padre, proa, popa, ap_y, ap_x, ap_z, tubos=None, torreta=None):
    """Dotación de la sección 5.11: proa/popa = altura e y de cada torreta."""
    tam, c1, c2, n = {"T": (0.062, 3, 2, 5), "S": (0.085, 2, 2, 3), "V": (0.13, 1, 0, 2)}[kind]
    flak((0, proa[0], proa[1]), torreta or tam, c1, padre)
    if c2:
        flak((0, popa[0], popa[1]), (torreta or tam) * 0.88, c2, padre, popa=True)
    for k in range(n):
        y = ap_y[0] + (ap_y[1] - ap_y[0]) * k / (n - 1)
        x = ap_x(y) if callable(ap_x) else ap_x
        for lado in (1, -1):
            K.antiproximidad(k * 2 + (lado > 0), (lado * x, y, ap_z), lado, padre, escala=tam * 0.8)
    if tubos and kind != "T":
        r = 0.011 if kind == "S" else 0.02
        for lado in (1, -1):
            K.tubo_torpedo(1 if lado > 0 else 2, (lado * tubos[0], tubos[1], tubos[2]), padre, r=r, largo=r * 10)


def motores(padre, puntos, r):
    for k, p in enumerate(puntos):
        K.motor(k + 1, p, r, r * 3, padre)


def costados(kind, padre, y0, y1, x, z, filas=2, jaulas=True):
    """Detalle de acorazado en los costados: ojos de buey tenues, cinta de blindaje y gemas conductoras enjauladas.
    x(y) da el semiancho del casco a la altura z."""
    n = {"T": 26, "S": 14, "V": 7}[kind]
    r = {"T": 0.0011, "S": 0.0021, "V": 0.0042}[kind]
    ojos = []
    for lado in (1, -1):
        for f in range(filas):
            for i in range(n):
                if (i * 5 + f * 3) % 7 < 2:
                    continue
                y = y0 + (y1 - y0) * (i + 0.5) / n
                ojos.append(((lado * (x(y) + r * 0.3), y, z - f * r * 7), (lado, 0, 0)))
        m = 12
        for i in range(m):
            a, b = (y0 + (y1 - y0) * (i + q) / m for q in (0, 1))
            viga("cinta", (lado * x(a), a, z + r * 5), (lado * x(b), b, z + r * 5), r * 1.3, M.BRONCE, padre, 4)
        if jaulas:
            for i in range({"T": 4, "S": 2, "V": 1}[kind]):
                y = y0 + (y1 - y0) * (i + 0.8) / {"T": 4.4, "S": 2.4, "V": 1.6}[kind]
                K.jaula_gema(f"costado_{lado}_{i}", r * 3.4, (lado * x(y), y, z + r * 1.5), (lado, 0, 0.1), padre)
    for q, (pos, nor) in enumerate(ojos):
        K.cilindro("luz_ojo", r, r * 0.8, pos, M.LUZ, padre, rot=Vector(nor).to_track_quat("Z", "Y").to_euler(), seg=8)


def puente(pos, s, padre):
    """Torre de mando ciega: tres cuerpos sellados con una sola rendija de luz, tubos y antenas de escucha."""
    x, y, z = pos
    for w, l, h, zz, mat in ((1.0, 1.9, 0.4, 0, M.PLACA), (0.76, 1.3, 0.42, 0.4, M.ACERO), (0.9, 0.72, 0.26, 0.82, M.PLACA)):
        K.caja("torre", (w * s, l * s, h * s), (x, y - (0.1 * s if zz else 0), z + (zz + h / 2) * s), mat, padre, 0.04 * s)
    K.caja("torre_techo", (s, 0.84 * s, 0.05 * s), (x, y - 0.1 * s, z + 1.1 * s), M.BRONCE, padre)
    K.caja("luz_rendija", (0.74 * s, 0.03 * s, 0.05 * s), (x, y + 0.265 * s, z + 0.96 * s), M.LUZ, padre)
    for dx, h in ((-0.25, 1.5), (0, 2.3), (0.25, 1.2)):
        K.cilindro("antena", 0.03 * s, h * s, (x + dx * s, y - 0.3 * s, z + (1.1 + h / 2) * s), M.BRONCE, padre, seg=6, r2=0.012 * s)
    for lado in (1, -1):
        for q in range(2):
            viga("tubo", (x + lado * (0.62 + q * 0.13) * s, y - 1.5 * s, z + 0.08 * s), (x + lado * (0.62 + q * 0.13) * s, y + 1.6 * s, z + 0.08 * s), 0.045 * s, M.BRONCE, padre, 8)


def devoradora(pos, r, padre):
    """Boca de la Apagavelas: esfera negra con una corona de luz fina."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=r)
    K.objeto("apagavelas_vacio", bm, M.HOLLIN, padre, liso=True, pos=pos)
    aro("gema_corona", r * 1.18, r * 0.035, r * 0.035, pos, M.GEMA, padre)


# ---------------------------------------------------------------- estilos

def eclipse(k, p):
    g = {"T": 1.0, "S": 1.15, "V": 1.35}[k]
    w = 0.046 * g
    casco("casco", [(-0.5, w * 0.5, w * 0.5, -w * 0.5), (-0.38, w * 1.1, w, -w), (0.05, w, w * 0.9, -w), (0.27, w * 0.5, w * 0.45, -w * 0.5)], M.ACERO, p, 30, 0.0016)
    casco("lomo", [(-0.36, w * 0.4, w * 0.5, 0), (-0.3, w * 0.55, w * 0.55, 0), (0.0, w * 0.5, w * 0.35, 0), (0.08, w * 0.3, w * 0.1, 0)], M.PLACA, p, 12, 0.001, z=w * 0.9)
    R = 0.155 * g
    aro("anillo", R, 0.017 * g, 0.026 * g, (0, 0.33, 0), M.ACERO, p, 48, placas=0.0014)
    aro("anillo_canto", R * 1.09, 0.006, 0.012, (0, 0.33, 0), M.BRONCE, p, 64)
    aro("gema_anillo", R * 0.885, 0.0014, 0.0014, (0, 0.33, 0), M.GEMA, p, 64)
    for j in range(6):
        a = j * TAU / 6 + TAU / 12
        d = Vector((math.cos(a), 0, math.sin(a)))
        viga("brazo", d * w * 0.6 + Vector((0, 0.12, 0)), d * R + Vector((0, 0.32, 0)), 0.011 * g, M.PLACA, p, 4, 0.007 * g)
    if k == "T":
        devoradora((0, 0.33, 0), 0.05, p)
        aro("anillo_popa", 0.085, 0.009, 0.02, (0, -0.33, 0), M.ACERO, p, 40, placas=0.001)
        for j in range(4):
            a = j * TAU / 4 + TAU / 8
            d = Vector((math.cos(a), 0, math.sin(a)))
            viga("brazo_popa", d * w * 0.8 + Vector((0, -0.3, 0)), d * 0.08 + Vector((0, -0.33, 0)), 0.006, M.BRONCE, p, 4)
    else:
        K.gema("gema_proa", 0.02 * g, (0, 0.28, 0), p, rot=HACIA_PROA)
    costados(k, p, -0.3, 0.1, lambda y: w * 1.03, w * 0.1)
    puente((0, -0.14, w * 1.35), {"T": 0.03, "S": 0.045, "V": 0.075}[k], p)
    armas(k, p, (0.13, w * 0.78), (-0.41, w * 0.95), (-0.27, 0.06), w * 1.02, 0, (w * 0.75, 0.24, -w * 0.4))
    motores(p, [(-w * 0.45, -0.5, 0), (w * 0.45, -0.5, 0)], w * 0.33)


def diapason(k, p):
    g = {"T": 1.0, "S": 1.15, "V": 1.4}[k]
    x0 = 0.085 * g
    casco("cuerpo", [(-0.5, 0.045 * g, 0.03 * g, -0.03 * g), (-0.42, 0.1 * g, 0.055 * g, -0.055 * g), (-0.2, 0.125 * g, 0.06 * g, -0.065 * g), (-0.06, 0.118 * g, 0.045 * g, -0.05 * g)], M.ACERO, p, 14, 0.002)
    prisma("cubierta", [(-0.06 * g, -0.42), (0.06 * g, -0.42), (0.085 * g, -0.12), (-0.085 * g, -0.12)], 0.05 * g, 0.078 * g, M.PLACA, p, 0.88)
    for s in (1, -1):
        casco("brazo", [(-0.12, 0.034 * g, 0.045 * g, -0.05 * g), (0.1, 0.026 * g, 0.038 * g, -0.042 * g), (0.42, 0.018 * g, 0.032 * g, -0.034 * g), (0.5, 0.008 * g, 0.018 * g, -0.012 * g)], M.ACERO, p, 24, 0.0014, x=s * x0)
        casco("riel", [(-0.05, 0.007 * g, 0.012 * g, -0.012 * g), (0.44, 0.005 * g, 0.01 * g, -0.01 * g)], M.BRONCE, p, 2, x=s * (x0 - 0.03 * g))
        for j in range(9 if k == "T" else 5):
            y = 0.02 + 0.4 * j / (8 if k == "T" else 4)
            K.caja("aleta", (0.02 * g, 0.012, 0.055 * g), (s * (x0 - 0.026 * g), y, 0), M.PLACA, p)
            K.gema("gema_riel", 0.0035 * g, (s * (x0 - 0.04 * g), y, 0), p)
    if k == "T":
        devoradora((0, 0.0, 0), 0.034, p)
        K.caja("puente_brazos", (0.17, 0.014, 0.014), (0, 0.13, -0.034), M.BRONCE, p)
        K.caja("puente_brazos", (0.17, 0.012, 0.012), (0, 0.27, -0.03), M.BRONCE, p)
    costados(k, p, -0.4, 0.4, lambda y: (0.113 + 0.013 * min(1, (y + 0.4) / 0.2)) * g if y < -0.1 else x0 + (0.034 - 0.028 * (y + 0.1)) * g, 0.004)
    puente((0, -0.27, 0.077 * g), {"T": 0.03, "S": 0.045, "V": 0.075}[k], p)
    armas(k, p, (-0.17, 0.077 * g), (-0.375, 0.077 * g), (-0.4, 0.3), lambda y: 0.125 * g if y < -0.06 else x0 + 0.03 * g * (1 - y), 0, (x0, 0.5, -0.015 * g))
    motores(p, [(s * 0.055 * g, -0.5, 0) for s in (-1, 1)], 0.022 * g)


def guadana(k, p):
    g = {"T": 1.0, "S": 1.0, "V": 1.05}[k]
    R, n = 0.36, 44
    cen, sec, eje = [], [], []
    for i in range(n + 1):
        u = -1 + 2 * i / n
        a = u * math.radians(118)
        f = (1 - abs(u) ** 2.2)
        cen.append((R * math.sin(a), 0.02 - R * math.cos(a) * 1.05, 0.03 * abs(u) ** 2))
        eje.append((math.sin(a), -math.cos(a), 0))
        sec.append(octo(0.006 + 0.085 * f * g, 0.005 + 0.036 * f * g, -0.005 - 0.045 * f * g, 0.45))
    loft("media_luna", cen, sec, M.ACERO, p, 0.0018, eje)
    filo = [Vector(c) + Vector(e) * (max(x for x, _ in s) + 0.001) for c, e, s in zip(cen, eje, sec)]
    for a, b in zip(filo[2:-2], filo[3:-1]):
        viga("filo", a, b, 0.0045, M.BRONCE, p, 5)
    casco("quilla", [(-0.5, 0.02, 0.025, -0.02), (-0.4, 0.05 * g, 0.06, -0.055), (-0.2, 0.034 * g, 0.045, -0.04), (-0.06, 0.008, 0.012, -0.012)], M.PLACA, p, 16, 0.0016)
    if k == "T":
        devoradora((0, 0.0, 0), 0.05, p)
        for s in (1, -1):
            viga("tirante", (s * 0.27, -0.13, 0.0), (s * 0.055, -0.0, 0), 0.005, M.BRONCE, p, 5)
    else:
        K.gema("gema_proa", 0.02, (0, -0.05, 0), p, rot=HACIA_PROA)
    for s in (1, -1):
        for j in range(4):
            a = math.radians(35 + j * 20)
            K.gema("gema_lomo", 0.0045, (s * R * math.sin(a), 0.02 - R * math.cos(a) * 1.05, 0.045 - j * 0.006), p)
    borde = lambda y: R * math.sin(math.acos(max(-1, min(1, (0.02 - y) / (R * 1.05))))) + 0.05
    costados(k, p, -0.2, 0.1, borde, 0.006, 1)
    puente((0, -0.345, 0.052), {"T": 0.03, "S": 0.045, "V": 0.075}[k], p)
    armas(k, p, (-0.24, 0.046), (-0.435, 0.045), (-0.28, 0.08), lambda y: R * math.sin(math.acos(max(-1, min(1, (0.02 - y) / (R * 1.05))))) + 0.045, 0.012, (0.06, -0.12, -0.005))
    motores(p, [(s * 0.1, -0.44, 0) for s in (-1, 1)] + [(0, -0.5, 0)], 0.018)


def isopodo(k, p):
    n = {"T": 11, "S": 8, "V": 6}[k]
    for i in range(n):
        t = i / (n - 1)
        y = -0.42 + 0.8 * t
        w = 0.135 * (math.sin(math.pi * (0.16 + 0.74 * t)) ** 0.7)
        h = w * 0.62
        largo = 0.8 / (n - 1)
        cen, sec = [], []
        for dy, f in ((-largo * 0.72, 1.07), (-largo * 0.6, 1.09), (largo * 0.35, 0.95), (largo * 0.5, 0.86)):
            cen.append((0, y + dy, 0))
            arco = [(math.cos(b) * w * f * 1.0, math.sin(b) * h * f) for b in (j * math.pi / 10 for j in range(11))]
            sec.append([(w * f * 1.1, -0.028)] + arco + [(-w * f * 1.1, -0.028), (-w * f * 0.8, -0.03), (w * f * 0.8, -0.03)])
        loft("segmento", cen, sec, M.ACERO if i % 2 else M.PLACA, p, 0.0012)
        for s in (1, -1):
            prisma("faldon", [(s * w * 0.95, y - largo * 0.45), (s * w * 1.28, y - largo * 0.75), (s * w * 1.2, y - largo * 0.1), (s * w * 0.95, y + largo * 0.3)], -0.036, -0.014, M.ACERO, p, 0.96)
            if 0 < i < n - 1:
                K.gema("gema_costado", 0.0045, (s * w * 1.05, y - largo * 0.1, 0.006), p)
        K.caja("cresta", (0.012, largo * 0.8, 0.016), (0, y - largo * 0.1, h * 1.03), M.BRONCE, p)
    casco("vientre", [(-0.48, 0.03, 0, -0.03), (-0.3, 0.095, 0, -0.055), (0.2, 0.105, 0, -0.055), (0.42, 0.05, 0, -0.03)], M.ACERO, p, 18, 0.0016, z=-0.02)
    prisma("escudo_proa", [(-0.095, 0.36), (0.095, 0.36), (0.12, 0.42), (0.06, 0.49), (-0.06, 0.49), (-0.12, 0.42)], -0.03, 0.045, M.PLACA, p, 0.7)
    K.caja("rendija", (0.13, 0.03, 0.006), (0, 0.462, 0.0), M.HOLLIN, p)
    for s in (1, -1):
        viga("cola", (s * 0.03, -0.44, 0), (s * 0.075, -0.52, -0.005), 0.016, M.PLACA, p, 5, 0.004)
    if k == "T":
        devoradora((0, 0.475, 0.004), 0.026, p)
    z = 0.135 * 0.62
    costados(k, p, -0.3, 0.26, lambda y: 0.107, -0.034, 1, False)
    puente((0, -0.02, z * 1.02), {"T": 0.03, "S": 0.045, "V": 0.075}[k], p)
    armas(k, p, (0.16, z * 0.98), (-0.2, z * 0.98), (-0.25, 0.25), 0.14, 0.012, (0.05, 0.505, -0.02))
    motores(p, [(s * 0.03, -0.49, -0.012) for s in (-1, 1)], 0.016)


def candelero(k, p):
    a = {"T": 0.21, "S": 0.22, "V": 0.24}[k]
    tri = lambda f, y0: [(-a * f, y0), (a * f, y0), (a * f * 1.05, y0 + 0.07), (0.012, y0 + 0.98 * f), (-0.012, y0 + 0.98 * f), (-a * f * 1.05, y0 + 0.07)]
    prisma("losa_baja", tri(0.8, -0.44), -0.02, -0.055, M.ACERO, p, 0.72)
    prisma("losa_media", tri(1.0, -0.48), -0.02, 0.012, M.ACERO, p, 0.95)
    prisma("losa_alta", tri(0.72, -0.44), 0.012, 0.038, M.PLACA, p, 0.93)
    prisma("losa_cima", tri(0.42, -0.4), 0.038, 0.062, M.ACERO, p, 0.9)
    for s in (1, -1):
        for j in range(10 if k == "T" else 6):
            u = (j + 0.5) / (10 if k == "T" else 6)
            K.caja("placa_borde", (0.012, 0.055 if k == "T" else 0.09, 0.03), (s * (a * 1.05 * (1 - u) + 0.012 * u), -0.41 + 0.91 * u, -0.004), M.PLACA, p, rot=(0, 0, s * math.atan(a / 0.91)))
    por_lado = {"T": 7, "S": 3, "V": 1}[k]
    def vela(x, y, z, h, r):
        K.cilindro("vela", r, h, (x, y, z + h / 2), M.ACERO, p, seg=8, r2=r * 0.7)
        K.cilindro("vela_plato", r * 1.5, r * 0.4, (x, y, z + h), M.BRONCE, p, seg=12)
        K.gema("gema_vela", r * 0.6, (x, y, z + h + r * 0.75), p)
        for b in range(4):
            c = b * TAU / 4
            viga("vela_jaula", (x + math.cos(c) * r, y + math.sin(c) * r, z + h), (x, y, z + h + r * 3), r * 0.14, M.BRONCE, p, 4)
    for s in (1, -1):
        for j in range(por_lado):
            u = (j + 0.5) / por_lado
            vela(s * a * 0.86 * (1 - u * 0.86), -0.4 + 0.7 * u, 0.01, 0.045 + 0.075 * (1 - u) if por_lado > 1 else 0.08, 0.0085 if k == "T" else 0.013)
    vela(0, -0.36, 0.06, 0.12, 0.013 if k == "T" else 0.018)
    if k == "T":
        devoradora((0, 0.475, -0.004), 0.022, p)
    costados(k, p, -0.4, 0.38, lambda y: a * 1.05 * (0.5 - y) / 0.91 + 0.019, 0.002)
    puente((0, -0.2, 0.06), {"T": 0.03, "S": 0.045, "V": 0.075}[k], p)
    armas(k, p, (0.05, 0.036), (-0.44, 0.036), (-0.36, 0.25), lambda y: a * 1.05 * (0.5 - y) / 0.91 + 0.012, -0.012, (0.03, 0.46, -0.032))
    motores(p, [(s * a * 0.5, -0.48, -0.015) for s in (-1, 1)] + [(0, -0.48, -0.03)], 0.018)


def estalactita(k, p):
    g = {"T": 1.0, "S": 1.15, "V": 1.4}[k]
    casco("cubierta", [(-0.5, 0.03 * g, 0.012, -0.012), (-0.4, 0.075 * g, 0.022 * g, -0.03 * g), (0.15, 0.07 * g, 0.022 * g, -0.03 * g), (0.5, 0.008, 0.008, -0.012)], M.ACERO, p, 30, 0.0016, chaflan=0.8)
    casco("lomo", [(-0.36, 0.03 * g, 0.014 * g, 0), (0.0, 0.035 * g, 0.014 * g, 0), (0.1, 0.015 * g, 0.006 * g, 0)], M.PLACA, p, 10, 0.001, z=0.02 * g)
    filas = {"T": 9, "S": 5, "V": 3}[k]
    for j in range(filas):
        u = j / (filas - 1)
        y = -0.36 + 0.56 * u
        h = (0.07 + 0.2 * math.sin(math.pi * (0.12 + 0.72 * u)) ** 2) * g * (1 if j % 2 == 0 else 0.72)
        r = 0.032 * g * (9 / filas) ** 0.35
        K.cilindro("aguja_base", r * 1.05, h * 0.35, (0, y, -0.025 * g - h * 0.175), M.PLACA, p, rot=(math.pi, 0, 0), seg=8, r2=r * 0.85)
        K.cilindro("aguja", r * 0.8, h * 0.75, (0, y, -0.025 * g - h * 0.62), M.ACERO, p, rot=(math.pi, 0, 0), seg=8, r2=r * 0.12)
        K.cilindro("aguja_aro", r * 0.92, h * 0.03, (0, y, -0.025 * g - h * 0.36), M.BRONCE, p, seg=8)
        K.gema("gema_aguja", r * 0.16, (0, y, -0.03 * g - h * 1.02), p)
        if k != "V":
            for s in (1, -1):
                h2 = h * 0.45
                K.cilindro("aguja_lado", r * 0.5, h2, (s * 0.045 * g, y + 0.03, -0.02 * g - h2 / 2), M.ACERO, p, rot=(math.pi, 0, 0), seg=6, r2=r * 0.08)
        for q in range(3 if k == "T" else 1):
            for s in (1, -1):
                K.caja("luz_ventana", (0.002, 0.004, 0.007), (s * r * 0.93, y, -0.03 * g - h * (0.1 + 0.08 * q)), M.LUZ, p)
    if k == "T":
        aro("boca", 0.034, 0.007, 0.03, (0, 0.38, -0.034), M.PLACA, p, 24)
        devoradora((0, 0.4, -0.034), 0.023, p)
        viga("soporte_boca", (0, 0.2, -0.03), (0, 0.38, -0.034), 0.02, M.ACERO, p, 8)
    costados(k, p, -0.38, 0.14, lambda y: (0.074 - 0.005 * (y + 0.4) / 0.55) * g, 0.0)
    puente((0, -0.2, 0.033 * g), {"T": 0.03, "S": 0.045, "V": 0.075}[k], p)
    armas(k, p, (0.17, 0.022 * g), (-0.41, 0.022 * g), (-0.32, 0.12), 0.076 * g, -0.004, (0.022 * g, 0.42, -0.012 * g))
    motores(p, [(s * 0.03 * g, -0.49, -0.006) for s in (-1, 1)], 0.016 * g)


ESTILOS = {"eclipse": eclipse, "diapason": diapason, "guadana": guadana, "isopodo": isopodo, "candelero": candelero, "estalactita": estalactita}


# ---------------------------------------------------------------- escena

def escena(estilo):
    K.usar_coleccion(K.escena_nueva("hadal_" + estilo))
    materiales()
    puestos = {"T": ((0, 0, 0), 0), "S": ((56, 14, -10), 0), "V": ((62, 50, 2), 0)}
    for kind, (pos, giro) in puestos.items():
        raiz = K.vacio("nave_" + kind, pos, rot=(0, 0, giro))
        raiz.scale = (ESLORA[kind],) * 3
        ESTILOS[estilo](kind, raiz)


def luces_y_mundo():
    sc = bpy.context.scene
    w = bpy.data.worlds.new("abismo")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.009, 0.027, 0.031, 1)
    for nombre, e, rot, color in (("clave", 6.0, (50, -12, 60), (0.7, 0.86, 0.92)), ("contra", 4.0, (-65, 0, 215), (0.35, 0.7, 0.72)), ("relleno", 1.0, (80, 0, 130), (0.4, 0.6, 0.75))):
        d = bpy.data.lights.new(nombre, "SUN")
        d.energy, d.color = e, color
        o = bpy.data.objects.new(nombre, d)
        o.rotation_euler = tuple(math.radians(v) for v in rot)
        sc.collection.objects.link(o)


def disparar(carpeta, estilo, muestras, porcentaje):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = muestras
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1920, 1080
    sc.render.resolution_percentage = porcentaje
    sc.view_settings.view_transform = "AgX"
    d = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    d.clip_end = 2000
    vistas = {"flota": ((150, 105, 52), (24, 13, -2), 54, None), "arriba": ((20, 0, 400), (20, 0, 0), 50, 228)}
    for v, (pos, mira, lente, orto) in vistas.items():
        cam.location = pos
        d.lens = lente
        d.type = "ORTHO" if orto else "PERSP"
        if orto:
            d.ortho_scale = orto
            cam.rotation_euler = (0, 0, math.radians(90))
        else:
            cam.rotation_euler = (Vector(mira) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(carpeta, f"{estilo}_{v}.png")
        bpy.ops.render.render(write_still=True)


def usar_gpu():
    """Usa la tarjeta gráfica si Blender encuentra una; si no, el procesador."""
    pref = bpy.context.preferences.addons["cycles"].preferences
    for tipo in ("OPTIX", "CUDA", "HIP"):
        try:
            pref.compute_device_type = tipo
        except TypeError:
            continue
        pref.get_devices()
        gpus = [x for x in pref.devices if x.type == tipo]
        if gpus:
            for x in pref.devices:
                x.use = x.type == tipo
            bpy.context.scene.cycles.device = "GPU"
            return tipo
    return "CPU"


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    carpeta = os.path.abspath(args[0])
    os.makedirs(carpeta, exist_ok=True)
    elegidos = args[1].split(",") if len(args) > 1 and args[1] != "todos" else list(ESTILOS)
    muestras = int(args[2]) if len(args) > 2 else 96
    porcentaje = int(args[3]) if len(args) > 3 else 100
    for e in elegidos:
        escena(e)
        luces_y_mundo()
        print("HADAL", e, usar_gpu(), flush=True)
        disparar(carpeta, e, muestras, porcentaje)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(carpeta, f"hadal_{e}.blend"))
