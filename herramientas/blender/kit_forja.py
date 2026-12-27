"""Kit de piezas de la Forja de Batis para Blender 5.x.

Lo importan los scripts de cada casco (forja_ascua.py, ...). Sigue la
convención de nombres que lee el importador de Godot:
  anc_<tipo>_NN  anclaje (Empty)      gema_<n>  gema (material en Godot)
  mov_<n>        pieza móvil          brasa_<n> junta que brilla como brasa
  luz_<n>        ojos de buey y luces tobera_<n> brillo de motor
Ejes: 1 unidad = 1 m, Z arriba, proa hacia +Y. El exportador glTF lo pasa a
Y arriba con la proa hacia -Z, como espera Godot.
"""
import math
import os

import bpy  # antes que bmesh: con el módulo bpy, bmesh llega al importar bpy
import bmesh
from mathutils import Matrix, Vector

TAU = math.tau

# ---------------------------------------------------------------- escena

def escena_nueva(nombre):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    col = bpy.data.collections.new(nombre)
    sc.collection.children.link(col)
    return col


_COL = None


def usar_coleccion(col):
    global _COL
    _COL = col


# ---------------------------------------------------------------- materiales

def _material(nombre, color, metal, rough, emision=None, fuerza=0.0):
    m = bpy.data.materials.get(nombre)
    if m:
        return m
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emision:
        b.inputs["Emission Color"].default_value = (*emision, 1)
        b.inputs["Emission Strength"].default_value = fuerza
    return m


class M:
    """Materiales de la Forja. Se crean al llamar a M.crear()."""

    @classmethod
    def crear(cls):
        cls.ACERO = _material("forja_acero_oscuro", (0.032, 0.032, 0.036), 0.85, 0.55)
        cls.PLACA = _material("forja_placa_blindaje", (0.055, 0.05, 0.052), 0.8, 0.42)
        cls.BRONCE = _material("forja_bronce_ennegrecido", (0.15, 0.085, 0.04), 0.95, 0.38)
        cls.COBRE = _material("forja_cobre", (0.3, 0.12, 0.06), 1.0, 0.3)
        cls.HOLLIN = _material("forja_hollin", (0.012, 0.01, 0.01), 0.3, 0.85)
        cls.TOBERA = _material("forja_tobera", (0.1, 0.03, 0.01), 0.0, 0.5, (1.0, 0.42, 0.1), 10.0)
        cls.LUZ = _material("forja_luz_casco", (0.1, 0.08, 0.05), 0.0, 0.5, (1.0, 0.68, 0.32), 10.0)
        cls.BRASA = _material("forja_brasa", (0.1, 0.01, 0.0), 0.0, 0.6, (1.0, 0.14, 0.02), 6.0)
        # Solo para los renders: en Godot la gema usa el shader de gema.
        cls.GEMA = _material("gema_provisional", (0.25, 0.0, 0.02), 0.0, 0.08, (1.0, 0.04, 0.07), 18.0)


# ---------------------------------------------------------------- mallas base

# Piezas que no se biselan: las gemas conservan sus facetas (shader de gema),
# las zonas son cajas de impacto invisibles y las luces son puntos de brillo.
_SIN_BISEL = ("gema_", "zona_", "luz_", "remache")
# Piezas más pequeñas que esto (en metros) no se biselan: remaches, ojos de
# buey, pernos... Sus biseles no se ven y multiplicaban los triángulos.
BISEL_TAM_MIN = 0.35
BISEL_ANGULO = 30.0


def _marcar_bisel(bm, nombre):
    """Marca con peso de bisel las aristas vivas de las piezas grandes. Las
    marcas sobreviven al unir mallas, así el modificador de detallar() solo
    bisela lo que merece la pena."""
    if nombre.lower().startswith(_SIN_BISEL) or not bm.verts:
        return
    xs = [v.co for v in bm.verts]
    tam = max(max(c[i] for c in xs) - min(c[i] for c in xs) for i in range(3))
    if tam < BISEL_TAM_MIN:
        return
    capa = bm.edges.layers.float.get("bevel_weight_edge") or bm.edges.layers.float.new("bevel_weight_edge")
    limite = math.radians(BISEL_ANGULO)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) >= limite:
            e[capa] = 1.0


def objeto(nombre, bm, material, padre=None, liso=False, pos=(0, 0, 0), rot=(0, 0, 0)):
    me = bpy.data.meshes.new(nombre)
    bm.normal_update()
    _marcar_bisel(bm, nombre)
    bm.to_mesh(me)
    bm.free()
    if liso:
        for p in me.polygons:
            p.use_smooth = True
    me.materials.append(material)
    o = bpy.data.objects.new(nombre, me)
    _COL.objects.link(o)
    o.location = pos
    o.rotation_euler = rot
    if padre:
        o.parent = padre
    return o


def bm_caja(tam, bisel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=tam, verts=bm.verts)
    if bisel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bisel, segments=1, affect="EDGES", profile=0.5)
    return bm


