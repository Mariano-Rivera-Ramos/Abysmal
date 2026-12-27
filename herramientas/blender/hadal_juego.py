"""Versión para el juego de las naves de Hadal: la misma nave de hadal_tenebrario.py, hadal_sepulcro.py y hadal_vigilia.py, aligerada.

Uso: blender --background --factory-startup --python hadal_juego.py -- <tenebrario|sepulcro|vigilia> [--sin-hornear] [--silueta <carpeta>] [--salida <carpeta>]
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
from mathutils import Vector

import kit_forja as K
import hadal_piezas as P
import nave_juego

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


def material(nombre):
    if nombre == "gema":
        return K._material("gema_provisional", (0.03, 0.02, 0.2), 0.0, 0.1, P.INDIGO, 3.0)
    if nombre == "hadal_ventana":
        return K._material(nombre, (0.05, 0.05, 0.1), 0.0, 0.5, (0.32, 0.28, 1.0), 2.0)
    return K._material(nombre, COLORES[nombre], 0.5, 0.55)


def destino(o, grupos):
    """Malla de juego a la que va una pieza de la maqueta."""
    m = o.material_slots[0].material.name
    if "gira" in o:
        return "mov_" + o["gira"]
    if o.name.startswith("farol"):
        return f"gema_farol_{sum(k.startswith('gema_farol') for k in grupos) + 1:02d}"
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


if __name__ == "__main__":
    NAVE = sys.argv[sys.argv.index("--") + 1]
    nave_juego.sacar(importlib.import_module("hadal_" + NAVE), NAVE, "hadal", NAVES[NAVE], armar, destino, MATERIALES, material, COLORES)
