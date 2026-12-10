# Buffy Ultra

Paquete de shaders **pesado** para Minecraft. La version fuerte de Buffy Lite.

**Version 1.3.1:** agua cristalina, olas reales, lava caliente y luz de sol bajo el agua.
Agua azul oscuro si miras abajo y azul claro si miras arriba, como en el mar de verdad.

## Aviso

Este paquete usa bastante tarjeta grafica. Es normal que los FPS bajen.
Si tu PC no es buena, usa **Buffy Lite**.

## Para qué versiones es

- **Minecraft 1.17 a 1.21** con **Iris** u **OptiFine**.
- Hecho para **1.20.6** con Iris.
- Necesita una tarjeta con OpenGL 3.3 o más nuevo (casi todas desde 2012).

## Qué hace (contra Buffy Lite)

1. **Sombras suaves y claras** del sol y la luna. Shadow map de 2048 con 9 lecturas por pixel.
2. **Agua nueva**: el agua se mueve de verdad (sube y baja), 4 capas de olas,
   ondas de lluvia, reflejo del cielo, brillo del sol, brillo de la luna y
   transparencia por ángulo.
3. **Cielo nuevo**: sol y luna con disco, degradado mas profundo, estrellas de noche.
4. **Niebla** del color del cielo, más densa en la distancia.
5. **Bajo el agua**: el agua tiñe la pantalla de azul, pero se ve lejos.
6. **Viento** en plantas, cultivos y hojas de los arboles (las hojas se mueven poco, en rachas).
7. **Color vivido**: 32% mas de saturacion, curva de contraste suave, luz calida y
   sombra fria. Las sombras son mas oscuras y con un tono azul de cielo.
8. **Mas detalle en los bloques**: textura mas nitida, luz de relieve (la textura
   toma luz como si tuviera bultos) y un cambio de color muy pequeño por bloque.
9. **Agua cristalina**: se ve el fondo. La niebla del agua llega mucho mas lejos.
10. **Luz bajo el agua**: un gran resplandor azul claro alrededor del sol, franjas
    de luz que bajan por el agua y unas manchas suaves de luz en el fondo.
11. **Lava con calor**: brilla y cambia de brillo poco a poco. Su imagen no cambia.
12. **Viñeta** suave.

## Qué NO hace

- No tiene reflejos de espejo en el agua.
- No tiene oclusión ambiental (SSAO) ni bloom.
- No tiene Distant Horizons ni LOD.

## Instalación

1. Instala **Iris** (con Fabric) u **OptiFine** para tu versión.
2. Abre la carpeta `shaderpacks` (dentro de `.minecraft`).
3. Copia ahí `Buffy-Ultra.zip`. No lo descomprimas.
4. En el juego: Opciones → Gráficos → Shaders → elige **Buffy Ultra**.
5. Si ya habia otra version cargada, borra la vieja y pulsa **F3 + R** o reabre el juego.

## Si va muy lento

- Baja el render distance a 8 chunks.
- Cambia `const int shadowMapResolution = 2048;` en `shaders/shadow.fsh` a `1024`.
- Baja `const float shadowDistance = 192.0;` a `96.0` (menos zona con sombras).

## Ajustes rapidos

- `shaders/shadow.fsh`: `shadowMapResolution` y `shadowDistance`.
- `shaders/gbuffers_terrain.vsh`: en `if (leaf)` el `float amp = 0.030;` cambia cuanto se mueven las hojas. Mas grande = mas viento.
- `shaders/gbuffers_water.fsh`: la funcion `waveNormal` cambia el tamaño de las olas; el `320.0` del brillo del sol lo hace mas o menos fino.
- `shaders/final.fsh`: `VIVID = 1.32` es la saturacion. 1.0 = color normal, 1.6 = muy fuerte.
- `shaders/final.fsh`: `AMBIENT = 0.72` es la luz de la sombra. Mas bajo = sombra mas negra.
- `shaders/gbuffers_terrain.fsh`: `0.60` y `0.30` son la fuerza de la luz de relieve. 0.0 = sin relieve.
- `shaders/gbuffers_terrain.fsh`: `0.982 + 0.036 * h` es el cambio de color por bloque. Pon `1.0` para quitarlo.
- `shaders/final.fsh`: `color *= 1.05` cambia el brillo general.
- `shaders/final.fsh`: `WATER_FOG = 0.045` es la claridad del agua. Mas bajo = mas claro.
- `shaders/final.fsh`: `WATER_DEEP` y `WATER_SHALLOW` son los dos azules del agua.
- `shaders/final.fsh`: `glow` es el resplandor del sol bajo el agua. Mas bajo = menos luz.
- `shaders/final.fsh`: `sunShafts(uv) * 0.55` es la fuerza de las franjas bajo el agua.
- `shaders/gbuffers_water.vsh`: `0.055`, `0.035` y `0.045` son la altura de las olas.
- `shaders/gbuffers_terrain.fsh`: en `if (lava)` los numeros `1.02` y `0.10` son el brillo de la lava.
- `shaders/final.fsh`: en `caustics` el `0.22` separa las manchas (mas pequeño = mas grandes)
  y el `7.0` las hace mas suaves. Solo se ven a menos de 22 bloques.