def bm_cilindro(r, h, seg=16, r2=None):
    """Cilindro sobre el eje Z, centrado."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    return bm


def caja(nombre, tam, pos, material, padre=None, bisel=0.0, rot=(0, 0, 0)):
    return objeto(nombre, bm_caja(tam, bisel), material, padre, pos=pos, rot=rot)


def cilindro(nombre, r, h, pos, material, padre=None, rot=(0, 0, 0), seg=16, r2=None):
    return objeto(nombre, bm_cilindro(r, h, seg, r2), material, padre, liso=True, pos=pos, rot=rot)


def vacio(nombre, pos, padre=None, rot=(0, 0, 0), tam=0.5):
    o = bpy.data.objects.new(nombre, None)
    o.empty_display_type = "ARROWS"
    o.empty_display_size = tam
    o.location = pos
    o.rotation_euler = rot
    _COL.objects.link(o)
    if padre:
        o.parent = padre
    return o


# Rotaciones útiles: el cilindro va sobre Z; estas lo apuntan a otro eje.
HACIA_PROA = (-math.pi / 2, 0, 0)   # eje del cilindro a +Y
HACIA_LADO = (0, math.pi / 2, 0)    # eje del cilindro a X


def unir(nombre, objs):
    """Une mallas estáticas en una sola (menos objetos en Godot)."""
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = nombre
    o.data.name = nombre
    return o


# ---------------------------------------------------------------- casco

def casco_loft(nombre, largo, seccion, n_secciones, material, material_placas=None, alto_placa=0.0):
    """Casco por secciones. seccion(t) -> lista de puntos (x, z) del lado
    de estribor, de la cubierta (x=0) a la quilla (x=0). t: 0 popa, 1 proa."""
    bm = bmesh.new()
    anillos = []
    for i in range(n_secciones + 1):
        t = i / n_secciones
        y = -largo / 2 + t * largo
        lado = seccion(t)
        pts = [(x, y, z) for x, z in lado] + [(-x, y, z) for x, z in reversed(lado[1:-1])]
        anillos.append([bm.verts.new(p) for p in pts])
    n = len(anillos[0])
    for a, b in zip(anillos, anillos[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(list(reversed(anillos[0])))
    bm.faces.new(anillos[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.001)
    # Placas de blindaje: hundir la junta entre caras del costado.
    lados = [f for f in bm.faces if abs(f.normal.z) < 0.75 and f.calc_area() > 0.01]
    if alto_placa > 0 and lados:
        r = bmesh.ops.inset_individual(bm, faces=lados, thickness=alto_placa, depth=alto_placa * 0.4)
        for f in lados:
            f.material_index = 1 if material_placas else 0
    o = objeto(nombre, bm, material)
    if material_placas:
        o.data.materials.append(material_placas)
    return o


# ---------------------------------------------------------------- piezas

def gema(nombre, r, pos, padre=None, rot=(0, 0, 0)):
    """Gema facetada y alargada (eje Z). En Godot recibe el shader de gema."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=r, radius2=r * 0.55, depth=r * 1.2)
    bmesh.ops.translate(bm, vec=(0, 0, r * 0.6), verts=bm.verts)
    punta = bmesh.new()
    bmesh.ops.create_cone(punta, cap_ends=True, segments=6, radius1=r, radius2=0.0, depth=r * 1.0)
    bmesh.ops.rotate(punta, verts=punta.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "X"))
    bmesh.ops.translate(punta, vec=(0, 0, -r * 0.5), verts=punta.verts)
    me = bpy.data.meshes.new("tmp")
    punta.to_mesh(me)
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    punta.free()
    return objeto(nombre, bm, M.GEMA, padre, pos=pos, rot=rot)


def jaula_gema(sufijo, r, pos, normal, padre=None):
    """Gema conductora en jaula de bronce, saliendo del casco según `normal`.
    Devuelve (piezas estáticas, gema)."""
    n = Vector(normal).normalized()
    rot = n.to_track_quat("Z", "Y").to_euler()
    p = Vector(pos)
    piezas = [cilindro(f"jaula_base_{sufijo}", r * 1.25, r * 0.5, p, M.BRONCE, padre, rot=rot, seg=8)]
    m = rot.to_matrix()
    for k in range(4):
        a = k * TAU / 4 + math.pi / 4
        off = m @ Vector((math.cos(a) * r * 1.05, math.sin(a) * r * 1.05, r * 1.1))
        piezas.append(cilindro(f"jaula_barra_{sufijo}_{k}", r * 0.12, r * 1.6, p + off, M.BRONCE, padre, rot=rot, seg=5))
    piezas.append(cilindro(f"jaula_tapa_{sufijo}", r * 1.15, r * 0.18, p + m @ Vector((0, 0, r * 1.95)), M.BRONCE, padre, rot=rot, seg=8))
    g = gema(f"gema_{sufijo}", r * 0.75, p + m @ Vector((0, 0, r * 0.85)), padre, rot=rot)
    return piezas, g


# Estilo de torreta: "esfera" (bola en un aro, gira hacia cualquier lado)
# o "casamata" (torreta clásica de cubierta, gira en horizontal y eleva).
ESTILO_TORRETA = "esfera"


def torreta(num, pos, escala=1.0, canones=1, padre=None, rot_z=0.0, estilo=None):
    """Torreta de ráfagas. mov_torreta_NN es la pieza que gira."""
    if (estilo or ESTILO_TORRETA) == "esfera":
        return torreta_esfera(num, pos, escala, canones, padre, rot_z)
    return torreta_casamata(num, pos, escala, canones, padre, rot_z)


