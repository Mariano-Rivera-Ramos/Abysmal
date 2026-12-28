"""Versión para el juego de las naves de la Forja que salen de una maqueta de concepto: el Crisol de la boca de horno (forja_crisol_concepto.py), el Martillo de la proa de ariete (forja_martillo_concepto.py) y el Ascua de los dos tubos (forja_ascua_concepto.py), aligerados.

Uso: blender --background --factory-startup --python forja_juego.py -- <crisol_horno|martillo_ariete|ascua_tubos> [--sin-hornear] [--silueta <carpeta>] [--salida <carpeta>]
Escribe arte/blender/forja_<nave>.blend y modelos/forja/<nave>.glb. Son las naves que se juegan; al cambiar anclajes o zonas, pasa después herramientas/generar_cascos_forja.gd.

Qué cambia respecto a la maqueta: piezas unidas por función; costuras, remaches y suciedad los pone casco_forja.gdshader; sin barandas ni cables;
las conductoras son gemas; el fuego de la boca es una textura horneada (brasa_boca). Del dibujo se queda una casamata por lado en el Crisol y el Martillo (llevan 4 antiproximidad). Se añade lo que el dibujo no enseña y la nave necesita: una antiproximidad por lado para llegar a las decididas y, en el Martillo y el Ascua, sus gemas conductoras.
"""
import importlib
import os
import sys

_AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [_AQUI, os.path.join(_AQUI, "concepto")]
import bpy
import bmesh
import math
from mathutils import Vector

import kit_forja as K
import hadal_piezas as P
import forja_piezas as F
import nave_juego

# Mismos campos que NAVES de hadal_juego.py; eslora, la de su equivalente de Hadal. boca: tiene horno; materiales: los que cambian respecto a MATERIALES; bocas: las de torpedo de estribor; gemas: (y, z) de las que se añaden en cada costado; casamatas: y de las del dibujo que se quedan en el juego; purga: y de las salidas de calor sobre la cubierta (las chimeneas ya traen la suya).
NAVES = {
    "crisol_horno": dict(maqueta="forja_crisol_concepto", boca=True, materiales={"forja_casco": "forja_herrumbre_oscura", "forja_placa": "forja_placa_gris", "contrafuerte": "forja_placa_gris"}, largo=180.0, extremos=(-121.6, 58.5), motor=(0, -106, -2.6), aliento=(0, 57, 3.5), sensor=(0, -15, 34),
                         costado=[(33.0, 10.6)], casamatas=(-45.8,), antiprox=1.0,
                         zonas=dict(semiancho=10.0, z_quilla=-9.6, z_cubierta=12.0, y_proa=-4.0, y_popa=-70.0, techo_proa=20.0, techo_popa=20.0, torre=(-25.5, 14.0, 59.0, 12.0, 39.0), lados=(40.0, -72.0))),
    "martillo_ariete": dict(maqueta="forja_martillo_concepto", largo=60.0, extremos=(-69.4, 53.4), motor=(0, -60, 1.6), sensor=(0, -2, 25), bocas=[(6.5, 46.5, 2.9), (6.5, 46.5, -0.6)],
                            costado=[(25.8, 6.2)], casamatas=(-19.6,), antiprox=1.0, gemas=[(-7.0, 3.6), (-14.6, 3.6)],
                            zonas=dict(semiancho=9.0, z_quilla=-7.4, z_cubierta=8.6, y_proa=7.5, y_popa=-30.0, techo_proa=17.0, techo_popa=17.0, torre=(-1.0, 12.0, 14.0, 9.0, 29.0), lados=(29.0, -34.0))),
    "ascua_tubos": dict(maqueta="forja_ascua_concepto", materiales={"negro": "forja_hueco"}, largo=15.0, extremos=(-48.06, 46.0), motor=(0, -48.1, -0.2), sensor=(0, -8.6, 21.6), bocas=[(5.2, 46.0, 0.3)],
                        costado=[(12.0, 5.0), (-14.5, 5.0)], antiprox=1.0, gemas=[(12.5, -1.6)], purga=[-20.0],
                        zonas=dict(semiancho=9.9, z_quilla=-12.8, z_cubierta=8.0, y_proa=18.0, y_popa=-22.0, techo_proa=12.0, techo_popa=13.0, torre=(-2.0, 6.6, 22.0, 8.0, 21.6), lados=(18.0, -22.0))),
}

