"""Piezas para explosiones submarinas sobre sfx-skill (sfxkit). Un diseño las importa y las combina; ver ejemplos/.

Cada función devuelve capas ya colocadas en segundos. También es una herramienta:

    python explosiones.py base <script.py> <carpeta> [--variaciones 3] [--ajuste NOMBRE=VALOR ...]
    python explosiones.py callar <carpeta_render> <sonido> <desde> <hasta>
"""
import argparse
import importlib.util
import json
import random
import sys
import wave
from pathlib import Path

from sfxkit import bp, clip, decay, hp, lp, noise, rec, take, thump, tone

SR = 48000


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


def burbuja(t, crece=0.8, tono=54.0, gain=-6.0):
    """La burbuja de gas crece y se comprime: un empuje largo y un cierre blando. No vuelve a estallar (biblia, armas)."""
    empuje = [[0, 0], [0.35 * crece, 1, 'cos'], [crece, 0.25, 'cos'], [1.15 * crece, 0, 'cos']]
    cierre = [[0, 0], [0.09, 1, 'db'], [1.9 * crece, 0]]
    return [
        noise(t, 1.15 * crece, 'brown', env=empuje, filt=lp(5 * tono), gain=gain),
        noise(t + crece, 1.9 * crece, 'brown', env=cierre, filt=lp(4 * tono), gain=gain - 1),
        tone(t + crece, 1.9 * crece, [[0, 1.2 * tono, 'exp'], [1.9 * crece, 0.7 * tono]], env=cierre, gain=gain - 4),
    ]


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


def escribir(ruta, x):
    """WAV mono de 24 bits a 48 kHz."""
    enteros = [round(max(-1.0, min(1.0, v)) * 8388607) for v in x]
    with wave.open(str(ruta), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(3)
        w.setframerate(SR)
        w.writeframes(b''.join(v.to_bytes(3, 'little', signed=True) for v in enteros))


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
        escribir(carpeta / f'{Path(script).stem}_{i:02d}.wav', mod.synthesize(mod.variation_params(i)).tolist())


def callar(carpeta, sonido, desde, hasta):
    """Deja a cero exacto un tramo de todas las variantes: el filtro y el limitador de sfx-skill siempre dejan un resto."""
    archivos = sorted(carpeta.rglob(f'{sonido}*.wav'))
    if not archivos:
        raise SystemExit(f'no hay WAV de {sonido} en {carpeta}')
    for ruta in archivos:
        with wave.open(str(ruta)) as w:
            formato, datos = w.getparams(), bytearray(w.readframes(w.getnframes()))
        paso = formato.sampwidth * formato.nchannels
        a, b = round(desde * formato.framerate) * paso, round(hasta * formato.framerate) * paso
        datos[a:b] = bytes(b - a)
        # Bajada de 5 ms hasta el corte: el resto que se borra es un salto, y sin ella se oiría un clic.
        ancho, bajada = formato.sampwidth, round(0.005 * formato.framerate) * paso
        for i in range(max(0, a - bajada), a, ancho):
            valor = int.from_bytes(datos[i:i + ancho], 'little', signed=True) * (a - i) // bajada
            datos[i:i + ancho] = valor.to_bytes(ancho, 'little', signed=True)
        with wave.open(str(ruta), 'wb') as w:
            w.setparams(formato)
            w.writeframes(datos)
    print(f'{len(archivos)} archivos con silencio exacto de {desde} a {hasta} s')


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
    a = p.parse_args()
    if a.orden == 'base':
        base(a.script, a.carpeta, a.variaciones, {k: json.loads(v) for k, v in (t.split('=') for t in a.ajuste)})
    else:
        callar(a.carpeta, a.sonido, a.desde, a.hasta)


if __name__ == '__main__':
    main()
