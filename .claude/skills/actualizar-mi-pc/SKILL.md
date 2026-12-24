---
name: actualizar-mi-pc
description: >
  Pone la copia del juego que Mariano tiene en Venator (C:\Users\maria\Godot\Abysmal) al día con main, sin perder cambios
  suyos ni estropear una medida en marcha. Úsala cuando pida «actualiza mi copia», «mi clon», «mi compu», «pásalo a mi PC»,
  «quiero probarlo en mi Godot», o cuando pida fusionar algo y dejarlo listo para jugar.
---

# Actualizar la copia de Mariano

Es la copia que él abre y juega. Solo avanza hasta `main`: nunca se prueba, se importa ni se edita nada en ella.

## 1. Antes

- Lo que quiere ver tiene que estar en `main`. Si sigue en un pull request abierto, díselo: fusionarlo lo decide él.
- Apunta el commit de `origin/main` que esperas y qué novedades trae, para decirle qué mirar.

## 2. Encargo

Desde la nube, una sesión de Remote Control en `C:\Program Files (x86)\GODOT` con el modelo `claude-haiku-5-5` y este texto. Desde
una sesión en Venator, síguelo tú.

> Pon al día el clon de Mariano, `/c/Users/maria/Godot/Abysmal`, con `origin/main` (se espera `<commit>` o posterior).
> No uses `reset`, `clean`, `checkout -f`, `stash drop`, `push` ni fuerces nada. No abras ni cierres Godot.
>
> 1. Mira `git status -sb`, `git stash list` y `git diff --stat`. Mira también si hay un Godot abierto con el clon:
>    `powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object Name -like '*godot*' | Select-Object ProcessId,CommandLine"`.
>    Los que apuntan a `%TEMP%` son pruebas de otros hilos: no estorban y no se tocan.
> 2. Si no está en `main` o tiene commits sin subir, para e informa.
> 3. `git fetch origin main` y `git merge --ff-only origin/main`.
> 4. Si se niega por cambios locales, mira el `git diff` de los archivos que nombra. Solo si el único es `project.godot` y el
>    editor nada más ha cambiado el orden o los comentarios, guárdalo con
>    `git stash push -m "project.godot reordenado por el editor, <fecha>" -- project.godot` y repite el paso 3. Con cualquier otra
>    cosa, para y copia el mensaje y el diff.
> 5. Comprueba con `git log -1 --oneline` que está en ese commit, y que los `.glb` nuevos pesan cientos de KB y no son punteros.
>
> Responde con: commit de antes y de ahora, qué guardaste en el stash si hizo falta, si Godot está abierto con el clon o no se sabe,
> y los mensajes literales de git si algo falló.

Si para por cambios suyos, enséñaselos en una frase y pregúntale qué hacer. No los descartes por él.

## 3. Decirle que ya está

En pocas líneas:

- Que su copia está al día y cómo ver lo nuevo: F5 y qué opción del título.
- **Si Godot estaba abierto:** que use Proyecto > Recargar proyecto actual **antes de guardar nada**; si guarda primero, pisa lo nuevo.
- **Si hay una medida de FPS en marcha** (de este hilo o de otro): que espere a tu aviso para abrir Godot, porque la estropearía.
- Si entraron modelos o texturas, que la primera vez tarda un poco en importar.
- Lo que no se ha probado, si lo hay.

Si Venator no responde, está apagado o dormido: dile que lo encienda y que lo haces en cuanto avise.
