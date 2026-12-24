"""Tenebrario del Coro de Hadal, copiado de su arte conceptual con la misma cámara.

Referencia: PF facciones/referencias/hadal-tenebrario-concepto.webp. Maqueta de concepto, no modelo de producción.
Uso: blender --background --factory-startup --python hadal_tenebrario.py -- <carpeta> [muestras] [porcentaje] [vistas]
Vistas: concepto, bloques (en gris, sin efectos), proa, popa, arriba. Ejes: proa +Y, estribor +X, Z arriba; unas 100 u de eslora.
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

import kit_forja as K
from kit_forja import TAU
from calco import Camara, punto_de_fuga
from hadal_conceptos import usar_gpu

CAM = Camara(1344, 756, punto_de_fuga((110, 255), (750, 345), (290, 440), (900, 560)), 59, (650, 427), 150)
INDIGO = (0.075, 0.04, 1.0)


class Mat:
    pass


# ---------------------------------------------------------------- materiales

def _metal(nombre, claro, oscuro, oxido, nieve, placas=0.0):
    """Metal pintado a mano: manchas, óxido, cantos raspados y nieve en lo que mira hacia arriba."""
    m = K._material(nombre, claro, 0.55, 0.5)
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]

    def nodo(tipo, **e):
        n = nt.nodes.new("ShaderNode" + tipo)
        for k, v in e.items():
            n.inputs[k.replace("_", " ")].default_value = v
        return n

    def une(a, z):
        nt.links.new(a, z)

    def mezcla(fac, a, z):
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        une(fac, n.inputs[0])
        for s, v in ((6, a), (7, z)):
            if isinstance(v, tuple):
                n.inputs[s].default_value = (*v, 1)
            else:
                une(v, n.inputs[s])
        return n.outputs[2]

    def rango(v, a, z, hasta=1.0):
        n = nodo("MapRange", From_Min=a, From_Max=z, To_Max=hasta)
        une(v, n.inputs["Value"])
        return n.outputs[0]

    geo = nodo("NewGeometry")
    estira = nodo("Mapping", Scale=(1, 1, 0.28))
    une(geo.outputs["Position"], estira.inputs[0])
    chorreo = nodo("TexNoise", Scale=0.9, Detail=8.0, Roughness=0.65)
    une(estira.outputs[0], chorreo.inputs["Vector"])
    grande = nodo("TexNoise", Scale=0.33, Detail=6.0, Roughness=0.6)
    une(geo.outputs["Position"], grande.inputs["Vector"])
    color = mezcla(rango(chorreo.outputs[0], 0.35, 0.68), oscuro, claro)
    color = mezcla(rango(grande.outputs[0], 0.53, 0.7, oxido), color, (0.2, 0.075, 0.036))

    sep = nodo("SeparateXYZ")
    une(geo.outputs["Position"], sep.inputs[0])
    if placas:
        # Chapas a lo largo de la eslora: ladrillos en el plano (y, altura).
        junto = nodo("CombineXYZ")
        une(sep.outputs["Y"], junto.inputs[0])
        une(sep.outputs["Z"], junto.inputs[1])
        ladrillo = nodo("TexBrick", Scale=1.0, Mortar_Size=0.035, Brick_Width=placas, Row_Height=placas * 0.46)
        ladrillo.inputs["Color1"].default_value = (1, 1, 1, 1)
        ladrillo.inputs["Color2"].default_value = (0.6, 0.6, 0.6, 1)
        ladrillo.inputs["Mortar"].default_value = (0.08, 0.08, 0.08, 1)
        une(junto.outputs[0], ladrillo.inputs["Vector"])
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type, n.blend_type = "RGBA", "MULTIPLY"
        n.inputs[0].default_value = 0.75
        une(color, n.inputs[6])
        une(ladrillo.outputs["Color"], n.inputs[7])
        color = n.outputs[2]

    # Cantos: donde la normal biselada se aparta de la real hay una arista.
    bisel = nodo("Bevel", Radius=0.05)
    bisel.samples = 4
    punto = nt.nodes.new("ShaderNodeVectorMath")
    punto.operation = "DOT_PRODUCT"
    une(bisel.outputs[0], punto.inputs[0])
    une(geo.outputs["True Normal"], punto.inputs[1])
    canto = nodo("MapRange", From_Min=0.985, From_Max=0.8)
    une(punto.outputs["Value"], canto.inputs["Value"])
    color = mezcla(canto.outputs[0], color, (0.42, 0.48, 0.47))

    # Rincones a oscuras, como el trazo del dibujo
    rincon = nodo("AmbientOcclusion", Distance=1.6)
    rincon.samples = 6
    color = mezcla(rango(rincon.outputs["AO"], 0.12, 0.75), (0.006, 0.008, 0.009), color)

    normal = nodo("SeparateXYZ")
    une(geo.outputs["Normal"], normal.inputs[0])
    helada = nodo("TexNoise", Scale=0.55, Detail=12.0, Roughness=0.6)
    une(estira.outputs[0], helada.inputs["Vector"])
    suma = nt.nodes.new("ShaderNodeMath")
    suma.operation = "MULTIPLY_ADD"
    une(normal.outputs["Z"], suma.inputs[0])
    suma.inputs[1].default_value = 0.14
    une(helada.outputs[0], suma.inputs[2])
    color = mezcla(rango(suma.outputs[0], 0.63, 0.75, nieve), color, (0.5, 0.62, 0.64))
    une(color, b.inputs["Base Color"])
    relieve = nodo("Bump", Strength=0.35, Distance=0.12)
    une(chorreo.outputs[0], relieve.inputs["Height"])
    une(relieve.outputs[0], b.inputs["Normal"])
    return m


def _halo(nombre, color, fuerza):
    """Luz sin superficie: brilla de frente y se deshace hacia el borde."""
    m = K._material(nombre, color, 0, 1)
    nt = m.node_tree
    nt.nodes.clear()
    sale, suma, claro, luz, cara, pot, por = (nt.nodes.new("ShaderNode" + t) for t in ("OutputMaterial", "AddShader", "BsdfTransparent", "Emission", "LayerWeight", "Math", "Math"))
    luz.inputs["Color"].default_value = (*color, 1)
    pot.operation, por.operation = "POWER", "MULTIPLY"
    resta = nt.nodes.new("ShaderNodeMath")
    resta.operation = "SUBTRACT"
    resta.inputs[0].default_value, pot.inputs[1].default_value, por.inputs[1].default_value = 1.0, 2.2, fuerza
    cara.inputs["Blend"].default_value = 0.5
    for a, b in ((cara.outputs["Facing"], resta.inputs[1]), (resta.outputs[0], pot.inputs[0]), (pot.outputs[0], por.inputs[0]), (por.outputs[0], luz.inputs["Strength"]),
                 (claro.outputs[0], suma.inputs[0]), (luz.outputs[0], suma.inputs[1]), (suma.outputs[0], sale.inputs["Surface"])):
        nt.links.new(a, b)
    return m


def materiales():
    Mat.CASCO = _metal("casco", (0.12, 0.128, 0.126), (0.034, 0.038, 0.04), 0.7, 0.9, 6.5)
    Mat.PIEDRA = _metal("contrafuerte", (0.25, 0.262, 0.255), (0.08, 0.086, 0.086), 0.2, 0.55)
    Mat.MURO = _metal("muro", (0.085, 0.09, 0.088), (0.025, 0.028, 0.029), 0.5, 0.5, 3.6)
    Mat.TERRAZA = _metal("terraza", (0.21, 0.125, 0.088), (0.075, 0.055, 0.045), 0.9, 0.45)
    Mat.BLINDAJE = _metal("faldon", (0.18, 0.15, 0.132), (0.05, 0.048, 0.047), 1.0, 0.9, 5.5)
    Mat.NEGRO = K._material("negro", (0.006, 0.007, 0.008), 0.3, 0.6)
    Mat.HIERRO = K._material("jaula", (0.05, 0.065, 0.062), 0.7, 0.45)
    Mat.HIELO = K._material("hielo", (0.4, 0.53, 0.55), 0.0, 0.22)
    Mat.FAROL = K._material("farol", (0.05, 0.1, 0.09), 0.0, 0.4, (0.2, 0.15, 1.0), 2.3)
    Mat.VENTANA = K._material("ventana", (0.05, 0.1, 0.09), 0.0, 0.4, (0.5, 0.48, 1.0), 2.2)
    Mat.ANILLO = K._material("anillo", (0, 0, 0), 0.0, 1.0, (0.09, 0.045, 1.0), 2.4)
    Mat.RAYO = K._material("rayo", (0, 0, 0), 0.0, 1.0, (0.4, 0.34, 1.0), 4.5)
    Mat.VELO = _halo("velo", INDIGO, 1.35)
    Mat.NUCLEO = K._material("nucleo", (0, 0, 0), 0.0, 1.0, (0.5, 0.46, 1.0), 18.0)
    Mat.COPO = K._material("copo", (0.1, 0.15, 0.15), 0.0, 1.0, (0.35, 0.38, 0.7), 0.04)


# ---------------------------------------------------------------- formas

def malla(nombre, vs, caras, mat, liso=False, grosor=0.0):
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in vs]
    for c in caras:
        bm.faces.new([v[i] for i in c])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = K.objeto(nombre, bm, mat, liso=liso)
    if grosor:
        s = o.modifiers.new("grosor", "SOLIDIFY")
        s.thickness, s.offset = grosor, 0
    return o


def rejilla(nombre, filas, mat, cerrada=False, tapas=False, liso=False, grosor=0.0):
    """Superficie por filas de puntos, todas con el mismo número. cerrada: une el final de cada fila con el principio."""
    n = len(filas[0])
    caras = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k)
             for i in range(len(filas) - 1) for k in range(n if cerrada else n - 1)]
    if tapas:
        caras += [tuple(range(n)), tuple(range(len(filas) * n - n, len(filas) * n))]
    return malla(nombre, [p for f in filas for p in f], caras, mat, liso, grosor)


def caja(a, b, mat, nombre="bloque"):
    return K.caja(nombre, tuple(abs(q - p) for p, q in zip(a, b)), tuple((p + q) / 2 for p, q in zip(a, b)), mat)


def cil(r, a, b, mat, seg=16, r2=None, nombre="cilindro", liso=None):
    """Cilindro o cono de a hasta b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = d.to_track_quat("Z", "Y").to_euler()
    return K.objeto(nombre, K.bm_cilindro(r, d.length, seg, r2), mat, liso=seg > 10 if liso is None else liso, pos=(a + b) / 2, rot=rot)


