"""Piezas de las naves de la Forja que salen de un arte conceptual: chapa, remaches, torres, chimeneas y torretas. Las usan forja_crisol_concepto.py y forja_martillo_concepto.py."""
import math

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import kit_forja as K
import hadal_piezas as P
from kit_forja import TAU
from hadal_piezas import Mat, caja, cil, interpola, malla, movil, rejilla, tubo

FUEGO = (1.0, 0.19, 0.002)
_PIEL = None


def _mate(m, metalico=0.25, rugosidad=0.62):
    """Quita al metal de Hadal su brillo frío: cantos raspados pardos y reflejos apagados."""
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metalico, rugosidad
    for n in nt.nodes:
        if n.type == "MIX" and n.data_type == "RGBA" and abs(n.inputs[7].default_value[2] - 0.47) < 0.01:
            n.inputs[7].default_value = (0.36, 0.265, 0.185, 1)
    return m


def materiales(chapa=None, casco=None, cubierta=None):
    """Los tonos salen de los dibujos: acero pardo y mate, sin blancos ni azules. chapa, casco y cubierta: (claro, oscuro, óxido) si la nave no usa los de siempre."""
    P.materiales()
    metal = lambda *a: _mate(P._metal(*a))
    Mat.CASCO = metal("forja_casco", *(casco or ((0.1, 0.073, 0.055), (0.03, 0.021, 0.016), 0.85)), 0.0)
    Mat.PLACA = metal("forja_placa", *(chapa or ((0.2, 0.15, 0.113), (0.062, 0.045, 0.034), 0.45)), 0.0)
    Mat.CUBIERTA = metal("forja_cubierta", *(cubierta or ((0.38, 0.255, 0.15), (0.17, 0.11, 0.065), 0.35)), 0.0)
    Mat.COBRE = metal("forja_tubo", (0.36, 0.19, 0.095), (0.12, 0.065, 0.04), 0.3, 0.0)
    Mat.CHIMENEA = metal("forja_chimenea", (0.24, 0.145, 0.09), (0.07, 0.045, 0.034), 1.0, 0.0)
    Mat.BRASA = K._material("forja_brasa", (0.1, 0.01, 0.0), 0.0, 0.6, FUEGO, 0.85)
    Mat.GEMA = K._material("forja_gema", (0.3, 0.0, 0.02), 0.0, 0.15, (1.0, 0.012, 0.018), 0.6)
    Mat.LUZ = K._material("forja_luz", (0.1, 0.05, 0.02), 0.0, 0.5, (1.0, 0.22, 0.03), 0.95)
    Mat.NUCLEO = K._material("forja_nucleo", (0, 0, 0), 0.0, 1.0, (1.0, 0.42, 0.03), 1.6)
    Mat.CHISPA = K._material("forja_chispa", (0, 0, 0), 0.0, 1.0, (1.0, 0.16, 0.012), 4.0)


def vientre(tabla):
    """Cilindro grande del casco. tabla: (y, radio, altura del centro) de popa a proa."""
    a, b = tabla[0][0], tabla[-1][0]
    seg, pasos = (40, 22) if P.LIGERO else (64, 90)
    ys = sorted({a + (b - a) * i / pasos for i in range(pasos + 1)} | {e[0] for e in tabla}) if not P.LIGERO else [e[0] for e in tabla]
    filas = []
    for y in ys:
        r, z = interpola(tabla, y)
        filas.append([(r * math.sin(a), y, z + r * math.cos(a)) for a in ((k + 0.5) * TAU / seg for k in range(seg))])
    return rejilla("vientre", filas, Mat.CASCO, True, True, True)


def obra(tabla):
    """Casco alto sobre el vientre. tabla: (y, semiancho arriba, semiancho abajo, cubierta, fondo) de popa a proa."""
    a, z = tabla[0][0], tabla[-1][0]
    ys = [e[0] for e in tabla] if P.LIGERO else sorted({a + (z - a) * i / 50 for i in range(51)} | {e[0] for e in tabla})
    filas = []
    for y in ys:
        w, wb, t, b = interpola(tabla, y)
        lado = [(w, y, t), (w * 0.985, y, t - 1.4), (w * 0.6 + wb * 0.4, y, (t + b) / 2), (wb, y, b)]
        filas.append(lado + [(-x, y, z) for x, y, z in reversed(lado)])
    return rejilla("obra_muerta", filas, Mat.CASCO, True, True)