def torreta_esfera(num, pos, escala=1.0, canones=1, padre=None, rot_z=0.0):
    """Bola blindada asentada en un aro del casco, como una rótula: apunta
    hacia cualquier lado sin casamata. Los cañones salen de una ranura
    frontal y la gema del arma va engastada en la bola."""
    s = escala
    nn = f"{num:02d}"
    p = Vector(pos)
    r = 0.5 * s
    vacio(f"anc_torreta_{nn}", pos, padre, rot=(0, 0, rot_z))
    # Aro fijo en el casco, con garras de bronce que abrazan la bola.
    aro = [cilindro(f"torreta_{nn}_aro", r * 1.22, r * 0.32, p + Vector((0, 0, r * 0.16)), M.PLACA, padre, seg=24, r2=r * 1.1),
           cilindro(f"torreta_{nn}_aro_bronce", r * 1.12, r * 0.1, p + Vector((0, 0, r * 0.36)), M.BRONCE, padre, seg=24)]
    for k in range(6):
        a = k * TAU / 6 + math.pi / 6
        off = Vector((math.cos(a) * r * 1.02, math.sin(a) * r * 1.02, r * 0.55))
        garra = caja(f"torreta_{nn}_garra_{k}", (r * 0.2, r * 0.14, r * 0.5), p + off, M.BRONCE, padre, r * 0.03,
                     rot=(0, 0, a + math.pi / 2))
        garra.rotation_euler = (math.cos(a + math.pi / 2) * 0.35, math.sin(a + math.pi / 2) * 0.35, a + math.pi / 2)
        aro.append(garra)
    unir(f"torreta_{nn}_asiento", aro).parent = padre
    # La bola: gira entera (rumbo y elevación a la vez).
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=r)
    bola = objeto(f"mov_torreta_{nn}", bm, M.ACERO, padre, liso=True, pos=p + Vector((0, 0, r * 0.75)), rot=(0, 0, rot_z))
    det = []
    # Bandas de blindaje: ecuador y meridiano.
    det.append(cilindro(f"torreta_{nn}_ecuador", r * 1.03, r * 0.12, (0, 0, 0), M.BRONCE, bola, seg=24))
    det.append(cilindro(f"torreta_{nn}_meridiano", r * 1.03, r * 0.1, (0, 0, 0), M.BRONCE, bola, rot=HACIA_LADO, seg=24))
    # Placa frontal con la ranura de los cañones.
    det.append(caja(f"torreta_{nn}_mascara", (r * (0.5 + 0.45 * canones), r * 0.3, r * 0.7), (0, r * 0.88, 0), M.PLACA, bola, r * 0.05))
    det.append(caja(f"torreta_{nn}_ranura", (r * (0.38 + 0.45 * canones), r * 0.05, r * 0.22), (0, r * 1.04, 0), M.HOLLIN, bola))
    sep = r * 0.45
    for c in range(canones):
        x = (c - (canones - 1) / 2) * sep
        det.append(cilindro(f"canon_{nn}_{c}", r * 0.1, r * 2.6, (x, r * 2.2, 0), M.BRONCE, bola, rot=HACIA_PROA, seg=10))
        det.append(cilindro(f"canon_{nn}_{c}_manguito", r * 0.15, r * 0.7, (x, r * 1.25, 0), M.ACERO, bola, rot=HACIA_PROA, seg=10))
        for k, f in enumerate((0.55, 0.8)):
            det.append(cilindro(f"canon_{nn}_{c}_aro_{k}", r * 0.13, r * 0.08, (x, r * (1.0 + 2.6 * f), 0), M.ACERO, bola, rot=HACIA_PROA, seg=10))
        det.append(cilindro(f"canon_{nn}_{c}_boca", r * 0.16, r * 0.22, (x, r * 3.45, 0), M.ACERO, bola, rot=HACIA_PROA, seg=10, r2=r * 0.12))
    # Remaches a lo largo del ecuador.
    for k in range(16):
        a = k * TAU / 16
        if abs(math.sin(a)) > 0.9 and math.sin(a) > 0:
            continue
        det.append(cilindro(f"torreta_{nn}_remache_{k}", r * 0.04, r * 0.05, (math.cos(a) * r * 1.07, math.sin(a) * r * 1.07, 0), M.BRONCE, bola,
                            rot=Vector((math.cos(a), math.sin(a), 0)).to_track_quat("Z", "Y").to_euler(), seg=6))
    # Gema del arma engastada en la parte alta y trasera de la bola.
    n = Vector((0, -0.55, 0.83)).normalized()
    det.append(cilindro(f"torreta_{nn}_engaste", r * 0.3, r * 0.12, n * r * 0.98, M.BRONCE, bola, rot=n.to_track_quat("Z", "Y").to_euler(), seg=12))
    gema(f"gema_torreta_{nn}", r * 0.2, n * r * 1.08, bola, rot=n.to_track_quat("Z", "Y").to_euler())
    unir(f"torreta_{nn}_bola", det).parent = bola
    return bola