def tubo(puntos, r, mat, nombre="tubo", ciclico=False):
    """Hilo redondo que pasa por los puntos. r: un radio o uno por punto."""
    c = bpy.data.curves.new(nombre, "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution = "3D", 1.0, 1
    s = c.splines.new("POLY")
    s.points.add(len(puntos) - 1)
    s.use_cyclic_u = ciclico
    for i, (p, q) in enumerate(zip(s.points, puntos)):
        p.co, p.radius = (*q, 1), r[i] if isinstance(r, (list, tuple)) else r
    c.materials.append(mat)
    o = bpy.data.objects.new(nombre, c)
    K._COL.objects.link(o)
    return o


def lamina(contorno, y, grosor, mat, nombre="lamina"):
    """Pieza plana recortada en el plano (x, z), con grosor a lo largo de la eslora."""
    n = len(contorno)
    vs = [(x, y + s * grosor / 2, z) for s in (-1, 1) for x, z in contorno]
    caras = [tuple(range(n)), tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
    return malla(nombre, vs, caras, mat)


def arco(a, b, y, alto, grosor, mat, subida=0.75):
    """Arbotante en el plano (x, z): recto por arriba y en cuarto de círculo por abajo, de a (fuera) hasta b (dentro)."""
    n = 7
    arriba = [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n + alto) for i in range(n + 1)]
    abajo = [(a[0] + (b[0] - a[0]) * (1 - math.cos(i / n * math.pi / 2)), a[1] - subida + (b[1] - a[1] + subida) * math.sin(i / n * math.pi / 2)) for i in range(n + 1)]
    return lamina(arriba + abajo[::-1], y, grosor, mat, "arbotante")


def interpola(tabla, y):
    """Fila de la tabla (y, valores...) en y, con paso suave entre estaciones."""
    a, b = next(((a, b) for a, b in zip(tabla, tabla[1:]) if y <= b[0]), (tabla[-2], tabla[-1]))
    u = max(0.0, min(1.0, (y - a[0]) / (b[0] - a[0])))
    return [p + (q - p) * u for p, q in zip(a[1:], b[1:])]


def carambanos(puntos, n, largo, rng, grueso=0.16):
    """Hielo colgando de una línea, en grupos, con un reborde de nieve."""
    for _ in range(n):
        i = rng.randrange(len(puntos) - 1)
        base = Vector(puntos[i]).lerp(Vector(puntos[i + 1]), rng.random())
        grupo = rng.random() ** 2.2
        lomo = [base + Vector((0, u * (1.1 + 1.4 * grupo), 0.08 * math.sin(u * 9))) for u in (i / 4 - 1 for i in range(9))]
        tubo(lomo, [grueso * (0.9 + grupo) * (1.05 - abs(i / 4 - 1)) * rng.uniform(0.7, 1.3) for i in range(9)], Mat.HIELO, "nieve")
        for k in range(rng.randint(3, 6)):
            p = base + Vector((0, rng.uniform(-0.9, 0.9), 0.1))
            h = largo * (0.2 + grupo) * rng.uniform(0.35, 1.0)
            cil(grueso * (0.6 + grupo), p, p - Vector((0, 0, h)), Mat.HIELO, 6, 0.004, "hielo", liso=True)


# ---------------------------------------------------------------- faroles

def globo(p, r, cupula=False, luz=60.0, alto=1.0):
    """Farol redondo enjaulado."""
    p = Vector(p)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r * 0.86)
    o = K.objeto("farol", bm, Mat.FAROL, liso=True, pos=p)
    o.scale.z = alto
    for k in range(5):
        a = k * math.pi / 5
        tubo([p + Vector((math.cos(a) * math.cos(t) * r, math.sin(a) * math.cos(t) * r, math.sin(t) * r * alto)) for t in (i * TAU / 24 for i in range(24))], r * 0.05, Mat.HIERRO, ciclico=True)
    for t in (-0.55, 0.0, 0.55):
        tubo([p + Vector((math.cos(a) * math.cos(t) * r, math.sin(a) * math.cos(t) * r, math.sin(t) * r * alto)) for a in (i * TAU / 24 for i in range(24))], r * 0.055, Mat.HIERRO, ciclico=True)
    cil(r * 0.75, p - Vector((0, 0, r * (alto + 0.75))), p - Vector((0, 0, r * alto * 0.45)), Mat.HIERRO, 14, r * 1.06, "copa")
    if cupula:
        cil(r * 1.02, p + Vector((0, 0, r * 0.42)), p + Vector((0, 0, r * 1.25)), Mat.HIERRO, 10, r * 0.15, "cupula")
        cil(r * 0.09, p + Vector((0, 0, r)), p + Vector((0, 0, r * 1.8)), Mat.HIERRO, 6, 0.01)
    lampara(p, luz, r)