def restar(o, corte):
    m = o.modifiers.new("corte", "BOOLEAN")
    m.object, m.operation, m.solver, m.material_mode = corte, "DIFFERENCE", "EXACT", "TRANSFER"
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    o.data = me
    bpy.data.objects.remove(corte)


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


def en_casco(cam, cubierta, px, py, x, y_max, z_min):
    """(y, z) del casco bajo un píxel del concepto."""
    for _ in range(4):
        _, y, z = cam.en(px, py, x=x)
        y = min(y, y_max)
        z = max(z_min, min(cubierta(y) - 0.3, z))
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


def aro(p, n, r, grueso, mat, lados=20):
    u = n.cross(Vector((0, 0, 1))).normalized()
    v = n.cross(u)
    lados = 8 if P.LIGERO else lados
    tubo([p + (u * math.cos(a) + v * math.sin(a)) * r for a in (k * TAU / lados for k in range(lados))], grueso, mat, "aro", True)


def curva(p, n):
    """Redondea los codos de una línea quebrada."""
    sale = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        r = min(2.2, (b - a).length * 0.45, (c - b).length * 0.45)
        u, v = b + (a - b).normalized() * r, b + (c - b).normalized() * r
        sale += [u * (1 - t) ** 2 + b * 2 * t * (1 - t) + v * t * t for t in (i / n for i in range(n + 1))]
    return sale + [p[-1]]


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


def respiradero(p, s, r, alto):
    """Tubo de ventilación con la boca doblada hacia fuera."""
    x, y, z = p
    tubo(curva([Vector((x, y, z)), Vector((x, y, z + alto)), Vector((x + s * r * 3.6, y, z + alto - r))], 2 if P.LIGERO else 6), r, Mat.PLACA if r < 0.55 else Mat.COBRE, "respiradero").data.bevel_resolution = 2


def chimenea(num, y, z0, z1, r, rake, viento, tiro=True, tomas=True):
    """viento: (x, dy, dz) donde se amarra su cable, desde la base; tiro: si se ve arder por dentro; tomas: sus tubos de ventilación."""
    a, b = Vector((0, y, z0)), Vector((0, y - rake, z1))
    d = (b - a).normalized()
    lados = 32 if P.LIGERO else 40
    cil(r, a, b, Mat.CHIMENEA, lados, r * 1.0, "chimenea")
    cil(r * 1.12, a, a + d * 1.6, Mat.CHIMENEA, lados, nombre="chimenea")
    for f in (0.35, 0.58, 0.8):
        cil(r * 1.03, a.lerp(b, f) - d * 0.12, a.lerp(b, f) + d * 0.12, Mat.HIERRO, lados, nombre="zuncho")
    cil(r * 1.08, b - d * 0.5, b, Mat.PLACA, lados, nombre="corona")
    cil(r * 0.9, b - d * 0.1, b + d * 0.04, Mat.NEGRO, lados, nombre="hollin")
    if tiro:
        cil(r * 0.7, b, b + d * 0.1, Mat.BRASA, lados, nombre="brasa_chimenea")
    for s in (1, -1):
        cil(0.36, a + Vector((s * r * 0.72, r * 0.72, 0)), a.lerp(b, 0.82) + Vector((s * r * 0.75, r * 0.75, 0)), Mat.PLACA, 6)
        tubo([a.lerp(b, 0.75) + Vector((s * r, 0, 0)), (s * viento[0], y + viento[1], z0 + viento[2])], 0.045, Mat.HIERRO, "cable")
        for k in (0, 1) if tomas else ():
            respiradero((s * (r + 0.7), y - 1.2 - 1.9 * k, z0 - 0.6), s, 0.62, 4.4)
    K.vacio(f"anc_purga_{num:02d}", b + d * 0.3, rot=(math.pi / 2, 0, 0))