# Materiales de la maqueta -> material de juego (nucleo/naves/materiales/<nombre>.tres)
MATERIALES = {"forja_casco": "forja_herrumbre", "forja_placa": "forja_placa_parda", "contrafuerte": "forja_placa_parda", "forja_cubierta": "forja_tablazon", "forja_tubo": "forja_cobre",
              "forja_chimenea": "forja_bronce_ennegrecido", "negro": "forja_hollin", "jaula": "forja_hollin",
              "forja_brasa": "brasa_viva", "forja_tiro": "brasa_tiro", "forja_nucleo": "brasa_nucleo", "forja_llama": "forja_fuego", "forja_luz": "forja_luz_casco"}
COLORES = {"forja_herrumbre": (0.06, 0.045, 0.036), "forja_placa_parda": (0.075, 0.055, 0.042), "forja_placa_gris": (0.06, 0.052, 0.045), "forja_herrumbre_oscura": (0.045, 0.038, 0.032), "forja_tablazon": (0.16, 0.115, 0.075),
           "forja_cobre": (0.3, 0.12, 0.06), "forja_bronce_ennegrecido": (0.15, 0.085, 0.04), "forja_hollin": (0.012, 0.01, 0.01), "forja_hueco": (0.004, 0.004, 0.004)}
EMISION = {"gema": ("gema_provisional", (1.0, 0.04, 0.07), 6.0), "brasa_viva": ("brasa_viva", (1.0, 0.09, 0.004), 2.2), "brasa_tiro": ("brasa_tiro", (1.0, 0.11, 0.008), 0.9),
           "brasa_nucleo": ("brasa_nucleo", (1.0, 0.36, 0.04), 2.5), "forja_luz_casco": ("forja_luz_casco", (1.0, 0.2, 0.025), 1.8)}
FUEGO = 1.5  # brillo de la pared del horno


def material(nombre):
    if nombre in EMISION:
        n, color, fuerza = EMISION[nombre]
        return K._material(n, (0.05, 0.01, 0.0), 0.0, 0.5, color, fuerza)
    if nombre == "forja_fuego":
        m = K._material(nombre, (0, 0, 0), 0.0, 1.0, (1, 1, 1), FUEGO)
        nt = m.node_tree
        if "fuego" not in nt.nodes:
            t = nt.nodes.new("ShaderNodeTexImage")
            t.name, t.image = "fuego", bpy.data.images["crisol_fuego"]
            nt.links.new(t.outputs[0], nt.nodes["Principled BSDF"].inputs["Emission Color"])
        return m
    return K._material(nombre, COLORES[nombre], 0.5, 0.5)


def destino(o, grupos):
    """Malla de juego a la que va una pieza de la maqueta."""
    m = o.material_slots[0].material.name
    if "gira" in o:
        return "mov_" + o["gira"]
    if o.name.startswith("nucleo_tobera"):  # aparte: brilla con el empuje
        return "tobera_motor"
    if m == "forja_gema":
        return f"gema_conductora_{sum(k.startswith('gema_conductora') for k in grupos) + 1:02d}"
    return {"forja_llama": "brasa_boca", "forja_nucleo": "brasa_boca", "forja_brasa": "brasa_costuras", "forja_tiro": "brasa_costuras", "forja_luz": "luz_casco"}.get(m, "casco")


