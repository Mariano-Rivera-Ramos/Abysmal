"""Busca en el código lo que una máquina puede ver sola: bloques repetidos, funciones
largas, comentarios de más, marcas de parche, números que cambian y pruebas aflojadas.
Lo usa el agente .claude/agents/guardian-codigo.md, que es quien decide si importan.

  python3 herramientas/guardian/revisar.py                 solo lo que añade la rama actual
  python3 herramientas/guardian/revisar.py --ref mi-rama
  python3 herramientas/guardian/revisar.py --todo          todo el proyecto

Lee los archivos de Git (del commit, no de la carpeta). Solo pone al día origin/main.
"""
import argparse
import collections
import re
import subprocess
import sys

from catalogo import catalogo

CODIGO = (".gd", ".gdshader", ".gdshaderinc", ".py", ".ps1")
CON_NUMEROS = CODIGO + (".tres", ".tscn")
AJENO = ("addons/", ".claude/", "herramientas/effekseer/GeneradorEfekseer/")
PRUEBAS = "pruebas/"

DEL_MOTOR = re.compile(r"_(ready|process|physics_process|input|unhandled_input|draw|init|initialize|enter_tree|exit_tree|notification)$")

LINEAS_REPETIDAS = 6
LINEAS_FUNCION = 80
LINEAS_ARCHIVO = 800
LINEAS_COMENTARIO = 6

PARCHE = re.compile(r"\b(TODO|FIXME|HACK|XXX|(?i:parche|chapuza|de momento|por ahora|temporal(?:mente)?))\b")
CODIGO_COMENTADO = re.compile(
    r"^#\s?(var \w+|func \w+\(|return\b.*[()=]|await \w+|(if|for|while|elif) .+:$|[\w.]+\(.*\)$|[\w.\[\]]+ [-+*/:]?= \S+$)"
)
FUNCION = re.compile(r"^(?:static )?func (\w+)|^def (\w+)")
NUMERO = re.compile(r"(?<![\w.])-?\d+(?:\.\d+)?(?![\w.])")