def torreta(y, z, sentido, tubos, elevacion, e=1.0, largo=1.0):
    """Torreta grande de caras planas, con el frente tumbado y los cañones en sus ranuras. e: escala; largo: el de los cañones, sobre el de la triple."""
    f = lambda x, v, h: (x * e, y + sentido * v * e, z + h * e)
    lados = 20 if P.LIGERO else 48
    cil(6.0 * e, f(0, 0, -0.1), f(0, 0, 0.6), Mat.PLACA, lados)
    cil(5.4 * e, f(0, 0, 0.5), f(0, 0, 1.0), Mat.NEGRO, lados)
    antes = set(K._COL.objects)
    bajo = [(-4.0, 5.2), (4.0, 5.2), (4.9, 3.6), (4.9, -4.8), (3.4, -7.0), (-3.4, -7.0), (-4.9, -4.8), (-4.9, 3.6)]
    tapa = [(-3.4, 1.9), (3.4, 1.9), (4.1, 0.9), (4.1, -4.6), (2.9, -6.3), (-2.9, -6.3), (-4.1, -4.6), (-4.1, 0.9)]
    rejilla("torreta", [[f(*p, 0.95) for p in bajo], [f(*p, 2.2) for p in ((a * 1.02, b) for a, b in bajo)], [f(*p, 4.7) for p in tapa]], Mat.PLACA, True, True)
    for a, b in ((-1.8, -1.2), (1.6, -3.6)):
        caja(f(a - 0.9, b - 0.8, 4.6), f(a + 0.9, b + 0.8, 5.15), Mat.PLACA, "escotilla")
    q = e * largo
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
        cil(0.72 * e, a, a + d * 4.6 * q, Mat.PLACA, n, 0.6 * e, "canon")
        cil(0.5 * e, a + d * 4.4 * q, a + d * 13.6 * q, Mat.PLACA, n, 0.42 * e, "canon")
        cil(0.56 * e, a + d * 13.2 * q, a + d * 14.2 * q, Mat.PLACA, n, nombre="canon")
        cil(0.34 * e, a + d * 14.15 * q, a + d * 14.24 * q, Mat.NEGRO, n, nombre="canon")
    movil("torreta", f(0, 0, 0.95), sentido, antes)


def canon_costado(p, s):
    """Pieza ligera de dos cañones que apunta hacia fuera (s: 1 estribor, -1 babor). p: centro de su base."""
    x, y, z = p
    antes = set(K._COL.objects)
    perfil = [(-1.7, 0.35), (1.7, 0.35), (1.7, 1.9), (0.9, 2.95), (-1.1, 3.05), (-1.7, 2.5)]
    malla("casamata", [(x + s * a, y + v, z + h) for v in (-1.55, 1.55) for a, h in perfil], [tuple(range(6)), tuple(range(6, 12))] + [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)], Mat.PLACA)
    for v in (-0.5, 0.5):
        cil(0.42, p + Vector((s * 1.4, v, 1.55)), p + Vector((s * 2.0, v, 1.55)), Mat.NEGRO, 8)
        cil(0.2, p + Vector((s * 1.6, v, 1.55)), p + Vector((s * 5.0, v, 1.6)), Mat.PLACA, 6 if P.LIGERO else 10)
    movil("antiprox", p + Vector((0, 0, 1.55)), 1, antes, -s * math.pi / 2)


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


def cantos():
    """Deja en arista viva las tapas de los cilindros lisos."""
    for o in K._COL.objects:
        if o.type == "MESH" and o.data.polygons and o.data.polygons[0].use_smooth:
            o.data.set_sharp_from_angle(angle=math.radians(35))


def humo(a, alto, r, semilla, tumba=0.42):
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
    o = K.objeto("humo", bm, m, pos=Vector(a) + Vector((0, -math.sin(tumba), math.cos(tumba))) * alto * 0.65, rot=(tumba, 0, 0))
    o.scale, o["efecto"] = (r, r, alto * 0.8), 1


