"""MARTILLO: nave de línea de la Forja de Batis (60 m), el grueso de la flota.

Modelo ANTERIOR: el que se juega es martillo_ariete.glb, de forja_juego.py.

Uso (desde la raíz del repositorio):
  blender -b -P herramientas/blender/forja_martillo.py -- [--render carpeta]
  python herramientas/blender/forja_martillo.py [--render carpeta]
Escribe arte/blender/forja_martillo.blend, modelos/forja/martillo.glb y
arte/blender/martillo_horneado.png (oclusión y bordes, también dentro del GLB).
Dotación (biblia, forja-de-batis.md): 2 torretas dobles de ráfagas (una delante
del puente y otra en la popa), 2 tubos de torpedos a la vista en la proa,
6 antiproximidad (3 por lado). Más ancho y robusto que la Ascua, con la proa
reforzada por un tajamar de bronce: de ahí el nombre.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit_forja as K  # noqa: E402

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
LARGO = 60.0
ANCHO = 6.6  # semimanga: casco ancho para su tamaño
AP_Y = (18.0, 4.5, -16.0)  # antiproximidad, de proa a popa (entre las gemas)


def seccion_datos(t):
    """t: 0 popa, 1 proa -> (semiancho, cubierta, quilla)."""
    if t < 0.14:
        w = ANCHO * (0.64 + 0.36 * math.sin(t / 0.14 * math.pi / 2))
    elif t < 0.66:
        w = ANCHO
    else:
        u = (t - 0.66) / 0.34
        w = ANCHO * (1 - 0.72 * u ** 1.4)  # proa roma: no acaba en punta
    top = 2.0 + 0.3 * min(1.0, t / 0.7)
    if t > 0.9:
        top -= (t - 0.9) / 0.1 * 1.2
    bot = -3.6 if t < 0.74 else -3.6 + (t - 0.74) / 0.26 * 2.2
    if t < 0.1:
        bot = -2.6 - 1.0 * t / 0.1
    return w, top, bot


def seccion(t):
    w, top, bot = seccion_datos(t)
    h = top - bot
    return [
        (0.0, top + 0.15),
        (w * 0.74, top),
        (w, top - 0.1 * h),
        (w * 1.04, top - 0.36 * h),
        (w * 0.94, top - 0.66 * h),
        (w * 0.5, bot + 0.05 * h),
        (0.0, bot),
    ]


def x_casco(y, extra=0.0):
    return seccion_datos((y + LARGO / 2) / LARGO)[0] * 1.04 + extra


def construir():
    col = K.escena_nueva("Martillo")
    K.usar_coleccion(col)
    K.M.crear()
    casco = K.casco_loft("casco", LARGO, seccion, 44, K.M.ACERO, K.M.PLACA, alto_placa=0.08)
    casco.name = "Martillo"
    est, luces, brasas, toberas = [], [], [], []

    # Cubiertas superpuestas.
    est.append(K.caja("cubierta_1", (9.4, 38.0, 0.8), (0, -3.0, 2.5), K.M.PLACA, casco, 0.12))
    est.append(K.caja("cubierta_2", (6.0, 20.0, 0.8), (0, -6.0, 3.3), K.M.ACERO, casco, 0.12))
    est.append(K.caja("cubierta_proa", (5.0, 10.0, 0.5), (0, 16.5, 2.45), K.M.ACERO, casco, 0.1))

    # Proa reforzada: tajamar de bronce, la cabeza del martillo.
    y_proa = LARGO / 2
    w_p, top_p, bot_p = seccion_datos(1.0)
    est.append(K.caja("tajamar", (w_p * 2 + 0.6, 1.6, top_p - bot_p + 0.6), (0, y_proa - 0.3, (top_p + bot_p) / 2), K.M.BRONCE, casco, 0.25))
    est.append(K.caja("espolon", (0.6, 6.0, 1.2), (0, y_proa - 1.0, bot_p + 0.2), K.M.BRONCE, casco, 0.12))

    # Cinturón blindado con remaches.
    for s in (1, -1):
        est.append(K.caja(f"cinturon_{s}", (0.3, 36.0, 1.5), (s * (ANCHO * 1.04 + 0.1), -4.0, 0.3), K.M.PLACA, casco, 0.08))
        pts = [(s * (ANCHO * 1.04 + 0.27), -21.5 + j * 1.25, z) for j in range(29) for z in (0.9, -0.3)]
        est += K.remaches(pts, 0.07, (s, 0, 0), casco, f"remache_{s}")
    est.append(K.caja("quilla", (0.5, 34.0, 0.8), (0, -4.0, -3.7), K.M.ACERO, casco, 0.1))

    # Torre de mando en la mitad trasera y chimeneas.
    t_est, t_luces = K.torre_mando((0, -7.0, 3.7), 3.2, casco)
    est += t_est
    luces += t_luces
    for k, y in enumerate((-13.5, -16.5)):
        p, b = K.chimenea(k + 1, (0, y, 3.7), 0.75, 3.2 - k * 0.4, casco)
        est += p
        brasas.append(b)

    # Torretas dobles en la línea central, sobre barbetas: una delante del
    # puente y otra en la popa mirando hacia atrás, como en el Crisol.
    for k, (y, giro) in enumerate(((6.0, 0.0), (-20.0, math.pi))):
        est.append(K.cilindro(f"barbeta_{k + 1}", 1.9, 1.1, (0, y, 3.4), K.M.PLACA, casco, seg=20, r2=1.7))
        est.append(K.cilindro(f"barbeta_{k + 1}_aro", 1.72, 0.15, (0, y, 3.98), K.M.BRONCE, casco, seg=20))
        K.torreta(k + 1, (0, y, 3.95), escala=2.6, canones=2, padre=casco, rot_z=giro)

    # Tubos de torpedos a los lados del tajamar.
    # Tubos de torpedos a la vista, uno a cada lado de la proa.
    for k, s in enumerate((1, -1)):
        est += K.tubo_torpedo(k + 1, (s * 4.5, 22.5, -0.4), casco, r=0.5, largo=6.5)

    # Antiproximidad: 3 por lado, repartidas por todo el costado.
    n = 0
    for s in (1, -1):
        for y in AP_Y:
            n += 1
            K.antiproximidad(n, (s * x_casco(y, 0.5), y, 1.3), s, casco, escala=2.0)

    # Motores de popa.
    for k, (x, z) in enumerate(((2.2, -0.6), (-2.2, -0.6), (0.0, -2.4))):
        e, tob = K.motor(k + 1, (x, -30.5, z), 1.3 if k < 2 else 1.0, 5.0, casco)
        est += e
        toberas.append(tob)
    K.vacio("anc_motor_01", (0, -34.0, -1.0), casco, rot=(math.pi / 2, 0, 0), tam=2)
    est.append(K.caja("timon", (0.25, 3.5, 4.0), (0, -28.0, -4.0), K.M.ACERO, casco, 0.08))
    for s in (1, -1):
        est.append(K.caja(f"aleta_{s}", (3.6, 3.0, 0.25), (s * 6.4, -24.0, -1.0), K.M.ACERO, casco, 0.08, rot=(0, -s * 0.1, 0)))

    # Gemas conductoras: fila por costado (motor y escudo), sensor en la torre.
    gemas_y = []
    for s in (1, -1):
        lado = "e" if s > 0 else "b"
        for j, (mod, y) in enumerate((("motor", -22.0), ("escudo", -10.0), ("escudo", 0.0), ("escudo", 9.0))):
            nombre = f"{mod}_{lado}{j + 1}" if mod == "escudo" else f"motor_{lado}"
            p, _ = K.jaula_gema(nombre, 0.42, (s * x_casco(y, 0.05), y, 0.9), (s, 0, 0.2), casco)
            est += p
            gemas_y.append(y)
    p, _ = K.jaula_gema("sensor_01", 0.35, (0, -5.65, 6.6), (0, 1, 0.3), casco)
    est += p
    K.vacio("anc_sensor_01", (0, -5.4, 6.9), casco)
    K.vacio("anc_nucleo_01", (0, -4.0, -1.0), casco, tam=1.5)
    K.vacio("anc_escudo_01", (0, -2.0, 0.0), casco, tam=8)

    # Ojos de buey: dos filas por costado.
    ojos = []
    for s in (1, -1):
        for z, y0, y1 in ((-0.6, -24.0, 20.0), (1.7, -22.0, 18.0)):
            y = y0
            while y < y1:
                if not any(abs(y - g) < 1.4 for g in gemas_y + list(AP_Y)):
                    ojos.append(((s * x_casco(y, 0.06 if z < 0 else -0.12), y, z), (s, 0, 0)))
                y += 1.6
    luces += K.ojos_de_buey(ojos, 0.16, casco)

    # Zonas de impacto.
    K.zonas_casco(LARGO, ANCHO * 1.04, -3.7, 3.1, 5.0, -14.5, 7.5, 7.5, (-7.0, 3.6, 5.0, 3.7, 11.5), casco,
                  lados=(22.0, -26.0))

    K.unir("casco_detalle", est).parent = casco
    K.unir("luz_casco", luces).parent = casco
    K.unir("brasa_chimeneas", brasas).parent = casco
    K.unir("tobera_motores", toberas).parent = casco
    return casco


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    construir()
    K.exportar(os.path.join(RAIZ, "arte", "blender", "forja_martillo.blend"),
               os.path.join(RAIZ, "modelos", "forja", "martillo.glb"), largo=LARGO, horneado=True)
    if "--render" in args:
        K.renders(args[args.index("--render") + 1], "martillo", LARGO,
                  vistas=("tres_cuartos", "perfil", "popa", "estrategica", "proa"),
                  extra={"torreta": ((12.0, 16.0, 9.0), 40, (0, 6.0, 4.5)), "tubos": ((14.0, 34.0, 3.0), 40, (0, 21.0, -0.4))})
    print("Martillo listo.")


main()
