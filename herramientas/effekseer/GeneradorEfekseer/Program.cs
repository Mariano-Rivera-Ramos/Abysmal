// Generador de los efectos de Effekseer de Abysmal.
//
// Escribe los .efkefc con la librería del editor de Effekseer (EffekseerCore)
// en lugar de montarlos a mano en el editor, para que se puedan rehacer y
// revisar como código. Todos los efectos son blancos o grises: Godot los tiñe
// con la propiedad `color` del EffekseerEmitter3D (el color del elemento del
// arma), igual que el resto de efectos de combate.
//
// Unidades: 1 = 1 metro a escala 1. La explosión mide 1 m de radio; Godot
// escala el emisor por el radio de la receta. Tiempo en fotogramas a 60 fps.
//
// Rendimiento: el plugin hace una llamada de dibujo, con su malla nueva en cada
// fotograma, por cada cambio de textura o de mezcla entre piezas seguidas. Por eso
// todas usan el mismo atlas y las de suma van juntas, sin una Blend en medio.
//
// Uso (desde la raíz del repo):
//   dotnet run --project herramientas/effekseer/GeneradorEfekseer -- datos/effekseer
using System;
using System.IO;
using Effekseer;
using Effekseer.Data;
using FloatWithRandom = Effekseer.Data.Value.FloatWithRandom;
using Path = System.IO.Path;

static class Programa
{
	// Orden, columnas y margen del atlas: los mismos que en texturas.py.
	static readonly string[] Dibujos = { "brillo", "destello", "chispa", "anillo", "vapor", "fuego" };
	const int Columnas = 3;
	const int Lado = 256;
	const int Margen = 32;

	static string _atlas = "";

	static int Main(string[] args)
	{
		var salida = Path.GetFullPath(args.Length > 0 ? args[0] : "datos/effekseer");
		_atlas = Path.Combine(salida, "texturas", "atlas.png");
		if (!File.Exists(_atlas))
		{
			Console.Error.WriteLine("Falta el atlas: python3 herramientas/effekseer/texturas.py " + Path.GetDirectoryName(_atlas));
			return 1;
		}

		System.Threading.Thread.CurrentThread.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
		Core.Initialize("en");

		Generar(salida, "explosion", Explosion);
		Generar(salida, "fogonazo", Fogonazo);
		Generar(salida, "impacto", Impacto);
		Generar(salida, "chispazo_roca", ChispazoRoca);
		return 0;
	}

	static void Generar(string carpeta, string nombre, Action<NodeRoot> montar)
	{
		Core.New();
		var raiz = Core.Root;
		raiz.RemoveChild(raiz.Children[0]);
		montar(raiz);
		var ruta = Path.Combine(carpeta, nombre + ".efkefc");
		Core.SaveTo(ruta);
		Console.WriteLine("Escrito " + ruta);
	}

	// ── Explosión submarina (radio 1 m) ────────────────────────────────────
	// Destello de un instante, bola caliente que crece y se enfría, onda de
	// presión, chispas que frenan en el agua, brasas que se apagan despacio y
	// vapor que sube. Las burbujas sueltas las pone Godot (ExplosionSubmarina).
	static void Explosion(NodeRoot r)
	{
		// El vapor va primero: se dibuja detrás del fuego y sale
		// cuando el destello ya pasó, para no apagar la bola caliente.
		var vapor = Sprite(r, "Vapor", "vapor", AlphaBlendType.Blend);
		Rafaga(vapor, 8, 70, 110, 22f);
		Desplazar(vapor, (-1.0f, 1.0f), (0.6f, 2.2f), (-1.0f, 1.0f), EasingType.EaseOutQuadratic);
		Escala(vapor, 0.9f, 1.2f, 2.3f, 3.0f, EasingType.EaseOutCubic);
		GiroAlAzar(vapor, 15f);
		Color(vapor, (150, 160, 170, 120), (60, 65, 72, 0));
		Aparecer(vapor, 14);

		var destello = Sprite(r, "Destello", "destello", AlphaBlendType.Add);
		Una(destello, 10);
		Escala(destello, 2.6f, 3.2f, 4.6f, 5.4f, EasingType.EaseOutCubic);
		GiroAlAzar(destello);
		Color(destello, (255, 255, 255, 255), (255, 255, 255, 0));

		var nucleo = Sprite(r, "Nucleo", "fuego", AlphaBlendType.Add);
		Rafaga(nucleo, 3, 22, 30);
		Escala(nucleo, 0.6f, 0.9f, 2.0f, 2.6f, EasingType.EaseOutCubic);
		GiroAlAzar(nucleo, 40f);
		Color(nucleo, (255, 255, 255, 255), (150, 150, 150, 0));

		var onda = Sprite(r, "Onda", "anillo", AlphaBlendType.Add);
		Una(onda, 15);
		Escala(onda, 0.5f, 0.5f, 4.5f, 4.5f, EasingType.EaseOutQuartic);
		GiroAlAzar(onda);
		Color(onda, (230, 235, 240, 80), (230, 235, 240, 0));

		var chispas = Sprite(r, "Chispas", "chispa", AlphaBlendType.Add, RendererValues.BillboardType.DirectionalBillboard);
		Rafaga(chispas, 48, 16, 36);
		HaciaFuera(chispas, 3.6f, -3.6f, 3.6f, EasingType.EaseOutCubic);
		EscalaFija(chispas, 0.12f, 0.9f);
		Color(chispas, (255, 255, 255, 255), (255, 255, 255, 0));

		var brasas = Sprite(r, "Brasas", "brillo", AlphaBlendType.Add);
		Rafaga(brasas, 26, 40, 85);
		HaciaFuera(brasas, 2.2f, -1.6f, 2.6f, EasingType.EaseOutQuadratic);
		Escala(brasas, 0.18f, 0.34f, 0.02f, 0.05f, EasingType.EaseInQuadratic);
		Color(brasas, (255, 255, 255, 255), (200, 200, 200, 0));

	}

