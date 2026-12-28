#!/bin/sh
# Prepara sfx-skill para hacer sonidos: ./preparar.sh <carpeta>. Necesita unos 7 GB libres mientras instala (luego ocupa 4) y pocos minutos; si ya está, no repite nada.
# Después: . <carpeta>/entorno
set -eu
mkdir -p "$1"
raiz=$(cd "$1" && pwd)
# Versión 0.5.2 revisada. Para subirla, lee antes sus cambios: se ejecuta tal cual.
version=d03796ab90a04088f92f037d23a3ba3906d3da16
skill="$raiz/sfx-skill-$version/skills/sound-effects"

if [ ! -d "$skill" ]; then
	curl -fsSL "https://codeload.github.com/owoevan-dev/sfx-skill/tar.gz/$version" -o "$raiz/skill.tgz"
	tar -xzf "$raiz/skill.tgz" -C "$raiz"
fi
[ -x "$raiz/venv/bin/python" ] || python3 -m venv "$raiz/venv"
"$raiz/venv/bin/python" -m pip install -q -r "$skill/requirements.txt"
# Aparte: el fichero de arriba lleva huellas y con ellas pip rechaza lo que no esté en él.
"$raiz/venv/bin/python" -m pip install -q scipy==1.18.1

cat > "$raiz/entorno" <<FIN
export SFX="$skill/scripts" PY="$raiz/venv/bin/python" SFX_SKILL_LIBRARY="$raiz/biblioteca"
sfx() { "\$PY" "\$SFX/sfx.py" "\$@"; }
FIN
. "$raiz/entorno"
# Grabaciones de FSD50K, solo las CC0.
if [ ! -f "$raiz/biblioteca.lista" ]; then
	sfx samples --download-fsd50k "$raiz/descargas"
	touch "$raiz/biblioteca.lista"
	rm -rf "$raiz/descargas"
fi
echo "Listo. Ahora: . $raiz/entorno"