def torreta_casamata(num, pos, escala=1.0, canones=1, padre=None, rot_z=0.0):
    """Torreta clásica de cubierta: mov_torreta_NN gira; lleva su gema detrás."""
    s = escala
    nn = f"{num:02d}"
    vacio(f"anc_torreta_{nn}", pos, padre, rot=(0, 0, rot_z))
    base = cilindro(f"mov_torreta_{nn}", 0.55 * s, 0.3 * s, pos, M.ACERO, padre, seg=20, r2=0.5 * s)
    base.rotation_euler = (0, 0, rot_z)
    estat = []
    # Casamata con frente inclinado.
    bm = bm_caja((1.0 * s, 1.1 * s, 0.42 * s), 0.03 * s)
    for v in bm.verts:
        if v.co.y > 0 and v.co.z > 0:
            v.co.y -= 0.22 * s
    estat.append(objeto(f"torreta_{nn}_casamata", bm, M.PLACA, base, pos=(0, 0.05 * s, 0.33 * s)))
    estat.append(caja(f"torreta_{nn}_techo", (0.7 * s, 0.6 * s, 0.06 * s), (0, -0.15 * s, 0.57 * s), M.ACERO, base, 0.01))
    # Remaches del frente.
    for k in range(5):
        x = (-0.4 + k * 0.2) * s
        estat.append(cilindro(f"torreta_{nn}_remache_{k}", 0.025 * s, 0.03 * s, (x, 0.43 * s, 0.25 * s), M.BRONCE, base, rot=HACIA_PROA, seg=6))
    unir(f"torreta_{nn}_cuerpo", estat).parent = base
    # Pivote de elevación con los cañones.
    piv = vacio(f"mov_torreta_{nn}_elevacion", (0, 0.35 * s, 0.3 * s), base, tam=0.2)
    sep = 0.24 * s
    canos = []
    for c in range(canones):
        x = (c - (canones - 1) / 2) * sep
        canos.append(cilindro(f"canon_{nn}_{c}", 0.06 * s, 1.5 * s, (x, 0.75 * s, 0), M.BRONCE, piv, rot=HACIA_PROA, seg=10))
        canos.append(cilindro(f"canon_{nn}_{c}_manguito", 0.085 * s, 0.45 * s, (x, 0.2 * s, 0), M.ACERO, piv, rot=HACIA_PROA, seg=10))
        canos.append(cilindro(f"canon_{nn}_{c}_boca", 0.09 * s, 0.14 * s, (x, 1.5 * s, 0), M.ACERO, piv, rot=HACIA_PROA, seg=10))
        # Lente de enfoque: el láser sale de una pequeña gema en la boca.
    unir(f"torreta_{nn}_canones", canos).parent = piv
    # Gema conductora del arma, detrás de la casamata.
    piezas, _ = jaula_gema(f"torreta_{nn}", 0.13 * s, (0, -0.55 * s, 0.33 * s), (0, -1, 0.35), base)
    unir(f"torreta_{nn}_jaula", piezas).parent = base
    return base


def antiproximidad(num, pos, lado, padre=None, escala=1.0):
    """Arma corta común: rótula con dos cañones cortos. lado = +1 estribor, -1 babor."""
    nn = f"{num:02d}"
    s = escala
    vacio(f"anc_antiprox_{nn}", pos, padre, rot=(0, 0, -lado * math.pi / 2))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.2 * s)
    rotula = objeto(f"mov_antiprox_{nn}", bm, M.BRONCE, padre, liso=True, pos=pos)
    canos = [cilindro(f"antiprox_{nn}_c{k}", 0.035 * s, 0.5 * s, (lado * 0.18 * s, 0.06 * (k * 2 - 1) * s, 0.02 * s), M.ACERO, rotula, rot=HACIA_LADO, seg=8)
             for k in range(2)]
    canos.append(cilindro(f"antiprox_{nn}_collar", 0.23 * s, 0.08 * s, (lado * 0.05 * s, 0, 0), M.ACERO, rotula, rot=HACIA_LADO, seg=12))
    unir(f"antiprox_{nn}_canones", canos).parent = rotula
    return rotula


def tubo_torpedo(num, boca, padre=None, r=0.14, largo=1.6):
    """Tubo de torpedos fijo de proa, a la vista: un cañón de bronce con
    carenado de placas y la boca abierta en `boca` (apunta a +Y)."""
    nn = f"{num:02d}"
    b = Vector(boca)
    centro = b - Vector((0, largo / 2, 0))
    piezas = [cilindro(f"tubo_{nn}", r, largo, centro, M.BRONCE, padre, rot=HACIA_PROA, seg=14),
              caja(f"tubo_{nn}_carenado", (r * 2.3, largo * 0.8, r * 1.6), centro - Vector((0, largo * 0.08, 0)), M.PLACA, padre, r * 0.2),
              cilindro(f"tubo_{nn}_collar", r * 1.25, r * 0.5, b - Vector((0, r * 0.25, 0)), M.BRONCE, padre, rot=HACIA_PROA, seg=14),
              cilindro(f"tubo_{nn}_boca", r * 0.8, 0.04, b + Vector((0, 0.005, 0)), M.HOLLIN, padre, rot=HACIA_PROA, seg=14)]
    for k, f in enumerate((0.3, 0.65)):
        piezas.append(cilindro(f"tubo_{nn}_aro_{k}", r * 1.1, r * 0.25, b - Vector((0, largo * f, 0)), M.BRONCE, padre, rot=HACIA_PROA, seg=14))
    vacio(f"anc_tubo_{nn}", b + Vector((0, 0.05, 0)), padre, rot=(-math.pi / 2, 0, 0))
    return piezas


