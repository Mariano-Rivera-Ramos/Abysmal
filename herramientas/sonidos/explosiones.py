"""Piezas para explosiones submarinas sobre sfx-skill (sfxkit). Un diseño las importa y las combina; ver ejemplos/.

Cada función devuelve capas ya colocadas en segundos. También es una herramienta:

    python explosiones.py base <script.py> <carpeta> [--variaciones 3] [--ajuste NOMBRE=VALOR ...]
    python explosiones.py callar <carpeta_render> <sonido> <desde> <hasta>
    python explosiones.py tapar <carpeta_render> <sonido> [--subir dB]
    python explosiones.py escuchar <carpeta_render> <carpeta_nueva>
"""
import argparse
import importlib.util
import json
import random
import re
import shutil
import sys
from pathlib import Path

import numpy as np
from sfxkit import bp, clip, decay, hp, lp, noise, rec, take, thump, tone
from scipy.signal import butter, sosfilt
from sfxlib import wav

SR = 48000
# `chain` de un sonido tapado por el agua: por encima de 750 Hz solo quedan siseo y brillos de metal, y sin graves de 250 a 700 un
# móvil no lo oye.
CORTE_AGUA = 750
BAJO_AGUA = {'eq': {'low_cut_hz': 26, 'high_cut_hz': CORTE_AGUA}}


def succion(fin, tono=118.0, gain=-8.0):
    """El agua converge hacia un punto y se corta en seco en `fin`. Todo acaba en `tono`."""
    sube = [[0, 0], [0.55 * fin, 0.18, 'cos'], [fin - 0.004, 1, 'cos'], [fin, 0]]
    capas = [noise(0.0, fin, 'pink', env=sube, gain=gain,
                   filt={'type': 'bandpass', 'cutoff': [[0, 900, 'exp'], [fin, 2 * tono]], 'q': 1.6})]
    for lejos in (0.45, 1.9, 3.1):
        capas.append(tone(0.0, fin, [[0, lejos * tono, 'exp'], [fin, tono]], env=sube, gain=gain - 6))
    return capas


def frente(t, gain=-8.0, corte=2600.0):
    """El chasquido del frente de presión: muy corto y sin agudos de aire."""
    return [noise(t, 0.045, 'white', env=[[0, 1, 'db'], [0.045, 0]], filt=lp(corte), gain=gain)]


def golpe(t, alto=110.0, bajo=35.0, largo=0.9, gain=0.0):
    """El «UNFFF»: agua cediendo de golpe. El ruido de 80 a 200 Hz es lo que se oye en altavoces pequeños."""
    return [
        thump(t, alto, bajo, largo, gain=gain, glide=0.16),
        noise(t, 0.55 * largo, 'pink', env=decay(0.55 * largo, 0.006), filt=bp(1.25 * alto, 0.8), gain=gain - 1),
        noise(t, 0.35 * largo, 'brown', env=decay(0.35 * largo, 0.004), filt=lp(4.5 * alto), gain=gain - 5),
    ]


def burbuja(t, crece=0.8, tono=54.0, gain=-6.0, cierre=None):
    """La burbuja de gas crece y se comprime: un empuje largo y un cierre blando. No vuelve a estallar (biblia, armas).

    `cierre`: segundos, desde `t`, en que empieza a comprimirse, en que ya no está y en que se deja de oír. Los marca el efecto visual.
    """
    empieza, cerrada, calla = cierre or (0.75 * crece, 1.2 * crece, 3.55 * crece)
    dura = calla - empieza
    empuje = [[0, 0], [0.35 * crece, 1, 'cos'], [crece, 0.25, 'cos'], [1.15 * crece, 0, 'cos']]
    # Sube despacio: si entra de golpe suena a segundo impacto.
    apaga = [[0, 0], [cerrada - empieza, 1, 'db'], [dura, 0]]
    return [
        noise(t, 1.15 * crece, 'brown', env=empuje, filt=lp(5 * tono), gain=gain),
        noise(t + empieza, dura, 'brown', env=apaga, filt=lp(4 * tono), gain=gain - 4),
        tone(t + empieza, dura, [[0, 1.2 * tono, 'exp'], [dura, 0.7 * tono]], env=apaga, gain=gain - 8),
    ]