def farolillo(p, r, h, luz=30.0):
    """Farol de seis caras: vidrio, montantes y dos tapas en punta."""
    p = Vector(p)
    cil(r * 0.84, p - Vector((0, 0, h / 2)), p + Vector((0, 0, h / 2)), Mat.FAROL, 6, nombre="farol")
    for k in range(6):
        d = Vector((math.cos(k * TAU / 6), math.sin(k * TAU / 6), 0)) * r
        d.x, d.y = -d.y, d.x
        tubo([p + d - Vector((0, 0, h / 2)), p + d + Vector((0, 0, h / 2))], r * 0.08, Mat.HIERRO)
    for z in (-h / 2, 0, h / 2):
        tubo([p + Vector((-math.sin(k * TAU / 6) * r, math.cos(k * TAU / 6) * r, z)) for k in range(6)], r * 0.09, Mat.HIERRO, ciclico=True)
    lampara(p, luz, r)


def lampara(p, w, r):
    d = bpy.data.lights.new("lampara", "POINT")
    d.energy, d.color, d.shadow_soft_size = w * 2, INDIGO, r
    o = bpy.data.objects.new("lampara", d)
    o.location = p
    o["efecto"] = 1
    K._COL.objects.link(o)


# ---------------------------------------------------------------- casco

# y, radio, altura del centro
VIENTRE = [(-54, 0.6, 3.4), (-50, 2.0, 2.6), (-44, 3.7, 1.7), (-37, 5.3, 0.7), (-29, 6.35, 0.1), (-20, 6.6, 0), (14, 6.6, 0), (19, 6.2, 0), (22.5, 5.3, 0), (25, 3.9, 0), (26.6, 2.0, 0), (27.1, 0.2, 0)]
# y, semiancho arriba, semiancho abajo, cubierta, fondo
OBRA = [(-60.5, 0.5, 0.2, 8.1, 6.6), (-58, 2.4, 1.0, 8.0, 5.0), (-52, 3.7, 2.4, 7.9, 3.0), (-44, 4.4, 3.8, 7.8, 2.4), (-30, 4.6, 4.7, 7.9, 2.4), (3, 4.6, 4.9, 8.5, 2.4), (20, 4.7, 5.0, 9.1, 2.4), (28, 4.8, 4.9, 9.8, 2.4), (32, 4.5, 4.4, 10.6, 3.0)]


def cubierta(y):
    return interpola(OBRA, y)[2]


def casco(rng):
    ys = [-54 + 81.1 * i / 60 for i in range(61)]
    filas = []
    for y in ys:
        r, z = interpola(VIENTRE, y)
        filas.append([(r * math.sin(a), y, z + r * math.cos(a)) for a in (k * TAU / 40 for k in range(40))])
    rejilla("vientre", filas, Mat.CASCO, True, True, True)
    for y in (-37, -31, -25, -18.5, -12.6, -5.6, 1.8, 10.4, 16.6):
        r, z = interpola(VIENTRE, y)
        rejilla("cincho", [[(q * math.sin(a), y + h, z + q * math.cos(a)) for a in (k * TAU / 48 for k in range(48))] for h, q in ((-0.42, r), (-0.3, r + 0.3), (0.3, r + 0.3), (0.42, r))], Mat.PIEDRA, True)
    filas = []
    for i in range(48):
        y = -60.5 + 92.5 * i / 47
        w, wb, t, b = interpola(OBRA, y)
        filas.append([(w, y, t), (w, y, t - 0.5), (w * 0.97, y, t - 0.6), (wb, y, b), (-wb, y, b), (-w * 0.97, y, t - 0.6), (-w, y, t - 0.5), (-w, y, t)])
    rejilla("obra_muerta", filas, Mat.MURO, True, True)
    for a, b in ((-60, -33), (6, 32)):
        borde = [a + (b - a) * i / 14 for i in range(15)]
        rejilla("cubierta", [[(s * (interpola(OBRA, y)[0] - 0.15), y, cubierta(y) + 0.06) for s in (1, 0, -1)] for y in borde], Mat.TERRAZA)
        for s in (1, -1):
            linea = [(s * (interpola(OBRA, y)[0] + 0.05), y, cubierta(y)) for y in borde]
            tubo([(x, y, z + 0.05) for x, y, z in linea], 0.17, Mat.PIEDRA)
            if a > 0:
                tubo([(x, y, z + 0.95) for x, y, z in linea], 0.09, Mat.PIEDRA)
                for y in [a + 1.3 * k for k in range(int((b - a) / 1.3))]:
                    w = interpola(OBRA, y)[0]
                    tubo([(s * (w + 0.05), y, cubierta(y)), (s * (w + 0.05), y, cubierta(y) + 0.95)], 0.06, Mat.PIEDRA)
            carambanos(linea, 14 if a < 0 else 9, 3.0 if a < 0 else 1.9, rng)
    # Ojos de buey del costado
    for y in [-49 + 1.7 * k for k in range(8)] + [9.5 + 1.8 * k for k in range(8)]:
        if rng.random() < 0.88:
            w, wb, t, b = interpola(OBRA, y)
            for s in (1, -1):
                ojo((s * (w * 0.97 + 0.02), y, t - 1.7), s, 0.19)
    # Quilla
    rejilla("quilla", [[(s * w, y, z) for s, z in ((1, za), (0.5, zb), (-0.5, zb), (-1, za))] for y, w, za, zb in ((-30, 0.3, -6, -6.4), (-20, 1.4, -6, -7.2), (18, 1.8, -5.6, -7.3), (32, 1.4, -3.5, -6.6), (41, 0.5, -3.6, -5.6))], Mat.CASCO, True, True)
    popa()
    for lado in (1, -1):
        for y, z, r in ((-29.2, 6.6, 1.35), (8.8, 7.0, 1.85)):
            globo((lado * 6.3, y, z), r, luz=70 * r)
            caja((lado * 4.4, y - r * 0.7, z - r * 1.6), (lado * 6.3, y + r * 0.7, z - r * 0.5), Mat.MURO)
        caja((lado * 5.9, 5.5, 0.6), (lado * 6.75, 9.8, 3.2), Mat.PIEDRA, "compuerta")
        caja((lado * 6.0, 6.0, 0.2), (lado * 6.8, 9.3, 2.8), Mat.NEGRO, "hueco")
        for k in range(4):
            caja((lado * 6.1, 6.5 + 0.75 * k, 0.4), (lado * 6.86, 6.7 + 0.75 * k, 2.6), Mat.PIEDRA, "reja")


def ojo(p, lado, r):
    x, y, z = p
    cil(r, (x - lado * 0.05, y, z), (x + lado * 0.06, y, z), Mat.VENTANA, 10, nombre="ventana")
    tubo([(x + lado * 0.05, y + math.cos(a) * r * 1.25, z + math.sin(a) * r * 1.25) for a in (k * TAU / 12 for k in range(12))], r * 0.28, Mat.PIEDRA, ciclico=True)