def chimenea(num, pos, r, alto, padre=None):
    """Chimenea de purga de calor: de aquí sale la columna de burbujas."""
    nn = f"{num:02d}"
    p = Vector(pos)
    piezas = [cilindro(f"chimenea_{nn}", r, alto, p + Vector((0, 0, alto / 2)), M.ACERO, padre, seg=14, r2=r * 0.9)]
    for k, f in enumerate((0.25, 0.6, 0.92)):
        piezas.append(cilindro(f"chimenea_{nn}_aro_{k}", r * 1.08, alto * 0.05, p + Vector((0, 0, alto * f)), M.BRONCE, padre, seg=14))
    piezas.append(cilindro(f"chimenea_{nn}_hollin", r * 0.78, 0.02, p + Vector((0, 0, alto + 0.005)), M.HOLLIN, padre, seg=14))
    brasa = cilindro(f"brasa_chimenea_{nn}", r * 0.92, alto * 0.04, p + Vector((0, 0, alto * 0.97)), M.BRASA, padre, seg=14)
    vacio(f"anc_purga_{nn}", p + Vector((0, 0, alto + 0.05)), padre, rot=(math.pi / 2, 0, 0))
    return piezas, brasa


def torre_mando(pos, escala=1.0, padre=None):
    """Torre de mando con puente y mástil. Devuelve (estáticas, luces)."""
    s = escala
    p = Vector(pos)
    est, luces = [], []
    est.append(objeto("torre_base", bm_caja((0.9 * s, 1.5 * s, 0.6 * s), 0.05 * s), M.PLACA, padre, pos=p + Vector((0, 0, 0.3 * s))))
    est.append(objeto("torre_cuerpo", bm_caja((0.75 * s, 1.0 * s, 0.6 * s), 0.05 * s), M.ACERO, padre, pos=p + Vector((0, -0.1 * s, 0.85 * s))))
    bm = bm_caja((1.05 * s, 0.6 * s, 0.28 * s), 0.03 * s)
    for v in bm.verts:
        if v.co.y > 0:
            v.co.x *= 0.85
    est.append(objeto("torre_puente", bm, M.PLACA, padre, pos=p + Vector((0, 0.15 * s, 1.27 * s))))
    est.append(caja("torre_techo", (1.15 * s, 0.7 * s, 0.05 * s), p + Vector((0, 0.15 * s, 1.44 * s)), M.BRONCE, padre))
    for k in range(5):
        x = (-0.36 + k * 0.18) * s
        luces.append(caja(f"luz_puente_{k}", (0.12 * s, 0.03 * s, 0.08 * s), p + Vector((x, 0.46 * s, 1.29 * s)), M.LUZ, padre))
    # Mástil con vergas y antena.
    est.append(cilindro("mastil", 0.045 * s, 1.9 * s, p + Vector((0, -0.05 * s, 2.35 * s)), M.BRONCE, padre, seg=8))
    est.append(caja("mastil_verga_1", (0.8 * s, 0.04 * s, 0.04 * s), p + Vector((0, -0.05 * s, 2.55 * s)), M.BRONCE, padre))
    est.append(caja("mastil_verga_2", (0.5 * s, 0.035 * s, 0.035 * s), p + Vector((0, -0.05 * s, 2.95 * s)), M.BRONCE, padre))
    est.append(cilindro("mastil_cofa", 0.13 * s, 0.12 * s, p + Vector((0, -0.05 * s, 2.15 * s)), M.ACERO, padre, seg=10))
    luces.append(cilindro("luz_mastil", 0.04 * s, 0.06 * s, p + Vector((0, -0.05 * s, 3.32 * s)), M.LUZ, padre, seg=8))
    return est, luces


def motor(num, pos, r, largo, padre=None):
    """Góndola de motor con tobera brillante en la popa (-Y)."""
    nn = f"{num:02d}"
    p = Vector(pos)
    est = [cilindro(f"motor_{nn}_gondola", r, largo, p, M.BRONCE, padre, rot=HACIA_PROA, seg=16, r2=r * 0.85)]
    for k in range(3):
        est.append(cilindro(f"motor_{nn}_aro_{k}", r * 1.06, largo * 0.06, p + Vector((0, -largo * 0.3 + k * largo * 0.3, 0)), M.ACERO, padre, rot=HACIA_PROA, seg=16))
    est.append(cilindro(f"motor_{nn}_campana", r * 0.85, largo * 0.25, p + Vector((0, -largo * 0.6, 0)), M.ACERO, padre, rot=HACIA_PROA, seg=16, r2=r * 1.0))
    tob = cilindro(f"tobera_{nn}", r * 0.78, 0.02, p + Vector((0, -largo * 0.74, 0)), M.TOBERA, padre, rot=HACIA_PROA, seg=16)
    return est, tob


def ojos_de_buey(lista, r, padre=None):
    """lista de (pos, normal). Devuelve los discos (para unir en luz_ojos)."""
    res = []
    for i, (pos, normal) in enumerate(lista):
        rot = Vector(normal).to_track_quat("Z", "Y").to_euler()
        res.append(cilindro(f"ojo_{i}", r, 0.03, pos, M.LUZ, padre, rot=rot, seg=8))
    return res


def remaches(puntos, r, normal, padre=None, nombre="remaches"):
    rot = Vector(normal).to_track_quat("Z", "Y").to_euler()
    return [cilindro(f"{nombre}_{i}", r, r * 0.8, p, M.BRONCE, padre, rot=rot, seg=6) for i, p in enumerate(puntos)]


