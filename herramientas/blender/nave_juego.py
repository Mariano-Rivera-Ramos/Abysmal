"""Lo común de las versiones para el juego que salen de una maqueta de concepto. Lo usan hadal_juego.py y forja_juego.py.

Une las piezas de la maqueta en una malla por función, la lleva a su eslora real y la exporta con los nombres que lee Godot (README, Convención de nombres).
"""
import os
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

import kit_forja as K
import hadal_piezas as P

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CABLE = 0.05  # radio por debajo del cual un hilo no se exporta


def aligerar(nombre, d, destino, juego, material):
    """Une las piezas sueltas, ya a su tamaño real y con la nave centrada en la eslora. Devuelve la malla del casco.
    destino(pieza, grupos) da el nombre de su malla de juego; juego, el material de juego de cada material de la maqueta; material(nombre) lo crea."""
    a, b = d["extremos"]
    e = d["largo"] / (b - a)
    a_metros = Matrix.Scale(e, 4) @ Matrix.Translation((0, -(a + b) / 2, 0))
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o.type == "CURVE":
            r = max(p.radius for s in o.data.splines for p in s.points)
            o.data.bevel_resolution = o.get("redondo", 1 if r > 0.32 else 0)
            if r <= CABLE:
                o.hide_render = True
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    grupos, pivotes, rumbos = {}, {}, {}
    sobrantes = [o for o in K._COL.objects if o.type != "EMPTY"]
    for o in sobrantes:
        if o.type == "LIGHT" or o.hide_render:
            continue
        clave = destino(o, grupos)
        bm, mats = grupos.setdefault(clave, (bmesh.new(), []))
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        me.transform(a_metros @ o.matrix_world)
        indices = []
        for s in o.material_slots:
            m = "gema" if clave.startswith("gema_") else juego[s.material.name]
            if m not in mats:
                mats.append(m)
            indices.append(mats.index(m))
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
    if d.get("aliento"):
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


def mascara(nave, d, ruta, juego):
    """Render de la silueta desde la cámara del concepto; con juego=True la cámara se lleva a la escala del modelo."""
    import numpy as np
    sc = bpy.context.scene
    cam = nave.CAM.poner(bpy, sc)
    if juego:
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


def sacar(nave, nombre, faccion, d, armar, destino, juego, material, cascos, blend=None):
    """La versión de juego entera: maqueta ligera, armas, unión, horneado y GLB. nave: módulo de la maqueta; cascos: materiales que llevan horneado.
    Lee --sin-hornear, --silueta <carpeta> y --salida <carpeta> (para probar sin pisar los archivos del juego)."""
    args = sys.argv[sys.argv.index("--") + 1:]
    opcion = lambda o: args[args.index(o) + 1] if o in args else None
    silueta, salida = opcion("--silueta"), opcion("--salida")
    if silueta:
        nave.nave()
        maqueta = mascara(nave, d, os.path.join(silueta, nombre + "_maqueta.png"), False)
    P.LIGERO = True
    nave.nave()
    armar(nombre)
    aligerar(nombre, d, destino, juego, material)
    contar(nombre)
    if silueta:
        ligera = mascara(nave, d, os.path.join(silueta, nombre + "_ligera.png"), True)
        print(f"SILUETA {nombre}: coincide el {100 * (maqueta & ligera).sum() / (maqueta | ligera).sum():.1f} %", flush=True)
    K.MATERIALES_CASCO = tuple(cascos)
    K.exportar(os.path.join(salida or os.path.join(RAIZ, "arte", "blender"), blend or f"{faccion}_{nombre}.blend"),
               os.path.join(salida or os.path.join(RAIZ, "modelos", faccion), nombre + ".glb"),
               largo=d["largo"], horneado="--sin-hornear" not in args, resolucion=2048, dispositivo="CPU" if K.usar_gpu() == "CPU" else "GPU")