	// ── Fogonazo de cañón (tamaño 1, dispara hacia -Z) ─────────────────────
	// Godot orienta el emisor con -Z en la dirección del disparo.
	static void Fogonazo(NodeRoot r)
	{
		var destello = Sprite(r, "Destello", "destello", AlphaBlendType.Add);
		Una(destello, 7);
		Escala(destello, 2.2f, 2.6f, 3.0f, 3.6f, EasingType.EaseOutQuadratic);
		GiroAlAzar(destello);
		Color(destello, (255, 255, 255, 255), (255, 255, 255, 0));

		var nucleo = Sprite(r, "Nucleo", "fuego", AlphaBlendType.Add);
		// Varias bocanadas de fuego en fila: llenan el hueco entre la boca y
		// las lenguas.
		Rafaga(nucleo, 5, 8, 12);
		Desplazar(nucleo, (-0.15f, 0.15f), (-0.15f, 0.15f), (-2.6f, -0.3f), EasingType.EaseOutCubic);
		Escala(nucleo, 0.7f, 1.0f, 1.2f, 1.7f, EasingType.EaseOutCubic);
		GiroAlAzar(nucleo);
		Color(nucleo, (255, 255, 255, 255), (200, 200, 200, 0));

		var lenguas = Sprite(r, "Lenguas", "chispa", AlphaBlendType.Add, RendererValues.BillboardType.DirectionalBillboard);
		Rafaga(lenguas, 16, 6, 11);
		Desplazar(lenguas, (-0.5f, 0.5f), (-0.5f, 0.5f), (-5.0f, -2.2f), EasingType.EaseOutCubic);
		EscalaFija(lenguas, 0.4f, 2.0f);
		Color(lenguas, (255, 255, 255, 255), (255, 255, 255, 0));

		var humo = Sprite(r, "Humo", "vapor", AlphaBlendType.Blend);
		Rafaga(humo, 4, 40, 65);
		Desplazar(humo, (-0.3f, 0.3f), (0.1f, 0.6f), (-1.8f, -0.7f), EasingType.EaseOutQuadratic);
		Escala(humo, 0.3f, 0.4f, 0.9f, 1.2f, EasingType.EaseOutCubic);
		GiroAlAzar(humo, 10f);
		Color(humo, (150, 155, 160, 110), (60, 65, 70, 0));
		Aparecer(humo, 3);
	}

