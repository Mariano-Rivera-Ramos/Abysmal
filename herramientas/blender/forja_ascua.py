"""ASCUA: casco ligero de exploración de la Forja de Batis (15 m).

Modelo ANTERIOR: el que se juega es ascua_tubos.glb, de forja_juego.py.

Uso (desde la raíz del repositorio):
  blender -b -P herramientas/blender/forja_ascua.py -- [--render carpeta]
o con el módulo bpy de Python:
  python herramientas/blender/forja_ascua.py [--render carpeta]
Escribe arte/blender/forja_ascua.blend, modelos/forja/ascua.glb y
arte/blender/ascua_horneado.png (oclusión y bordes, también dentro del GLB).
Dotación (facciones 4.13): 1 torreta mediana de ráfagas, 2 tubos de
torpedos, 4 antiproximidad (2 por lado). Pocas gemas visibles.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit_forja as K  # noqa: E402
from mathutils import Vector  # noqa: E402

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
LARGO = 15.0
AP_Y = (2.6, -3.9)  # antiproximidad, de proa a popa


def seccion_datos(t):
    """t: 0 popa, 1 proa -> (semiancho, cubierta, quilla)."""
    if t < 0.18:
        w = 1.05 + 0.65 * math.sin(t / 0.18 * math.pi / 2)
    elif t < 0.55:
        w = 1.7
    else:
        u = (t - 0.55) / 0.45
        w = 1.7 * (1 - u ** 1.5)
    w = max(w, 0.015)
    # Línea de cubierta: baja hacia el espolón de la proa.
    top = 0.45 + 0.08 * min(1.0, t / 0.6)
    if t > 0.82:
        top -= (t - 0.82) / 0.18 * 0.55
    bot = -0.8 if t < 0.7 else -0.8 + (t - 0.7) / 0.3 * 0.62
    if t < 0.1:
        bot = -0.55 - 0.25 * t / 0.1
    return w, top, bot


def seccion(t):
    w, top, bot = seccion_datos(t)
    h = top - bot
    return [
        (0.0, top + 0.04),            # lomo (cubierta algo abombada)
        (w * 0.72, top),              # borde de cubierta
        (w, top - 0.1 * h),           # regala
        (w * 1.03, top - 0.38 * h),   # cintura blindada
        (w * 0.92, top - 0.68 * h),   # pantoque
        (w * 0.45, bot + 0.05 * h),
        (0.0, bot),                   # quilla
    ]


def construir():
    col = K.escena_nueva("Ascua")
    K.usar_coleccion(col)
    K.M.crear()
    casco = K.casco_loft("casco", LARGO, seccion, 36, K.M.ACERO, K.M.PLACA, alto_placa=0.025)
    casco.name = "Ascua"  # raíz de la nave
    estat = []

    # Cubiertas superpuestas (más bajas y achatadas que en el Crisol).
    estat.append(K.caja("cubierta_1", (2.1, 7.4, 0.22), (0, -0.9, 0.58), K.M.PLACA, casco, 0.04))
    estat.append(K.caja("cubierta_2", (1.4, 4.2, 0.2), (0, -1.9, 0.78), K.M.ACERO, casco, 0.04))
    estat.append(K.caja("cubierta_proa", (1.2, 2.4, 0.14), (0, 3.4, 0.6), K.M.ACERO, casco, 0.03))
    # Espolón de bronce en la proa.
    estat.append(K.caja("espolon", (0.12, 1.6, 0.35), (0, 6.95, -0.08), K.M.BRONCE, casco, 0.03))
    # Cinturón blindado con remaches.
    for s in (1, -1):
        estat.append(K.caja(f"cinturon_{s}", (0.09, 8.4, 0.38), (s * 1.73, -0.8, 0.12), K.M.PLACA, casco, 0.025))
        pts = [(s * 1.79, -4.8 + j * 0.42, z) for j in range(20) for z in (0.27, -0.03)]
        estat += K.remaches(pts, 0.03, (s, 0, 0), casco, f"remache_{s}")
    # Quilla y timones.
    estat.append(K.caja("quilla", (0.14, 8.0, 0.25), (0, -1.2, -0.85), K.M.ACERO, casco, 0.03))
    estat.append(K.caja("timon", (0.07, 0.9, 1.0), (0, -7.0, -0.75), K.M.ACERO, casco, 0.02))
    for s in (1, -1):
        estat.append(K.caja(f"aleta_{s}", (1.0, 0.75, 0.06), (s * 1.35, -6.0, -0.3), K.M.ACERO, casco, 0.02, rot=(0, -s * 0.12, 0)))

    # Escotillas y respiraderos en cubierta.
    for k, (x, y) in enumerate(((0.55, 2.4), (-0.55, 2.4), (0.5, -0.6), (-0.5, -0.6))):
        estat.append(K.cilindro(f"escotilla_{k}", 0.18, 0.06, (x, y, 0.72), K.M.BRONCE, casco, seg=10))
    for k, y in enumerate((-3.6, -1.4, 0.2)):
        for s in (1, -1):
            estat.append(K.caja(f"respiradero_{k}_{s}", (0.28, 0.4, 0.14), (s * 0.85, y, 0.75), K.M.ACERO, casco, 0.02))
            estat.append(K.caja(f"rejilla_{k}_{s}", (0.2, 0.3, 0.02), (s * 0.85, y, 0.83), K.M.HOLLIN, casco))

    # Torre de mando en la mitad trasera, pequeña.
    t_est, luces = K.torre_mando((0, -2.6, 0.88), 0.85, casco)
    estat += t_est

    # Chimeneas de purga detrás de la torre.
    brasas = []
    for k, y in enumerate((-4.3, -5.0)):
        p, b = K.chimenea(k + 1, (0, y, 0.68), 0.19, 0.95, casco)
        estat += p
        brasas.append(b)

    # Torreta mediana en el lomo, delante de la torre.
    K.torreta(1, (0, 1.0, 0.89), escala=1.0, canones=1, padre=casco)

    # Tubos de torpedos en la proa, a ambos lados del espolón.
    # Tubos de torpedos a la vista, uno a cada lado de la proa.
    for k, s in enumerate((1, -1)):
        estat += K.tubo_torpedo(k + 1, (s * 1.18, 4.6, -0.12), casco, r=0.17, largo=2.4)

    # Antiproximidad, una por lado, sobre la cintura.
    # Antiproximidad: 2 por lado, repartidas por todo el costado (Mariano, 2026-12-18).
    n = 0
    for s in (1, -1):
        for y in AP_Y:
            n += 1
            w = seccion_datos((y + LARGO / 2) / LARGO)[0]
            K.antiproximidad(n, (s * w * 1.06, y, 0.42), s, casco)

    # Motores de popa.
    toberas = []
    for k, x in enumerate((0.6, -0.6)):
        e, tob = K.motor(k + 1, (x, -7.2, -0.12), 0.36, 1.3, casco)
        estat += e
        toberas.append(tob)
    K.vacio("anc_motor_01", (0, -7.9, -0.12), casco, rot=(math.pi / 2, 0, 0))

    # Gemas conductoras: motor (babor, popa) y sensor (estribor, proa).
    p, _ = K.jaula_gema("motor_01", 0.2, (-1.72, -5.0, 0.36), (-1, 0, 0.25), casco)
    estat += p
    # El sensor va en la torre (zona de torre en la biblia).
    p, _ = K.jaula_gema("sensor_01", 0.16, (0, -2.25, 1.6), (0, 1, 0.3), casco)
    estat += p

    # Anclajes internos.
    K.vacio("anc_sensor_01", (0, -2.4, 2.3), casco)
    K.vacio("anc_nucleo_01", (0, -1.0, -0.25), casco)
    K.vacio("anc_escudo_01", (0, -0.3, 0.0), casco, tam=2.0)

    # Ojos de buey a lo largo del costado.
    ojos = []
    for s in (1, -1):
        for j in range(10):
            y = -5.2 + j * 0.85
            if any(abs(y - g) < 0.4 for g in AP_Y):
                continue
            ojos.append(((s * 1.8, y, -0.28), (s, 0, 0)))
    luces += K.ojos_de_buey(ojos, 0.06, casco)

    # Zonas de impacto.
    K.zonas_casco(LARGO, 1.8, -0.9, 0.8, 0.5, -4.0, 2.0, 2.0, (-2.6, 1.3, 2.0, 0.9, 3.6), casco,
                  lados=(3.4, -6.0))

    # Unir lo estático para que Godot reciba pocas piezas.
    K.unir("casco_detalle", estat).parent = casco
    K.unir("luz_casco", luces).parent = casco
    K.unir("brasa_chimeneas", brasas).parent = casco
    K.unir("tobera_motores", toberas).parent = casco
    return casco


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    construir()
    K.exportar(os.path.join(RAIZ, "arte", "blender", "forja_ascua.blend"),
               os.path.join(RAIZ, "modelos", "forja", "ascua.glb"), largo=LARGO, horneado=True)
    if "--render" in args:
        K.renders(args[args.index("--render") + 1], "ascua", LARGO,
                  extra={"torreta": ((3.0, 4.5, 2.6), 40, (0, 1.4, 1.1)), "tubos": ((3.6, 9.5, 1.0), 40, (0, 4.0, -0.1))})
    print("Ascua lista.")


main()
