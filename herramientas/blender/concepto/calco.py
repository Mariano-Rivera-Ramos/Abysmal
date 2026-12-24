"""Cámara de un arte conceptual: se saca de su perspectiva y sirve para pasar de píxel a 3D y al revés.

La nave va a lo largo de Y (proa +Y), X a estribor y Z arriba. Con dos líneas del dibujo que en 3D sean paralelas a la
eslora (cubierta y quilla) sale el punto de fuga; con él y el ángulo que se le supone a la nave sale la focal.
No depende de Blender, así que se puede probar la cámara dibujando líneas sobre el concepto antes de modelar.
"""
import math


def punto_de_fuga(a1, a2, b1, b2):
    """Cruce de la recta a1-a2 con la recta b1-b2, en píxeles."""
    ma, mb = ((q[1] - p[1]) / (q[0] - p[0]) for p, q in ((a1, a2), (b1, b2)))
    x = (b1[1] - a1[1] + ma * a1[0] - mb * b1[0]) / (ma - mb)
    return x, a1[1] + ma * (x - a1[0])


class Camara:
    def __init__(self, ancho, alto, fuga, angulo, origen, distancia):
        """fuga: punto de fuga de popa; si cae a la derecha, la proa mira a la izquierda y se ve babor (-X). angulo: grados entre la eslora y la dirección de vista (90 = perfil puro).
        origen: píxel donde cae el (0, 0, 0). distancia: de la cámara a ese punto."""
        self.ancho, self.alto = ancho, alto
        dx, dy = fuga[0] - ancho / 2, alto / 2 - fuga[1]
        th = math.radians(angulo)
        # tan(th) / cos(p) = |dx| / f   y   tan(p) = dy / f
        f = 1000.0
        for _ in range(60):
            f = abs(dx) * math.cos(math.atan(dy / f)) / math.tan(th)
        self.f, self.p = f, math.atan(dy / f)
        lado = -1 if dx > 0 else 1
        fh = (-lado * math.sin(th), -math.cos(th))
        c, s = math.cos(self.p), math.sin(self.p)
        self.frente = (fh[0] * c, fh[1] * c, -s)
        self.derecha = (-math.cos(th), lado * math.sin(th), 0.0)
        self.arriba = (fh[0] * s, fh[1] * s, c)
        r = self.rayo(*origen)
        self.pos = tuple(-v * distancia for v in r)

    @property
    def lente(self):
        """Focal en mm para el sensor de 36 mm de Blender."""
        return 36 * self.f / self.ancho

    def rayo(self, px, py):
        u, v = (px - self.ancho / 2) / self.f, (self.alto / 2 - py) / self.f
        d = [self.frente[i] + u * self.derecha[i] + v * self.arriba[i] for i in range(3)]
        n = math.sqrt(sum(k * k for k in d))
        return tuple(k / n for k in d)

    def pixel(self, p):
        v = [p[i] - self.pos[i] for i in range(3)]
        d = lambda e: sum(e[i] * v[i] for i in range(3))
        return self.ancho / 2 + self.f * d(self.derecha) / d(self.frente), self.alto / 2 - self.f * d(self.arriba) / d(self.frente)

    def en(self, px, py, x=None, y=None, z=None):
        """Punto 3D bajo ese píxel, en el plano que se diga: x=, y= o z=."""
        eje, val = next((i, v) for i, v in enumerate((x, y, z)) if v is not None)
        r = self.rayo(px, py)
        t = (val - self.pos[eje]) / r[eje]
        return tuple(self.pos[i] + r[i] * t for i in range(3))

    def poner(self, bpy, escena):
        """Crea en Blender una cámara igual a esta."""
        from mathutils import Matrix, Vector
        d = bpy.data.cameras.new("cam_concepto")
        d.lens, d.sensor_width, d.clip_end = self.lente, 36, 3000
        o = bpy.data.objects.new("cam_concepto", d)
        m = Matrix((self.derecha, self.arriba, tuple(-v for v in self.frente))).transposed().to_4x4()
        m.translation = Vector(self.pos)
        o.matrix_world = m
        escena.collection.objects.link(o)
        escena.camera = o
        escena.render.resolution_x, escena.render.resolution_y = self.ancho, self.alto
        return o