# ---------------------------------------------------------------- zonas de impacto

def zonas_casco(largo, semiancho, z_quilla, z_cubierta, y_proa, y_popa, techo_proa, techo_popa, torre, padre=None,
                lados=None, franja=0.75):
    """Cajas de impacto (biblia, naves.md, «Zonas del casco»). Godot las
    convierte en áreas invisibles: un disparo cae en la caja que toca.
      zona_proa      tubos, Aliento y torreta delantera
      zona_babor     antiproximidad de babor
      zona_estribor  antiproximidad de estribor
      zona_torre     sonar, sensores y comunicaciones
      zona_popa      motor y torreta trasera
      zona_vientre   solo daño de área desde abajo
    La ciudadela (puente y núcleo) no tiene caja: está dentro del casco.
    y_proa / y_popa: dónde empiezan la proa y la popa (las torretas de
    proa y popa deben quedar dentro). torre = (centro_y, ancho, largo, z_base, z_techo).
    lados = (y_delante, y_detras): los costados siguen por fuera de la proa y
    la popa hasta ahí, en una franja exterior (|x| > franja * semiancho), para
    que las antiproximidad repartidas por todo el costado sigan en babor y
    estribor. Son cajas extra zona_babor_02, _03...; Godot les da prioridad."""
    m = 0.04 * largo  # margen para que las piezas salientes queden dentro
    w = semiancho + m
    z_v = z_quilla + 0.3 * (z_cubierta - z_quilla)
    cajas = {
        "vientre": ((-w, -largo / 2 - m, z_quilla - m), (w, largo / 2 + m, z_v)),
        "proa": ((-w, y_proa, z_v), (w, largo / 2 + m, techo_proa)),
        "popa": ((-w, -largo / 2 - m, z_v), (w, y_popa, techo_popa)),
        "babor": ((-w, y_popa, z_v), (0.0, y_proa, z_cubierta + m)),
        "estribor": ((0.0, y_popa, z_v), (w, y_proa, z_cubierta + m)),
    }
    cy, ancho, largo_t, z0, z1 = torre
    cajas["torre"] = ((-ancho / 2, cy - largo_t / 2, max(z0, z_cubierta + m)), (ancho / 2, cy + largo_t / 2, z1))
    if lados:
        y_del, y_det = lados
        xf = franja * semiancho
        z_lado = (z_v, z_cubierta + m)
        for nombre, sg in (("babor", -1), ("estribor", 1)):
            x0, x1 = sorted((sg * xf, sg * w))
            k = 2
            for ya, yb in ((y_proa, y_del), (y_det, y_popa)):
                if yb > ya:
                    cajas[f"{nombre}_{k:02d}"] = ((x0, ya, z_lado[0]), (x1, yb, z_lado[1]))
                    k += 1
    mat = _material("zona_impacto", (1.0, 0.2, 0.1), 0.0, 1.0)
    objs = []
    for nombre, (a, b) in cajas.items():
        a, b = Vector(a), Vector(b)
        o = caja(f"zona_{nombre}", tuple(b - a), tuple((a + b) / 2), mat, padre)
        o.display_type = "WIRE"
        o.hide_render = True
        objs.append(o)
    return objs


# ---------------------------------------------------------------- salida

def usar_gpu():
    """Usa la tarjeta gráfica si Blender encuentra una; si no, el procesador."""
    pref = bpy.context.preferences.addons["cycles"].preferences
    for tipo in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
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

def detallar(largo, angulo=30.0):
    """Pase de detalle antes de exportar, no destructivo (modificadores):
    - sombreado suave con aristas vivas a partir de `angulo` grados,
    - bisel de 1 segmento en las aristas marcadas por _marcar_bisel (las
      vivas de las piezas grandes), que atrapa la luz en los bordes de
      placas, torretas y chimeneas (con normales endurecidas),
    - normales ponderadas por área, para que las caras grandes queden planas
      y el bisel no ensucie el sombreado.
    El ancho del bisel crece con el tamaño de la nave (`largo` en metros).
    El exportador aplica los modificadores (export_apply=True); en el .blend
    quedan como modificadores para retocarlos a mano."""
    ancho = max(0.012, largo * 0.0011)
    for o in bpy.data.objects:
        if o.type != "MESH" or o.name.lower().startswith(_SIN_BISEL):
            continue
        me = o.data
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(angulo))
        if "bisel" not in o.modifiers:
            b = o.modifiers.new("bisel", "BEVEL")
            b.width = ancho
            b.segments = 1
            b.limit_method = "WEIGHT"
            b.harden_normals = True
            b.use_clamp_overlap = True
            b.miter_outer = "MITER_ARC"
        if "normales" not in o.modifiers:
            w = o.modifiers.new("normales", "WEIGHTED_NORMAL")
            w.mode = "FACE_AREA"
            w.keep_sharp = True


# ---------------------------------------------------------------- horneado

# Materiales de casco que Godot cambia por casco_forja.gdshader. Solo estos
# reciben el mapa horneado; gemas, luces, brasas y toberas no lo necesitan.
# Oclusión de los huecos del atlas. En negro (None) se cuela en los mipmaps y oscurece de lejos los cascos de muchas piezas.
FONDO_HORNEADO = None
MATERIALES_CASCO = ("forja_acero_oscuro", "forja_placa_blindaje", "forja_bronce_ennegrecido", "forja_cobre",
                    "forja_hollin")


