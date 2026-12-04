# Abismo (nombre provisional)

Juego de Roblox: lánzate al abismo, atrapa criaturas cada vez más raras, críalas en el nido y gana dinero en tu santuario.
Código sincronizado con Roblox Studio mediante [Rojo](https://rojo.space).

## Mecánicas
- **Abismo**: salta al pozo, caes despacio y atrapas criaturas al tocarlas. Más profundo = más raras. El oxígeno limita la bajada.
- **Racha**: cada bajada manual sube el multiplicador (×1.25 → ×3) de dinero y suerte. Se pierde a los 3 min sin bucear o al usar la campana.
- **Campana (AFK)**: siéntate y baja sola a las zonas 1–2, pescando criaturas comunes/raras.
- **Nido**: cruza dos criaturas; puede mutar a una rareza mayor. Algunas parejas dan criaturas **secretas**.
- **Ruleta**: una tirada gratis cada 15 min (×2 de rápido jugando activo).
- **Santuario**: tus mejores criaturas generan dinero por segundo.
- **Tienda**: mejoras de oxígeno, huecos del santuario y velocidad del nido.

## Estructura

| Carpeta       | Destino en Roblox                              |
|---------------|------------------------------------------------|
| `src/server`  | `ServerScriptService.Server`                   |
| `src/client`  | `StarterPlayer.StarterPlayerScripts.Client`    |
| `src/shared`  | `ReplicatedStorage.Shared`                     |

- `src/shared/Config.luau`: todo el balance (criaturas, rarezas, zonas, recetas, ruleta, mejoras).
- El mapa se genera en tiempo de ejecución (`src/server/MapBuilder.luau`).
- El servidor decide toda la aleatoriedad; el cliente solo pide.

## Uso
1. `rojo serve` en esta carpeta.
2. En Studio, plugin de Rojo → Connect.
3. Para guardar datos en Studio: Game Settings → Security → *Enable Studio Access to API Services*.
