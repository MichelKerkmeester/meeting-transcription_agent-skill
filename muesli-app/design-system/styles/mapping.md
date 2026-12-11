---
title: "Raycast style mapping"
description: "How the Raycast Style Reference maps onto muesli's one Dark appearance: the MuesliTheme color roles, the text hierarchy, the accent, the shape and depth rules, and a ledger of every Raycast rule as applied, adapted or not applied."
trigger_phrases:
  - "raycast style mapping"
  - "muesli style reference"
  - "dark theme role values"
  - "raycast rule ledger"
importance_tier: "important"
contextType: "reference"
version: 2.0.0.0
---

# Raycast style mapping

muesli has one appearance, Dark, and it takes its look from one measured Style Reference:

| Style Reference | Folder | Refero page |
| --- | --- | --- |
| Raycast, "midnight command center" | [`raycast/`](./raycast/DESIGN.md) | https://styles.refero.design/style/3b6a17f0-3bdf-418c-a95e-0b89e5a8b2f8 |

The folder holds the style's `DESIGN.md` and its `source.md`, with the original site, the preview picture and the capture date. Both are copies of the sk-design style library bundle; the only edit is that each em dash became a colon, as this repository's writing rule asks. The Light, Follow System and Ultra Dark modes, and the Granola and Warp references they used, were removed: muesli always draws Dark, and a saved config that still names another mode loads as Dark.

Future UI work reads this file first. A new role takes its value from the Raycast reference, as its neighbours did, and a changed value changes this file in the same commit.

---

## 1. ROLE MAP

`MuesliModeStyleTests` reads the table between the two markers below and resolves every role, so a value that drifts from it fails the gate. A value is an opaque sRGB hex, or `ink @ alpha` for a role drawn as a translucent ink.

<!-- role-map:start -->
| Role | Dark |
| --- | --- |
| backgroundDeep | #040506 |
| backgroundBase | #07080A |
| backgroundRaised | #111214 |
| backgroundHover | #161719 |
| surfacePrimary | #1B1C1E |
| surfaceSelected | #252628 |
| surfaceBorder | #FFFFFF @ 0.19 |
| borderStrong | #FFFFFF @ 0.36 |
| textPrimary | #FFFFFF |
| textSecondary | #B4B4B5 |
| textTertiary | #8C8D8D |
| defaultAccent | #63A1FF |
<!-- role-map:end -->

### Where each value comes from

| Role | Raycast source |
| --- | --- |
| backgroundDeep | Void Black, the page canvas |
| backgroundBase | Ink, the card surface |
| backgroundRaised | Obsidian, the input well and recessed surface |
| backgroundHover | Derived: halfway between Obsidian and Graphite |
| surfacePrimary | Graphite, the neutral form and badge fill |
| surfaceSelected | Derived: halfway between Graphite and Slate |
| surfaceBorder | The hairline border `#363739`: white at 0.19 over Ink gives exactly that value |
| borderStrong | No Raycast value; muesli's field edge, kept because it holds 3:1 |
| textPrimary | Pure White, the "text primary" of the style's color reference |
| textSecondary | Ash `#9C9C9D`, lifted to `#B4B4B5` so the three steps stay apart (section 2) |
| textTertiary | Smoke `#6A6B6C`, lifted 34 steps toward white to `#8C8D8D`, the lowest gray that reads 4.5:1 on the selected surface |
| defaultAccent | Electric Sky (section 3) |

---

## 2. TEXT HIERARCHY

Raycast's text ladder is Pure White, Ash and Smoke. Smoke reads only 3.82:1 on the canvas and 2.84:1 on the selected surface, so the earlier restyle lifted it to `#8C8D8D`, the lowest gray at 4.5:1 on every muesli surface. That left Ash and the lifted Smoke only 1.21 times apart, so secondary and tertiary text read as one level.

The tertiary step cannot go lower, so the other two moved up. Primary becomes Pure White, as the style names it, and secondary sits between the two:

