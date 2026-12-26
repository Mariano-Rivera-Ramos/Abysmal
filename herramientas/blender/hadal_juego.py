"""Versión para el juego de las naves de Hadal: la misma nave de hadal_tenebrario.py, hadal_sepulcro.py y hadal_vigilia.py, aligerada.

Uso: blender --background --factory-startup --python hadal_juego.py -- <tenebrario|sepulcro|vigilia> [--sin-hornear] [--silueta <carpeta>]
Escribe arte/blender/hadal_<nave>.blend y modelos/hadal/<nave>.glb con los nombres que lee Godot (README, Convención de nombres).

Qué cambia respecto a la maqueta: las piezas se unen en una malla por función, la nieve, el óxido y las juntas los pone
casco_forja.gdshader, los cables se quitan y cada farol es una gema (gema_farol_NN), sin lámpara.
--silueta saca la máscara de la maqueta y la de esta versión desde la cámara del concepto y dice cuánto coinciden.
"""
import importlib
import os
import sys

_AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [_AQUI, os.path.join(_AQUI, "concepto")]
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

import kit_forja as K
import hadal_piezas as P

RAIZ = os.path.dirname(os.path.dirname(_AQUI))

# costado: (y, z) de cada antiproximidad, a los dos lados; tubos y bocas: torpedos de estribor, con boca nueva o con la del dibujo.
# Eslora en metros, la de su equivalente en la Forja (Crisol, Martillo y Ascua), y datos de K.zonas_casco en unidades de la maqueta.
NAVES = {
    "tenebrario": dict(largo=180.0, extremos=(-60.5, 45.6), motor=(0, -57, 0.2), aliento=(0, 39.6, 8.8), sensor=(0, -8, 28), antiprox=0.9, costado=[(32, 5.0), (15, 5.0), (-3, 5.0), (-19, 5.0), (-36, 5.0)],
                       zonas=dict(semiancho=7.0, z_quilla=-7.3, z_cubierta=9.0, y_proa=17.0, y_popa=-33.0, techo_proa=15.0, techo_popa=14.0, torre=(-8.0, 13.0, 50.0, 9.0, 31.0), lados=(40.0, -45.0))),
    "vigilia": dict(largo=15.0, extremos=(-52.0, 43.0), motor=(0, -49, 0.3), aliento=None, sensor=(0, -5, 20), antiprox=1.0, costado=[(18, 5.6), (-23, 3.6)],
                    bocas=[(6.2, 37, -4.2)],
                    zonas=dict(semiancho=16.0, z_quilla=-10.7, z_cubierta=8.4, y_proa=10.0, y_popa=-14.0, techo_proa=13.5, techo_popa=14.5, torre=(-1.0, 12.0, 25.0, 8.0, 26.0), lados=(24.0, -30.0))),
    "sepulcro": dict(largo=60.0, extremos=(-66.2, 40.2), motor=(0, -62, -3.8), aliento=None, sensor=(0, -17.6, 24), tubos=[(9.3, 34, 5.0)],
                     zonas=dict(semiancho=12.0, z_quilla=-11.0, z_cubierta=9.2, y_proa=0.0, y_popa=-36.0, techo_proa=14.0, techo_popa=14.0, torre=(-18.0, 12.0, 36.0, 9.0, 30.0), lados=(33.0, -52.0))),
}

# Materiales de la maqueta -> material de juego (nucleo/naves/materiales/<nombre>.tres)
MATERIALES = {"casco": "hadal_hierro", "muro": "hadal_hierro", "contrafuerte": "hadal_contrafuerte", "jaula": "hadal_contrafuerte",
              "faldon": "hadal_oxido", "terraza": "hadal_oxido", "negro": "hadal_hueco", "hielo": "hadal_hielo", "ventana": "hadal_ventana"}
COLORES = {"hadal_hierro": (0.09, 0.095, 0.1), "hadal_contrafuerte": (0.2, 0.21, 0.21), "hadal_oxido": (0.16, 0.1, 0.08), "hadal_hueco": (0.01, 0.01, 0.012), "hadal_hielo": (0.5, 0.62, 0.66)}
CABLE = 0.05  # radio por debajo del cual un hilo no se exporta