def _resolucion_horneado(largo):
    """Unos 3 cm por píxel en la Ascua; las naves grandes, más píxeles."""
    return 2048 if largo < 100 else 4096


def _salida_bake(mat):
    """Material Output aparte, activo solo durante el horneado de bordes."""
    nodos = mat.node_tree.nodes
    links = mat.node_tree.links
    sal = nodos.new("ShaderNodeOutputMaterial")
    sal.name = "salida_bake"
    sal.target = "CYCLES"
    return sal, nodos, links


def _mascara_bordes(mat, radio):
    """Emisión = cuánto se dobla la normal cerca de una arista (nodo Bevel).
    Sale ~0 en las caras planas y ~1 en los cantos. No distingue cantos
    salientes de rincones: Godot lo multiplica por la oclusión, que es baja en
    los rincones, y así el desgaste queda en lo que sobresale."""
    sal, nodos, links = _salida_bake(mat)
    bev = nodos.new("ShaderNodeBevel")
    bev.samples = 16
    bev.inputs["Radius"].default_value = radio
    geo = nodos.new("ShaderNodeNewGeometry")
    dot = nodos.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    links.new(bev.outputs["Normal"], dot.inputs[0])
    links.new(geo.outputs["Normal"], dot.inputs[1])
    inv = nodos.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    links.new(dot.outputs["Value"], inv.inputs[1])
    amp = nodos.new("ShaderNodeMath")
    amp.operation = "MULTIPLY"
    amp.use_clamp = True
    amp.inputs[1].default_value = 6.0
    links.new(inv.outputs[0], amp.inputs[0])
    emi = nodos.new("ShaderNodeEmission")
    links.new(amp.outputs[0], emi.inputs["Color"])
    links.new(emi.outputs[0], sal.inputs["Surface"])
    temporales = [sal, bev, geo, dot, inv, amp, emi]
    for n in nodos:
        if n.type == "OUTPUT_MATERIAL":
            n.is_active_output = n is sal
    return temporales


def _grupo_gltf():
    """Grupo «glTF Material Output»: el exportador glTF lee su entrada
    Occlusion y mete la imagen en el GLB como mapa de oclusión. Godot la
    recibe como ao_texture del material y ProcesadorModelo se la pasa al
    shader de casco."""
    g = bpy.data.node_groups.get("glTF Material Output")
    if g:
        return g
    g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    g.nodes.new("NodeGroupInput")
    return g


def hornear(largo, ruta_png, resolucion=None, muestras=64, dispositivo="CPU"):
    """Hornea en una textura lo que solo la geometría sabe y el shader de
    Godot no puede adivinar:
      R  oclusión (los rincones, juntas entre piezas y bajos de torretas)
      G  bordes (aristas vivas, donde se gasta la pintura)
      B  libre (1)
    1. UVs automáticas (Smart UV Project) de todas las piezas de casco en un
       solo atlas, en la capa «horneado».
    2. Horneado con Cycles (AO y una máscara de bordes por emisión).
    3. Guarda el PNG en ruta_png y lo conecta a la salida glTF de cada
       material de casco para que vaya dentro del GLB.
    Se llama después de detallar(): hornea con los biseles ya puestos."""
    sc = bpy.context.scene
    objs = [o for o in bpy.data.objects
            if o.type == "MESH" and not o.hide_render
            and any(s.material and s.material.name in MATERIALES_CASCO for s in o.material_slots)]
    if not objs:
        return None
    res = resolucion or _resolucion_horneado(largo)
    mats = {s.material for o in objs for s in o.material_slots if s.material and s.material.name in MATERIALES_CASCO}

    # 1. UVs: todas las piezas en edición a la vez, para que compartan atlas.
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        if "horneado" not in o.data.uv_layers:
            o.data.uv_layers.new(name="horneado")
        o.data.uv_layers.active = o.data.uv_layers["horneado"]
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    margen = 4.0 / res
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=margen, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, margin_method="FRACTION", margin=margen)
    bpy.ops.object.mode_set(mode="OBJECT")

    # 2. Horneado.
    sc.render.engine = "CYCLES"
    sc.cycles.device = dispositivo
    sc.cycles.samples = muestras
    sc.render.bake.margin = 6
    sc.render.bake.margin_type = "EXTEND"
    if sc.world is None:
        sc.world = bpy.data.worlds.new("horneado")
    sc.world.light_settings.distance = max(0.8, largo * 0.08)

    def imagen(nombre):
        img = bpy.data.images.get(nombre) or bpy.data.images.new(nombre, res, res, alpha=False)
        img.colorspace_settings.name = "Non-Color"
        return img

    img_ao = imagen("horneado_ao")
    img_bordes = imagen("horneado_bordes")
    nodos_img = {}
    for m in mats:
        n = m.node_tree.nodes.new("ShaderNodeTexImage")
        n.name = "horneado_destino"
        nodos_img[m] = n

    def bake(img, tipo):
        for m, n in nodos_img.items():
            n.image = img
            m.node_tree.nodes.active = n
        bpy.ops.object.bake(type=tipo, use_selected_to_active=False, use_clear=True)

    bake(img_ao, "AO")
    radio = max(0.04, largo * 0.004)
    temporales = {m: _mascara_bordes(m, radio) for m in mats}
    bake(img_bordes, "EMIT")
    for m, ns in temporales.items():
        for n in ns:
            m.node_tree.nodes.remove(n)
        for n in m.node_tree.nodes:
            if n.type == "OUTPUT_MATERIAL":
                n.is_active_output = True
                break

    # 3. Combinar y guardar.
    import numpy as np
    ao = np.array(img_ao.pixels[:], dtype=np.float32).reshape(-1, 4)
    bo = np.array(img_bordes.pixels[:], dtype=np.float32).reshape(-1, 4)
    out = np.ones_like(ao)
    out[:, 0] = ao[:, 0]
    out[:, 1] = bo[:, 0]
    if FONDO_HORNEADO is not None:
        out[ao[:, 0] < 0.004, 0] = FONDO_HORNEADO
    nombre = os.path.splitext(os.path.basename(ruta_png))[0]
    final = bpy.data.images.get(nombre) or bpy.data.images.new(nombre, res, res, alpha=False)
    final.colorspace_settings.name = "Non-Color"
    final.pixels[:] = out.ravel()
    os.makedirs(os.path.dirname(ruta_png), exist_ok=True)
    final.filepath_raw = ruta_png
    final.file_format = "PNG"
    final.save()
    bpy.data.images.remove(img_ao)
    bpy.data.images.remove(img_bordes)

    grupo = _grupo_gltf()
    for m, n in nodos_img.items():
        n.image = final
        n.name = "horneado"
        n.label = "Horneado (R oclusión, G bordes)"
        n.location = (-600, -500)
        g = m.node_tree.nodes.new("ShaderNodeGroup")
        g.node_tree = grupo
        g.location = (-300, -500)
        m.node_tree.links.new(n.outputs["Color"], g.inputs["Occlusion"])
    return ruta_png


