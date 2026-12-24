"""Compara un render con el arte conceptual, los dos con el mismo encuadre.

Uso: python3 comparar.py <concepto> <render> <salida.png>
Saca una hoja con tres filas: concepto, render, y el render con los contornos del concepto encima en naranja.
"""
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps


def contornos(im):
    g = ImageOps.autocontrast(im.convert("L").filter(ImageFilter.GaussianBlur(1.2)), cutoff=1)
    g = g.point(lambda v: int(255 * (v / 255) ** 0.5))  # abre las sombras: en estos dibujos casi todo es oscuro
    return g.filter(ImageFilter.FIND_EDGES).point(lambda v: 255 if v > 34 else 0)


def hoja(concepto, render):
    a = Image.open(concepto).convert("RGB")
    b = Image.open(render).convert("RGB").resize(a.size, Image.LANCZOS)
    encima = Image.composite(Image.new("RGB", a.size, (255, 130, 30)), ImageChops.multiply(b, Image.new("RGB", a.size, (200, 200, 200))), contornos(a))
    w, h = a.size
    sale = Image.new("RGB", (w, h * 3 + 16))
    for i, (im, t) in enumerate(((a, "Concepto"), (b, "Blender"), (encima, "Contornos del concepto sobre Blender"))):
        sale.paste(im, (0, i * (h + 8)))
        ImageDraw.Draw(sale).text((14, i * (h + 8) + 10), t, fill=(235, 245, 245), font_size=22)
    return sale


if __name__ == "__main__":
    hoja(sys.argv[1], sys.argv[2]).save(sys.argv[3])