def llamarada(p, largo, r):
    """Llama de la tobera, hacia popa, con el humo que deja detrás."""
    p = Vector(p)
    for q, k, color, fuerza in ((1.0, 1.0, (1.0, 0.13, 0.01), 0.5), (0.72, 0.6, (1.0, 0.32, 0.03), 1.4), (0.45, 0.32, (1.0, 0.62, 0.16), 3.0)):
        m = K._material(f"llamarada_{k}", (0, 0, 0), 0.0, 1.0, color, fuerza)
        nt = m.node_tree
        b, sal = nt.nodes["Principled BSDF"], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        lw, tr, mz = (nt.nodes.new("ShaderNode" + n) for n in ("LayerWeight", "BsdfTransparent", "MixShader"))
        lw.inputs["Blend"].default_value = 0.35
        geo, est, ru, su = (nt.nodes.new("ShaderNode" + n) for n in ("NewGeometry", "Mapping", "TexNoise", "Math"))
        est.inputs["Scale"].default_value, ru.inputs["Scale"].default_value, ru.inputs["Detail"].default_value = (1, 0.22, 1), 0.5, 6.0
        su.operation, su.use_clamp = "MULTIPLY_ADD", True
        nt.links.new(geo.outputs["Position"], est.inputs[0])
        nt.links.new(est.outputs[0], ru.inputs["Vector"])
        nt.links.new(ru.outputs[0], su.inputs[0])
        su.inputs[1].default_value = 3.2
        sm = nt.nodes.new("ShaderNodeMath")
        sm.inputs[1].default_value = -1.45
        nt.links.new(lw.outputs["Facing"], sm.inputs[0])
        nt.links.new(sm.outputs[0], su.inputs[2])
        nt.links.new(su.outputs[0], mz.inputs[0])
        nt.links.new(b.outputs[0], mz.inputs[1])
        nt.links.new(tr.outputs[0], mz.inputs[2])
        nt.links.new(mz.outputs[0], sal.inputs["Surface"])
        n = 24
        filas = [[(p.x + r * q * f * math.cos(a), p.y - largo * k * t, p.z + r * q * f * math.sin(a) + 3.0 * (k * t) ** 2) for a in (i * TAU / n for i in range(n))]
                 for t, f in ((0.0, 0.85), (0.12, 1.0), (0.3, 0.92), (0.55, 0.62), (0.8, 0.28), (1.0, 0.03))]
        rejilla("llamarada", filas, m, True, True, True)["efecto"] = 1
    humo((p.x, p.y - largo * 0.75, p.z + 1.5), 26, r * 1.1, 3, 1.25)


def lampara(p, w, r, color=(1.0, 0.3, 0.06)):
    d = bpy.data.lights.new("fuego", "POINT")
    d.energy, d.color, d.shadow_soft_size = w, color, r
    o = bpy.data.objects.new("fuego", d)
    o.location, o["efecto"] = p, 1
    K._COL.objects.link(o)


def chispas_y_burbujas(chispas, burbujas):
    """Las dos nubes de bolitas, como efectos. Listas de (centro, radio)."""
    bolas("chispas", chispas, Mat.CHISPA)["efecto"] = 1
    bolas("burbujas", burbujas, K._material("burbuja", (0.4, 0.5, 0.52), 0.0, 0.2, (0.3, 0.42, 0.45), 0.06))["efecto"] = 1


def fondo(cam, rng):
    """Agua, nieve marina y luces de los dibujos de la Forja."""
    P.nieve_marina(cam, rng, 120)
    P.luces((0.4, 0.75), (-0.7, 0.25, 1.0), (0.6, -0.5, 0.6))
    # El fondo de Hadal es añil; el de la Forja, verde azulado, pero la luz que recibe la nave es cálida
    for n in bpy.context.scene.world.node_tree.nodes:
        if n.type == "VALTORGB":
            for e in n.color_ramp.elements:
                r, g, b, a = e.color
                e.color = (r * 0.45, (g + b) * 0.26, b * 0.4, a) if len(n.color_ramp.elements) > 2 else (*((0.045, 0.05, 0.056) if e.position < 0.5 else (0.125, 0.11, 0.096)), a)
    bpy.data.objects["contra"].data.color = (0.6, 0.72, 0.75)
    bpy.data.objects["contra"].data.energy = 0.7
    bpy.data.objects["cenital"].data.color = (1.0, 0.87, 0.73)
    bpy.data.objects["cenital"].data.energy = 5.0