| Step | Before | After | Lowest on the six surfaces | Against the next step |
| --- | --- | --- | --- | --- |
| textPrimary | `#E6E6E6` | `#FFFFFF` | 15.15:1 | 2.07 times secondary (was 2.20) |
| textSecondary | `#9C9C9D` | `#B4B4B5` | 7.31:1 | 1.61 times tertiary (was 1.21) |
| textTertiary | `#8C8D8D` | `#8C8D8D` | 4.55:1 | |

The six surfaces are deep, base, raised, hover, primary and selected. A typed field value reads 3.33 times its placeholder. The full pair table is in the packet that made the change; the app's own WCAG formula is the source of every number.

---

## 3. ACCENT

The six saved accent presets stay as they are, and a saved accent keeps its exact fill. The Default accent, the one a user has with no preset chosen, stays Raycast's Electric Sky `#63A1FF`; black labels read 8.07:1 on it, and the derived accent text `#95BFFF` reads at least 6.22:1 on every surface and accent tint.

Two Raycast rules argue against a colored default, and they were weighed:

- Raycast draws its primary actions as neutral Mist `#E6E6E6` fills with Iron `#454647` labels and has no chromatic button. In muesli the accent also marks state: a switch that is on, the selected row, the current item and the keyboard focus ring. A gray default would leave those cues with luminance alone, which is the problem the removed Ultra Dark mode needed extra selection outlines for, and it would make the accent presets the only way to get a hue. The default stays blue; secondary and raised buttons already follow the neutral rule.
- Coral Pulse `#FF6363` is Raycast's one brand accent, and it stays out of every action color: muesli keeps red for recording, stop and destructive actions, so a coral primary button would read as one of those.

---

## 4. RAYCAST RULE LEDGER

Each rule of the Raycast `DESIGN.md` that could touch an app screen, with what muesli did. Applied means taken as written; adapted means taken with a change, and why; not applied means left out, and why.

### Color

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| Void Black `#040506` is the only page background | Applied | `backgroundDeep` |
| Ink `#07080A` for cards, Obsidian `#111214` for input wells, Graphite `#1B1C1E` for badge and form fills | Applied | `backgroundBase`, `backgroundRaised` (fields), `surfacePrimary` (badges, secondary buttons) |
| The interface is about 98 percent achromatic, with one accent | Applied | Neutral surfaces, borders and text; one accent role |
| Coral Pulse is a brand mark, never an action, link, icon or border color | Applied | Coral is not used anywhere; red stays the recording and destructive hue |
| Primary actions are neutral Mist fills with Iron labels; no chromatic CTA | Adapted | The accent keeps the primary button fill because it also marks state (section 3); secondary and raised buttons are neutral |
| Electric Sky appears only in hero artwork | Adapted | It is the Default accent, as section 3 explains |
| Text primary Pure White, secondary Ash, muted Smoke | Adapted | White, `#B4B4B5` and `#8C8D8D`: Smoke fails 4.5:1 and Ash sat 1.21 times from the lifted Smoke (section 2) |
| Hairline borders `#363739` define edges instead of shadows | Applied | `surfaceBorder` is white at 0.19, which is `#363739` over Ink |
| Ember Hush `#452324` coral-tinted surface | Not applied | muesli has no brand-anchored content block; a warm tint would read as the recording or destructive state |
| Info Blue and Success Green are washes, never status colors | Not applied | muesli's success, warning and destructive hues carry real states and are checked for contrast; renaming them would remove state cues |
| Placeholder text in Ash | Adapted | The placeholder is the tertiary step, so an empty field reads clearly dimmer than a typed value while keeping 4.5:1 |

### Shape and spacing

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| 8 px radius for buttons and inputs | Applied | `cornerMedium` is 8 (was 10); buttons and fields default to it (they used `cornerSmall`, 6) |
| 6 px radius for badges | Applied | `MuesliBadge` is a 6 point rounded tag on `cornerSmall` (was a capsule) |
| 16 to 20 px radius for cards | Applied | `cornerLarge` is 16 (was 14) and `muesliCard` uses it (it used `cornerMedium`); `cornerXL` stays 20 |
| 9999 px pills and circular icon containers | Applied as before | Capsule and circle control shapes already exist and are unchanged |
| 8 px spacing grid snapping to 8, 12, 16, 24, 40 | Not applied | muesli's 4 point grid (4, 6, 8, 12, 16, 20, 24, 32) serves dense app rows and 28 point targets; Raycast's grid is measured on a marketing page with 80 to 120 px section gaps |
| Card padding 24 px | Not applied | `muesliCard` leaves the inset to the page that knows its density, as before |
| Page max width 1200 px | Not applied | muesli's page columns (720 reading, 960 and 1240) are set for windows and zoom |

