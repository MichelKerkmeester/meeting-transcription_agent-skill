---
title: "Mode style mapping"
description: "How the Granola, Raycast and Warp Style References map onto the MuesliTheme color roles of Light, Dark and Ultra Dark, with the accent, type and contrast decisions."
trigger_phrases:
  - "mode style mapping"
  - "muesli style references"
  - "granola raycast warp"
  - "theme role values"
importance_tier: "important"
contextType: "reference"
version: 1.0.0.0
---

# Mode style mapping

Each muesli appearance mode takes its look from one measured Style Reference:

| Mode | Style Reference | Folder | Refero page |
| --- | --- | --- | --- |
| Light | Granola, "field notes on warm parchment" | [`granola/`](./granola/DESIGN.md) | https://styles.refero.design/style/d6c2a911-45ed-4860-a992-43df22793c2a |
| Dark | Raycast, "midnight command center" | [`raycast/`](./raycast/DESIGN.md) | https://styles.refero.design/style/3b6a17f0-3bdf-418c-a95e-0b89e5a8b2f8 |
| Ultra Dark | Warp, "obsidian command center", with the muesli Ultra Dark rule | [`warp/`](./warp/DESIGN.md) | https://styles.refero.design/style/d4c51049-58eb-404a-9fcb-f195928b1c99 |

System follows the Mac appearance, so it shows the Light or the Dark values. Each folder holds the style's `DESIGN.md` and its `source.md`, with the original site, the preview picture and the capture date. Both are copies of the sk-design style library bundles; the only edit is that each em dash became a colon, as this repository's writing rule asks. The other bundle files the `source.md` lists were not copied.

The theme keeps its role names and structure. Only values changed. Future UI work reads this file first: a new role takes its value from the same Style Reference as its neighbours, and a changed value changes this table in the same commit.

---

## 1. ROLE MAP

`MuesliModeStyleTests` reads the table between the two markers below and resolves every role in every mode, so a value that drifts from it fails the gate. A value is an opaque sRGB hex, or `ink @ alpha` for a role drawn as a translucent ink. "Derived" names the two style tokens a value sits halfway between, in sRGB, for a step muesli has and the style does not name. "Lifted" names a style value moved toward the mode's ink, in 1/255 steps, only as far as 4.5:1 on every surface needs.

<!-- role-map:start -->
| Role | Light | Dark | Ultra Dark |
| --- | --- | --- | --- |
| backgroundDeep | #F7F7F2 | #040506 | #000000 |
| backgroundBase | #FFFFFF | #07080A | #000000 |
| backgroundRaised | #F1F1EC | #111214 | #121212 |
| backgroundHover | #EAEBE5 | #161719 | #1E1E1D |
| surfacePrimary | #E0E0DC | #1B1C1E | #181818 |
| surfaceSelected | #E5EACD | #252628 | #292928 |
| surfaceBorder | #000000 @ 0.11 | #FFFFFF @ 0.08 | #FFFFFF @ 0.28 |
| borderStrong | #000000 @ 0.44 | #FFFFFF @ 0.36 | #FFFFFF @ 0.36 |
| textPrimary | #0E0F0C | #E6E6E6 | #FAF9F6 |
| textSecondary | #454745 | #9C9C9D | #B4B4B2 |
| textTertiary | #636360 | #8C8D8D | #90908E |
| defaultAccent | #5B6F00 | #63A1FF | #FFFFFF |
<!-- role-map:end -->

### Where each value comes from

| Role | Light (Granola) | Dark (Raycast) | Ultra Dark (Warp) |
| --- | --- | --- | --- |
| backgroundDeep | Parchment Canvas | Void Black | Obsidian, the muesli black |
| backgroundBase | Pure Surface | Ink | Obsidian, the muesli black |
| backgroundRaised | Derived: Parchment Canvas and Fog Surface | Obsidian | Graphite |
| backgroundHover | Fog Surface, the style's hover fill | Derived: Obsidian and Graphite | Onyx |
| surfacePrimary | Derived: Fog Surface and Stone Border | Graphite, the style's neutral form fill | Derived: Graphite and Onyx |
| surfaceSelected | Sprout Tint, the style's lightest olive wash | Derived: Graphite and Slate | Derived: Onyx and Carbon |
| surfaceBorder | Ash Border, `#E3E3E3` on white | The Graphite ring `#1B1C1E` on Ink | The muesli Ultra Dark border |
| borderStrong | Unchanged; holds 3:1 on the new surfaces | Unchanged; holds 3:1 | Unchanged; holds 3:1 |
| textPrimary | Midnight Ink | Mist | Bone |
| textSecondary | Carbon | Ash | Ash Mid |
| textTertiary | Slate `#72726E`, lifted 33 steps | Smoke `#6A6B6C`, lifted 58 steps | Ash `#868684`, lifted 21 steps |
| defaultAccent | Forest CTA | Electric Sky | White, the muesli Ultra Dark rule |

