"""EFECTOS DE ARMAS: atlas animados (flipbooks) de explosión e impacto.

Uso (desde la raíz del repositorio):
  blender -b -P herramientas/blender/efectos_armas.py -- [--muestras 32] [--celda 256] [--solo explosion|impacto] [--paso N]
o con el módulo bpy de Python:
  python herramientas/blender/efectos_armas.py [--muestras 32]
Escribe datos/efectos/explosion.png (8x8 fotogramas), datos/efectos/impacto.png
(8x4) y una hoja de revisión de cada uno en arte/renders/efectos/.

Cada atlas guarda canales de datos, no un color: Godot los tiñe con el color
del elemento (biblia: armas, gemas). Valores en raíz cuadrada (Godot los eleva
al cuadrado) para que el 8 bits no pierda los tonos oscuros.
  R  espuma iluminada por fuera (luz alta y ladeada): la forma y la textura.
  G  calor: la luz del núcleo que atraviesa la espuma, más el núcleo a la vista.
  B  metal fundido (solo impacto): gotas incandescentes, siempre naranja.
  A  opacidad.

La explosión sigue el pulso de una burbuja submarina real: destello, la
burbuja de gas crece con la piel de espuma (un volumen que dispersa la luz), colapsa, rebota rota en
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
from mathutils import Vector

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
PASO = int(argumento("--paso", "1"))  # prueba: uno de cada N fotogramas, a una hoja temporal


# ---------------------------------------------------------------- escena

def escena_nueva():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = MUESTRAS
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.volume_bounces = 4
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
    o["brillo"] = 0.0
    return o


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
    ancho, alto = img.size
    px = np.empty(ancho * alto * 4, np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    os.remove(ruta)
    return px.reshape(alto, ancho, 4)  # filas de abajo arriba


def luminancia(px):
    return px[..., 0] * 0.2126 + px[..., 1] * 0.7152 + px[..., 2] * 0.0722


def normalizar(celdas, canales, percentil=99.5):
    """Lleva cada canal a 0..1 con un percentil de todo el atlas: el destello
    satura (es lo que debe) y el resto conserva su gradación."""
    for c in canales:
        valores = np.concatenate([x[..., c][x[..., c] > 1e-4] for x in celdas] or [np.zeros(1)])
        tope = float(np.percentile(valores, 97.0 if c == 1 else percentil)) if valores.size else 1.0
        tope = max(tope, 1e-4)
        print(f"canal {'RGBA'[c]}: tope {tope:.3f}")
        for x in celdas:
            if c == 1:
                # Calor: curva suave. El destello llega a 1 sin quemarse en un
                # disco plano y el resplandor a través de la espuma no se pierde.
                v = np.maximum(x[..., c], 0.0) / tope
                x[..., c] = v / (v + 0.8)
            else:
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
    col = (r[..., None] * esp * 0.35 * a[..., None] + g[..., None] * (nuc * 1.6 + 0.4 * g[..., None]) + b[..., None] * metal * 2.0)
    col = col / (1.0 + col)  # tono suave para verlo en PNG
    salida = np.concatenate([np.power(np.clip(col, 0, 1), 1 / 2.2), np.ones_like(a)[..., None]], axis=-1)
    img = bpy.data.images.new(os.path.basename(ruta), atlas.shape[1], atlas.shape[0], alpha=True)
    img.pixels.foreach_set(salida.astype(np.float32).ravel())
    img.filepath_raw = ruta
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("Revisión:", ruta)


# ---------------------------------------------------------------- espuma y burbujas

def material_burbuja(nombre):
    """Burbuja de gas: pared brillante y centro casi transparente.
    La propiedad 'opacidad' del objeto la desvanece."""
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nodo(nt, "ShaderNodeOutputMaterial", 900, 0)
    pb = nodo(nt, "ShaderNodeBsdfPrincipled", 300, 200)
    pb.inputs["Base Color"].default_value = (0.9, 0.92, 0.95, 1.0)
    pb.inputs["Roughness"].default_value = 0.2
    tr = nodo(nt, "ShaderNodeBsdfTranslucent", 300, 0, Color=(1.0, 1.0, 1.0, 1.0))
    mix = nodo(nt, "ShaderNodeMixShader", 500, 150)
    mix.inputs[0].default_value = 0.5
    nt.links.new(pb.outputs[0], mix.inputs[1])
    nt.links.new(tr.outputs[0], mix.inputs[2])
    op = nt.nodes.new("ShaderNodeAttribute")
    op.attribute_type = "OBJECT"
    op.attribute_name = "opacidad"
    peso = nodo(nt, "ShaderNodeLayerWeight", -300, -200)
    peso.inputs["Blend"].default_value = 0.5
    borde = _mate(nt, "POWER", peso.outputs["Facing"], 2.0)
    borde = _mate(nt, "MULTIPLY_ADD", borde, 0.75, 0.12)
    alfa = _mate(nt, "MULTIPLY", borde, op.outputs["Fac"])
    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix2 = nodo(nt, "ShaderNodeMixShader", 700, 0)
    nt.links.new(alfa, mix2.inputs[0])
    nt.links.new(transp.outputs[0], mix2.inputs[1])
    nt.links.new(mix.outputs[0], mix2.inputs[2])
    nt.links.new(mix2.outputs[0], out.inputs["Surface"])
    return m


def _mate(nt, op, a, b=None, c=None, limitar=False):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    n.use_clamp = limitar
    for i, v in enumerate((a, b, c)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


class NubeEspuma:
    """Espuma o vapor como volumen: millones de burbujas finas que dispersan la
    luz. La forma es una bola deformada con ruido; la densidad se concentra en
    la piel (dentro hay gas) y se deshace por un umbral de ruido.
    pon(...) fija los valores del fotograma."""

    PARAMS = ("radio", "arrugas", "chorros", "fase", "densidad", "hueco", "umbral", "calor", "blando")

    def __init__(self, sc, nombre, semilla=0.0, escala=3.0):
        import bmesh
        me = bpy.data.meshes.new(nombre)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=2.8)
        bm.to_mesh(me)
        bm.free()
        m = bpy.data.materials.new(nombre)
        self.obj = objeto(sc, nombre, me, m)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        self.v = {}
        for k in self.PARAMS:
            self.v[k] = nt.nodes.new("ShaderNodeValue").outputs[0]
        v = self.v
        coord = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
        largo = nt.nodes.new("ShaderNodeVectorMath")
        largo.operation = "LENGTH"
        nt.links.new(coord, largo.inputs[0])
        dist = largo.outputs["Value"]
        norma = nt.nodes.new("ShaderNodeVectorMath")
        norma.operation = "NORMALIZE"
        nt.links.new(coord, norma.inputs[0])

        def ruido(vector, esc, detalle, w):
            n = nt.nodes.new("ShaderNodeTexNoise")
            n.noise_dimensions = "4D"
            n.inputs["Scale"].default_value = esc
            n.inputs["Detail"].default_value = detalle
            n.inputs["Roughness"].default_value = 0.62
            nt.links.new(vector, n.inputs["Vector"])
            nt.links.new(_mate(nt, "ADD", v["fase"], w), n.inputs["W"])
            return _mate(nt, "SUBTRACT", n.outputs["Fac"], 0.5)

        grande = ruido(coord, escala, 7.0, semilla)
        fino = ruido(coord, escala * 4.5, 4.0, semilla + 9.0)
        chorro = ruido(norma.outputs[0], 3.2, 2.0, semilla + 20.0)
        # Coliflor: bultos redondos, como la espuma que empuja desde dentro.
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.voronoi_dimensions = "4D"
        vor.feature = "SMOOTH_F1"
        vor.inputs["Scale"].default_value = escala * 1.7
        nt.links.new(coord, vor.inputs["Vector"])
        nt.links.new(_mate(nt, "ADD", v["fase"], semilla), vor.inputs["W"])
        bulto = _mate(nt, "SUBTRACT", 0.45, vor.outputs["Distance"])
        rug = _mate(nt, "MULTIPLY_ADD", grande, 1.6, _mate(nt, "MULTIPLY_ADD", bulto, 0.9, _mate(nt, "MULTIPLY", fino, 0.5)))
        forma = _mate(nt, "MULTIPLY_ADD", rug, v["arrugas"], 1.0)
        forma = _mate(nt, "MULTIPLY_ADD", chorro, v["chorros"], forma)
        borde = _mate(nt, "SUBTRACT", _mate(nt, "MULTIPLY", forma, v["radio"]), dist)
        piel = _mate(nt, "DIVIDE", borde, v["blando"], limitar=True)
        # Dentro de la burbuja, gas: poca espuma.
        dentro = _mate(nt, "DIVIDE", dist, _mate(nt, "MULTIPLY", v["radio"], 0.8), limitar=True)
        dentro = _mate(nt, "POWER", dentro, 3.0)
        dentro = _mate(nt, "SUBTRACT", 1.0, _mate(nt, "MULTIPLY", v["hueco"], _mate(nt, "SUBTRACT", 1.0, dentro)))
        # Erosión: con el umbral alto solo quedan jirones.
        textura = _mate(nt, "ADD", _mate(nt, "MULTIPLY_ADD", grande, 1.3, 0.5), fino)
        jiron = _mate(nt, "DIVIDE", _mate(nt, "SUBTRACT", textura, v["umbral"]), 0.22, limitar=True)
        dens = _mate(nt, "MULTIPLY", _mate(nt, "MULTIPLY", piel, dentro), _mate(nt, "MULTIPLY", jiron, v["densidad"]))
        # Gas incandescente del centro.
        q = _mate(nt, "DIVIDE", dist, _mate(nt, "MULTIPLY", v["radio"], 0.42))
        nucleo = _mate(nt, "EXPONENT", _mate(nt, "MULTIPLY", _mate(nt, "MULTIPLY", q, q), -1.0))
        nucleo = _mate(nt, "MULTIPLY", nucleo, _mate(nt, "MULTIPLY_ADD", grande, 2.0, 1.0))
        nucleo = _mate(nt, "MAXIMUM", nucleo, 0.0)
        pv = nt.nodes.new("ShaderNodeVolumePrincipled")
        pv.inputs["Color"].default_value = (0.97, 0.97, 0.98, 1.0)
        pv.inputs["Density Attribute"].default_value = ""
        pv.inputs["Temperature Attribute"].default_value = ""
        nt.links.new(dens, pv.inputs["Density"])
        nt.links.new(_mate(nt, "MULTIPLY", nucleo, v["calor"]), pv.inputs["Emission Strength"])
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(pv.outputs[0], out.inputs["Volume"])

    def pon(self, **valores):
        for k, x in valores.items():
            self.v[k].default_value = x


def luz_de_forma(sc):
    """Luz alta y ladeada: da volumen a la espuma en la pasada A."""
    d = bpy.data.lights.new("forma", "SUN")
    d.energy = 4.0
    d.angle = 0.6
    o = bpy.data.objects.new("forma", d)
    o.rotation_euler = (math.radians(48), math.radians(-28), 0.0)
    sc.collection.objects.link(o)
    return o


def pasada_luz(sc, nombre, luz, sol, nube, calor):
    """Pasadas A (espuma alumbrada por fuera) y B (solo la luz de dentro)."""
    fondo(sc, 0.12)
    sol.hide_render = False
    luz.hide_render = True
    nube.pon(calor=0.0)
    a = render_exr(sc, nombre + "_a")
    if calor < 0.0005:
        return a, np.zeros_like(a)
    fondo(sc, 0.0)
    sol.hide_render = True
    luz.hide_render = False
    nube.pon(calor=26.0 * calor)
    return a, render_exr(sc, nombre + "_b")


def celda_de(a, b, c=None):
    """Junta las pasadas. R sin premultiplicar (Godot la multiplica por A);
    el borde de la celda se funde a cero para que nunca se vea el cuadrado."""
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot((x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1)
    marco = np.clip((0.99 - r) / 0.14, 0.0, 1.0)
    marco = marco * marco * (3 - 2 * marco)
    s = np.zeros_like(a)
    alfa = np.clip(a[..., 3], 0.0, 1.0)
    s[..., 0] = np.where(alfa > 0.004, luminancia(a) / np.maximum(alfa, 0.004), 0.0)
    s[..., 1] = luminancia(b) * marco
    if c is not None:
        s[..., 2] = luminancia(c) * marco
    s[..., 3] = alfa * marco
    return s


def fotogramas(n):
    """Todos, o uno de cada PASO (prueba rápida)."""
    return range(0, n, PASO)


def terminar(celdas, columnas, filas, nombre, canales):
    normalizar(celdas, canales)
    if PASO > 1:
        columnas, filas = 4, math.ceil(len(celdas) / 4)
        atlas = guardar_atlas(celdas, columnas, filas, os.path.join(TMP, nombre + ".png"))
        guardar_revision(atlas, os.path.join(TMP, nombre + "_prueba.png"))
        return
    atlas = guardar_atlas(celdas, columnas, filas, os.path.join(RAIZ, "datos", "efectos", nombre + ".png"))
    guardar_revision(atlas, os.path.join(RAIZ, "arte", "renders", "efectos", nombre + "_revision.png"))


# ---------------------------------------------------------------- explosión

def explosion(columnas=8, filas=8):
    sc = escena_nueva()
    nube = NubeEspuma(sc, "espuma", semilla=1.0, escala=2.6)
    sol = luz_de_forma(sc)
    luz_d = bpy.data.lights.new("luz_dentro", "POINT")
    luz_d.shadow_soft_size = 0.15
    luz = bpy.data.objects.new("luz_dentro", luz_d)
    luz.visible_camera = False
    sc.collection.objects.link(luz)
    # Nube de burbujas tras el colapso: muchas finas, pocas grandes.
    gas = material_burbuja("burbuja")
    rnd = random.Random(7)
    malla_b = malla_esfera("burbuja", 3, 1.0)
    burbujas = []
    for i in range(700):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        burbujas.append({
            "o": objeto(sc, f"b{i}", malla_b, gas),
            "dir": d,
            "dist": rnd.uniform(0.02, 1.0) ** 0.6,
            "tam": 0.008 + 0.045 * rnd.random() ** 4,
            "sube": rnd.uniform(0.5, 1.3),
            "muere": rnd.uniform(0.6, 1.05),
        })

    n = columnas * filas
    celdas = []
    for f in fotogramas(n):
        t = f / (n - 1)
        # Radio de la burbuja de gas (pulso: crece, colapsa, rebota).
        if t < 0.04:
            radio = 0.18 + 0.30 * sale(t / 0.04)
        elif t < 0.36:
            radio = 0.48 + 0.34 * sale((t - 0.04) / 0.32)
        elif t < 0.48:
            radio = 0.82 - 0.46 * entra((t - 0.36) / 0.12)
        else:
            radio = 0.36 + 0.46 * sale((t - 0.48) / 0.4)
        rota = suave((t - 0.42) / 0.16)
        sube = 0.16 * suave((t - 0.3) / 0.7)
        # Calor: destello, se enfría; el colapso recomprime el gas y brilla otra vez.
        calor = (0.75 * math.exp(-t * 24.0) + 0.25 * math.exp(-t * 4.5)) * (1.0 - suave((t - 0.45) / 0.3)) + 0.35 * math.exp(-((t - 0.48) / 0.035) ** 2)
        nube.pon(
            radio=radio,
            arrugas=0.34 + 0.12 * suave(t / 0.35) + 0.4 * rota,
            chorros=0.5 + 0.2 * rota,
            fase=t * 1.4,
            densidad=19.0 * (1.0 - 0.75 * suave((t - 0.5) / 0.4)),
            hueco=0.9 * (1.0 - rota),
            umbral=-0.2 + 0.4 * suave(t / 0.35) + 0.75 * suave((t - 0.46) / 0.5),
            blando=0.07 + 0.12 * rota,
        )
        nube.obj.location = (0, 0, sube)
        nube.obj.hide_render = t > 0.97
        luz.location = (0, 0, sube)
        luz_d.energy = 260.0 * calor * (radio + 0.2)
        k = (t - 0.42) / 0.58
        for b in burbujas:
            o = b["o"]
            vis = 0.0 <= k <= b["muere"]
            o.hide_render = not vis
            if vis:
                p = b["dir"] * (0.28 + 0.8 * sale(k) * b["dist"])
                p.z += 0.28 * k * b["sube"]
                o.location = p
                o.scale = Vector((1, 1, 1)) * b["tam"] * (1.0 - 0.4 * k)
                o["opacidad"] = suave(k / 0.08) * (1.0 - suave((k - b["muere"] + 0.2) / 0.2))
        a, b_px = pasada_luz(sc, f"exp_{f}", luz, sol, nube, calor)
        celdas.append(celda_de(a, b_px))
        print(f"explosión {f + 1}/{n}", flush=True)
    terminar(celdas, columnas, filas, "explosion", (0, 1))


# ---------------------------------------------------------------- impacto

def impacto(columnas=8, filas=4):
    sc = escena_nueva()
    nube = NubeEspuma(sc, "vapor", semilla=5.0, escala=3.4)
    sol = luz_de_forma(sc)
    gas = material_burbuja("burbuja")
    metal_m = material_emision("metal", (1.0, 0.55, 0.2))
    luz_d = bpy.data.lights.new("luz", "POINT")
    luz_d.shadow_soft_size = 0.08
    luz = bpy.data.objects.new("luz", luz_d)
    luz.visible_camera = False
    sc.collection.objects.link(luz)
    rnd = random.Random(11)
    malla_b = malla_esfera("burbuja", 3, 1.0)
    burbujas = []
    for i in range(260):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1) * 0.5, rnd.gauss(0, 1))).normalized()
        burbujas.append({"o": objeto(sc, f"bur{i}", malla_b, gas), "dir": d, "v": rnd.uniform(0.15, 1.0),
                         "tam": 0.007 + 0.026 * rnd.random() ** 3, "muere": rnd.uniform(0.55, 1.0)})
    # Malla propia: el material va en la malla y el metal no es espuma.
    malla_g = malla_esfera("gota", 2, 1.0)
    gotas = []
    for i in range(54):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1) * 0.4, rnd.gauss(0, 1) + 0.3)).normalized()
        gotas.append({"o": objeto(sc, f"gota{i}", malla_g, metal_m), "dir": d, "v": rnd.uniform(0.45, 1.35),
                      "tam": rnd.uniform(0.007, 0.017), "enfria": rnd.uniform(0.35, 0.85)})

    n = columnas * filas
    celdas = []
    for f in fotogramas(n):
        t = f / (n - 1)
        calor = (0.75 * math.exp(-t * 28.0) + 0.25 * math.exp(-t * 7.0)) * (1.0 - suave((t - 0.2) / 0.35))
        nube.pon(
            radio=0.14 + 0.52 * sale(t / 0.55),
            arrugas=0.45 + 0.35 * suave(t / 0.5),
            chorros=1.5,
            fase=t * 1.2,
            densidad=20.0 * (1.0 - 0.85 * suave((t - 0.1) / 0.75)),
            hueco=0.35,
            umbral=0.05 + 0.85 * suave((t - 0.05) / 0.9),
            blando=0.1 + 0.12 * t,
        )
        nube.obj.location = luz.location = (0, 0, 0.18 * t * t)
        nube.obj.hide_render = t > 0.95
        luz_d.energy = 120.0 * calor
        for b in burbujas:
            o = b["o"]
            arr = (1 - math.exp(-t * 6.0)) / (1 - math.exp(-6.0))
            p = b["dir"] * (0.08 + 0.95 * b["v"] * arr)
            p.z += 0.2 * t * t
            o.location = p
            o.scale = Vector((1, 1, 1)) * b["tam"]
            o["opacidad"] = 1.0 - suave((t - b["muere"] + 0.25) / 0.25)
            o.hide_render = o["opacidad"] <= 0.01
        for g in gotas:
            o = g["o"]
            arr = (1 - math.exp(-t * 4.0)) / (1 - math.exp(-4.0))
            p = g["dir"] * (0.05 + 0.85 * g["v"] * arr)
            p.z -= 0.3 * t * t  # el metal pesa y cae
            o.location = p
            # Estiradas por la velocidad al salir; el agua las frena y se redondean.
            vel = g["dir"] * (g["v"] * math.exp(-t * 4.0)) + Vector((0, 0, -0.15 * t))
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = vel.to_track_quat("Z", "Y")
            tam = g["tam"] * (1.0 - 0.4 * t)
            o.scale = Vector((tam, tam, tam * (1.0 + 6.0 * vel.length)))
            vivo = max(0.0, 1.0 - t / g["enfria"])
            o["brillo"] = 30.0 * vivo * vivo
            o.hide_render = True
        a, b_px = pasada_luz(sc, f"imp_{f}", luz, sol, nube, calor)
        # C: solo el metal fundido.
        ocultos = [nube.obj] + [b["o"] for b in burbujas]
        for o in ocultos:
            o.hide_render = True
        luz.hide_render = sol.hide_render = True
        for g in gotas:
            g["o"].hide_render = t >= g["enfria"]
        c_px = render_exr(sc, f"imp_{f}_c")
        celdas.append(celda_de(a, b_px, c_px))
        print(f"impacto {f + 1}/{n}", flush=True)
    terminar(celdas, columnas, filas, "impacto", (0, 1, 2))


if __name__ == "__main__":
    os.makedirs(os.path.join(RAIZ, "datos", "efectos"), exist_ok=True)
    os.makedirs(os.path.join(RAIZ, "arte", "renders", "efectos"), exist_ok=True)
    if SOLO in ("", "explosion"):
        explosion()
    if SOLO in ("", "impacto"):
        impacto()