def popa():
    for x in (2.9, -2.9):
        y, z, R = -54.5, 0.2, 3.2
        rejilla("tobera", [[(x + q * math.sin(a), y + h, z + q * math.cos(a)) for a in (k * TAU / 36 for k in range(36))] for h, q in ((-1.7, R * 0.9), (-1.6, R * 0.98), (1.3, R * 1.06), (1.5, R), (1.3, R * 0.9), (-1.6, R * 0.86), (-1.7, R * 0.9))], Mat.CASCO, True, liso=True)
        cil(0.55, (x, y + 9, z + 0.8), (x, y - 1.2, z), Mat.MURO, 12, 0.7)
        cil(0.7, (x, y - 1.2, z), (x, y - 2.4, z), Mat.PIEDRA, 12, 0.05)
        for k in range(5):
            a = k * TAU / 5 + 0.3
            u, v = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a)))
            c = Vector((x, y, z))
            malla("pala", [c + u * 0.5 - v * 0.3 + Vector((0, 0.3, 0)), c + u * 0.5 + v * 0.3 - Vector((0, 0.3, 0)), c + u * 2.7 + v * 1.2 - Vector((0, 0.5, 0)), c + u * 2.7 - v * 0.3 + Vector((0, 0.5, 0))], [(0, 1, 2, 3)], Mat.PIEDRA, grosor=0.12)
        s = 1 if x > 0 else -1
        malla("aleta", [(s * 3, -51, 0.8), (s * 9.5, -51.5, 0.2), (s * 9.2, -48.5, 0.2), (s * 3.4, -38, 0.8)], [(0, 1, 2, 3)], Mat.PIEDRA, grosor=0.35)
        malla("timon", [(s * 2.4, -47, -1), (s * 2.4, -40, -1.5), (s * 2.6, -41.5, -5.6), (s * 2.6, -46.5, -5.2)], [(0, 1, 2, 3)], Mat.CASCO, grosor=0.45)
    cil(0.16, (0, -57.6, 8), (0, -58.4, 12.2), Mat.PIEDRA, 6, 0.02)
    tubo([(math.cos(a) * 0.7, -57.6, 9 + math.sin(a) * 0.7) for a in (k * TAU / 14 for k in range(14))], 0.13, Mat.PIEDRA, ciclico=True)


# ---------------------------------------------------------------- iglesia

def pie(y, lado, ancho=1.0, alto=0.0):
    """Arranque del contrafuerte: sale del vientre y remata en un tejadillo inclinado contra el muro."""
    g = lado
    lamina([(g * 4.0, 3.2), (g * 6.15, 2.0), (g * 6.15, 7.6 + alto), (g * 5.95, 8.1 + alto), (g * 4.0, 11.4 + alto)], y, ancho, Mat.PIEDRA, "pie")
    lamina([(g * 6.35, 7.5 + alto), (g * 6.3, 8.0 + alto), (g * 4.0, 11.9 + alto), (g * 4.0, 11.3 + alto)], y, ancho * 1.25, Mat.PIEDRA, "tejadillo")


def pilar(y, lado, z=18.6):
    """Contrafuerte alto con farol y aguja: uno de los brazos del candelabro."""
    x = lado * 5.7
    pie(y, lado, 1.15)
    caja((x - 0.6, y - 0.6, 7), (x + 0.6, y + 0.6, z - 0.6), Mat.PIEDRA, "pilar")
    caja((x - 0.75, y - 0.2, 7), (x + 0.75, y + 0.2, z - 0.8), Mat.PIEDRA, "nervio")
    for q, h in ((0.95, 0.0), (1.15, 0.3)):
        caja((x - q, y - q, z - 0.6 + h), (x + q, y + q, z - 0.3 + h), Mat.PIEDRA, "capitel")
    farolillo((x, y, z + 1.2), 0.86, 2.3, 34)
    cil(1.05, (x, y, z + 2.35), (x, y, z + 3.5), Mat.HIERRO, 6, 0.34, "tejado")
    cil(0.36, (x, y, z + 3.4), (x, y, z + 6.6), Mat.PIEDRA, 6, 0.02, "aguja")
    for k in range(4):
        a = k * TAU / 4 + TAU / 8
        cil(0.09, (x + math.cos(a), y + math.sin(a), z), (x + math.cos(a), y + math.sin(a), z + 3.4), Mat.PIEDRA, 4, 0.02)


def cuchilla(y, lado):
    """Contrafuerte fino rematado en hoja curva."""
    g = lado
    pie(y, lado, 0.85, -0.2)
    caja((g * 4.0, y - 0.38, 8), (g * 4.95, y + 0.38, 14), Mat.PIEDRA, "pilar")
    caja((g * 3.85, y - 0.55, 13.4), (g * 5.1, y + 0.55, 13.8), Mat.PIEDRA, "collar")
    lamina([(g * 3.95, 13.8), (g * 4.95, 13.8), (g * 4.9, 15.6), (g * 4.6, 17.2), (g * 4.0, 18.9), (g * 3.95, 16.6), (g * 4.1, 15.2)], y, 0.42, Mat.PIEDRA, "hoja")
    arco((g * 4.2, 11.4), (g * 2.0, 14.8), y, 0.45, 0.4, Mat.PIEDRA, 1.6)


def costillas(x, z, y0, y1, n, alto, vuelo):
    """Fila de nervios curvos pegados a un muro, en los dos costados."""
    for k in range(n):
        y = y0 + (y1 - y0) * k / max(1, n - 1)
        for s in (1, -1):
            tubo([(s * (x + vuelo * math.cos(t)), y, z + alto * math.sin(t)) for t in (i * math.pi / 12 for i in range(7))], 0.17, Mat.PIEDRA)