def boca():
    """Saca de la proa la pared del horno y hornea su fuego en una textura: en Godot lo que brilla va en su propia malla, y sin nodos."""
    proa = next(o for o in K._COL.objects if o.name.startswith("proa"))
    k = next(i for i, s in enumerate(proa.material_slots) if s.material.name == "forja_llama")
    llama = proa.material_slots[k].material
    o = bpy.data.objects.new("boca", proa.data.copy())
    K._COL.objects.link(o)
    for q, fuera in ((o, lambda f: f.material_index != k), (proa, lambda f: f.material_index == k)):
        bm = bmesh.new()
        bm.from_mesh(q.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if fuera(f)], context="FACES")
        if q is o:
            fuego = next(x for x in K._COL.objects if x.name.startswith("fuego") and x.type == "MESH")
            bm.from_mesh(fuego.data)
            bpy.data.objects.remove(fuego)
            for f in bm.faces:
                f.material_index = 0
        bm.to_mesh(q.data)
        bm.free()
    o.data.materials.clear()
    o.data.materials.append(llama)
    proa.data.materials.pop(index=k)
    o.data.uv_layers.new(name="fuego")
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    im = bpy.data.images.new("crisol_fuego", 512, 512, alpha=False)
    n = llama.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = im
    llama.node_tree.nodes.active = n
    # Sin la fuerza de la emisión: la pone el material de juego
    fuerza = llama.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
    antes, fuerza.default_value = fuerza.default_value, 1.0
    sc = bpy.context.scene
    sc.render.engine, sc.cycles.samples, sc.render.bake.margin = "CYCLES", 8, 8
    bpy.ops.object.bake(type="EMIT", use_clear=True)
    fuerza.default_value = antes
    im.pack()


def numerar_antiprox():
    """Estribor y luego babor, de proa a popa: las flotas guardadas recuerdan cada módulo por su número, y un número no puede cambiar de costado."""
    anclas = [o for o in K._COL.objects if o.name.startswith("anc_antiprox_")]
    orden = sorted(anclas, key=lambda o: (o.location.x < 0, -o.location.y))
    nuevo = {o.name[4:]: f"antiprox_{k + 1:02d}" for k, o in enumerate(orden)}
    for o in anclas:
        o["numero"], o.name = nuevo[o.name[4:]], "x_" + o.name
    for o in anclas:
        o.name = "anc_" + o["numero"]
        del o["numero"]
    for o in K._COL.objects:
        if o.get("gira") in nuevo:
            o["gira"] = nuevo[o["gira"]]


def armar(nombre):
    """Lo que la maqueta no trae: la antiproximidad y las gemas que faltan, el fuego horneado, las bocas de torpedo y el sensor."""
    d = NAVES[nombre]
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    sitios = []
    for s in (1, -1):
        for y, z in d["costado"]:
            toca, p, *_ = bpy.context.scene.ray_cast(dg, Vector((s * 60, y, z)), Vector((-s, 0, 0)))
            sitios.append((p, Vector((s, 0, 0))))
    for p, frente in sitios:
        P.antiproximidad(p + frente * 0.4 * d["antiprox"], frente, d["antiprox"])
    numerar_antiprox()
    for k, (s, (x, y, z)) in enumerate((s, b) for b in d.get("bocas", ()) for s in (1, -1)):
        K.vacio(f"anc_tubo_{k + 1:02d}", (s * x, y, z), rot=K.HACIA_PROA)
    for s in (1, -1):
        for y, z in d.get("gemas", ()):
            F.conductora(*F.pega(s, y, z))
    for k, y in enumerate(d.get("purga", ())):
        _, p, *_ = bpy.context.scene.ray_cast(dg, Vector((0, y, 60)), Vector((0, 0, -1)))
        K.vacio(f"anc_purga_{k + 1:02d}", p + Vector((0, 0, 0.3)), rot=(math.pi / 2, 0, 0))
    if d.get("boca"):
        boca()
    for o in K._COL.objects:  # el tiro de las chimeneas arde menos que las costuras
        if o.name.startswith("brasa_chimenea"):
            o.data.materials[0] = K._material("forja_tiro", (0, 0, 0), 0.0, 1.0)
    K.vacio("anc_sensor_01", d["sensor"])


if __name__ == "__main__":
    NAVE = sys.argv[sys.argv.index("--") + 1]
    K.FONDO_HORNEADO = 0.85  # si no, el casco sale mucho más oscuro que las torretas, que no llevan horneado
    maqueta = importlib.import_module(NAVES[NAVE]["maqueta"])
    maqueta.CASAMATAS = NAVES[NAVE].get("casamatas", ())
    nave_juego.sacar(maqueta, NAVE, "forja", NAVES[NAVE], armar, destino, {**MATERIALES, **NAVES[NAVE].get("materiales", {})}, material, COLORES)
