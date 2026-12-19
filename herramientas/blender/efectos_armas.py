"""EFECTOS DE ARMAS: atlas animados (flipbooks) de explosión e impacto.

Uso (desde la raíz del repositorio):
  blender -b -P herramientas/blender/efectos_armas.py -- [--muestras 32] [--celda 256] [--solo explosion|impacto]
o con el módulo bpy de Python:
  python herramientas/blender/efectos_armas.py [--muestras 32]
Escribe arte/efectos/explosion.png (8x8 fotogramas), arte/efectos/impacto.png
(8x4) y una hoja de revisión de cada uno en arte/renders/efectos/.

Cada atlas guarda canales de datos, no un color: Godot los tiñe con el color
del elemento (biblia: armas, gemas). Valores en raíz cuadrada (Godot los eleva
al cuadrado) para que el 8 bits no pierda los tonos oscuros.
  R  espuma iluminada por fuera (luz ambiente pareja): la forma y la textura.
  G  calor: la luz del núcleo que atraviesa la espuma, más el núcleo a la vista.
  B  metal fundido (solo impacto): gotas incandescentes, siempre naranja.
  A  opacidad.

La explosión sigue el pulso de una burbuja submarina real: destello, la
burbuja de gas crece con la piel de espuma arrugada, colapsa, rebota rota en
una nube de burbujas que sube y se deshace. El impacto de un láser en el casco:
destello, chorro de vapor que se abre y gotas de metal fundido que salen
disparadas y caen.
"""
import math
import os
import random
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector, noise

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TMP = tempfile.mkdtemp(prefix="abysmal_efectos_")


def argumento(nombre, defecto):
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if nombre in args:
        i = args.index(nombre)
        if i + 1 < len(args):
            return args[i + 1]
    return defecto


MUESTRAS = int(argumento("--muestras", "32"))
CELDA = int(argumento("--celda", "256"))
SOLO = argumento("--solo", "")


# ---------------------------------------------------------------- escena