def material(nombre):
    if nombre == "gema":
        return K._material("gema_provisional", (0.03, 0.02, 0.2), 0.0, 0.1, P.INDIGO, 3.0)
    if nombre == "hadal_ventana":
        return K._material(nombre, (0.05, 0.05, 0.1), 0.0, 0.5, (0.32, 0.28, 1.0), 2.0)
    return K._material(nombre, COLORES[nombre], 0.5, 0.55)


def destino(o, n_farol):
    """Malla de juego a la que va una pieza de la maqueta."""
    m = o.material_slots[0].material.name
    if "gira" in o:
        return "mov_" + o["gira"]
    if o.name.startswith("farol"):
        return f"gema_farol_{n_farol:02d}"
    if m in ("farol", "nucleo"):
        return "gema_apagavelas_01" if o.name.startswith(("canon", "nucleo")) else "gema_lente_01"
    return "luz_ventanas" if m == "ventana" else "casco"


def armar(nombre):
    """Las armas que no están en el arte: antiproximidad pegada a lo primero que toca desde fuera, y bocas de torpedo."""
    d = NAVES[nombre]
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    puntos = []
    for s in (1, -1):
        for y, z in d.get("costado", ()):
            toca, p, *_ = bpy.context.scene.ray_cast(dg, Vector((s * 60, y, z)), Vector((-s, 0, 0)))
            if not toca:
                raise ValueError(f"{nombre}: no hay casco para la antiproximidad en y={y}, z={z}")
            puntos.append((p, Vector((s, 0, 0))))
    for p, frente in puntos:
        P.antiproximidad(p + frente * d["antiprox"] * 0.4, frente, d["antiprox"])
    bocas = list(d.get("bocas", ()))
    for x, y, z in d.get("tubos", ()):
        for s in (1, -1):
            P.cil(1.4, (s * x, y - 1, z), (s * x, y + 0.5, z), P.Mat.PIEDRA, 16, nombre="tubo_marco")
            P.cil(1.05, (s * x, y, z), (s * x, y + 0.6, z), P.Mat.NEGRO, 16, nombre="tubo_boca")
        bocas.append((x, y + 0.6, z))
    for k, (s, (x, y, z)) in enumerate((s, b) for s in (1, -1) for b in bocas):
        K.vacio(f"anc_tubo_{k + 1:02d}", (s * x, y, z), rot=K.HACIA_PROA)
    K.vacio("anc_sensor_01", d["sensor"])


def aligerar(nombre):
    """Une las piezas sueltas, ya a su tamaño real y con la nave centrada en la eslora. Devuelve la malla del casco."""
    d = NAVES[nombre]
    a, b = d["extremos"]
    e = d["largo"] / (b - a)
    a_metros = Matrix.Scale(e, 4) @ Matrix.Translation((0, -(a + b) / 2, 0))
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o.type == "CURVE":
            r = max(p.radius for s in o.data.splines for p in s.points)
            o.data.bevel_resolution = 1 if r > 0.32 else 0
            if r <= CABLE:
                o.hide_render = True
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    grupos, pivotes, rumbos, faroles = {}, {}, {}, 0
    sobrantes = [o for o in K._COL.objects if o.type != "EMPTY"]
    for o in sobrantes:
        if o.type == "LIGHT" or o.hide_render:
            continue
        faroles += o.name.startswith("farol")
        clave = destino(o, faroles)
        bm, mats = grupos.setdefault(clave, (bmesh.new(), []))
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        me.transform(a_metros @ o.matrix_world)
        indices = []
        for s in o.material_slots:
            juego = "gema" if clave.startswith("gema_") else MATERIALES[s.material.name]
            if juego not in mats:
                mats.append(juego)
            indices.append(mats.index(juego))
        antes = len(bm.faces)
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[antes:]:
            f.material_index = indices[min(f.material_index, len(indices) - 1)]
        bpy.data.meshes.remove(me)
        if clave.startswith("gema_"):
            pivotes.setdefault(clave, a_metros @ o.matrix_world.translation)
    for o in K._COL.objects:
        if o.type == "EMPTY":
            o.location = a_metros @ o.location
            pivotes[o.name.replace("anc_", "mov_")] = o.location.copy()
            rumbos[o.name.replace("anc_", "mov_")] = o.rotation_euler.copy()
    for o in sobrantes:
        bpy.data.objects.remove(o)
    raiz = None
    for clave, (bm, mats) in sorted(grupos.items(), key=lambda g: g[0] != "casco"):
        origen = pivotes.get(clave, Vector())
        rumbo = rumbos.get(clave, Euler())  # Godot apunta el frente de la pieza: tiene que ser el de sus cañones
        bm.transform(rumbo.to_matrix().to_4x4().inverted() @ Matrix.Translation(-origen))
        capa = bm.edges.layers.float.get("bevel_weight_edge")
        if capa:  # los cantos los pinta el mapa horneado, sin gastar caras en biseles
            bm.edges.layers.float.remove(capa)
        me = bpy.data.meshes.new(clave)
        bm.to_mesh(me)
        bm.free()
        for m in mats:
            me.materials.append(material(m))
        o = bpy.data.objects.new(nombre.capitalize() if clave == "casco" else clave, me)
        K._COL.objects.link(o)
        o.location, o.rotation_euler = origen, rumbo
        raiz = raiz or o
    K.vacio("anc_motor_01", a_metros @ Vector(d["motor"]), rot=(K.math.pi / 2, 0, 0))
    K.vacio("anc_nucleo_01", (0, 0, 0))
    if d["aliento"]:
        K.vacio("anc_aliento_01", a_metros @ Vector(d["aliento"]), rot=(-K.math.pi / 2, 0, 0))
    z = d["zonas"]
    y = lambda v: (v - (a + b) / 2) * e
    cy, *resto = z["torre"]
    K.zonas_casco(d["largo"], z["semiancho"] * e, z["z_quilla"] * e, z["z_cubierta"] * e, y(z["y_proa"]), y(z["y_popa"]), z["techo_proa"] * e, z["techo_popa"] * e,
                  (y(cy), *(v * e for v in resto)), lados=tuple(y(v) for v in z["lados"]))
    for o in K._COL.objects:
        if o is not raiz:
            o.parent = raiz
    return raiz


