"""Mide en un WAV lo que Mariano ya ha corregido en las explosiones. Uso:

    python revisar_explosion.py sonido.wav [...] [--golpe 0.860] [--silencio 0.815 0.860]

--golpe: segundo en que revienta (si falta, el instante más fuerte). --silencio: tramo que debe ser cero exacto.
No dice si suena bien: eso lo decide quien escucha.
"""
import argparse
import sys

import numpy as np
from scipy.ndimage import median_filter

NOTA_MAX_DB = 40.0    # Las rechazadas por sonar a xilófono dan de 58 a 66; las aceptadas, por debajo de 31.
CUERPO_MIN = 0.12     # Parte de la energía del golpe entre 80 y 200 Hz; por debajo solo avisa: el torpedo aprobado baja de ahí.
AGUDO_MAX = 0.05      # Parte de la energía total por encima de 4 kHz: más ya suena a aire, no a agua.


def leer(ruta):
    import wave

    with wave.open(ruta) as w:
        ancho, canales, sr = w.getsampwidth(), w.getnchannels(), w.getframerate()
        crudo = np.frombuffer(w.readframes(w.getnframes()), np.uint8).reshape(-1, ancho)
    # Los bytes van en la parte alta de un entero de 32 bits: vale igual para 16, 24 y 32.
    entero = np.zeros((len(crudo), 4), np.uint8)
    entero[:, 4 - ancho:] = crudo
    x = entero.view("<i4").reshape(-1, canales) / 2.0 ** 31
    return x.mean(axis=1), sr


def energia(x, sr, bajo, alto):
    p = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / sr)
    return p[(f >= bajo) & (f < alto)].sum() / (p.sum() + 1e-20)


def nota_suelta(x, sr):
    """Cuánto sobresale la nota más marcada sobre lo que la rodea, y cuál es."""
    n = sr // 4
    peor = (-99.0, 0.0, 0.0)
    limite = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12) - 25
    for i in range(0, len(x) - n, n // 2):
        trozo = x[i:i + n]
        if 20 * np.log10(np.sqrt(np.mean(trozo ** 2)) + 1e-12) < limite:
            continue
        db = 20 * np.log10(np.abs(np.fft.rfft(trozo * np.hanning(n))) + 1e-9)
        f = np.fft.rfftfreq(n, 1 / sr)
        sobra = db - median_filter(db, 61)
        zona = (f > 350) & (f < 6000) & (db > db.max() - 40)
        if zona.any():
            k = np.argmax(np.where(zona, sobra, -99))
            peor = max(peor, (sobra[k], f[k], i / sr))
    return peor


def revisar(ruta, golpe, silencio):
    x, sr = leer(ruta)
    fallos = []
    if golpe is None:
        golpe = np.argmax(np.abs(x)) / sr
    g = round(golpe * sr)
    if silencio:
        a, b = (round(t * sr) for t in silencio)
        pico = np.abs(x[a:b]).max()
        if pico > 0:
            fallos.append(f"el silencio no es cero: llega a {20 * np.log10(pico):.0f} dB")
        if np.abs(x[b:b + round(0.003 * sr)]).max() < 0.02:
            fallos.append("el estallido no empieza justo al acabar el silencio")
    cuerpo = energia(x[g:g + round(0.25 * sr)], sr, 80, 200)
    agudo = energia(x, sr, 4000, sr / 2)
    nota, hz, t = nota_suelta(x[g + round(0.1 * sr):], sr)
    if agudo > AGUDO_MAX:
        fallos.append("demasiado agudo para sonar bajo el agua")
    if nota > NOTA_MAX_DB:
        fallos.append(f"se oye una nota suelta de {hz:.0f} Hz a los {golpe + 0.1 + t:.2f} s")
    print(f"{ruta}: golpe {golpe:.3f} s, cuerpo {cuerpo:.0%}, agudo {agudo:.1%}, nota {nota:.0f} dB ({hz:.0f} Hz), "
          f"pico {20 * np.log10(np.abs(x).max() + 1e-12):.1f} dB")
    if cuerpo < CUERPO_MIN:
        print("  OJO: poco cuerpo entre 80 y 200 Hz, en altavoces pequeños se puede perder")
    for fallo in fallos:
        print(f"  FALLO: {fallo}")
    return not fallos


if __name__ == "__main__":
    p = argparse.ArgumentParser(description="Mide una explosión submarina")
    p.add_argument("wav", nargs="+")
    p.add_argument("--golpe", type=float)
    p.add_argument("--silencio", type=float, nargs=2)
    a = p.parse_args()
    sys.exit(0 if all([revisar(r, a.golpe, a.silencio) for r in a.wav]) else 1)