def git(*orden):
    r = subprocess.run(["git", *orden], capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        sys.exit(f"git {' '.join(orden)}: {r.stderr.strip()}")
    return r.stdout


def propio(ruta, extensiones):
    return ruta.endswith(extensiones) and not ruta.startswith(AJENO)


def leer_diff(base, ref):
    """Por archivo: números de las líneas añadidas y cambios [(quitadas, [(línea, añadida)])]."""
    anadidas, cambios = collections.defaultdict(set), collections.defaultdict(list)
    vieja = ruta = None
    for l in git("diff", "-U0", "-M", "--no-color", base, ref).splitlines():
        if l.startswith("--- "):
            vieja = l[6:]
        elif l.startswith("+++ "):
            ruta = vieja if l == "+++ /dev/null" else l[6:]
        elif l.startswith("@@"):
            n = int(re.search(r"\+(\d+)", l).group(1))
            cambios[ruta].append(([], []))
        elif l.startswith("-") and cambios[ruta]:
            cambios[ruta][-1][0].append(l[1:].strip())
        elif l.startswith("+") and cambios[ruta]:
            cambios[ruta][-1][1].append((n, l[1:].strip()))
            anadidas[ruta].add(n)
            n += 1
    return anadidas, cambios


def es_comentario(linea, ruta):
    return linea.strip().startswith("//" if ".gdshader" in ruta else "#")


def repetidos(textos):
    """Bloques de LINEAS_REPETIDAS o más líneas con código iguales, en dos sitios."""
    lineas, vistos = {}, collections.defaultdict(list)
    for ruta, texto in textos.items():
        utiles = [
            (i, " ".join(l.split()))
            for i, l in enumerate(texto, 1)
            if re.search(r"\w", l) and not es_comentario(l, ruta)
        ]
        lineas[ruta] = utiles
        for k in range(len(utiles) - LINEAS_REPETIDAS + 1):
            vistos[tuple(t for _, t in utiles[k:k + LINEAS_REPETIDAS])].append((ruta, k))
    parejas = set()
    for sitios in vistos.values():
        # Lo que sale en muchos sitios se compara con el primero: basta para verlo.
        parejas.update((sitios[0], otro) for otro in sitios[1:])
    bloques = []
    for (ra, a), (rb, b) in sorted(parejas):
        if ((ra, a - 1), (rb, b - 1)) in parejas:
            continue
        largo = LINEAS_REPETIDAS
        while ((ra, a + largo - LINEAS_REPETIDAS + 1), (rb, b + largo - LINEAS_REPETIDAS + 1)) in parejas:
            largo += 1
        if ra == rb and b < a + largo:
            continue
        la, lb = lineas[ra], lineas[rb]
        bloques.append((largo, (ra, la[a][0], la[a + largo - 1][0]), (rb, lb[b][0], lb[b + largo - 1][0])))
    return sorted(bloques, reverse=True)


def funciones(texto):
    """(nombre, primera línea, última línea) de cada función del nivel superior."""
    inicio = None
    ultima = 0
    for i, l in enumerate(texto, 1):
        if not l.strip():
            continue
        if not l[0].isspace() and not l.startswith((")", "]", "}")):
            if inicio:
                yield (*inicio, ultima)
            m = FUNCION.match(l)
            inicio = (m.group(1) or m.group(2), i) if m else None
        ultima = i
    if inicio:
        yield (*inicio, ultima)


def mismo_nombre(textos, anadidas):
    """Funciones nuevas que se llaman como otra de otro archivo: puede ser la misma escrita dos veces."""
    sitios = collections.defaultdict(list)
    for ruta, texto in textos.items():
        for i, l in enumerate(texto, 1):
            m = FUNCION.match(l)
            if m and not DEL_MOTOR.match(m.group(1) or m.group(2)):
                sitios[m.group(1) or m.group(2)].append((ruta, i))
    for nombre, donde in sitios.items():
        nuevas = [s for s in donde if s[1] in anadidas.get(s[0], ())]
        otras = [s for s in donde if s not in nuevas] or nuevas[1:]
        if nuevas and otras:
            yield f"{nuevas[0][0]}:{nuevas[0][1]}: {nombre}, también en " + ", ".join(f"{r}:{i}" for r, i in otras[:3])


def comentarios(ruta, texto):
    """Bloques largos (salvo la cabecera del archivo) y código comentado."""
    bloque = []
    cabecera = True
    for i, l in enumerate([*texto, ""], 1):
        if es_comentario(l, ruta):
            bloque.append(i)
            if ruta.endswith(".gd") and CODIGO_COMENTADO.match(l.strip()):
                yield i, i, "código comentado: " + l.strip()[:90]
            continue
        if len(bloque) > LINEAS_COMENTARIO and not cabecera:
            yield bloque[0], bloque[-1], f"comentario de {len(bloque)} líneas"
        if l.strip():
            cabecera = False
        bloque = []


def numeros_cambiados(cambios):
    """Líneas iguales salvo sus números: 'amount = 40' que pasa a 'amount = 20'."""
    for ruta, trozos in cambios.items():
        if not propio(ruta, CON_NUMEROS) or ruta.startswith(PRUEBAS):
            continue
        for quitadas, puestas in trozos:
            libres = list(quitadas)
            for n, nueva in puestas:
                molde = NUMERO.sub("#", nueva)
                vieja = next((q for q in libres if q != nueva and NUMERO.sub("#", q) == molde), None)
                if vieja and "#" in molde and not nueva.startswith(("[ext_resource", "[gd_", "##", "# ")):
                    libres.remove(vieja)
                    pares = zip(NUMERO.findall(vieja), NUMERO.findall(nueva))
                    yield f"{ruta}:{n}: {nueva[:80]}  ({', '.join(f'{v} -> {m}' for v, m in pares if v != m)})"


def pruebas_tocadas(cambios):
    """Comprobaciones que desaparecen o cambian: puede ser aflojar la prueba para que pase."""
    for ruta, trozos in cambios.items():
        if not ruta.startswith(PRUEBAS):
            continue
        # Las que solo cambian de sitio no cuentan.
        puestas = {l for _, nuevas in trozos for _, l in nuevas}
        for quitadas, _ in trozos:
            for q in quitadas:
                if q.startswith("_comprobar(") and q not in puestas:
                    yield f"{ruta}: ya no está igual: {q[:170]}"


def escribir(titulo, avisos, tope):
    avisos = list(avisos)
    print(f"\n{titulo}: {len(avisos) or 'nada'}")
    for a in avisos[:tope]:
        print("  " + a)
    if len(avisos) > tope:
        print(f"  ... y {len(avisos) - tope} más (--tope {len(avisos)})")


def main():
    p = argparse.ArgumentParser(description="Avisos mecánicos sobre el código de Abysmal.")
    p.add_argument("--ref", default="HEAD")
    p.add_argument("--base", help="por defecto, el punto de origin/main del que sale la rama")
    p.add_argument("--todo", action="store_true", help="todo el proyecto y no solo lo que añade la rama")
    p.add_argument("--tope", type=int, default=15, help="avisos por apartado")
    a = p.parse_args()

    anadidas, cambios = {}, {}
    if not a.todo:
        if not a.base:
            # Con un origin/main viejo saldría como nuevo lo que ya estaba fusionado.
            git("fetch", "-q", "origin", "+refs/heads/main:refs/remotes/origin/main")
        base = a.base or git("merge-base", "origin/main", a.ref).strip()
        anadidas, cambios = leer_diff(base, a.ref)
        print(f"Lo que añade {a.ref} sobre {base[:8]}")
    rutas = [r for r in git("ls-tree", "-r", "--name-only", "-z", a.ref).split("\0") if propio(r, CODIGO)]
    textos = {r: git("show", f"{a.ref}:{r}").splitlines() for r in rutas}
    print(f"{len(rutas)} archivos de código propio, {sum(map(len, textos.values()))} líneas")

    def toca(ruta, desde, hasta):
        return a.todo or any(desde <= n <= hasta for n in anadidas.get(ruta, ()))

    escribir(
        f"Bloques repetidos (desde {LINEAS_REPETIDAS} líneas)",
        (f"{n} líneas: {x[0]}:{x[1]}-{x[2]}  =  {y[0]}:{y[1]}-{y[2]}"
         for n, x, y in repetidos(textos) if toca(*x) or toca(*y)), a.tope)
    if not a.todo:
        escribir("Funciones nuevas con el nombre de otra", mismo_nombre(textos, anadidas), a.tope)
    guardado = subprocess.run(["git", "show", f"{a.ref}:CATALOGO.md"], capture_output=True, text=True, encoding="utf-8").stdout
    if guardado != catalogo(textos):
        print("\nCATALOGO.md ATRASADO: ejecuta herramientas/guardian/catalogo.py y súbelo")
    largas = sorted(
        ((fin - ini + 1, r, ini, nombre) for r, t in textos.items() for nombre, ini, fin in funciones(t)
         if fin - ini >= LINEAS_FUNCION and toca(r, ini, fin)), reverse=True)
    escribir(f"Funciones de más de {LINEAS_FUNCION} líneas", (f"{r}:{i}: {f} ({n})" for n, r, i, f in largas), a.tope)
    escribir(
        f"Archivos de más de {LINEAS_ARCHIVO} líneas",
        (f"{r}: {len(t)}" + ("" if a.todo else f" (+{len(anadidas[r])} escritas en la rama)")
         for r, t in sorted(textos.items(), key=lambda x: -len(x[1]))
         if len(t) > LINEAS_ARCHIVO and (a.todo or anadidas.get(r))), a.tope)
    escribir(
        "Comentarios que sobran o se alargan",
        (f"{r}:{i}: {que}" for r, t in textos.items() for i, j, que in comentarios(r, t) if toca(r, i, j)), a.tope)
    if not a.todo:
        nuevas = [(r, textos[r][n - 1]) for r in textos for n in anadidas.get(r, ()) if textos[r][n - 1].strip()]
        print(f"  De {len(nuevas)} líneas nuevas, {sum(es_comentario(l, r) for r, l in nuevas)} son comentario")
    escribir(
        "Marcas de parche o de algo a medias",
        (f"{r}:{i}: {l.strip()[:120]}" for r, t in textos.items() if not r.startswith("herramientas/guardian/")
         for i, l in enumerate(t, 1)
         if ("#" in l or "//" in l) and PARCHE.search(re.split(r"#|//", l, maxsplit=1)[1]) and toca(r, i, i)), a.tope)
    if not a.todo:
        escribir("Números que cambian (¿ajuste pedido o síntoma tapado?)", numeros_cambiados(cambios), a.tope)
        escribir("Comprobaciones quitadas o cambiadas (¿se aflojó la prueba?)", pruebas_tocadas(cambios), a.tope)


if __name__ == "__main__":
    main()