def contar(nombre):
    mallas = [o for o in K._COL.objects if o.type == "MESH" and not o.hide_render]
    dg = bpy.context.evaluated_depsgraph_get()
    tri = lambda o: sum(len(p.vertices) - 2 for p in o.evaluated_get(dg).data.polygons)
    print(f"PESO {nombre}: {sum(map(tri, mallas))} triangulos, {sum(len(o.data.materials) for o in mallas)} primitivas, "
          f"{len({m.name for o in mallas for m in o.data.materials})} materiales, {sum(o.name.startswith('gema_') for o in mallas)} gemas", flush=True)


def mascara(nave, nombre, ruta, juego):
    """Render de la silueta desde la cámara del concepto; con juego=True la cámara se lleva a la escala del modelo."""
    import numpy as np
    sc = bpy.context.scene
    cam = nave.CAM.poner(bpy, sc)
    if juego:
        d = NAVES[nombre]
        a, b = d["extremos"]
        cam.location = (cam.location - Vector((0, (a + b) / 2, 0))) * (d["largo"] / (b - a))
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.render.film_transparent = 4, True
    sc.render.filepath = ruta
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    im = bpy.data.images.load(ruta)
    alfa = np.array(im.pixels[:], dtype=np.float32)[3::4] > 0.5
    bpy.data.images.remove(im)
    return alfa


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    nombre = args[0]
    nave = importlib.import_module("hadal_" + nombre)
    silueta = args[args.index("--silueta") + 1] if "--silueta" in args else None
    if silueta:
        nave.nave()
        maqueta = mascara(nave, nombre, os.path.join(silueta, nombre + "_maqueta.png"), False)
    P.LIGERO = True
    nave.nave()
    armar(nombre)
    aligerar(nombre)
    contar(nombre)
    if silueta:
        ligera = mascara(nave, nombre, os.path.join(silueta, nombre + "_ligera.png"), True)
        print(f"SILUETA {nombre}: coincide el {100 * (maqueta & ligera).sum() / (maqueta | ligera).sum():.1f} %", flush=True)
    K.MATERIALES_CASCO = tuple(COLORES)
    K.exportar(os.path.join(RAIZ, "arte", "blender", f"hadal_{nombre}.blend"), os.path.join(RAIZ, "modelos", "hadal", nombre + ".glb"),
               largo=NAVES[nombre]["largo"], horneado="--sin-hornear" not in args, resolucion=2048,
               dispositivo="CPU" if K.usar_gpu() == "CPU" else "GPU")


if __name__ == "__main__":
    main()