def planta(x, y0, y1, z0, z1, mat=None, techo=None, ventanas=0, rng=None, merma=0.0):
    """Cuerpo de edificio con cornisa, tejado y fila de ojos de buey."""
    mat = mat or Mat.MURO
    malla("cuerpo", [(s * (x - m), y, z) for z, m in ((z0, 0), (z1, merma)) for s, y in ((1, y0 + m), (1, y1 - m), (-1, y1 - m), (-1, y0 + m))],
          [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat)
    x -= merma
    caja((-x - 0.22, y0 + merma - 0.2, z1 - 0.12), (x + 0.22, y1 - merma + 0.2, z1 + 0.16), Mat.PIEDRA, "cornisa")
    caja((-x, y0 + merma, z1), (x, y1 - merma, z1 + 0.24), techo or Mat.TERRAZA, "techo")
    for k in range(ventanas):
        y = y0 + (y1 - y0) * (k + 0.5) / ventanas
        if rng.random() < 0.9:
            for s in (1, -1):
                ojo((s * (x + merma * 0.45 + 0.03), y, z0 + (z1 - z0) * 0.55), s, 0.2)


def baranda(x, y0, y1, z):
    esquinas = [(x, y0, z), (x, y1, z), (-x, y1, z), (-x, y0, z)]
    for h in (0.45, 0.85):
        tubo([(a, b, c + h) for a, b, c in esquinas], 0.05, Mat.PIEDRA, ciclico=True)
    for k in range(int((y1 - y0) / 1.1) + 1):
        for s in (1, -1):
            tubo([(s * x, y0 + 1.1 * k, z), (s * x, y0 + 1.1 * k, z + 0.85)], 0.05, Mat.PIEDRA)


def octogono(y, r0, r1, z0, z1, mat, nombre="torre"):
    return rejilla(nombre, [[(r * math.sin(a), y + r * math.cos(a), z) for a in ((k + 0.5) * TAU / 8 for k in range(8))] for r, z in ((r0, z0), (r1, z1))], mat, True, True)


def campanario(y):
    """Torre mayor: cuerpo de ocho caras, galería con ventanas, el farol grande y la aguja."""
    octogono(y, 2.7, 1.9, 13, 19.6, Mat.MURO)
    for k in range(8):
        a = (k + 0.5) * TAU / 8
        d = Vector((math.sin(a), math.cos(a), 0))
        tubo([Vector((0, y, 13)) + d * 2.9, Vector((0, y, 19.6)) + d * 2.0, Vector((0, y, 22.4)) + d * 2.35, Vector((0, y, 23.3)) + d * 3.5], [0.3, 0.24, 0.22, 0.05], Mat.PIEDRA)
        a = k * TAU / 8
        d, t = Vector((math.sin(a), math.cos(a), 0)), Vector((math.cos(a), -math.sin(a), 0))
        for s in (-0.4, 0.4):
            c = Vector((0, y, 21.1)) + d * 2.12 + t * s
            malla("ventana", [c - t * 0.24 - Vector((0, 0, 0.6)), c + t * 0.24 - Vector((0, 0, 0.6)), c + t * 0.24 + Vector((0, 0, 0.6)), c - t * 0.24 + Vector((0, 0, 0.6))], [(0, 1, 2, 3)], Mat.VENTANA, grosor=0.08)
    octogono(y, 2.35, 2.35, 19.6, 19.95, Mat.PIEDRA, "cornisa")
    octogono(y, 2.1, 2.3, 19.9, 22.3, Mat.MURO, "galeria")
    octogono(y, 2.5, 3.3, 22.2, 22.6, Mat.PIEDRA, "balcon")
    globo((0, y, 24.6), 1.35, luz=130, alto=1.2)
    for k in range(6):
        a = k * TAU / 6
        d = Vector((math.sin(a), math.cos(a), 0))
        tubo([Vector((0, y, 22.6)) + d * 2.0, Vector((0, y, 25.4)) + d * 1.6, Vector((0, y, 28.6)) + d * 0.3], [0.13, 0.1, 0.06], Mat.PIEDRA)
        cil(0.16, Vector((0, y, 22.5)) + d * 2.5, Vector((0, y, 25.6 + (k % 2) * 0.9)) + d * 2.6, Mat.PIEDRA, 5, 0.01)
    cil(0.3, (0, y, 26), (0, y, 28.6), Mat.PIEDRA, 8, 0.24)
    cil(0.75, (0, y, 28.3), (0, y, 28.55), Mat.PIEDRA, 10, 0.6)
    cil(0.42, (0, y, 28.5), (0, y, 31), Mat.PIEDRA, 6, 0.01)


def aguja(y, z0, z1, r):
    """Aguja menor con su abanico de nervios en la base."""
    cil(r, (0, y, z0 - 4), (0, y, z1 - 4), Mat.PIEDRA, 8, r * 0.8)
    cil(r * 1.6, (0, y, z1 - 4.1), (0, y, z1 - 3.7), Mat.PIEDRA, 8, r * 1.3)
    cil(r * 0.8, (0, y, z1 - 3.7), (0, y, z1), Mat.PIEDRA, 6, 0.01)
    cil(r * 0.7, (0, y, z1 - 1.6), (0, y, z1 - 1.5), Mat.PIEDRA, 8)
    for k in range(8):
        a = (k + 0.5) * TAU / 8
        d = Vector((math.sin(a), math.cos(a), 0))
        tubo([Vector((0, y, z0 - 3.4)) + d * 3.0, Vector((0, y, z0 - 1.6)) + d * 2.0, Vector((0, y, z0 + 0.6)) + d * r], [0.24, 0.22, 0.14], Mat.PIEDRA)


def iglesia(rng):
    planta(4.3, -25.5, 5.5, 7.6, 11.0, ventanas=17, rng=rng)
    planta(3.3, -24.5, 5.8, 11, 13.6, techo=Mat.MURO, ventanas=19, rng=rng)
    planta(2.3, -23.5, 5.8, 13.6, 16.0, techo=Mat.MURO, ventanas=17, rng=rng)
    baranda(2.1, -13, 2, 16.2)
    planta(4.0, -33.0, -25.0, 7.6, 10.4, rng=rng, merma=0.8)
    costillas(3.4, 8.0, -32, -26.5, 4, 2.0, 0.9)
    planta(3.0, -31.5, -24.0, 10.4, 12.7, ventanas=2, rng=rng, techo=Mat.MURO)
    planta(2.4, -27.5, -23.0, 12.7, 14.3, techo=Mat.MURO)
    costillas(4.3, 9.0, -21.0, -17.2, 3, 2.2, 0.55)
    cil(0.13, (0, -31.3, 12.5), (0, -31.3, 16.8), Mat.PIEDRA, 5, 0.02)
    for lado in (1, -1):
        for y in (-22.1, -14.9, 4.0):
            pilar(y, lado, 18.6 if y < 0 else 19.4)
        for y in (-11.4, -7.8, -4.4, -0.9):
            cuchilla(y, lado)
        for y, z, x in ((-22.1, 16.6, 0.5), (-14.9, 16.8, 1.8), (4.0, 18.4, 0.6)):
            for dz in (0, -2.6):
                arco((lado * 5.2, z + dz), (lado * x, z + dz + 2.7), y, 0.4, 0.45, Mat.PIEDRA, 1.2)
            for k in range(1, 4):
                f = k / 4
                px, pz = lado * (5.2 + (x - 5.2) * f), z + 2.7 * f
                tubo([(px, y, pz - 2.0), (px, y, pz + 0.2)], 0.08, Mat.PIEDRA)
            arco((lado * 4.8, 11.0), (lado * 2.2, 14.4), y, 0.55, 0.5, Mat.PIEDRA, 1.6)
    campanario(-15.2)
    aguja(-22.1, 17, 22.6, 0.55)
    aguja(3.9, 18, 27.9, 0.7)
    for dz, comba in ((0, 3.0), (-0.5, 3.4)):
        tubo([(0, -15.2 + 19.1 * i / 20, 28.4 + dz + (26.3 - 28.4) * i / 20 - comba * 4 * (i / 20) * (1 - i / 20)) for i in range(21)], 0.035, Mat.HIERRO)
    for a, b in (((0, -15.2, 28.3), (5.7, -22.1, 22.0)), ((0, 3.9, 25), (0, 11.2, 20.6)), ((0, -22.1, 21), (0, -31.3, 16.2))):
        tubo([Vector(a).lerp(Vector(b), i / 10) - Vector((0, 0, 1.4 * i / 10 * (1 - i / 10))) for i in range(11)], 0.03, Mat.HIERRO)


def castillo(rng):
    """Puente escalonado a proa de la iglesia, con frente de facetas y el farol de la cúpula."""
    planta(4.1, 5.6, 14.5, 8.6, 11.4, rng=rng, merma=0.9)
    costillas(3.6, 9.2, 7.4, 12.8, 4, 2.0, 0.95)
    planta(3.5, 5.8, 15.0, 11.4, 13.9, ventanas=5, rng=rng, merma=0.3)
    costillas(3.25, 11.7, 8.3, 13.8, 3, 1.9, 0.6)
    planta(3.0, 6.2, 14.0, 13.9, 16.0, ventanas=5, rng=rng)
    octogono(13.6, 4.0, 2.9, 8.8, 14.4, Mat.PIEDRA, "frente")
    for k in range(8):
        a = (k + 0.5) * TAU / 8
        d = Vector((math.sin(a), math.cos(a), 0))
        tubo([Vector((0, 13.6, 8.9)) + d * 4.25, Vector((0, 13.6, 14.4)) + d * 3.1], 0.27, Mat.PIEDRA)
        a = k * TAU / 8
        d, t = Vector((math.sin(a), math.cos(a), 0)), Vector((math.cos(a), -math.sin(a), 0))
        c = Vector((0, 13.6, 11.2))
        tubo([c + d * (3.38 - (h - 0) * 0.18) + t * s + Vector((0, 0, h)) for s, h in ((-0.75, -1.8), (-0.75, 0.6), (-0.4, 1.4), (0, 1.7), (0.4, 1.4), (0.75, 0.6), (0.75, -1.8))], 0.14, Mat.PIEDRA)
        for s in (-0.5, 0, 0.5):
            q = Vector((0, 13.6, 15.4)) + d * 2.32 + t * s
            malla("ventana", [q + t * u + Vector((0, 0, h)) for u, h in ((-0.18, -0.32), (0.18, -0.32), (0.18, 0.32), (-0.18, 0.32))], [(0, 1, 2, 3)], Mat.VENTANA, grosor=0.1)
    octogono(13.6, 3.3, 3.3, 14.3, 14.6, Mat.PIEDRA, "cornisa")
    octogono(13.6, 2.45, 2.5, 14.5, 16.4, Mat.MURO, "puente")
    octogono(13.6, 2.8, 2.8, 16.3, 16.6, Mat.PIEDRA, "cornisa")
    baranda(2.8, 6.4, 13.2, 16.2)
    cil(1.7, (0, 11.4, 16), (0, 11.4, 17), Mat.PIEDRA, 12)
    globo((0, 11.4, 18.5), 1.75, True, 130)
    cil(0.08, (1.5, 7.6, 16), (1.5, 7.6, 19.4), Mat.PIEDRA, 5, 0.02)


# ---------------------------------------------------------------- armas

def torreta(y, sentido, escala, elevacion, largo):
    """Torreta de placas, sin curvas, con dos cañones largos. sentido: 1 a proa, -1 a popa."""
    z = cubierta(y)
    f = lambda x, v, h: (x * escala, y + sentido * v * escala, z + 0.6 + h * escala)
    bajo = [(-2.3, -3.6), (2.3, -3.6), (3.0, -2.2), (3.1, 0.8), (2.0, 3.5), (-2.0, 3.5), (-3.1, 0.8), (-3.0, -2.2)]
    alto = [(-1.7, -3.0), (1.7, -3.0), (2.3, -1.9), (2.3, 0.3), (1.6, 1.9), (-1.6, 1.9), (-2.3, 0.3), (-2.3, -1.9)]
    rejilla("torreta", [[f(a, b, 0.2) for a, b in ((p * 0.86, q * 0.86) for p, q in bajo)], [f(a, b, 0.9) for a, b in bajo], [f(a * 1.0, b * 1.0, 1.7) for a, b in bajo], [f(a, b, 3.7) for a, b in alto]], Mat.PIEDRA, True, True)
    cil(3.1 * escala, (0, y, z - 0.2), (0, y, z + 0.5), Mat.MURO, 24)
    cil(2.7 * escala, (0, y, z + 0.4), (0, y, z + 0.9), Mat.NEGRO, 24)
    for a, b in ((-1.0, -1.6), (0.7, -0.4)):
        cil(0.62 * escala, f(a, b, 3.6), f(a, b, 3.98), Mat.PIEDRA, 8, 0.5 * escala)
    for s in (1, -1):
        caja(f(s * 2.5, -2.3, 2.0), f(s * 3.35, -1.1, 2.9), Mat.PIEDRA, "telemetro")
        g = math.radians(elevacion)
        a = Vector(f(s * 0.95, 1.9, 2.1))
        d = Vector((0, sentido * math.cos(g), math.sin(g)))
        lamina([(s * 0.95 * escala - 0.5 * escala, a.z - 0.8 * escala), (s * 0.95 * escala + 0.5 * escala, a.z - 0.8 * escala), (s * 0.95 * escala + 0.5 * escala, a.z + 0.85 * escala), (s * 0.95 * escala - 0.5 * escala, a.z + 0.85 * escala)], a.y, 1.5 * escala, Mat.NEGRO, "tronera")
        cil(0.58 * escala, a, a + d * largo * 0.42, Mat.CASCO, 14, 0.5 * escala)
        cil(0.36 * escala, a + d * largo * 0.4, a + d * largo, Mat.CASCO, 14, 0.33 * escala)
        cil(0.47 * escala, a + d * largo * 0.93, a + d * largo * 1.01, Mat.PIEDRA, 14)
        cil(0.24 * escala, a + d * largo, a + d * (largo * 1.012), Mat.NEGRO, 12)


# ---------------------------------------------------------------- proa y Apagavelas

EJE = Vector((0, 32, 8.5))
BOCA = Vector((0, 39.6, 8.8))
# Faldón de la proa por meridianos, de la cubierta a la quilla: borde de popa y borde de proa.
FALDON = [((4.7, 19.5, 9.0), (3.0, 35.0, 13.4)), ((6.3, 21.0, 8.1), (4.6, 34.0, 12.2)), ((7.3, 25.4, 6.6), (5.7, 33.6, 9.6)), ((7.6, 26.6, 4.0), (5.4, 34.2, 6.0)),
          ((7.5, 26.8, 1.6), (3.6, 36.4, 3.6)), ((7.0, 25.2, -1.0), (1.3, 39.2, 1.6)), ((5.0, 30.0, -2.2), (0.55, 41.6, -1.6)), ((2.6, 34.0, -3.6), (0.12, 44.4, -5.2))]


def proa(rng):
    def punto(i, v, s):
        a, b = (Vector(p) for p in FALDON[i])
        m = (a + b) / 2 + Vector((0.8, 0, -0.9 if i < 3 else -0.4))
        p = a * (1 - v) ** 2 + m * 2 * v * (1 - v) + b * v * v
        return (s * p.x, p.y, p.z)

    pasos = 9
    for s in (1, -1):
        rejilla("faldon", [[punto(i, v / pasos, s) for v in range(pasos + 1)] for i in range(len(FALDON))], Mat.BLINDAJE, grosor=0.5)
        for i in range(len(FALDON)):
            tubo([Vector(punto(i, v / pasos, s)) for v in range(pasos + 1)], 0.13 if i not in (0, 7) else 0.3, Mat.PIEDRA)
        for v in (0, pasos):
            tubo([punto(i, v / pasos, s) for i in range(len(FALDON))], 0.34, Mat.PIEDRA)
        for v in (3, 6):
            tubo([punto(i, v / pasos, s) for i in range(len(FALDON))], 0.1, Mat.PIEDRA)
        # Púas del borde de popa, como la chapa rota del concepto
        for i, d in ((0, (0.3, -4.0, -0.3)), (5, (0.1, -1.6, -1.6))):
            a = Vector(punto(i, 0, s))
            cil(0.5, a, a + Vector((s * d[0], d[1], d[2])), Mat.PIEDRA, 5, 0.02)
        carambanos([punto(i, 0, s) for i in (0, 1, 2)], 7, 2.6, rng)
        carambanos([punto(i, 0, s) for i in (4, 5)] , 6, 3.0, rng, 0.2)
        carambanos([punto(5, v / pasos, s) for v in range(6)], 9, 2.8, rng, 0.2)
        carambanos([punto(7, v / pasos, s) for v in range(pasos)], 9, 3.4, rng, 0.2)
        for k in range(5):
            tubo([(s * 7.75, 28.0 + 0.55 * k, 5.4), (s * 7.75, 28.5 + 0.55 * k, 3.5)], 0.14, Mat.NEGRO)
        # Tubo lateral con lente
        cil(0.95, (s * 6.5, 27.5, 8.6), (s * 6.4, 31.5, 8.9), Mat.PIEDRA, 12, 1.15)
        cil(0.8, (s * 6.4, 31, 8.9), (s * 6.3, 34, 9.1), Mat.CASCO, 16)
        cil(1.0, (s * 6.3, 33.8, 9.1), (s * 6.3, 34.4, 9.13), Mat.PIEDRA, 16)
        cil(0.72, (s * 6.3, 34.3, 9.13), (s * 6.3, 34.5, 9.14), Mat.FAROL, 16)
    # Tajamar: la hoja central que baja hasta el espolón
    lamina_yz([(38.6, 2.8), (40.0, 3.6), (41.2, 0.6), (43.0, -2.6), (45.6, -6.0), (42.6, -5.0), (36, -4.8), (33, -3.4)], 1.0)
    for p, q in (((5.0, 33.2, 0.9), (5.2, 34.6, 5.2)), ((-3.2, 40.3, 1.3), (-2.0, 38.0, 4.6))):
        p, q = Vector(p), Vector(q)
        farolillo(p, 1.05, 2.0, 60)
        cil(1.25, p + Vector((0, 0, 1)), p + Vector((0, 0, 2.3)), Mat.HIERRO, 6, 0.12)
        cil(0.12, p - Vector((0, 0, 2.2)), p - Vector((0, 0, 1)), Mat.HIERRO, 6, 1.1)
        gancho = p + Vector((0, 0, 3.9))
        tubo([p + Vector((0, 0, 2.2)), gancho], 0.07, Mat.HIERRO)
        tubo([gancho, gancho + Vector((0, 0.3, 0.35)), q], 0.16, Mat.PIEDRA)


def lamina_yz(contorno, grosor):
    n = len(contorno)
    vs = [(s * grosor / 2, y, z) for s in (-1, 1) for y, z in contorno]
    return malla("tajamar", vs, [tuple(range(n)), tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], Mat.PIEDRA)


def apagavelas():
    d = (BOCA - EJE).normalized()
    for r, a, b, m in ((4.6, -2, 1.2, Mat.NEGRO), (4.3, 1.0, 1.6, Mat.PIEDRA), (3.7, 1.5, 2.4, Mat.CASCO), (3.9, 2.4, 2.8, Mat.PIEDRA), (3.0, 2.7, 4.3, Mat.CASCO), (3.25, 3.3, 3.55, Mat.PIEDRA),
                       (3.3, 4.2, 4.7, Mat.PIEDRA), (2.85, 4.6, 6.6, Mat.FAROL), (3.3, 6.5, 7.0, Mat.PIEDRA), (2.7, 6.9, 7.5, Mat.CASCO)):
        cil(r, EJE + d * a, EJE + d * b, m, 32, nombre="canon")
    cil(2.2, EJE + d * 7.4, EJE + d * 7.7, Mat.NUCLEO, 32, nombre="nucleo")
    u = d.to_track_quat("Z", "Y")
    for k in range(14):
        a = k * TAU / 14
        r = u @ Vector((math.cos(a), math.sin(a), 0))
        tubo([EJE + d * 4.4 + r * 3.05, EJE + d * 6.8 + r * 3.05], 0.26, Mat.PIEDRA)
    for k in range(6):
        a = k * TAU / 6 + 0.02
        r, t = u @ Vector((math.cos(a), math.sin(a), 0)), u @ Vector((-math.sin(a), math.cos(a), 0))
        perfil = [(1.2, 3.7), (2.4, 4.2), (6.2, 4.1), (7.4, 3.9), (9.9, 2.9), (7.6, 3.1), (6.0, 3.3), (2.0, 3.0)]
        vs = [EJE + d * p + r * q + t * s for s in (-0.42, 0.42) for p, q in perfil]
        n = len(perfil)
        malla("garra", vs, [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], Mat.PIEDRA)


def rayo(a, b, r, rng, desvio=0.16, ramas=2, pasos=5):
    """Relámpago por desplazamiento del punto medio, con ramas."""
    p = [Vector(a), Vector(b)]
    amp = (p[1] - p[0]).length * desvio
    for _ in range(pasos):
        q = [p[0]]
        for u, v in zip(p, p[1:]):
            q += [(u + v) / 2 + Vector([rng.uniform(-amp, amp) for _ in range(3)]), v]
        p, amp = q, amp * 0.52
    n = len(p)
    o = tubo(p, [r * (1 - 0.85 * i / n) for i in range(n)], Mat.RAYO, "rayo")
    o["efecto"] = 1
    for _ in range(ramas):
        i = rng.randrange(n // 4, n * 3 // 4)
        v = (p[-1] - p[0]) * rng.uniform(0.2, 0.45)
        v += Vector([rng.uniform(-1, 1) for _ in range(3)]) * v.length * 0.8
        rayo(p[i], p[i] + v, r * 0.5, rng, desvio, 0, 4)


def energia(rng):
    """Anillo, chorro y relámpagos del disparo."""
    c = Vector(CAM.en(1208, 385, x=0))
    borde = lambda px, py: (Vector(CAM.en(px, py, x=0)) - c)
    # En el dibujo el anillo es una elipse derecha el doble de alta que de ancha: su plano se arma con los ejes de la
    # cámara y se abre un poco más de la cuenta, porque al estar a un lado del cuadro la perspectiva lo estrecha.
    v = Vector(CAM.arriba)
    u = Vector(CAM.derecha) * 0.73 + Vector(CAM.frente) * 0.68
    normal = u.cross(v)
    R = borde(1208, 125).length
    fase = [(rng.uniform(0, TAU), rng.randint(2, 11), rng.uniform(0.2, 1.0)) for _ in range(9)]
    for hebra in range(15):
        g = hebra / 14
        pts, rad = [], []
        for i in range(240):
            a = i * TAU / 240
            onda = sum(math.sin(a * f + p + hebra * (1.7 + q)) * q for p, f, q in fase) / 9
            r = R * (1 + (g - 0.5) * 0.1) + onda * 1.5
            fuera = sum(math.cos(a * f + p * 2 + hebra * 2.3) * q for p, f, q in fase) / 9
            pts.append(c + (u * math.cos(a) + v * math.sin(a)) * r + normal * fuera * 2.0)
            rad.append((0.22 if hebra % 5 == 1 else 0.075) * (0.55 + 0.45 * math.sin(a * 3 + hebra)) + 0.03)
        tubo(pts, rad, Mat.ANILLO, "anillo", True)["efecto"] = 1
    for k, ancho in ((1.0, 1.5), (0.97, 0.8), (1.035, 0.7)):
        tubo([c + (u * math.cos(a) + v * math.sin(a)) * R * k * (1 + 0.012 * math.sin(a * 5 + k * 90)) for a in (i * TAU / 160 for i in range(160))],
             [ancho * (0.8 + 0.35 * math.sin(i * TAU / 160 * 4 + k * 50)) for i in range(160)], Mat.VELO, "velo", True)["efecto"] = 1
    for _ in range(26):
        a = rng.uniform(0, TAU)
        q = lambda t, k: c + (u * math.cos(t) + v * math.sin(t)) * R * k
        rayo(q(a, 1), q(a + rng.uniform(-0.5, 0.5), rng.choice((0.9, 1.08, 1.16))), 0.09, rng, 0.2, 1)
    fin = BOCA + (Vector(CAM.en(1344, 390, x=0)) - BOCA) * 9
    for i in range(13):
        o = Vector([rng.uniform(-1, 1) for _ in range(3)])
        rayo(BOCA + o * 0.9, BOCA.lerp(fin, rng.uniform(0.15, 0.4)) + o * 0.8, 0.09, rng, 0.03, 0)
    tubo([BOCA, BOCA.lerp(fin, 0.02), BOCA.lerp(fin, 0.1), fin], [1.3, 0.42, 0.3, 0.2], Mat.NUCLEO, "chorro")["efecto"] = 1
    tubo([BOCA, BOCA.lerp(fin, 0.02), BOCA.lerp(fin, 0.1), fin], [3.6, 2.0, 1.5, 1.2], Mat.VELO, "velo")["efecto"] = 1
    for _ in range(14):
        dv = Vector((rng.uniform(-0.6, 0.8), rng.uniform(0.2, 1.0), rng.uniform(-1, 1))).normalized()
        rayo(BOCA + dv * 1.5, BOCA + dv * rng.uniform(5, 12), 0.11, rng, 0.17, 2)
    for p, w, r in ((BOCA + Vector((3, 5, 0)), 3500, 2.0), (c + u * R * 0.9 * (1 if u.x > 0 else -1), 9000, 5.0), (c + v * R * 0.8, 5000, 5.0), (c - v * R * 0.8, 5000, 5.0)):
        d = bpy.data.lights.new("destello", "POINT")
        d.energy, d.color, d.shadow_soft_size = w * 2.6, INDIGO, r
        o = bpy.data.objects.new("destello", d)
        o.location = p
        o["efecto"] = 1
        K._COL.objects.link(o)


def nieve_marina(rng, n=170):
    bm = bmesh.new()
    for _ in range(n):
        p = Vector(CAM.en(rng.uniform(-20, 1364), rng.uniform(-20, 776), x=rng.choice((-60, -40, -25, 14, 30, 50))))
        i = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rng.uniform(0.02, 0.15) * (1 - p.x / 160))
        for v in i["verts"]:
            v.co = Vector((v.co.x, v.co.y * 1.3, v.co.z * rng.uniform(0.7, 1.0))) + p
    K.objeto("nieve_marina", bm, Mat.COPO)["efecto"] = 1


# ---------------------------------------------------------------- escena

def luces():
    sc = bpy.context.scene
    w = bpy.data.worlds.new("abismo")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    fondo = nt.nodes["Background"]
    # La cámara ve el degradado del dibujo; la nave recibe luz ambiente azulada que viene de arriba.
    coord, camino = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeLightPath")
    dist = nt.nodes.new("ShaderNodeVectorMath")
    dist.operation = "DISTANCE"
    dist.inputs[1].default_value = (0.8, 0.52, 0)
    nt.links.new(coord.outputs["Window"], dist.inputs[0])
    rampa = nt.nodes.new("ShaderNodeValToRGB")
    e = rampa.color_ramp.elements
    e[0].color, e[1].position, e[1].color = (0.017, 0.019, 0.085, 1), 0.8, (0.001, 0.0018, 0.0065, 1)
    e.new(0.4).color = (0.0045, 0.0065, 0.026, 1)
    nt.links.new(dist.outputs["Value"], rampa.inputs[0])
    sep, cielo = nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(coord.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], cielo.inputs[0])
    cielo.color_ramp.elements[0].color, cielo.color_ramp.elements[1].color = (0.012, 0.015, 0.034, 1), (0.17, 0.2, 0.28, 1)
    mez = nt.nodes.new("ShaderNodeMix")
    mez.data_type = "RGBA"
    nt.links.new(camino.outputs["Is Camera Ray"], mez.inputs[0])
    nt.links.new(cielo.outputs[0], mez.inputs[6])
    # Bruma de fondo
    bruma = nt.nodes.new("ShaderNodeTexNoise")
    bruma.inputs["Scale"].default_value, bruma.inputs["Detail"].default_value = 3.2, 7.0
    nt.links.new(coord.outputs["Window"], bruma.inputs["Vector"])
    fuerza = nt.nodes.new("ShaderNodeMapRange")
    for k, val in (("From Min", 0.32), ("From Max", 0.72), ("To Min", 0.3), ("To Max", 2.1)):
        fuerza.inputs[k].default_value = val
    nt.links.new(bruma.outputs[0], fuerza.inputs["Value"])
    velo = nt.nodes.new("ShaderNodeVectorMath")
    velo.operation = "SCALE"
    nt.links.new(rampa.outputs[0], velo.inputs[0])
    nt.links.new(fuerza.outputs[0], velo.inputs["Scale"])
    nt.links.new(velo.outputs[0], mez.inputs[7])
    nt.links.new(mez.outputs[2], fondo.inputs[0])
    for nombre, e, desde, color, ang in (("cenital", 4.4, (1.0, 0.45, 0.95), (0.8, 0.88, 1.0), 12), ("contra", 2.5, (-1, 0.4, 0.5), (0.3, 0.3, 1.0), 20)):
        d = bpy.data.lights.new(nombre, "SUN")
        d.energy, d.color, d.angle = e, color, math.radians(ang)
        o = bpy.data.objects.new(nombre, d)
        o.rotation_euler = Vector(desde).to_track_quat("Z", "Y").to_euler()
        sc.collection.objects.link(o)