def rugido(t, abre=800.0, largo=2.4, gain=0.0):
    """El gas abriéndose y el agua cerrándolo: es lo que se oye de una explosión en un altavoz de móvil."""
    corte = [[0, 220, 'exp'], [0.07, abre, 'exp'], [0.35 * largo, 0.45 * abre, 'exp'], [largo, 160]]
    capas = []
    # Sin ruido blanco: al cerrarse el filtro suena a plato de batería.
    for color, nivel, cola in (('pink', 3, 0.8), ('brown', 0, 1.0)):
        dura = cola * largo
        capas.append(noise(t, dura, color, env=[[0, 0], [0.03, 1], [0.12 * dura, 0.85, 'db'], [dura, 0]], gain=gain + nivel,
                           filt=lp([p for p in corte if p[0] < dura] + [[dura, 160]])))
    return capas


def hervor(tomas, t, largo, gain=0.0, cents=-1700, corte=900.0, sube=0.25):
    """Agua hirviendo contra el calor. Bajada de tono: que sea una masa que hierve, no una cacerola."""
    return [rec(tomas[0]['library'], tomas, t, largo, cents=cents, gain=gain, filt=lp(corte),
                env=[[0, 0], [sube, 1, 'cos'], [0.45 * largo, 0.7, 'cos'], [largo, 0, 'cos']])]


def fracturas(tomas, desde, hasta, cantidad, semilla, cents=-900, gain=-6.0, corte=2600.0, largo=0.5):
    """Roturas reales repartidas: juntas tras el golpe y luego sueltas. Cada variante recibe tomas distintas.

    `tomas`: lista de take(). La grabación se corta corta y sin agudos: una pieza que se queda sonando parece un xilófono.
    """
    azar = random.Random(semilla)
    # Huecos que crecen, como una estructura que termina de asentarse.
    huecos = [azar.uniform(0.6, 1.4) * 1.22 ** i for i in range(cantidad)]
    capas, t = [], desde
    for i, hueco in enumerate(huecos):
        dura = largo * azar.uniform(0.6, 1.2)
        capas.append(rec(tomas[0]['library'], azar.sample(tomas, len(tomas)), t, dura, env=clip(dura, 0.004, 0.75 * dura),
                         cents=cents + azar.randint(-250, 250), gain=gain - 7 * i / cantidad + azar.uniform(-2.5, 1.5),
                         filt=lp(corte * azar.uniform(0.7, 1.1))))
        t += hueco * (hasta - desde) / sum(huecos)
    return capas


def tomas(paquete, archivo, cortes, gain=0.0):
    """Tomas de una grabación, una por instante de `cortes` (los da `sfx samples --events`)."""
    return [take(archivo, corte, gain=gain, library=paquete) for corte in cortes]


def base(script, carpeta, variaciones, ajustes):
    """Saca de un sintetizador nuestro (synthesize + variation_params) un WAV por variante, sin tocar el script."""
    spec = importlib.util.spec_from_file_location('sintetizador', script)
    mod = importlib.util.module_from_spec(spec)
    sys.modules['sintetizador'] = mod  # Las dataclasses buscan su módulo aquí.
    spec.loader.exec_module(mod)
    # A la frecuencia final desde el origen: remuestrear después mancha el silencio.
    mod.SR = SR
    for nombre, valor in ajustes.items():
        if not hasattr(mod, nombre):
            raise SystemExit(f'{script} no tiene {nombre}')
        setattr(mod, nombre, valor)
    carpeta.mkdir(parents=True, exist_ok=True)
    for i in range(1, variaciones + 1):
        wav.write(carpeta / f'{Path(script).stem}_{i:02d}.wav', mod.synthesize(mod.variation_params(i)), rate=SR, dither=False)


def variantes(carpeta, sonido):
    archivos = [r for r in sorted(carpeta.rglob('*.wav')) if re.fullmatch(rf'{re.escape(sonido)}(_\d+)?', r.stem)]
    if not archivos:
        raise SystemExit(f'no hay WAV de {sonido} en {carpeta}')
    return archivos


