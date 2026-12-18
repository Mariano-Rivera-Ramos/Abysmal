"""CRISOL: nave insignia (Arca) de la Forja de Batis, un dreadnought de 180 m.

Uso (desde la raíz del repositorio):
  blender -b -P herramientas/blender/forja_crisol.py -- [--render carpeta]
  python herramientas/blender/forja_crisol.py [--render carpeta]
Escribe arte/blender/forja_crisol.blend y modelos/forja/crisol.glb.
Base: referencias/forja-crisol-y-ascuas.jpg y facciones 4.13 y 4.16.
Dotación: Aliento de Batis (superarma fija en la punta de la proa),
1 torreta triple dorsal, 3 antiproximidad por lado, sin torpedos.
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


def seccion_datos(t):
    """t: 0 popa, 1 proa -> (semiancho, cubierta, quilla)."""
    if t < 0.1:
        w = ANCHO * (0.62 + 0.38 * math.sin(t / 0.1 * math.pi / 2))
    elif t < 0.6:
        w = ANCHO
    else:
        u = (t - 0.6) / 0.4
        w = ANCHO * (1 - u ** 1.7)
    w = max(w, 0.15)
    top = 5.5 + 0.8 * min(1.0, t / 0.7)
    if t > 0.88:
        top -= (t - 0.88) / 0.12 * 6.5
    bot = -9.5 if t < 0.72 else -9.5 + (t - 0.72) / 0.28 * 8.5
    if t < 0.08:
        bot = -6.5 - 3.0 * t / 0.08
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
    est.append(K.caja("cubierta_3", (9.0, 40.0, 2.0), (0, 14.0, 10.7), K.M.PLACA, casco, 0.25))
    est.append(K.caja("cubierta_popa", (12.0, 26.0, 1.6), (0, -64.0, 6.4), K.M.ACERO, casco, 0.25))
    # Barandillas y vigas laterales de cubierta.
    for s in (1, -1):
        est.append(K.caja(f"viga_cubierta_{s}", (0.4, 118.0, 0.4), (s * 9.7, -6.0, 7.7), K.M.BRONCE, casco))
        est.append(K.caja(f"viga_cubierta2_{s}", (0.35, 80.0, 0.35), (s * 7.2, -2.0, 9.8), K.M.BRONCE, casco))

    # ---- cinturón blindado con remaches, dos bandas ----
    for s in (1, -1):
        for b, z in enumerate((2.5, -2.2)):
            est.append(K.caja(f"cinturon_{b}_{s}", (0.6, 112.0, 3.0), (s * 13.25, -8.0, z), K.M.PLACA, casco, 0.15))
            pts = [(s * 13.58, -63.0 + j * 2.2, z + dz) for j in range(51) for dz in (1.15, -1.15)]
            est += K.remaches(pts, 0.14, (s, 0, 0), casco, f"remache_{b}_{s}")

    # ---- espolón y Aliento de Batis en la punta de la proa ----
    est.append(K.caja("espolon", (1.2, 22.0, 4.5), (0, 80.0, -0.8), K.M.BRONCE, casco, 0.3))
    y_al = 88.0
    est.append(K.cilindro("aliento_cuerpo", 2.6, 16.0, (0, y_al - 6.0, 1.6), K.M.ACERO, casco, rot=K.HACIA_PROA, seg=20, r2=2.1))
    for k in range(4):
        est.append(K.cilindro(f"aliento_aro_{k}", 2.9 - k * 0.15, 0.9, (0, y_al - 12.0 + k * 3.6, 1.6), K.M.BRONCE, casco, rot=K.HACIA_PROA, seg=20))
    est.append(K.cilindro("aliento_boca", 2.4, 1.2, (0, y_al + 2.4, 1.6), K.M.BRONCE, casco, rot=K.HACIA_PROA, seg=20, r2=2.9))
    est.append(K.cilindro("aliento_hollin", 1.9, 0.1, (0, y_al + 3.05, 1.6), K.M.HOLLIN, casco, rot=K.HACIA_PROA, seg=20))
    p, _ = K.jaula_gema("aliento_01", 1.5, (0, y_al - 6.0, 3.8), (0, 0.2, 1), casco)
    est += p
    K.vacio("anc_aliento_01", (0, y_al + 3.2, 1.6), casco, rot=(-math.pi / 2, 0, 0), tam=4)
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
    t_est, t_luces = K.torre_mando((0, 20.0, 11.7), 9.0, casco)
    est += t_est
    luces += t_luces
    # Chimeneas grandes detrás de la torre.
    for k, y in enumerate((-2.0, -12.0)):
        purga += 1
        p, b = K.chimenea(purga, (0, y, 9.7), 2.6, 11.0 - k * 2.0, casco)
        est += p
        brasas.append(b)
    # Bloques de cubierta y grúas.
    for k, (x, y, sx, sy, sz) in enumerate(((5.5, -30.0, 4.0, 10.0, 3.0), (-5.5, -30.0, 4.0, 10.0, 3.0),
                                             (0, -44.0, 8.0, 8.0, 4.0), (4.5, 2.0, 3.0, 6.0, 2.5), (-4.5, 2.0, 3.0, 6.0, 2.5))):
        est.append(K.caja(f"bloque_{k}", (sx, sy, sz), (x, y, 8.6 + sz / 2), K.M.ACERO, casco, 0.2))
        est.append(K.caja(f"bloque_{k}_techo", (sx * 0.8, sy * 0.8, 0.3), (x, y, 8.6 + sz + 0.15), K.M.BRONCE, casco))
    for k, y in enumerate((-50.0, -36.0)):
        est.append(K.cilindro(f"grua_{k}", 0.35, 9.0, (0, y, 14.0), K.M.BRONCE, casco, seg=8))
        est.append(K.caja(f"grua_{k}_brazo", (0.4, 12.0, 0.4), (0, y + 4.0, 18.0), K.M.BRONCE, casco, rot=(0.25, 0, 0)))

    # ---- torreta triple dorsal, delante de la torre ----
    K.torreta(1, (0, 42.0, 11.7), escala=7.0, canones=3, padre=casco)
    # Antiproximidad: 3 por lado, a lo largo de la cintura.
    n = 0
    for s in (1, -1):
        for y in (40.0, -5.0, -50.0):
            n += 1
            K.antiproximidad(n, (s * 13.9, y, 4.4), s, casco, escala=4.0)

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
    p, _ = K.jaula_gema("sensor_01", 0.8, (0, 28.5, 15.5), (0, 1, 0.3), casco)
    est += p
    K.vacio("anc_sensor_01", (0, 30.0, 16.0), casco, tam=2)
    K.vacio("anc_nucleo_01", (0, -10.0, -2.0), casco, tam=3)
    K.vacio("anc_escudo_01", (0, -4.0, 0.0), casco, tam=20)

    # ---- ojos de buey: tres filas por costado ----
    ojos = []
    for s in (1, -1):
        for fila, (z, y0, y1) in enumerate(((0.6, -66.0, 52.0), (-4.6, -60.0, 44.0), (7.3, -64.0, 52.0))):
            y = y0
            while y < y1:
                x = s * (13.45 if fila < 2 else 9.55)
                if not any(abs(y - g) < 3.0 for g in (-70.0, -58.0, -32.0, -14.0, 22.0, 40.0, -5.0, -50.0)):
                    ojos.append(((x, y, z), (s, 0, 0)))
                y += 2.6
    luces += K.ojos_de_buey(ojos, 0.32, casco)
    # Faroles rojos en la proa y el mástil.
    luces.append(K.cilindro("luz_farol_proa", 0.5, 0.5, (0, 71.0, 6.8), K.M.LUZ, casco, seg=8))

    K.unir("casco_detalle", est).parent = casco
    K.unir("luz_casco", luces).parent = casco
    K.unir("brasa_chimeneas", brasas).parent = casco
    K.unir("tobera_motores", toberas).parent = casco
    return casco


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    construir()
    K.exportar(os.path.join(RAIZ, "arte", "blender", "forja_crisol.blend"),
               os.path.join(RAIZ, "modelos", "forja", "crisol.glb"))
    if "--render" in args:
        K.renders(args[args.index("--render") + 1], "crisol", LARGO)
    print("Crisol listo.")


main()
