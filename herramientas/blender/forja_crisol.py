"""CRISOL: nave insignia (Arca) de la Forja de Batis, un dreadnought de 180 m.

Modelo ANTERIOR: el que se juega es crisol_horno.glb, de forja_juego.py.

Uso (desde la raíz del repositorio):
  blender -b -P herramientas/blender/forja_crisol.py -- [--render carpeta]
  python herramientas/blender/forja_crisol.py [--render carpeta]
Escribe arte/blender/forja_crisol.blend, modelos/forja/crisol.glb y
arte/blender/crisol_horneado.png (oclusión y bordes, también dentro del GLB).
Base: referencias/forja-crisol-y-ascuas.jpg y facciones 4.13 y 4.16.
Dotación: Aliento de Batis (la propia proa es el arma), 1 torreta triple
delante del puente y 1 doble pesada en la popa, 5 antiproximidad por lado (Mariano, 2026-12-18), sin torpedos.
Los conductos de purga del Aliento ocupan la mitad delantera del casco.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit_forja as K  # noqa: E402

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
LARGO = 180.0
ANCHO = 13.0  # semimanga
AP_Y = (66.0, 40.0, 12.0, -18.0, -48.0)  # antiproximidad, de proa a popa
# Proa ancha: el casco no se estrecha; acaba en una cara de proa casi tan
# grande como la sección maestra, y el Aliento de Batis es su boca.
# Con PROA_ANCHA = False vuelve la proa afilada.
PROA_ANCHA = True
# Boca del Aliento en la proa afilada (semiancho, borde alto, borde bajo).
BOCA_ANCHO = 3.6
BOCA_ALTO = 4.6
BOCA_BAJO = -1.6
BOCA_Z = (BOCA_ALTO + BOCA_BAJO) / 2 if not PROA_ANCHA else -1.2
BOCA_RADIO = 2.7 if not PROA_ANCHA else 5.0


def seccion_datos(t):
    """t: 0 popa, 1 proa -> (semiancho, cubierta, quilla)."""
    if PROA_ANCHA:
        return seccion_ancha(t)
    if t < 0.1:
        w = ANCHO * (0.62 + 0.38 * math.sin(t / 0.1 * math.pi / 2))
    elif t < 0.6:
        w = ANCHO
    else:
        u = (t - 0.6) / 0.4
        w = ANCHO * (1 - u ** 1.7)
    # La proa no acaba en punta: acaba en la boca del Aliento de Batis.
    w = max(w, BOCA_ANCHO)
    top = 5.5 + 0.8 * min(1.0, t / 0.7)
    if t > 0.88:
        top -= (t - 0.88) / 0.12 * (top - BOCA_ALTO)
    bot = -9.5 if t < 0.72 else -9.5 + (t - 0.72) / 0.28 * (9.5 - BOCA_BAJO)
    if t < 0.08:
        bot = -6.5 - 3.0 * t / 0.08
    return w, top, bot


def seccion_ancha(t):
    if t < 0.1:
        w = ANCHO * (0.62 + 0.38 * math.sin(t / 0.1 * math.pi / 2))
    else:
        w = ANCHO
    top = 5.5 + 0.8 * min(1.0, t / 0.7)
    bot = -9.5 if t > 0.08 else -6.5 - 3.0 * t / 0.08
    # Chaflán corto en la cara de proa, como un acorazado de frente plano.
    if t > 0.94:
        u = (t - 0.94) / 0.06
        w *= 1 - 0.18 * u ** 1.5
        top -= 1.5 * u ** 2
        bot += 2.5 * u ** 1.5
    return w, top, bot


def seccion(t):
    w, top, bot = seccion_datos(t)
    h = top - bot
    return [
        (0.0, top + 0.4),
        (w * 0.7, top),
        (w, top - 0.08 * h),
        (w * 1.03, top - 0.3 * h),   # cintura blindada superior
        (w * 1.0, top - 0.5 * h),
        (w * 0.9, top - 0.72 * h),   # pantoque
        (w * 0.5, bot + 0.06 * h),
        (0.0, bot),
    ]


def y_de(t):
    return -LARGO / 2 + t * LARGO


def construir():
    col = K.escena_nueva("Crisol")
    K.usar_coleccion(col)
    K.M.crear()
    casco = K.casco_loft("casco", LARGO, seccion, 72, K.M.ACERO, K.M.PLACA, alto_placa=0.18)
    casco.name = "Crisol"
    est, luces, brasas, toberas = [], [], [], []

    # ---- cubiertas superpuestas, cada vez más cortas ----
    est.append(K.caja("cubierta_1", (19.0, 120.0, 2.0), (0, -6.0, 6.6), K.M.PLACA, casco, 0.3))
    est.append(K.caja("cubierta_2", (14.0, 82.0, 2.2), (0, -2.0, 8.6), K.M.ACERO, casco, 0.3))
    est.append(K.caja("cubierta_3", (9.0, 46.0, 2.0), (0, 8.0, 10.7), K.M.PLACA, casco, 0.25))
    est.append(K.caja("cubierta_popa", (12.0, 26.0, 1.6), (0, -64.0, 6.4), K.M.ACERO, casco, 0.25))
    # Barandillas y vigas laterales de cubierta.
    for s in (1, -1):
        est.append(K.caja(f"viga_cubierta_{s}", (0.4, 118.0, 0.4), (s * 9.7, -6.0, 7.7), K.M.BRONCE, casco))
        est.append(K.caja(f"viga_cubierta2_{s}", (0.35, 80.0, 0.35), (s * 7.2, -2.0, 9.8), K.M.BRONCE, casco))

    # ---- cinturón blindado con remaches, dos bandas ----
    for s in (1, -1):
        for b, z in enumerate((2.5, -2.2)):
            est.append(K.caja(f"cinturon_{b}_{s}", (0.6, 94.0, 3.0), (s * 13.25, -17.0, z), K.M.PLACA, casco, 0.15))
            pts = [(s * 13.58, -63.0 + j * 2.2, z + dz) for j in range(43) for dz in (1.15, -1.15)]
            est += K.remaches(pts, 0.14, (s, 0, 0), casco, f"remache_{b}_{s}")

    # ---- Aliento de Batis: la propia proa es el arma ----
    y_boca = LARGO / 2
    # Marco de bronce enrasado con la cara de proa y la boca ennegrecida.
    est.append(K.cilindro("aliento_marco", BOCA_RADIO, 1.2, (0, y_boca - 0.4, BOCA_Z), K.M.BRONCE, casco, rot=K.HACIA_PROA, seg=24))
    est.append(K.cilindro("aliento_garganta", BOCA_RADIO * 0.78, 0.3, (0, y_boca + 0.25, BOCA_Z), K.M.HOLLIN, casco, rot=K.HACIA_PROA, seg=24))
    # Brasa al fondo de la boca: el Aliento siempre está algo caliente.
    brasas.append(K.cilindro("brasa_aliento", BOCA_RADIO * 0.4, 0.2, (0, y_boca + 0.45, BOCA_Z), K.M.BRASA, casco, rot=K.HACIA_PROA, seg=24))
    # Placas de refuerzo que envuelven la proa: el casco es el cañón.
    for k, y in enumerate(() if PROA_ANCHA else (y_boca - 4.0, y_boca - 9.0, y_boca - 14.0)):
        w, top, bot = seccion_datos((y + LARGO / 2) / LARGO)
        est.append(K.caja(f"aliento_zuncho_{k}", (2 * w * 1.04 + 0.4, 1.1, top - bot + 0.4), (0, y, (top + bot) / 2), K.M.BRONCE, casco, 0.15))
    if PROA_ANCHA:
        # Aros concéntricos de la boca y placas de blindaje a su alrededor.
        est.append(K.cilindro("aliento_aro_interior", BOCA_RADIO * 0.6, 0.5, (0, y_boca + 0.1, BOCA_Z), K.M.BRONCE, casco, rot=K.HACIA_PROA, seg=24))
        for s in (1, -1):
            est.append(K.caja(f"proa_placa_{s}", (3.2, 0.8, 9.0), (s * 8.6, y_boca - 0.3, BOCA_Z), K.M.PLACA, casco, 0.2))
    # Quilla reforzada bajo la boca, sin sobresalir.
    if not PROA_ANCHA:
        est.append(K.caja("espolon", (1.0, 16.0, 2.5), (0, y_boca - 9.0, BOCA_BAJO - 1.0), K.M.BRONCE, casco, 0.2))
    # Gema conductora del Aliento, sobre la proa.
    w, top, _ = seccion_datos((y_boca - 9.0 + LARGO / 2) / LARGO)
    p, _ = K.jaula_gema("aliento_01", 1.5, (0, y_boca - 9.0, top + 0.6), (0, 0.15, 1), casco)
    est += p
    K.vacio("anc_aliento_01", (0, y_boca + 0.4, BOCA_Z), casco, rot=(-math.pi / 2, 0, 0), tam=4)
    # Conductos de purga del Aliento: medio casco de tubos hacia las chimeneas.
    for s in (1, -1):
        for c in range(3):
            x = s * (4.0 + c * 1.6)
            est.append(K.cilindro(f"conducto_{s}_{c}", 0.55, 50.0, (x, 35.0, 7.0 + c * 0.25), K.M.COBRE, casco, rot=K.HACIA_PROA, seg=10))
            for j in range(6):
                est.append(K.cilindro(f"conducto_abraz_{s}_{c}_{j}", 0.68, 0.5, (x, 13.0 + j * 9.0, 7.0 + c * 0.25), K.M.BRONCE, casco, rot=K.HACIA_PROA, seg=10))
    purga = 0
    for s in (1, -1):
        for j, y in enumerate((22.0, 34.0, 46.0, 58.0)):
            purga += 1
            p, b = K.chimenea(purga, (s * 6.0, y, 7.4), 1.1, 4.0 - j * 0.5, casco)
            est += p
            brasas.append(b)

    # ---- superestructura: torre de mando alta con mástil ----
    t_est, t_luces = K.torre_mando((0, -2.0, 11.7), 9.0, casco)
    est += t_est
    luces += t_luces
    # Chimeneas grandes detrás de la torre.
    for k, y in enumerate((-22.0, -32.0)):
        purga += 1
        p, b = K.chimenea(purga, (0, y, 9.7), 2.6, 11.0 - k * 2.0, casco)
        est += p
        brasas.append(b)
    # Bloques de cubierta y grúas.
    for k, (x, y, sx, sy, sz) in enumerate(((5.5, -27.0, 3.0, 10.0, 3.0), (-5.5, -27.0, 3.0, 10.0, 3.0),
                                             (5.5, -14.0, 3.0, 6.0, 2.5), (-5.5, -14.0, 3.0, 6.0, 2.5))):
        est.append(K.caja(f"bloque_{k}", (sx, sy, sz), (x, y, 8.6 + sz / 2), K.M.ACERO, casco, 0.2))
        est.append(K.caja(f"bloque_{k}_techo", (sx * 0.8, sy * 0.8, 0.3), (x, y, 8.6 + sz + 0.15), K.M.BRONCE, casco))
    for k, y in enumerate((-40.0,)):
        est.append(K.cilindro(f"grua_{k}", 0.35, 9.0, (0, y, 14.0), K.M.BRONCE, casco, seg=8))
        est.append(K.caja(f"grua_{k}_brazo", (0.4, 12.0, 0.4), (0, y + 4.0, 18.0), K.M.BRONCE, casco, rot=(0.25, 0, 0)))

    # ---- torreta triple dorsal, delante de la torre ----
    K.torreta(1, (0, 20.0, 11.7), escala=7.0, canones=3, padre=casco)
    # Torreta doble pesada en la popa, mirando hacia atrás (Mariano, 2026-12-18),
    # sobre una barbeta, lejos del calor del Aliento.
    est.append(K.cilindro("barbeta_popa", 5.2, 2.2, (0, -54.0, 8.7), K.M.PLACA, casco, seg=24, r2=4.6))
    est.append(K.cilindro("barbeta_popa_aro", 4.75, 0.3, (0, -54.0, 9.85), K.M.BRONCE, casco, seg=24))
    K.torreta(2, (0, -54.0, 9.8), escala=7.0, canones=2, padre=casco, rot_z=math.pi)
    # Antiproximidad: 5 por lado, repartidas por todo el costado.
    n = 0
    for s in (1, -1):
        for y in AP_Y:
            n += 1
            w = seccion_datos((y + LARGO / 2) / LARGO)[0]
            K.antiproximidad(n, (s * (w * 1.03 + 0.9), y, 4.4), s, casco, escala=4.0)

    # ---- motores de popa: cuatro góndolas ----
    for k, (x, z) in enumerate(((5.0, 0.0), (-5.0, 0.0), (9.5, -4.0), (-9.5, -4.0))):
        e, tob = K.motor(k + 1, (x, -88.0, z), 2.6 if k < 2 else 2.0, 14.0, casco)
        est += e
        toberas.append(tob)
    K.vacio("anc_motor_01", (0, -98.0, -1.0), casco, rot=(math.pi / 2, 0, 0), tam=3)
    est.append(K.caja("timon", (0.6, 10.0, 12.0), (0, -84.0, -11.0), K.M.ACERO, casco, 0.2))
    for s in (1, -1):
        est.append(K.caja(f"aleta_{s}", (10.0, 9.0, 0.6), (s * 14.0, -76.0, -3.0), K.M.ACERO, casco, 0.2, rot=(0, -s * 0.1, 0)))
    # Estructuras colgantes bajo el casco (como en la imagen).
    for k, y in enumerate((-40.0, -15.0, 10.0, 35.0)):
        est.append(K.caja(f"ventral_{k}", (5.0, 12.0, 3.5), (0, y, -10.5), K.M.ACERO, casco, 0.25))
        for s in (1, -1):
            est.append(K.cilindro(f"ventral_{k}_puntal_{s}", 0.3, 4.0, (s * 2.0, y, -9.0), K.M.BRONCE, casco, rot=(0, s * 0.4, 0), seg=6))

    # ---- gemas conductoras ----
    # Motores (2 por lado, popa), sensor (proa), escudo: manto de vapor (3 por lado).
    for s in (1, -1):
        lado = "e" if s > 0 else "b"
        for j, y in enumerate((-70.0, -58.0)):
            p, _ = K.jaula_gema(f"motor_{lado}{j + 1}", 0.9, (s * 13.2, y, 0.2), (s, 0, 0.2), casco)
            est += p
        for j, y in enumerate((-32.0, -14.0, 22.0)):
            p, _ = K.jaula_gema(f"escudo_{lado}{j + 1}", 0.9, (s * 13.4, y, 0.2), (s, 0, 0.2), casco)
            est += p
    p, _ = K.jaula_gema("sensor_01", 0.8, (0, 4.75, 15.5), (0, 1, 0.3), casco)
    est += p
    K.vacio("anc_sensor_01", (0, 5.5, 16.0), casco, tam=2)
    K.vacio("anc_nucleo_01", (0, -10.0, -2.0), casco, tam=3)
    K.vacio("anc_escudo_01", (0, -4.0, 0.0), casco, tam=20)

    # ---- ojos de buey: tres filas por costado ----
    ojos = []
    for s in (1, -1):
        for fila, (z, y0, y1) in enumerate(((0.6, -66.0, 52.0), (-4.6, -60.0, 44.0), (7.3, -64.0, 52.0))):
            y = y0
            while y < y1:
                w = seccion_datos((y + LARGO / 2) / LARGO)[0]
                x = s * (w * 1.02 + 0.2 if fila < 2 else 9.55)
                if not any(abs(y - g) < 3.0 for g in (-70.0, -58.0, -32.0, -14.0, 22.0) + AP_Y):
                    ojos.append(((x, y, z), (s, 0, 0)))
                y += 2.6
    luces += K.ojos_de_buey(ojos, 0.32, casco)
    # Faroles rojos en la proa y el mástil.
    luces.append(K.cilindro("luz_farol_proa", 0.5, 0.5, (0, 71.0, 6.8), K.M.LUZ, casco, seg=8))

    # Zonas de impacto. La torre cubre también las chimeneas grandes de detrás.
    K.zonas_casco(LARGO, ANCHO * 1.04, -9.5, 7.6, 15.0, -42.0, 21.0, 18.0, (-14.5, 10.0, 43.0, 9.7, 32.0), casco,
                  lados=(74.0, -56.0))

    K.unir("casco_detalle", est).parent = casco
    K.unir("luz_casco", luces).parent = casco
    K.unir("brasa_chimeneas", brasas).parent = casco
    K.unir("tobera_motores", toberas).parent = casco
    return casco


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    construir()
    K.exportar(os.path.join(RAIZ, "arte", "blender", "forja_crisol.blend"),
               os.path.join(RAIZ, "modelos", "forja", "crisol.glb"), largo=LARGO, horneado=True)
    if "--render" in args:
        K.renders(args[args.index("--render") + 1], "crisol", LARGO,
                  vistas=("tres_cuartos", "perfil", "popa", "estrategica", "proa"),
                  extra={"torreta": ((22.0, 44.0, 22.0), 40, (0, 20.0, 14.0))})
    print("Crisol listo.")


main()