def resplandor():
    """Halo alrededor de lo que brilla."""
    sc = bpy.context.scene
    g = bpy.data.node_groups.new("resplandor", "CompositorNodeTree")
    g.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    capa, brillo, sale = (g.nodes.new(t) for t in ("CompositorNodeRLayers", "CompositorNodeGlare", "NodeGroupOutput"))
    for k, v in (("Type", "Bloom"), ("Quality", "High"), ("Threshold", 0.6), ("Strength", 0.32), ("Size", 0.6)):
        brillo.inputs[k].default_value = v
    g.links.new(capa.outputs["Image"], brillo.inputs["Image"])
    g.links.new(brillo.outputs["Image"], sale.inputs[0])
    sc.compositing_node_group = g
    sc.render.compositor_device = "CPU"


def construir():
    K.usar_coleccion(K.escena_nueva("Tenebrario"))
    materiales()
    rng = random.Random(7)
    casco(rng)
    iglesia(rng)
    castillo(rng)
    torreta(20.9, 1, 1.12, 5, 8.6)
    torreta(-38.0, -1, 1.0, 12, 9.6)
    proa(rng)
    apagavelas()
    energia(random.Random(11))
    nieve_marina(random.Random(5))
    luces()


VISTAS = {"proa": ((66, 104, 30), (0, 12, 8), 38), "popa": ((70, -122, 40), (0, -12, 8), 42), "arriba": ((0, -4, 175), (0, -4, 0), 50)}