### Depth

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| No drop shadows on cards or panels | Applied | Cards keep no shadow |
| The "keyboard key" stack: white 5 percent inset top highlight, white 25 percent outer ring, black 20 percent inset bottom | Adapted | Secondary and raised buttons draw a 1 point white highlight at 10 percent (16 percent with Increase Contrast) along their top edge, Raycast's `rgba(255,255,255,0.1) 0 1px 0 inset`, instead of a black lip that did not read on near-black; cards keep their single hairline ring. The full three-layer stack was left out under the restrained-depth rule |
| Download buttons take a soft lift shadow | Adapted | Primary, success and recording buttons keep their 1 point darker lip and inset rim, the same lift without a blurred shadow |
| Glass navigation bar with a 48 px backdrop blur | Not applied | The sidebar is native, and the design rules forbid ornamental blur for its rendering cost |
| Hero gradient geometry | Not applied | It is the one place Raycast breaks its own system; an app screen has no hero |

### Type

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| Inter for all text | Not applied | Nunito Sans stays: it matches the muesli website, is bundled with its registration and caching, and every layout and test is measured in it. A second family would add font loading for a look the colors and shapes already carry |
| Weights 400 to 600, headings never shout with 700 | Applied | The page title is 26 semibold (was bold); the rest of the scale already sits at 400 to 600 |
| Slightly positive letter spacing at large sizes | Not applied | Tracking values are measured for Inter; on Nunito Sans they would loosen text the zoom already scales |
| Geist Mono for technical micro-labels and version strings | Not applied | Code and identifiers keep the system monospaced font, as the design rules say |
| SF Pro Text only for icon glyphs and numeric callouts | Applied as before | SF Symbols keep the system symbol font |
| Icons in Mist on dark surfaces | Not applied | Icons follow the text step of the row they sit in, so a disabled or secondary row dims its icon too |

### Components

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| Inset input field: dark well, 8 px radius, white text | Applied | `muesliField`: Obsidian fill, 8 point radius, white value, plus muesli's 3:1 edge and accent focus ring |
| Badge tag: Graphite fill, white text, 6 px radius, tight padding | Applied | The neutral `MuesliBadge` is Graphite with white text in a 6 point tag; status badges keep their hue tints |
| Ghost link: Ash text that turns white on hover | Not applied | muesli's quiet buttons and text buttons keep their fill feedback and 28 point targets |
| Edge-highlight card defined by a 1 px border | Applied | `muesliCard`: Obsidian fill, `#363739` hairline, 16 point radius |
| Selected row: a single coral highlight | Not applied | Coral is never an action or state color here; selection uses `surfaceSelected` and the accent |
| Focus | Not specified by Raycast | muesli's 2 point accent-text focus ring stays |

---

## 5. CONTRAST

Every pair was computed with the app's own WCAG formula. Text needs 4.5:1, a field edge and a non-text control 3:1, and accent text 6:1.

| Pair | Lowest |
| --- | --- |
| textPrimary on the six surfaces | 15.15 |
| textSecondary on the six surfaces | 7.31 |
| textTertiary on the six surfaces | 4.55 |
| borderStrong on raised, base and primary | 3.23 |
| Destructive, success and warning text on the six surfaces | 5.48 |
| onAccent on every preset and the default, with hover and pressed shades | 4.96 |
| accentText on every surface and accent tint, every preset and the default | 6.11 |
| Field value against its placeholder | 3.33 times |

No pair fails. The Amber and Green preset switch fills that stayed under 3:1 were Light-surface findings, and Light is gone.
