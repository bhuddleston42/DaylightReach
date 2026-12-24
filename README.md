# Daylight Reach

Daylight Reach adds the small bar below your character. In these two shots, the same attack shows red **Out of range** on the left and green **Ready** on the right after moving closer.

![Daylight Reach below the character, out of range on the left and ready on the right](https://media.forgecdn.net/attachments/2363/261/reach-comparison-png.png)

- Shows **Out of range**, **Ready**, or an in-range cooldown/usability state when the client can provide it.
- When your target comes into range, the indicator flashes and a short chime sounds once, even during a cooldown. In **/reach settings**, choose **Play sound** to hear the chime at your sound effects volume. You can turn off **Flash on entering range** and **Sound on entering range** independently.
- Automatic selection follows your class, equipped weapon and druid form. Cat uses a learned Claw or Rake, and Bear and Dire Bear use Maul. To pick your own attack, shift into that form and use **Choose attack**.
- Uses Daylight's native colors, typography, options and mover.
- Shows no status when there is no valid hostile target or the client cannot establish range.

Open **/reach** to choose an attack, or **/reach settings** for options. **/rch** is also registered when unclaimed. The **Daylight Reach** broker opens settings with a left-click and the attack picker with a right-click. Out of combat, left-click the indicator for settings or right-click it to choose an attack. These configuration clicks can be disabled and pass through during combat.

Move it with Daylight's normal frame unlock controls. The options page includes a clearly labeled appearance preview.

Requires **DaylightUI with public API 1.22 or later** on **WoW: Forever**. It reports the chosen attack's range, rather than a guessed universal distance, and it does not cast or select targets for you. Readiness reflects the information exposed by the game; line of sight and other server-side restrictions can still prevent a cast.

## Named settings profiles

Open **Profiles** to save display and attack preferences. Each character starts with a separate profile. Choose a profile under **Current profile** to share future edits. **Copy from** replaces the active settings once. Use **Save as** first if you want a separate copy. Switching profiles takes effect in game.

Display settings and attack choices transfer. Choose a profile suitable for this class.

## What's a broker?

A broker is a small icon or live readout from an addon. Hover over **Daylight Reach** to check the current attack or see when none is available. Click to open settings or right-click to choose an attack.

- **Ellesmere UI** — In Data Bars, add a **Broker Plugin** block and choose the source.
- **Daylight** — Pick the broker for a **Data Texts** slot in the Info Panel.
- **Standalone bars** — Try [Broker Steward](https://github.com/bhuddleston42/BrokerWarden), Titan Panel or Bazooka. One display is enough.

## UI support

**Daylight** is required. The range indicator uses your Daylight fonts and colors. Move it alongside the rest of your layout with Daylight’s frame unlock controls.

## Support

Report reproducible problems through this repository's Issues tab. Include the addon version, client version and relevant error text.
