"""Texturas en escala de grises para los efectos de Effekseer de Abysmal.

Blancas sobre negro (o con alfa): el color lo pone Godot con la propiedad
`color` del EffekseerEmitter3D, igual que el resto de efectos se tiñen con el
color del elemento. Uso:

    python3 herramientas/effekseer/texturas.py datos/effekseer/texturas
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(1804)


def rejilla(n=N):
    v = (np.arange(n) + 0.5) / n * 2.0 - 1.0
    x, y = np.meshgrid(v, v)
    return x, y, np.sqrt(x * x + y * y), np.arctan2(y, x)


def ruido(n, octavas=5, base=4):
    """Ruido de valor suave por octavas, en [0, 1]."""
    total = np.zeros((n, n))
    amp, peso = 1.0, 0.0
    for o in range(octavas):
        celdas = base * 2 ** o
        g = rng.random((celdas + 1, celdas + 1))
        g[-1, :] = g[0, :]
        g[:, -1] = g[:, 0]
        t = np.linspace(0, celdas, n, endpoint=False)
        i = t.astype(int)
        f = t - i
        f = f * f * (3 - 2 * f)
        a = g[i][:, i]
        b = g[i][:, i + 1]
        c = g[i + 1][:, i]
        d = g[i + 1][:, i + 1]
        fx, fy = np.meshgrid(f, f)
        total += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        peso += amp
        amp *= 0.5
    return total / peso


def guardar(ruta, lum, alfa=None):
    lum = np.clip(lum, 0, 1)
    rgb = (lum * 255).astype(np.uint8)
    if alfa is None:
        alfa = lum
    a = (np.clip(alfa, 0, 1) * 255).astype(np.uint8)
    img = np.dstack([rgb, rgb, rgb, a])
    Image.fromarray(img, "RGBA").save(ruta)


def main(salida):
    out = Path(salida)
    out.mkdir(parents=True, exist_ok=True)
    x, y, r, ang = rejilla()

    # Brillo: halo suave con núcleo caliente (fogonazos, núcleo de la explosión).
    brillo = np.exp(-r * r * 4.0) * 0.7 + np.exp(-r * r * 25.0) * 0.6
    brillo *= np.clip(1.0 - r, 0, 1) ** 0.5
    guardar(out / "brillo.png", brillo)

    # Destello: estrella de rayos irregulares (el chispazo del primer instante).
    rayos = np.zeros_like(r)
    for k, (n_rayos, fase, fino) in enumerate([(4, 0.0, 60.0), (4, np.pi / 4, 140.0), (7, 0.3, 220.0)]):
        rayos += (np.abs(np.cos(ang * n_rayos / 2 + fase)) ** fino) * (0.8 - k * 0.2)
    destello = rayos * np.exp(-r * 2.0) + np.exp(-r * r * 18.0)
    destello *= np.clip(1.0 - r, 0, 1)
    guardar(out / "destello.png", destello)

    # Chispa: trazo alargado en vertical, para billboards direccionales.
    sx = np.exp(-(x * x) / 0.004)
    sy = np.clip(1.0 - np.abs(y), 0, 1) ** 1.5
    nucleo = np.exp(-((x * x) / 0.012 + (y * y) / 0.08))
    chispa = sx * sy + nucleo * 0.5
    guardar(out / "chispa.png", chispa)

    # Anillo: onda de presión, borde fino y algo roto por el ruido.
    n = ruido(N, 4, 6)
    borde = np.exp(-((r - 0.82) ** 2) / 0.0025) * (0.6 + 0.6 * n)
    borde += np.exp(-((r - 0.75) ** 2) / 0.02) * 0.25
    guardar(out / "anillo.png", borde * (r < 1.0))

    # Vapor: nube de burbujas y gas, borde deshilachado. Para mezcla normal.
    n1 = ruido(N, 6, 3)
    n2 = ruido(N, 5, 8)
    masa = np.clip(1.0 - r * (1.0 + (n1 - 0.5) * 0.9), 0, 1)
    masa = np.clip(masa * 1.6 - 0.15, 0, 1) ** 1.2
    lum = 0.55 + 0.45 * n2
    guardar(out / "vapor.png", lum * masa, masa * (0.6 + 0.4 * n2))

    # Burbuja: aro con brillo arriba, hueco por dentro.
    aro = np.exp(-((r - 0.78) ** 2) / 0.006)
    reflejo = np.exp(-(((x + 0.3) ** 2) + ((y + 0.35) ** 2)) / 0.02) * 0.9
    burbuja = (aro * 0.8 + reflejo + 0.08) * (r < 0.95)
    guardar(out / "burbuja.png", burbuja, np.clip(aro + reflejo + 0.12, 0, 1) * (r < 0.95))

    # Fuego: lenguas de llama para el núcleo del fogonazo y la bola caliente.
    n3 = ruido(N, 6, 4)
    llama = np.clip(1.0 - r * (1.2 + (n3 - 0.5) * 1.6), 0, 1) ** 1.4
    llama *= 0.7 + 0.5 * ruido(N, 4, 10)
    guardar(out / "fuego.png", llama)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "datos/effekseer/texturas")