The Ultra Dark ladder stops below Warp's Carbon `#333333` and Slate Deep `#40403F`: white accent text on the pressed accent tint over Carbon reads 5.41:1, under the 6:1 the accent text role keeps, so the top Ultra Dark step is the midpoint of Onyx and Carbon.

Dark text is Mist, not Raycast's Pure White, because muesli's primary role carries body text as well as headings, and because Ultra Dark must keep stronger text than Dark: Bone, Ash Mid and lifted Ash each sit above Mist, Ash and lifted Smoke.

---

## 2. ACCENT

The six saved accent presets stay as they are, and a saved accent keeps its exact fill in every mode. The style accent becomes the **Default** accent, the one a user has when no preset is chosen:

- **Light:** Granola's Forest CTA `#5B6F00`, its primary action fill. White labels read 5.65:1 on it.
- **Dark:** Raycast's Electric Sky `#63A1FF`. Raycast's own signature, Coral Pulse `#FF6363`, was not taken: Raycast keeps coral for its logo and AI badge and draws its actions as neutral fills, and muesli keeps red for recording, stop and destructive actions, so a coral primary button would read as one of those. Electric Sky is the blue of Raycast's own palette, and dark labels read 8.07:1 on it.
- **Ultra Dark:** white, as the Ultra Dark rule says, with Warp's Phosphor Violet `#CBB0F7` dropped. Switches keep the saved accent, and with no saved accent they show the Dark default, as before.

`accentText`, `onAccent`, the state shade and the badge fill are derived from the fill by `MuesliAccentPalette`, as before, now over the new surfaces. The notification card's start button and the dictionary suggestion prompt use the Light and the Dark default fills.

---

## 3. TYPE, SHAPE AND SPACING

The type stays Nunito Sans on the shared scale. Granola's serif headings were the one case for a bundled face, and it was not added: muesli's type is one scale for all modes, a heading face only in Light would make the font depend on the appearance, and the three styles disagree on type (a regular-weight serif, Inter at 400 to 600, Matter at 400 to 700 with tight tracking). Nunito Sans already covers the sans of Raycast and Warp.

Radii and spacing are shared by all modes. Muesli's corners (6, 10, 14 and 20 points) sit inside the three styles' card and input radii (Granola 8 and 16, Raycast 8 and 16, Warp 7 and 20), and all three styles use a 4 or 8 point base, as muesli's 4 point grid does. They did not change.

Depth stays restrained, as the design rules ask: the styles' shadows and Raycast's inset key strokes were not taken over.

---

## 4. CONTRAST

Every pair was computed with the app's own WCAG formula. Text needs 4.5:1, a field edge and a non-text control 3:1, and accent text 6:1, the target the app already held.

| Pair | Light | Dark | Ultra Dark |
| --- | --- | --- | --- |
| textPrimary, lowest on the six surfaces | 14.52 | 12.14 | 13.83 |
| textSecondary, lowest | 7.08 | 5.52 | 7.01 |
| textTertiary, lowest | 4.55 | 4.55 | 4.55 |
| borderStrong on raised, base and primary, lowest | 3.12 | 3.23 | 3.14 |
| Destructive, success and warning text, lowest | 4.68 | 5.48 | 5.26 |
| onAccent on every preset and the default, with hover and pressed shades, lowest | 4.96 | 4.96 | 14.45 |
| accentText on every surface and accent tint, lowest | 6.15 | 6.11 | 6.01 |
| Field value against its placeholder, lowest | 3.19 times | 2.67 times | 3.04 times |

The six surfaces are deep, base, raised, hover, primary and selected. The three tertiary values were lifted to reach 4.5:1 on the selected surface, as the source table records. One finding predates this change and was left: the Amber and Green presets reach only 1.90 to 2.54:1 as a switch fill on the Light surfaces, as they did on the old ones. Muesli keeps a saved accent exactly, and a test holds it, so changing a preset is the user's choice, not a value of these styles.
