"""Piezas comunes de las naves de Hadal copiadas de su arte conceptual: materiales, formas, faroles, torretas, efectos y render.

Lo importan hadal_tenebrario.py, hadal_sepulcro.py y hadal_vigilia.py. Ejes: proa +Y, estribor +X, Z arriba.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

import kit_forja as K
from kit_forja import TAU
from hadal_conceptos import usar_gpu

INDIGO = (0.075, 0.04, 1.0)


# Lo pone hadal_juego.py antes de construir: menos caras y sin adornos que desde la cámara de batalla no se ven.
LIGERO = False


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


def materiales(limpio=False):
    """limpio: casco casi sin óxido y sin chapas pintadas, para naves que las llevan modeladas."""
    Mat.CASCO = _metal("casco", (0.12, 0.128, 0.126), (0.034, 0.038, 0.04), *((0.12, 0.38) if limpio else (0.7, 0.9, 6.5)))
    Mat.PIEDRA = _metal("contrafuerte", (0.25, 0.262, 0.255), (0.08, 0.086, 0.086), 0.2, 0.55)
    Mat.MURO = _metal("muro", (0.085, 0.09, 0.088), (0.025, 0.028, 0.029), 0.5, 0.5, 3.6)
    Mat.TERRAZA = _metal("terraza", (0.21, 0.125, 0.088), (0.075, 0.055, 0.045), 0.9, 0.45)
    Mat.BLINDAJE = _metal("faldon", (0.18, 0.15, 0.132), (0.05, 0.048, 0.047), *((0.45, 0.5) if limpio else (1.0, 0.9, 5.5)))
    Mat.NEGRO = K._material("negro", (0.006, 0.007, 0.008), 0.3, 0.6)
    Mat.HIERRO = K._material("jaula", (0.05, 0.065, 0.062), 0.7, 0.45)
    Mat.HIELO = K._material("hielo", (0.4, 0.53, 0.55), 0.0, 0.22)
    Mat.FAROL = K._material("farol", (0.05, 0.1, 0.09), 0.0, 0.4, (0.2, 0.15, 1.0), 2.3)
    Mat.VENTANA = K._material("ventana", (0.05, 0.1, 0.09), 0.0, 0.4, (0.32, 0.28, 1.0), 2.0)
    Mat.ANILLO = K._material("anillo", (0, 0, 0), 0.0, 1.0, (0.09, 0.045, 1.0), 2.4)
    Mat.RAYO = K._material("rayo", (0, 0, 0), 0.0, 1.0, (0.4, 0.34, 1.0), 4.5)
    Mat.VELO = _halo("velo", INDIGO, 1.35)
    Mat.VAHO = _halo("vaho", (0.35, 0.42, 0.65), 0.035)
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
    if LIGERO:
        n = math.ceil(n / 3)
    for _ in range(n):
        i = rng.randrange(len(puntos) - 1)
        a, b = Vector(puntos[i]), Vector(puntos[i + 1])
        base, borde = a.lerp(b, rng.random()), (b - a).normalized()
        grupo = rng.random() ** 2.2
        if LIGERO:
            for k in range(2):
                p, h = base + borde * (k * 1.1 - 0.5), largo * rng.uniform(0.45, 1.0)
                cil(grueso * 1.7, p, p - Vector((0, 0, h)), Mat.HIELO, 4, 0.004, "hielo")
            continue
        lomo = [base + borde * u * (1.1 + 1.4 * grupo) + Vector((0, 0, 0.08 * math.sin(u * 9))) for u in (i / 4 - 1 for i in range(9))]
        tubo(lomo, [grueso * (0.9 + grupo) * (1.05 - abs(i / 4 - 1)) * rng.uniform(0.7, 1.3) for i in range(9)], Mat.HIELO, "nieve")
        for k in range(rng.randint(3, 6)):
            p = base + borde * rng.uniform(-0.9, 0.9) + Vector((0, 0, 0.1))
            h = largo * (0.2 + grupo) * rng.uniform(0.35, 1.0)
            cil(grueso * (0.6 + grupo), p, p - Vector((0, 0, h)), Mat.HIELO, 6, 0.004, "hielo", liso=True)


# ---------------------------------------------------------------- faroles

def globo(p, r, cupula=False, luz=60.0, alto=1.0):
    """Farol redondo enjaulado."""
    p = Vector(p)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=8 if LIGERO else 20, v_segments=6 if LIGERO else 12, radius=r * (0.92 if LIGERO else 0.86))
    o = K.objeto("farol", bm, Mat.FAROL, liso=not LIGERO, pos=p)
    o.scale.z = alto
    o.visible_shadow = False  # si no, el vidrio tapa la lámpara de dentro
    lados, meridianos = (12, 3) if LIGERO else (24, 5)
    for k in range(meridianos):
        a = k * math.pi / meridianos
        tubo([p + Vector((math.cos(a) * math.cos(t) * r, math.sin(a) * math.cos(t) * r, math.sin(t) * r * alto)) for t in (i * TAU / lados for i in range(lados))], r * 0.05, Mat.HIERRO, ciclico=True)
    for t in (0.0,) if LIGERO else (-0.55, 0.0, 0.55):
        tubo([p + Vector((math.cos(a) * math.cos(t) * r, math.sin(a) * math.cos(t) * r, math.sin(t) * r * alto)) for a in (i * TAU / lados for i in range(lados))], r * 0.055, Mat.HIERRO, ciclico=True)
    cil(r * 0.75, p - Vector((0, 0, r * (alto + 0.75))), p - Vector((0, 0, r * alto * 0.45)), Mat.HIERRO, 14, r * 1.06, "copa")
    if cupula:
        cil(r * 1.02, p + Vector((0, 0, r * 0.42)), p + Vector((0, 0, r * 1.25)), Mat.HIERRO, 10, r * 0.15, "cupula")
        cil(r * 0.09, p + Vector((0, 0, r)), p + Vector((0, 0, r * 1.8)), Mat.HIERRO, 6, 0.01)
    lampara(p, luz, r)


def farolillo(p, r, h, luz=30.0):
    """Farol de seis caras: vidrio, montantes y dos tapas en punta."""
    p = Vector(p)
    cil(r * 0.84, p - Vector((0, 0, h / 2)), p + Vector((0, 0, h / 2)), Mat.FAROL, 6, nombre="farol").visible_shadow = False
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


# ---------------------------------------------------------------- edificio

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


def ojo(p, lado, r):
    x, y, z = p
    cil(r, (x - lado * 0.05, y, z), (x + lado * 0.06, y, z), Mat.VENTANA, 10, nombre="ventana")
    tubo([(x + lado * 0.05, y + math.cos(a) * r * 1.25, z + math.sin(a) * r * 1.25) for a in (k * TAU / 12 for k in range(12))], r * 0.28, Mat.PIEDRA, ciclico=True)


# ---------------------------------------------------------------- armas

def movil(tipo, pivote, sentido, antes, giro=None):
    """Marca como pieza que gira lo creado desde `antes` y pone su anclaje. tipo: "torreta" o "antiprox". giro: rumbo en radianes, si no es a proa o a popa."""
    nn = f"{sum(o.name.startswith(f'anc_{tipo}_') for o in antes) + 1:02d}"
    for o in set(K._COL.objects) - antes:
        o["gira"] = f"{tipo}_{nn}"
    K.vacio(f"anc_{tipo}_{nn}", pivote, rot=(0, 0, giro if giro is not None else 0 if sentido > 0 else math.pi))


def antiproximidad(p, frente, r):
    """Rótula con dos cañones cortos que mira hacia `frente` (vector horizontal)."""
    p, d = Vector(p), Vector(frente).normalized()
    lado = Vector((-d.y, d.x, 0))
    antes = set(K._COL.objects)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=r)
    K.objeto("rotula", bm, Mat.PIEDRA, liso=True, pos=p)
    for s in (1, -1):
        cil(r * 0.2, p + lado * s * r * 0.35, p + lado * s * r * 0.35 + d * r * 2.4, Mat.PIEDRA, 6)
    movil("antiprox", p, 1, antes, math.atan2(-d.x, d.y))


def torreta(y, z, sentido, escala, elevacion, largo, alto=1.0):
    """Torreta de placas, sin curvas, con dos cañones largos. sentido: 1 a proa, -1 a popa. alto: achata el cuerpo."""
    f = lambda x, v, h: (x * escala, y + sentido * v * escala, z + 0.6 + h * escala * alto)
    bajo = [(-2.3, -3.6), (2.3, -3.6), (3.0, -2.2), (3.1, 0.8), (2.0, 3.5), (-2.0, 3.5), (-3.1, 0.8), (-3.0, -2.2)]
    tapa = [(-1.7, -3.0), (1.7, -3.0), (2.3, -1.9), (2.3, 0.3), (1.6, 1.9), (-1.6, 1.9), (-2.3, 0.3), (-2.3, -1.9)]
    cil(3.1 * escala, (0, y, z - 0.2), (0, y, z + 0.5), Mat.MURO, 24)
    cil(2.7 * escala, (0, y, z + 0.4), (0, y, z + 0.9), Mat.NEGRO, 24)
    antes = set(K._COL.objects)
    rejilla("torreta", [[f(a, b, 0.2) for a, b in ((p * 0.86, q * 0.86) for p, q in bajo)], [f(a, b, 0.9) for a, b in bajo], [f(a * 1.0, b * 1.0, 1.7) for a, b in bajo], [f(a, b, 3.7) for a, b in tapa]], Mat.PIEDRA, True, True)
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
    movil("torreta", (0, y, z + 0.6), sentido, antes)


# ---------------------------------------------------------------- efectos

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


def nieve_marina(cam, rng, n=170):
    bm = bmesh.new()
    lado = 1 if cam.pos[0] > 0 else -1
    for _ in range(n):
        x = lado * rng.choice((-60, -40, -25, 14, 30, 50))
        p = Vector(cam.en(rng.uniform(-20, 1364), rng.uniform(-20, 776), x=x))
        i = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rng.uniform(0.02, 0.15) * (1 - lado * p.x / 160))
        for v in i["verts"]:
            v.co = Vector((v.co.x, v.co.y * 1.3, v.co.z * rng.uniform(0.7, 1.0))) + p
    K.objeto("nieve_marina", bm, Mat.COPO)["efecto"] = 1


# ---------------------------------------------------------------- escena

def luces(foco, clave, contra):
    """foco: punto claro del fondo, en fracción del cuadro. clave y contra: de dónde vienen las dos luces."""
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
    dist.inputs[1].default_value = (*foco, 0)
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
    for k, val in (("From Min", 0.32), ("From Max", 0.72), ("To Min", 0.3), ("To Max", 1.6)):
        fuerza.inputs[k].default_value = val
    nt.links.new(bruma.outputs[0], fuerza.inputs["Value"])
    velo = nt.nodes.new("ShaderNodeVectorMath")
    velo.operation = "SCALE"
    nt.links.new(rampa.outputs[0], velo.inputs[0])
    nt.links.new(fuerza.outputs[0], velo.inputs["Scale"])
    nt.links.new(velo.outputs[0], mez.inputs[7])
    nt.links.new(mez.outputs[2], fondo.inputs[0])
    for nombre, e, desde, color, ang in (("cenital", 4.4, clave, (0.8, 0.88, 1.0), 12), ("contra", 2.5, contra, (0.3, 0.3, 1.0), 20)):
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


def disparar(cam, nombre, camaras, carpeta, vistas, muestras, porcentaje):
    """vistas: "concepto", "bloques" (en gris, sin efectos) o una de camaras: nombre -> (posición, hacia dónde mira, focal)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = muestras, True, 5
    sc.cycles.transparent_max_bounces = 32
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.render.resolution_percentage = porcentaje
    propia = cam.poner(bpy, sc)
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
        if v in camaras:
            pos, mira, lente = camaras[v]
            otra.location, otra.data.lens = pos, lente
            otra.rotation_euler = (Vector(pos) - Vector(mira)).to_track_quat("Z", "Y").to_euler()
            if v == "arriba":
                otra.rotation_euler = (0, 0, math.pi / 2)
            sc.camera = otra
        sc.render.filepath = os.path.join(carpeta, f"{nombre}_{v}.png")
        bpy.ops.render.render(write_still=True)


def principal(cam, nombre, camaras, construir):
    """Argumentos tras --: <carpeta> [muestras] [porcentaje] [vistas separadas por comas]."""
    args = sys.argv[sys.argv.index("--") + 1:]
    carpeta = os.path.abspath(args[0])
    os.makedirs(carpeta, exist_ok=True)
    construir()
    print(nombre.upper(), usar_gpu(), len(bpy.data.objects), "piezas", flush=True)
    disparar(cam, nombre, camaras, carpeta, args[3].split(",") if len(args) > 3 else ["concepto", "bloques", *camaras], int(args[1]) if len(args) > 1 else 128, int(args[2]) if len(args) > 2 else 100)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(carpeta, f"{nombre}.blend"))