	// ── Impacto en un casco (tamaño 1, la normal es +Y) ────────────────────
	// Godot orienta el emisor con +Y hacia fuera del casco, y pone él las gotas
	// de metal fundido (ImpactoCasco).
	static void Impacto(NodeRoot r)
	{
		var destello = Sprite(r, "Destello", "destello", AlphaBlendType.Add);
		Una(destello, 8);
		Escala(destello, 1.6f, 2.0f, 2.6f, 3.0f, EasingType.EaseOutCubic);
		GiroAlAzar(destello);
		Color(destello, (255, 255, 255, 255), (255, 255, 255, 0));

		var onda = Sprite(r, "Onda", "anillo", AlphaBlendType.Add);
		Una(onda, 14);
		Escala(onda, 0.2f, 0.2f, 2.2f, 2.2f, EasingType.EaseOutQuartic);
		Color(onda, (220, 225, 230, 150), (220, 225, 230, 0));

		var chispas = Sprite(r, "Chispas", "chispa", AlphaBlendType.Add, RendererValues.BillboardType.DirectionalBillboard);
		Rafaga(chispas, 36, 14, 30);
		Desplazar(chispas, (-2.0f, 2.0f), (0.3f, 2.6f), (-2.0f, 2.0f), EasingType.EaseOutCubic);
		EscalaFija(chispas, 0.08f, 0.6f);
		Color(chispas, (255, 255, 255, 255), (255, 255, 255, 0));

		var vapor = Sprite(r, "Vapor", "vapor", AlphaBlendType.Blend);
		Rafaga(vapor, 6, 60, 95);
		Desplazar(vapor, (-0.5f, 0.5f), (0.5f, 1.6f), (-0.5f, 0.5f), EasingType.EaseOutQuadratic);
		Escala(vapor, 0.4f, 0.55f, 1.3f, 1.7f, EasingType.EaseOutCubic);
		GiroAlAzar(vapor, 12f);
		Color(vapor, (150, 160, 170, 130), (40, 45, 50, 0));
		Aparecer(vapor, 4);
	}

	// ── Chispazo contra la roca (tamaño 1, la normal es +Y) ────────────────
	// Sin metal fundido: polvo de roca que se queda flotando.
	static void ChispazoRoca(NodeRoot r)
	{
		var destello = Sprite(r, "Destello", "destello", AlphaBlendType.Add);
		Una(destello, 8);
		Escala(destello, 1.8f, 2.2f, 2.8f, 3.3f, EasingType.EaseOutCubic);
		GiroAlAzar(destello);
		Color(destello, (255, 255, 255, 255), (255, 255, 255, 0));

		var chispas = Sprite(r, "Chispas", "chispa", AlphaBlendType.Add, RendererValues.BillboardType.DirectionalBillboard);
		Rafaga(chispas, 32, 14, 30);
		Desplazar(chispas, (-2.2f, 2.2f), (0.3f, 2.8f), (-2.2f, 2.2f), EasingType.EaseOutCubic);
		EscalaFija(chispas, 0.16f, 0.95f);
		Color(chispas, (255, 255, 255, 255), (255, 255, 255, 0));

		var polvo = Sprite(r, "Polvo", "vapor", AlphaBlendType.Blend);
		Rafaga(polvo, 8, 80, 130, 10f);
		Desplazar(polvo, (-0.9f, 0.9f), (0.2f, 1.2f), (-0.9f, 0.9f), EasingType.EaseOutQuadratic);
		Escala(polvo, 0.5f, 0.7f, 1.6f, 2.2f, EasingType.EaseOutCubic);
		GiroAlAzar(polvo, 8f);
		Color(polvo, (120, 115, 110, 80), (40, 38, 36, 0));
		Aparecer(polvo, 14);
	}

	// ── Piezas ─────────────────────────────────────────────────────────────

	static Node Sprite(NodeBase padre, string nombre, string dibujo, AlphaBlendType mezcla, RendererValues.BillboardType cara = RendererValues.BillboardType.Billboard)
	{
		var n = padre.AddChild();
		n.Name.SetValue(nombre);
		n.DrawingValues.Type.SetValue(RendererValues.ParamaterType.Sprite);
		n.DrawingValues.Sprite.Billboard.SetValue(cara);
		n.RendererCommonValues.AlphaBlend.SetValue(mezcla);
		n.RendererCommonValues.ColorTexture.SetAbsolutePath(_atlas);
		var i = Array.IndexOf(Dibujos, dibujo);
		if (i < 0)
			throw new ArgumentException("No está en el atlas: " + dibujo);
		var celda = Lado + 2 * Margen;
		var uv = n.RendererCommonValues.UVFixed;
		n.RendererCommonValues.UV.SetValue(RendererCommonValues.UVType.Fixed);
		uv.Start.X.SetValue(i % Columnas * celda + Margen);
		uv.Start.Y.SetValue(i / Columnas * celda + Margen);
		uv.Size.X.SetValue(Lado);
		uv.Size.Y.SetValue(Lado);
		n.RendererCommonValues.Wrap.SetValue(RendererCommonValues.WrapType.Clamp);
		n.RendererCommonValues.ZWrite.SetValue(false);
		// Se apaga en sus últimos fotogramas aunque el color ya baje.
		n.RendererCommonValues.FadeOutType.SetValue(RendererCommonValues.FadeOutMethod.WithinLifetime);
		n.RendererCommonValues.FadeOut.Frame.SetValue(4);
		return n;
	}