def disparar(carpeta, vistas, muestras, porcentaje):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = muestras, True, 5
    sc.cycles.transparent_max_bounces = 32
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.render.resolution_percentage = porcentaje
    propia = CAM.poner(bpy, sc)
    resplandor()
    otra = bpy.data.objects.new("cam_libre", bpy.data.cameras.new("cam_libre"))
    otra.data.clip_end = 3000
    sc.collection.objects.link(otra)
    gris = K._material("arcilla", (0.5, 0.5, 0.5), 0.0, 0.8)
    for v in vistas:
        bloques = v == "bloques"
        for o in bpy.data.objects:
            if "efecto" in o:
                o.hide_render = bloques
        bpy.context.view_layer.material_override = gris if bloques else None
        sc.render.use_compositing = not bloques
        sc.camera = propia
        if v in VISTAS:
            pos, mira, lente = VISTAS[v]
            otra.location, otra.data.lens = pos, lente
            otra.rotation_euler = (Vector(pos) - Vector(mira)).to_track_quat("Z", "Y").to_euler()
            if v == "arriba":
                otra.rotation_euler = (0, 0, math.pi / 2)
            sc.camera = otra
        sc.render.filepath = os.path.join(carpeta, f"tenebrario_{v}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    carpeta = os.path.abspath(args[0])
    os.makedirs(carpeta, exist_ok=True)
    construir()
    print("TENEBRARIO", usar_gpu(), len(bpy.data.objects), "piezas", flush=True)
    disparar(carpeta, args[3].split(",") if len(args) > 3 else ["concepto", "bloques", *VISTAS], int(args[1]) if len(args) > 1 else 128, int(args[2]) if len(args) > 2 else 100)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(carpeta, "tenebrario.blend"))