def escena_nueva():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = MUESTRAS
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.transparent_max_bounces = 8
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = CELDA
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = 0.0
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    _usar_gpu(sc)
    w = bpy.data.worlds.new("mundo")
    sc.world = w
    try:
        w.use_nodes = True
    except AttributeError:
        pass
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 2.6
    cam = bpy.data.objects.new("cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    # Vista lateral: el efecto sube hacia arriba del fotograma.
    cam.location = (0.0, -10.0, 0.0)
    cam.rotation_euler = (math.radians(90), 0.0, 0.0)
    return sc


def _usar_gpu(sc):
    try:
        cp = bpy.context.preferences.addons["cycles"].preferences
        for tipo in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                cp.compute_device_type = tipo
                cp.get_devices()
            except Exception:
                continue
            gpus = [d for d in cp.devices if d.type == tipo]
            if gpus:
                for d in cp.devices:
                    d.use = d.type == tipo
                sc.cycles.device = "GPU"
                print("Cycles en GPU:", tipo, [d.name for d in gpus])
                return
    except Exception as e:  # noqa: BLE001
        print("Sin GPU:", e)
    sc.cycles.device = "CPU"
    print("Cycles en CPU")


def fondo(sc, fuerza, color=(1.0, 1.0, 1.0)):
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (*color, 1.0)
    bg.inputs[1].default_value = fuerza


def nodo(nt, tipo, x=0, y=0, **valores):
    n = nt.nodes.new(tipo)
    n.location = (x, y)
    for k, v in valores.items():
        n.inputs[k].default_value = v
    return n


def material_espuma(nombre):
    """Espuma de burbujas: blanca, áspera, deja pasar la luz de dentro.
    El valor 'opacidad' del objeto (propiedad personalizada) la desvanece y la
    agujerea; 'oscura' la apaga a negro (pasada de calor: solo cuenta la luz)."""
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nodo(nt, "ShaderNodeOutputMaterial", 900, 0)
    coord = nodo(nt, "ShaderNodeTexCoord", -900, 0)
    attr_op = nt.nodes.new("ShaderNodeAttribute")
    attr_op.attribute_type = "OBJECT"
    attr_op.attribute_name = "opacidad"
    attr_op.location = (-300, -400)
    attr_os = nt.nodes.new("ShaderNodeAttribute")
    attr_os.attribute_type = "OBJECT"
    attr_os.attribute_name = "oscura"
    attr_os.location = (-300, 300)
    # Celdas de espuma (burbujas pegadas) y grumos.
    vor = nodo(nt, "ShaderNodeTexVoronoi", -650, 100, Scale=38.0)
    nt.links.new(coord.outputs["Object"], vor.inputs["Vector"])
    ruido = nodo(nt, "ShaderNodeTexNoise", -650, -150, Scale=6.0, Detail=6.0, Roughness=0.6)
    nt.links.new(coord.outputs["Object"], ruido.inputs["Vector"])
    bump = nodo(nt, "ShaderNodeBump", -150, 100, Strength=0.6, Distance=0.02)
    mezcla_alt = nodo(nt, "ShaderNodeMath", -380, 100)
    mezcla_alt.operation = "MULTIPLY_ADD"
    mezcla_alt.inputs[1].default_value = 0.6
    nt.links.new(vor.outputs["Distance"], mezcla_alt.inputs[0])
    nt.links.new(ruido.outputs["Fac"], mezcla_alt.inputs[2])
    nt.links.new(mezcla_alt.outputs[0], bump.inputs["Height"])
    # Color: blanco grisáceo con puntos oscuros (como la referencia).
    rampa = nt.nodes.new("ShaderNodeValToRGB")
    rampa.location = (-380, 400)
    rampa.color_ramp.elements[0].position = 0.25
    rampa.color_ramp.elements[0].color = (0.35, 0.36, 0.38, 1)
    rampa.color_ramp.elements[1].position = 0.7
    rampa.color_ramp.elements[1].color = (0.92, 0.92, 0.94, 1)
    nt.links.new(ruido.outputs["Fac"], rampa.inputs["Fac"])
    negro = nodo(nt, "ShaderNodeMix", -100, 400)
    negro.data_type = "RGBA"
    nt.links.new(attr_os.outputs["Fac"], negro.inputs[0])
    nt.links.new(rampa.outputs["Color"], negro.inputs[6])
    negro.inputs[7].default_value = (0.0, 0.0, 0.0, 1.0)
    pb = nodo(nt, "ShaderNodeBsdfPrincipled", 150, 300)
    pb.inputs["Roughness"].default_value = 0.55
    nt.links.new(negro.outputs[2], pb.inputs["Base Color"])
    nt.links.new(bump.outputs["Normal"], pb.inputs["Normal"])
    # La luz del núcleo atraviesa la espuma: más donde es fina.
    tr = nodo(nt, "ShaderNodeBsdfTranslucent", 150, 50, Color=(1.0, 0.97, 0.92, 1.0))
    nt.links.new(bump.outputs["Normal"], tr.inputs["Normal"])
    mix = nodo(nt, "ShaderNodeMixShader", 450, 200)
    mix.inputs[0].default_value = 0.45
    nt.links.new(pb.outputs[0], mix.inputs[1])
    nt.links.new(tr.outputs[0], mix.inputs[2])
    # Opacidad: se agujerea por las celdas al deshacerse.
    umbral = nodo(nt, "ShaderNodeMath", 150, -300)
    umbral.operation = "GREATER_THAN"
    resta = nodo(nt, "ShaderNodeMath", -50, -300)
    resta.operation = "SUBTRACT"
    resta.inputs[0].default_value = 1.0
    nt.links.new(attr_op.outputs["Fac"], resta.inputs[1])
    nt.links.new(ruido.outputs["Fac"], umbral.inputs[0])
    nt.links.new(resta.outputs[0], umbral.inputs[1])
    alfa = nodo(nt, "ShaderNodeMath", 350, -300)
    alfa.operation = "MULTIPLY"
    nt.links.new(umbral.outputs[0], alfa.inputs[0])
    nt.links.new(attr_op.outputs["Fac"], alfa.inputs[1])
    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    transp.location = (450, -100)
    mix2 = nodo(nt, "ShaderNodeMixShader", 700, 0)
    nt.links.new(alfa.outputs[0], mix2.inputs[0])
    nt.links.new(transp.outputs[0], mix2.inputs[1])
    nt.links.new(mix.outputs[0], mix2.inputs[2])
    nt.links.new(mix2.outputs[0], out.inputs["Surface"])
    return m


def material_emision(nombre, color):
    """Emisión con fuerza por objeto (propiedad 'brillo')."""
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nodo(nt, "ShaderNodeOutputMaterial", 400, 0)
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_type = "OBJECT"
    attr.attribute_name = "brillo"
    attr.location = (-300, -100)
    em = nodo(nt, "ShaderNodeEmission", 100, 0, Color=(*color, 1.0))
    nt.links.new(attr.outputs["Fac"], em.inputs["Strength"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def malla_esfera(nombre, sub, r=1.0):
    import bmesh
    me = bpy.data.meshes.new(nombre)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    return me


def objeto(sc, nombre, malla, material):
    o = bpy.data.objects.new(nombre, malla)
    if material and not o.data.materials:
        o.data.materials.append(material)
    sc.collection.objects.link(o)
    o["opacidad"] = 1.0
    o["oscura"] = 0.0
    o["brillo"] = 0.0
    return o


class PielDeformable:
    """Esfera cuya superficie se arruga con ruido fractal (recalculado por fotograma)."""

    def __init__(self, sc, nombre, material, sub=5, semilla=0.0):
        self.obj = objeto(sc, nombre, malla_esfera(nombre, sub), material)
        me = self.obj.data
        self.base = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", self.base)
        self.base = self.base.reshape(-1, 3)
        self.semilla = Vector((semilla * 13.1, semilla * 7.7, semilla * 3.3))

    def forma(self, radio, arrugas, escala_ruido, fase, aplastado=0.0):
        me = self.obj.data
        nuevos = np.empty_like(self.base)
        for i, v in enumerate(self.base):
            p = Vector(v) * escala_ruido + self.semilla + Vector((0.0, 0.0, -fase))
            n = noise.fractal(p, 0.6, 2.1, 5) * 0.5
            n += noise.noise(p * 3.7) * 0.25
            r = radio * (1.0 + arrugas * n)
            nuevos[i] = (v[0] * r, v[1] * r, v[2] * r * (1.0 - aplastado))
        me.vertices.foreach_set("co", nuevos.ravel())
        me.update()


def suave(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def sale(x):
    x = min(max(x, 0.0), 1.0)
    return 1 - (1 - x) ** 3


def entra(x):
    x = min(max(x, 0.0), 1.0)
    return x ** 2.2


# ---------------------------------------------------------------- render por pasadas

def render_exr(sc, nombre):
    ruta = os.path.join(TMP, nombre + ".exr")
    sc.render.filepath = ruta
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(ruta)
    px = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    os.remove(ruta)
    return px.reshape(img.size[1], img.size[0], 4)  # filas de abajo arriba


def luminancia(px):
    return px[..., 0] * 0.2126 + px[..., 1] * 0.7152 + px[..., 2] * 0.0722


def normalizar(celdas, canales, percentil=99.5):
    """Lleva cada canal a 0..1 con un percentil de todo el atlas: el destello
    satura (es lo que debe) y el resto conserva su gradación."""
    for c in canales:
        valores = np.concatenate([x[..., c][x[..., c] > 1e-4] for x in celdas] or [np.zeros(1)])
        tope = float(np.percentile(valores, percentil)) if valores.size else 1.0
        tope = max(tope, 1e-4)
        print(f"canal {'RGBA'[c]}: tope {tope:.3f}")
        for x in celdas:
            x[..., c] = np.clip(x[..., c] / tope, 0.0, 1.0)


def guardar_atlas(celdas, columnas, filas, ruta):
    """celdas: lista de arrays (h, w, 4) lineales 0..1, filas de abajo arriba
    (como Blender). El atlas sale con el fotograma 0 arriba a la izquierda."""
    h, w = celdas[0].shape[:2]
    atlas = np.zeros((filas * h, columnas * w, 4), np.float32)
    for i, c in enumerate(celdas):
        col, fila = i % columnas, i // columnas
        y0 = (filas - 1 - fila) * h  # Blender cuenta las filas desde abajo
        atlas[y0:y0 + h, col * w:(col + 1) * w] = c
    codificado = np.sqrt(np.clip(atlas, 0.0, 1.0))
    codificado[..., 3] = np.clip(atlas[..., 3], 0.0, 1.0)
    img = bpy.data.images.new(os.path.basename(ruta), columnas * w, filas * h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(codificado.ravel())
    img.filepath_raw = ruta
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("Atlas:", ruta)
    return atlas


def guardar_revision(atlas, ruta, color_nucleo=(1.0, 0.35, 0.12)):
    """Hoja de revisión: el atlas tal como lo pintaría Godot sobre negro."""
    r, g, b, a = (atlas[..., i] for i in range(4))
    esp = np.array([0.55, 0.58, 0.6])
    nuc = np.array(color_nucleo)
    metal = np.array([1.0, 0.55, 0.2])
    col = (r[..., None] * esp * 0.35 + g[..., None] * (nuc * 1.6 + 0.4 * g[..., None]) + b[..., None] * metal * 2.0)
    col = col * a[..., None]
    col = col / (1.0 + col)  # tono suave para verlo en PNG
    salida = np.concatenate([np.power(np.clip(col, 0, 1), 1 / 2.2), np.ones_like(a)[..., None]], axis=-1)
    img = bpy.data.images.new(os.path.basename(ruta), atlas.shape[1], atlas.shape[0], alpha=True)
    img.pixels.foreach_set(salida.astype(np.float32).ravel())
    img.filepath_raw = ruta
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("Revisión:", ruta)


# ---------------------------------------------------------------- explosión

def explosion(columnas=8, filas=8):
    sc = escena_nueva()
    esp = material_espuma("espuma")
    nucleo_m = material_emision("nucleo", (1.0, 0.95, 0.85))
    piel = PielDeformable(sc, "piel", esp, sub=5, semilla=1.0)
    nucleo = objeto(sc, "nucleo", malla_esfera("nucleo", 3, 1.0), nucleo_m)
    luz_d = bpy.data.lights.new("luz_dentro", "POINT")
    luz_d.shadow_soft_size = 0.25
    luz = bpy.data.objects.new("luz_dentro", luz_d)
    sc.collection.objects.link(luz)
    # Nube de burbujas tras el colapso.
    rnd = random.Random(7)
    malla_b = malla_esfera("burbuja", 2, 1.0)
    nube = []
    for i in range(260):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        o = objeto(sc, f"b{i}", malla_b, esp)
        nube.append({
            "o": o,
            "dir": d,
            "dist": rnd.uniform(0.25, 1.0) ** 0.6,
            "tam": rnd.uniform(0.02, 0.09) * (1.6 if rnd.random() < 0.12 else 1.0),
            "sube": rnd.uniform(0.6, 1.4),
            "muere": rnd.uniform(0.75, 1.05),
        })
    # Grumos de espuma que sobreviven al rebote.
    grumos = [PielDeformable(sc, f"grumo{i}", esp, sub=3, semilla=2.0 + i) for i in range(9)]
    dirs_g = [Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 1))).normalized() for _ in grumos]

    n = columnas * filas
    celdas = []
    for f in range(n):
        t = f / (n - 1)
        # Radio de la burbuja de gas (pulso: crece, colapsa, rebota).
        if t < 0.04:
            radio = 0.18 + 0.32 * sale(t / 0.04)
        elif t < 0.38:
            radio = 0.5 + 0.42 * sale((t - 0.04) / 0.34)
        elif t < 0.5:
            radio = 0.92 - 0.55 * entra((t - 0.38) / 0.12)
        else:
            radio = 0.37 + 0.33 * sale((t - 0.5) / 0.14)
        arrugas = 0.05 + 0.12 * suave(t / 0.4) + 0.35 * suave((t - 0.4) / 0.2)
        op_piel = 1.0 - suave((t - 0.5) / 0.14)
        piel.forma(radio, arrugas, 2.2, t * 2.0, aplastado=0.06 * suave(t / 0.4))
        piel.obj.location = (0, 0, 0.12 * suave((t - 0.3) / 0.5))
        piel.obj["opacidad"] = op_piel
        piel.obj.hide_render = op_piel <= 0.01
        # Calor: destello, se enfría; el colapso recomprime el gas y brilla otra vez.
        calor = math.exp(-t * 9.0) + 0.25 * math.exp(-((t - 0.5) / 0.035) ** 2)
        nucleo.scale = Vector((1, 1, 1)) * max(radio * (0.75 if t < 0.05 else 0.35), 0.01)
        nucleo["brillo"] = 40.0 * calor
        nucleo.hide_render = calor < 0.02
        luz_d.energy = 900.0 * calor * (radio + 0.2)
        luz.location = piel.obj.location
        # Nube y grumos.
        k = (t - 0.46) / 0.54
        for b in nube:
            o = b["o"]
            vis = 0.0 <= k <= b["muere"]
            o.hide_render = not vis
            if vis:
                r = (0.3 + 0.95 * sale(k) * b["dist"])
                p = b["dir"] * r
                p.z += 0.45 * k * b["sube"]
                o.location = p
                o.scale = Vector((1, 1, 1)) * b["tam"] * (1.0 - 0.6 * k)
                o["opacidad"] = 1.0 - suave((k - b["muere"] + 0.15) / 0.15)
        for g, d in zip(grumos, dirs_g):
            vis = 0.0 <= k <= 0.85
            g.obj.hide_render = not vis
            if vis:
                g.forma(0.2 * (1.0 - 0.5 * k), 0.6, 4.0, k * 2.0 + d.x)
                g.obj.location = d * (0.35 + 0.45 * sale(k)) + Vector((0, 0, 0.35 * k))
                g.obj["opacidad"] = (1.0 - suave((k - 0.4) / 0.45)) * 0.95
        # Pasada A: espuma con luz ambiente pareja (forma y alfa).
        fondo(sc, 0.9)
        luz.hide_render = True
        nucleo_oculto = nucleo.hide_render
        nucleo.hide_render = True
        for o in sc.objects:
            if o.type == "MESH":
                o["oscura"] = 0.0
        a = render_exr(sc, f"exp_{f}_a")
        # Pasada B: solo la luz de dentro (calor).
        fondo(sc, 0.0)
        luz.hide_render = False
        nucleo.hide_render = nucleo_oculto
        for o in sc.objects:
            if o.type == "MESH" and o is not nucleo:
                o["oscura"] = 1.0
        b_px = render_exr(sc, f"exp_{f}_b")
        celda = np.zeros_like(a)
        celda[..., 0] = luminancia(a)
        celda[..., 1] = luminancia(b_px)
        celda[..., 3] = a[..., 3]
        celdas.append(celda)
        print(f"explosión {f + 1}/{n}")
    normalizar(celdas, (0, 1))
    atlas = guardar_atlas(celdas, columnas, filas, os.path.join(RAIZ, "arte", "efectos", "explosion.png"))
    guardar_revision(atlas, os.path.join(RAIZ, "arte", "renders", "efectos", "explosion_revision.png"))


# ---------------------------------------------------------------- impacto

def impacto(columnas=8, filas=4):
    sc = escena_nueva()
    esp = material_espuma("vapor")
    nucleo_m = material_emision("chispazo", (1.0, 0.95, 0.85))
    metal_m = material_emision("metal", (1.0, 0.55, 0.2))
    nucleo = objeto(sc, "chispazo", malla_esfera("chispazo", 3, 1.0), nucleo_m)
    luz_d = bpy.data.lights.new("luz", "POINT")
    luz_d.shadow_soft_size = 0.1
    luz = bpy.data.objects.new("luz", luz_d)
    sc.collection.objects.link(luz)
    rnd = random.Random(11)
    vapor = []
    for i in range(34):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1) * 0.5, rnd.gauss(0, 1))).normalized()
        g = PielDeformable(sc, f"vapor{i}", esp, sub=3, semilla=5.0 + i)
        vapor.append({"g": g, "dir": d, "v": rnd.uniform(0.5, 1.0), "tam": rnd.uniform(0.07, 0.16),
                      "sube": rnd.uniform(0.2, 0.5)})
    burb = malla_esfera("gotita", 2, 1.0)
    burbujas = []
    for i in range(90):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1) * 0.5, rnd.gauss(0, 1))).normalized()
        o = objeto(sc, f"bur{i}", burb, esp)
        burbujas.append({"o": o, "dir": d, "v": rnd.uniform(0.4, 1.2), "tam": rnd.uniform(0.012, 0.035)})
    gotas = []
    for i in range(40):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1) * 0.4, rnd.gauss(0, 1) + 0.3)).normalized()
        o = objeto(sc, f"gota{i}", burb, metal_m)
        gotas.append({"o": o, "dir": d, "v": rnd.uniform(0.9, 1.9), "tam": rnd.uniform(0.008, 0.02),
                      "enfria": rnd.uniform(0.35, 0.8)})

    n = columnas * filas
    celdas = []
    for f in range(n):
        t = f / (n - 1)
        calor = math.exp(-t * 14.0)
        nucleo.scale = Vector((1, 1, 1)) * (0.06 + 0.12 * sale(t / 0.08)) * (1.0 - 0.6 * t)
        nucleo["brillo"] = 60.0 * calor
        nucleo.hide_render = calor < 0.02
        luz_d.energy = 500.0 * calor
        for v in vapor:
            g = v["g"]
            arr = (1 - math.exp(-t * 7.0)) / (1 - math.exp(-7.0))
            p = v["dir"] * (0.08 + 0.55 * v["v"] * arr)
            p.z += v["sube"] * t * t
            g.forma(v["tam"] * (0.5 + 1.6 * sale(t / 0.6)), 0.45, 5.0, t * 3.0)
            g.obj.location = p
            g.obj["opacidad"] = 1.0 - suave((t - 0.45) / 0.5)
            g.obj.hide_render = g.obj["opacidad"] <= 0.01
        for b in burbujas:
            o = b["o"]
            arr = (1 - math.exp(-t * 6.0)) / (1 - math.exp(-6.0))
            p = b["dir"] * (0.1 + 0.9 * b["v"] * arr)
            p.z += 0.5 * t * t
            o.location = p
            o.scale = Vector((1, 1, 1)) * b["tam"]
            o["opacidad"] = 1.0 - suave((t - 0.6) / 0.4)
            o.hide_render = o["opacidad"] <= 0.01
        for g in gotas:
            o = g["o"]
            arr = (1 - math.exp(-t * 4.0)) / (1 - math.exp(-4.0))
            p = g["dir"] * (0.05 + 0.75 * g["v"] * arr)
            p.z -= 0.6 * t * t  # el metal pesa y cae
            o.location = p
            o.scale = Vector((1, 1, 1)) * g["tam"] * (1.0 - 0.4 * t)
            vivo = max(0.0, 1.0 - t / g["enfria"])
            o["brillo"] = 30.0 * vivo * vivo
            o.hide_render = vivo <= 0.0
        humo = [v["g"].obj for v in vapor] + [b["o"] for b in burbujas]
        metal = [g["o"] for g in gotas]
        visibles_metal = {o.name: o.hide_render for o in metal}
        # A: vapor con luz pareja (sin metal ni chispazo).
        fondo(sc, 0.9)
        luz.hide_render = True
        nuc_vis = nucleo.hide_render
        nucleo.hide_render = True
        for o in metal:
            o.hide_render = True
        for o in humo:
            o["oscura"] = 0.0
        a = render_exr(sc, f"imp_{f}_a")
        # B: luz del chispazo a través del vapor.
        fondo(sc, 0.0)
        luz.hide_render = False
        nucleo.hide_render = nuc_vis
        for o in humo:
            o["oscura"] = 1.0
        b_px = render_exr(sc, f"imp_{f}_b")
        # C: solo el metal fundido.
        luz.hide_render = True
        nucleo.hide_render = True
        humo_vis = {o.name: o.hide_render for o in humo}
        for o in humo:
            o.hide_render = True
        for o in metal:
            o.hide_render = visibles_metal[o.name]
        c_px = render_exr(sc, f"imp_{f}_c")
        for o in humo:
            o.hide_render = humo_vis[o.name]
        celda = np.zeros_like(a)
        celda[..., 0] = luminancia(a)
        celda[..., 1] = luminancia(b_px)
        celda[..., 2] = luminancia(c_px)
        celda[..., 3] = np.maximum(a[..., 3], c_px[..., 3])
        celdas.append(celda)
        print(f"impacto {f + 1}/{n}")
    normalizar(celdas, (0, 1, 2))
    atlas = guardar_atlas(celdas, columnas, filas, os.path.join(RAIZ, "arte", "efectos", "impacto.png"))
    guardar_revision(atlas, os.path.join(RAIZ, "arte", "renders", "efectos", "impacto_revision.png"))


if __name__ == "__main__":
    os.makedirs(os.path.join(RAIZ, "arte", "efectos"), exist_ok=True)
    os.makedirs(os.path.join(RAIZ, "arte", "renders", "efectos"), exist_ok=True)
    if SOLO in ("", "explosion"):
        explosion()
    if SOLO in ("", "impacto"):
        impacto()
