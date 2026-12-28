"""Escribe CATALOGO.md: las funciones compartidas del juego (estáticas y públicas) con la
primera frase de su comentario ##. Sale del código, así que no se edita a mano.

  python3 herramientas/guardian/catalogo.py

revisar.py avisa si una rama lo deja atrasado.
"""
import pathlib
import re

RAIZ = pathlib.Path(__file__).resolve().parents[2]
SALIDA = RAIZ / "CATALOGO.md"
TEMAS = {
    "combate": "Combate y efectos", "sonido": "Sonido", "luces": "Luces", "espacio": "Espacio y roca", "movimiento": "Movimiento",
    "vision": "Sonar y visión", "ia": "IA", "naves": "Naves", "gemas": "Gemas", "datos": "Datos",
    "ambiente": "Mapas y ambiente", "interfaz": "Interfaz", "": "Sombreadores comunes",
}
CABECERA = """# Catálogo de funciones compartidas

**Míralo antes de escribir una función.** Si ya hay una, úsala; si casi sirve, amplíala. Si vas a copiar algo que ya está en otro
archivo, pásalo a la clase de su tema (o a una nueva si ninguna encaja) y llámalo desde los dos sitios.

Generado con `python3 herramientas/guardian/catalogo.py`: no lo edites a mano. Los textos salen del comentario `##` de cada función.
"""
FUNCION = re.compile(r"^static func ([a-z]\w*)\((.*)\)(?: -> ([\w\[\], ]+))?:")
FUNCION_SOMBREADOR = re.compile(r"^(?:float|vec[234]|mat[34]|void|bool|int) (?!vertex|fragment|light)(\w+)\((.*?)\)")


def frase(lineas, i, marca):
    """Primera frase del comentario que hay justo encima de la línea i."""
    j = i
    while j > 0 and lineas[j - 1].startswith(marca):
        j -= 1
    texto = " ".join(l[len(marca):].strip() for l in lineas[j:i])
    return re.split(r"(?<=\.) ", texto, maxsplit=1)[0]


def entradas(ruta, lineas):
    clase = next((l.split()[1] for l in lineas if l.startswith("class_name ")), None)
    sombreador = ruta.endswith(".gdshaderinc")
    if not clase and not sombreador:
        return None, []
    patron, marca = (FUNCION_SOMBREADOR, "//") if sombreador else (FUNCION, "##")
    filas = []
    for i, l in enumerate(lineas):
        m = patron.match(l)
        if m:
            vuelve = f" -> {m.group(3)}" if not sombreador and m.group(3) not in (None, "void") else ""
            filas.append((f"{m.group(1)}({m.group(2)}){vuelve}", frase(lineas, i, marca)))
    return clase or ruta.rsplit("/", 1)[-1], filas


def catalogo(textos):
    """El catálogo entero a partir de {ruta: líneas}."""
    temas = {t: [] for t in TEMAS}
    for ruta in sorted(r for r in textos if r.startswith("nucleo/") and r.endswith((".gd", ".gdshaderinc"))):
        nombre, filas = entradas(ruta, textos[ruta])
        if filas:
            tema = "" if ruta.endswith(".gdshaderinc") else ruta.split("/")[1]
            temas.setdefault(tema, []).append((nombre, ruta, filas))
    trozos = [CABECERA]
    for tema, clases in temas.items():
        if clases:
            trozos.append(f"\n## {TEMAS.get(tema, tema.capitalize())}\n")
        for nombre, ruta, filas in clases:
            trozos.append(f"\n**`{nombre}`** · `{ruta}`\n\n")
            trozos += [f"- `{firma}`{': ' + que if que else ''}\n" for firma, que in filas]
    return "".join(trozos)


if __name__ == "__main__":
    archivos = {r.relative_to(RAIZ).as_posix(): r.read_text(encoding="utf-8").splitlines() for r in RAIZ.glob("nucleo/**/*.gd*")}
    nuevo = catalogo(archivos)
    SALIDA.write_text(nuevo, encoding="utf-8", newline="\n")
    print(f"{SALIDA.name}: {len(re.findall('^- `', nuevo, re.M))} funciones, {len(re.findall('^- `[^`]*`$', nuevo, re.M))} sin explicación")
