# Cielo (nombre provisional)

Juego de Roblox: lánzate desde un cañón al cielo, atrapa criaturas cada vez más raras, críalas en el nido y gana dinero en tu santuario.
Código sincronizado con Roblox Studio mediante [Rojo](https://rojo.space).

## Mecánicas
- **Cañón**: ponte encima y mantén pulsado (o la tecla F). La barra sube y baja: suelta arriba del todo para un lanzamiento **perfecto**.
- **Vuelo**: te mueves a los lados para atravesar criaturas (las atrapas), **anillos** (impulso + combo + monedas), **nubes** (rebote) y evitar **obstáculos** (frenan y rompen el combo). Un **anillo dorado** muy raro te lanza a la capa siguiente.
- **Capas**: Prado → Nubes → Tormenta → Aurora → Espacio. Más alto = criaturas más raras.
- **Energía (AFK)**: el generador de tu santuario carga energía mientras estás en el servidor. Gástala en lanzamientos potenciados (×1.5).
- **Racha**: cada lanzamiento que sube lo suficiente aumenta el multiplicador (×1.25 → ×3) de dinero y suerte. Se pierde a los 3 min sin lanzarte.
- **Nido**: cruza dos criaturas; puede mutar a una rareza mayor. Algunas parejas dan criaturas **secretas**.
- **Ruleta**: una tirada gratis cada 15 min (×2 de rápido jugando activo).
- **Santuario**: tus mejores criaturas generan dinero por segundo.
- **Tienda**: mejoras de cañón, generador, huecos del santuario y velocidad del nido.

## Estructura

| Carpeta       | Destino en Roblox                              |
|---------------|------------------------------------------------|
| `src/server`  | `ServerScriptService.Server`                   |
| `src/client`  | `StarterPlayer.StarterPlayerScripts.Client`    |
| `src/shared`  | `ReplicatedStorage.Shared`                     |

- `src/shared/Config.luau`: todo el balance (criaturas, capas, cañón, energía, recetas, ruleta, mejoras).
- El mapa se genera en tiempo de ejecución (`src/server/MapBuilder.luau`); el cielo en `src/server/FlightService.luau`.
- Modelos y geometría son provisionales.
- El servidor decide toda la aleatoriedad y valida capturas y anillos; la física del vuelo la hace el cliente.

## Uso
1. `rojo serve` en esta carpeta.
2. En Studio, plugin de Rojo → Connect.
3. Para guardar datos en Studio: Game Settings → Security → *Enable Studio Access to API Services*.