def tapar(carpeta, sonido, subir=0.0):
    """Apaga los agudos como BAJO_AGUA, en un render ya hecho y sin que suene más flojo.

    `subir` repone en dB, por encima de 250 Hz, el volumen que se va con los agudos. En los graves inflaría la cola del golpe.
    """
    listos = []
    for ruta in variantes(carpeta, sonido):
        x, formato = wav.read(ruta)
        x = sosfilt(butter(4, CORTE_AGUA, 'lowpass', fs=formato['rate'], output='sos'), x, axis=0)
        medios = sosfilt(butter(1, 250, 'highpass', fs=formato['rate'], output='sos'), x, axis=0)
        listos.append((ruta, x + (10 ** (subir / 20) - 1) * medios, formato))
    # La misma ganancia para todas las variantes: si no, dejarían de sonar igual de fuertes entre sí.
    ganancia = min(1.0, 10 ** (-1.2 / 20) / max(np.abs(x).max() for _, x, _ in listos))
    for ruta, x, formato in listos:
        wav.write(ruta, x * ganancia, rate=formato['rate'], bits=formato['bits'], dither=False)
    print(f'{len(listos)} archivos tapados, {20 * np.log10(ganancia):.1f} dB')


def callar(carpeta, sonido, desde, hasta):
    """Deja a cero exacto un tramo de todas las variantes: el filtro y el limitador de sfx-skill siempre dejan un resto."""
    archivos = variantes(carpeta, sonido)
    for ruta in archivos:
        x, formato = wav.read(ruta)
        a, b, bajada = (round(t * formato['rate']) for t in (desde, hasta, 0.005))
        # El resto que se borra es un salto: sin esta bajada hasta el corte se oiría un clic.
        inicio = max(0, a - bajada)
        x[inicio:a] *= np.linspace(1, 0, a - inicio, dtype=x.dtype)[:, None]
        x[a:b] = 0
        wav.write(ruta, x, rate=formato['rate'], bits=formato['bits'], dither=False)
    print(f'{len(archivos)} archivos con silencio exacto de {desde} a {hasta} s')


def escuchar(render, copia, silencio=1.0):
    """Copia un render con silencio delante y detrás de cada WAV: el móvil se come el principio. El original, para el juego, no se toca."""
    shutil.copytree(render, copia)
    for ruta in copia.rglob('*.wav'):
        x, formato = wav.read(ruta)
        hueco = round(silencio * formato['rate'])
        wav.write(ruta, np.pad(x, ((hueco, hueco), (0, 0))), rate=formato['rate'], bits=formato['bits'], dither=False)


def main():
    p = argparse.ArgumentParser(description='Herramientas para explosiones submarinas')
    orden = p.add_subparsers(dest='orden', required=True)
    b = orden.add_parser('base')
    b.add_argument('script')
    b.add_argument('carpeta', type=Path)
    b.add_argument('--variaciones', type=int, default=3)
    b.add_argument('--ajuste', action='append', default=[], metavar='NOMBRE=VALOR')
    c = orden.add_parser('callar')
    c.add_argument('carpeta', type=Path)
    c.add_argument('sonido')
    c.add_argument('desde', type=float)
    c.add_argument('hasta', type=float)
    t = orden.add_parser('tapar')
    t.add_argument('carpeta', type=Path)
    t.add_argument('sonido')
    t.add_argument('--subir', type=float, default=0.0)
    e = orden.add_parser('escuchar')
    e.add_argument('render', type=Path)
    e.add_argument('copia', type=Path)
    a = p.parse_args()
    if a.orden == 'base':
        base(a.script, a.carpeta, a.variaciones, {k: json.loads(v) for k, v in (t.split('=') for t in a.ajuste)})
    elif a.orden == 'tapar':
        tapar(a.carpeta, a.sonido, a.subir)
    elif a.orden == 'escuchar':
        escuchar(a.render, a.copia)
    else:
        callar(a.carpeta, a.sonido, a.desde, a.hasta)


if __name__ == '__main__':
    main()