	/// Una sola partícula que vive `vida` fotogramas.
	static void Una(Node n, int vida) => Rafaga(n, 1, vida, vida);

	/// `cantidad` partículas a la vez, cada una con su vida al azar.
	static void Rafaga(Node n, int cantidad, int vidaMin, int vidaMax, float retraso = 0f)
	{
		var c = n.CommonValues;
		c.MaxGeneration.Infinite.SetValue(false);
		c.MaxGeneration.Value.SetValue(cantidad);
		c.Life.SetMax(vidaMax);
		c.Life.SetMin(vidaMin);
		c.Generation.Timing.SetValue(CommonValues.GenerationTimingType.Continuous);
		Rango(c.Generation.GenerationTime, 0.00001f, 0.00001f);
		Rango(c.Generation.GenerationTimeOffset, retraso, retraso);
	}

	static void Rango(FloatWithRandom f, float min, float max)
	{
		f.SetMax(max);
		f.SetMin(min);
	}

	/// Escala uniforme que va de [ini] a [fin] con la curva dada.
	static void Escala(Node n, float iniMin, float iniMax, float finMin, float finMax, EasingType curva)
	{
		var s = n.ScalingValues;
		s.Type.SetValue(ScaleValues.ParamaterType.SingleEasing);
		Rango(s.SingleEasing.Start, iniMin, iniMax);
		Rango(s.SingleEasing.End, finMin, finMax);
		s.SingleEasing.Type.SetValue(curva);
	}

	static void EscalaFija(Node n, float x, float y)
	{
		var s = n.ScalingValues;
		s.Type.SetValue(ScaleValues.ParamaterType.Fixed);
		s.Fixed.Scale.X.SetValue(x);
		s.Fixed.Scale.Y.SetValue(y);
		s.Fixed.Scale.Z.SetValue(1f);
	}

	/// Sale del centro hacia un punto al azar de la caja y frena (el agua).
	static void HaciaFuera(Node n, float lado, float abajo, float arriba, EasingType curva)
		=> Desplazar(n, (-lado, lado), (abajo, arriba), (-lado, lado), curva);

	static void Desplazar(Node n, (float, float) x, (float, float) y, (float, float) z, EasingType curva)
	{
		var l = n.LocationValues;
		l.Type.SetValue(LocationValues.ParamaterType.Easing);
		Rango(l.Easing.Start.X, 0f, 0f);
		Rango(l.Easing.Start.Y, 0f, 0f);
		Rango(l.Easing.Start.Z, 0f, 0f);
		Rango(l.Easing.End.X, x.Item1, x.Item2);
		Rango(l.Easing.End.Y, y.Item1, y.Item2);
		Rango(l.Easing.End.Z, z.Item1, z.Item2);
		l.Easing.Type.SetValue(curva);
	}

	/// Giro al azar en el plano de la pantalla y, si se da, giro lento.
	static void GiroAlAzar(Node n, float gradosPorSegundo = 0f)
	{
		var g = n.RotationValues;
		g.Type.SetValue(RotationValues.ParamaterType.PVA);
		Rango(g.PVA.Rotation.Z, 0f, 360f);
		var v = gradosPorSegundo / 60f;
		Rango(g.PVA.Velocity.Z, -v, v);
		// El giro en Z solo cuenta con el billboard girado.
		if (n.DrawingValues.Sprite.Billboard.Value == RendererValues.BillboardType.Billboard)
			n.DrawingValues.Sprite.Billboard.SetValue(RendererValues.BillboardType.RotatedBillboard);
	}

	/// Color de toda la partícula de [ini] a [fin] (RGBA 0-255).
	static void Color(Node n, (int, int, int, int) ini, (int, int, int, int) fin)
	{
		var c = n.DrawingValues.ColorAll;
		c.Type.SetValue(StandardColorType.Easing);
		c.Easing.Start.SetMax(ini.Item1, ini.Item2, ini.Item3, ini.Item4);
		c.Easing.Start.SetMin(ini.Item1, ini.Item2, ini.Item3, ini.Item4);
		c.Easing.End.SetMax(fin.Item1, fin.Item2, fin.Item3, fin.Item4);
		c.Easing.End.SetMin(fin.Item1, fin.Item2, fin.Item3, fin.Item4);
	}

	static void Aparecer(Node n, int fotogramas)
	{
		n.RendererCommonValues.FadeInType.SetValue(RendererCommonValues.FadeInMethod.Use);
		n.RendererCommonValues.FadeIn.Frame.SetValue(fotogramas);
	}
}