def exportar(ruta_blend, ruta_glb, largo=None, horneado=False, resolucion=None, dispositivo="CPU"):
    """horneado: hornea oclusión y bordes (hornear()) y los mete en el GLB; resolucion en píxeles, si no la del tamaño de la nave.
    Una copia suelta queda junto al .blend (<nave>_horneado.png, para verla o
    retocarla); Godot extrae la del GLB al importar."""
    if largo:
        detallar(largo)
    if horneado and largo:
        nave = os.path.splitext(os.path.basename(ruta_glb))[0]
        hornear(largo, os.path.join(os.path.dirname(ruta_blend), nave + "_horneado.png"), resolucion, dispositivo=dispositivo)
    os.makedirs(os.path.dirname(ruta_blend), exist_ok=True)
    os.makedirs(os.path.dirname(ruta_glb), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=ruta_blend)
    bpy.ops.export_scene.gltf(filepath=ruta_glb, export_format="GLB", export_apply=True, export_yup=True,
                              export_extras=False, export_lights=False, export_cameras=False)


def renders(carpeta, prefijo, largo, vistas=("tres_cuartos", "perfil", "popa", "estrategica"), muestras=64, extra=None):
    """extra: {nombre: (posición de cámara, lente, punto al que mira)} para vistas de detalle."""
    """Renders de revisión con una luz de estudio tenue (no es la luz del juego)."""
    os.makedirs(carpeta, exist_ok=True)
    sc = bpy.context.scene
    w = bpy.data.worlds.new("abismo")
    sc.world = w
    w.use_nodes = True
    fondo = w.node_tree.nodes["Background"]
    fondo.inputs[0].default_value = (0.006, 0.016, 0.018, 1)
    fondo.inputs[1].default_value = 1.0

    def luz(nombre, e, rot, color):
        d = bpy.data.lights.new(nombre, "SUN")
        d.energy = e
        d.color = color
        o = bpy.data.objects.new(nombre, d)
        o.rotation_euler = rot
        sc.collection.objects.link(o)
    luz("clave", 3.5, (math.radians(55), math.radians(-15), math.radians(35)), (0.65, 0.8, 0.85))
    luz("contra", 2.0, (math.radians(-70), 0, math.radians(200)), (0.35, 0.65, 0.65))
    cam_d = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = muestras
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.view_settings.view_transform = "AgX"
    L = largo
    posiciones = {
        "tres_cuartos": ((0.85 * L, 0.75 * L, 0.45 * L), 45),
        "perfil": ((1.45 * L, 0, 0.03 * L), 40),
        "estrategica": ((0.35 * L, -0.45 * L, 1.5 * L), 30),
        "popa": ((-0.6 * L, -0.9 * L, 0.3 * L), 45),
        "proa": ((0.3 * L, 1.35 * L, 0.12 * L), 40),
    }
    rutas = []
    objetivos = {v: (0, 0, 0.02 * L) for v in posiciones}
    for nombre, (pos, lente, obj) in (extra or {}).items():
        posiciones[nombre] = (pos, lente)
        objetivos[nombre] = obj
        vistas = tuple(vistas) + (nombre,)
    for v in vistas:
        pos, lente = posiciones[v]
        cam.location = pos
        cam_d.lens = lente
        d = Vector(objetivos[v]) - Vector(pos)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        ruta = os.path.join(carpeta, f"{prefijo}_{v}.png")
        sc.render.filepath = ruta
        bpy.ops.render.render(write_still=True)
        rutas.append(ruta)
    return rutas
