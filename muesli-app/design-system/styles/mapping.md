---
title: "Raycast style mapping"
description: "How the Raycast Style Reference maps onto muesli's one Dark appearance: the MuesliTheme color roles, the text hierarchy, the neutral accent, the rationed color ledger, the Inter type scale, the shape and depth rules, and a ledger of every Raycast rule as applied, adapted or not applied."
trigger_phrases:
  - "raycast style mapping"
  - "muesli style reference"
  - "dark theme role values"
  - "raycast rule ledger"
  - "muesli color ledger"
importance_tier: "important"
contextType: "reference"
version: 3.0.0.0
---

# Raycast style mapping

muesli has one appearance, Dark, and it takes its look from one measured Style Reference:

| Style Reference | Folder | Refero page |
| --- | --- | --- |
| Raycast, "midnight command center" | [`raycast/`](./raycast/DESIGN.md) | https://styles.refero.design/style/3b6a17f0-3bdf-418c-a95e-0b89e5a8b2f8 |

The folder holds the style's `DESIGN.md` and its `source.md`, with the original site, the preview picture and the capture date. Both are copies of the sk-design style library bundle; the edits are that each em dash became a colon, as this repository's writing rule asks, and a marked **Muesli extension** section at the end of `DESIGN.md` that records the colors muesli adds and the roles it gives Raycast's supporting washes.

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
| defaultAccent | #E6E6E6 |
| onAccent | #454647 |
| toggleAccent | #9C9C9D |
| joinAction | #E6E6E6 |
| joinActionSecondary | #CDCDCE |
| recording | #FF6363 |
| transcribing | #FFC531 |
| success | #59D499 |
| info | #56C2FF |
| destructiveText | #FF6363 |
| warningText | #FFC531 |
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
| defaultAccent | Mist, Raycast's one filled action color (section 3) |
| onAccent | Iron, the label on a Mist fill |
| toggleAccent | Ash, so a switch that is on is gray and its white knob still reads |
| joinAction | Mist: the join button is a primary action like any other |
| joinActionSecondary | Derived: Mist ten percent toward Iron, so the menu half of the split button reads as a second segment |
| recording | Coral Pulse, the brand accent, used for the live state |
| transcribing | Muesli extension: Signal Amber (section 4) |
| success | Success Green, given a status role by the Muesli extension (section 4) |
| info | Info Blue, given a status role by the Muesli extension (section 4) |
| destructiveText | Coral Pulse: Raycast's own app draws destructive actions in this red |
| warningText | Muesli extension: Signal Amber (section 4) |

---

## 2. TEXT HIERARCHY

Raycast's text ladder is Pure White, Ash and Smoke. Smoke reads only 3.82:1 on the canvas and 2.84:1 on the selected surface, so the earlier restyle lifted it to `#8C8D8D`, the lowest gray at 4.5:1 on every muesli surface. That left Ash and the lifted Smoke only 1.21 times apart, so secondary and tertiary text read as one level.

The tertiary step cannot go lower, so the other two moved up. Primary becomes Pure White, as the style names it, and secondary sits between the two:

| Step | Before | After | Lowest on the six surfaces | Against the next step |
| --- | --- | --- | --- | --- |
| textPrimary | `#E6E6E6` | `#FFFFFF` | 15.15:1 | 2.07 times secondary (was 2.20) |
| textSecondary | `#9C9C9D` | `#B4B4B5` | 7.31:1 | 1.61 times tertiary (was 1.21) |
| textTertiary | `#8C8D8D` | `#8C8D8D` | 4.55:1 | |

The six surfaces are deep, base, raised, hover, primary and selected. A typed field value reads 3.33 times its placeholder. The app's own WCAG formula is the source of every number.

---

## 3. THE NEUTRAL ACCENT

muesli has no chromatic accent. Raycast draws every filled action as a neutral Mist `#E6E6E6` fill with an Iron `#454647` label and says so twice: "the system has no chromatic CTA" and "most interactive surfaces are neutral light-gray buttons on dark". The accent role is therefore Mist, and everything drawn from it is gray or white:

| Drawn from the accent | What it looks like now |
| --- | --- |
| Primary buttons, the join split button, the new meeting button | Mist fill, Iron label |
| Selected rows, segmented control selection, tinted buttons | A Mist tint at 15, 21 and 27 percent over the surface, white text |
| Links, folder chips, sort and filter menus, "in 2 h" countdowns | `accentText`, which derives to Mist itself: it already reads 6.97:1 on every surface and tint |
| Keyboard focus ring | A 2 point Mist ring |
| Badge fills such as "New" | Mist darkened until white reads 4.74:1, a `#737373` gray |
| Switches that are on | Ash `#9C9C9D`, not Mist: a white knob on Mist would read 1.25:1, on Ash 2.74:1 |

The six accent presets and the Accent color row in Settings are gone. A saved config that still names a preset, or the old adaptive value, loads, keeps every other setting and is saved back without the `recording_color_hex` key; `MuesliNeutralAccentTests` proves it for all seven stored values.

The cue the old blue carried for state now comes from luminance and shape, as it does in Raycast: a selected row is lighter than its neighbours and keeps its rounded selection plate, a switch that is on is lighter and its knob moves, and the focus ring is the brightest edge on the screen.

---

## 4. COLOR LEDGER

The interface is achromatic. Color marks meaning and nothing else: live and recording state, a status, a destructive action, agent activity on screen, or a category tag. No plain control carries a hue. Every color the app draws:

| Color | Value | Source | Role in muesli | Never used for |
| --- | --- | --- | --- | --- |
| Coral Pulse | `#FF6363` | Raycast | Recording and live state: the recording dot, waveform, badge and stop button (dark ink label), the notch and floating indicator while live, the Vidshot capture dot, the top word of the Insights word cloud. Destructive labels and error text | Links, focus, selection, plain buttons |
| Signal Amber | `#FFC531` | Muesli extension | Transcribing and processing, warnings and "needs input" notices | Decoration |
| Success Green | `#59D499` | Raycast wash, status role by the Muesli extension | Done, connected, installed and granted states, their badges and dots, the screen capture menu bar dot | Any action button: the old green Join and Donate buttons are neutral now |
| Info Blue | `#56C2FF` | Raycast wash, status role by the Muesli extension | The computer-use cursor highlight and the edge of its pill, the "Computer use" notch title | Links, selection, focus |
| Mist | `#E6E6E6` | Raycast | Primary fills, accent text, focus | |
| Iron | `#454647` | Raycast | Labels on Mist | |
| Ash | `#9C9C9D` | Raycast | Switches that are on | |
| Smoke | `#6A6B6C` | Raycast | A storage category tag | Text (it fails 4.5:1) |

The storage usage bar on Settings is the one place that needs more than one category hue. It uses Info Blue, Success Green, Signal Amber and Coral for its first four categories and Mist, Ash and Smoke for the other three, so the bar stays mostly gray.

Ember Hush `#452324`, Electric Sky, Cobalt Edge and Deep Space are not used: muesli has no hero artwork and no coral-anchored content block.

---

## 5. TYPE

Text is Inter, bundled with the app (the six static faces of the Inter 4.1 release, OFL). `AppFonts` registers them and turns on tabular figures, so counters and timers keep their width. SwiftUI builds its fonts from the same AppKit faces.

| Token | Size | Weight | Raycast basis |
| --- | --- | --- | --- |
| title1 (page title) | 24 | 500 | heading-sm 24; "regular weight at large size is a signature" |
| title2 | 20 | 500 | subheading 20 |
| title3 | 18 | 500 | body-lg 18 |
| headline | 14 | 600 | card labels 13 to 14 |
| reading | 16 | 400 | body 16/400 |
| body | 14 | 400 | labels 14 |
| callout | 13 | 400 | nav labels 13 |
| caption | 12 | 400 | 12 |
| captionMedium | 12 | 500 | 12 |
| sectionHeading | 11 | 600 | eyebrow 11 |
| metadata | 11 | 500 | 11 |
| largeTitle | 32 | 600 | heading 32, never 700 |

---

## 6. RAYCAST RULE LEDGER

Each rule of the Raycast `DESIGN.md` that could touch an app screen, with what muesli did. Applied means taken as written; adapted means taken with a change, and why; not applied means left out, and why.

### Color

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| Void Black `#040506` is the only page background | Applied | `backgroundDeep` |
| Ink `#07080A` for cards, Obsidian `#111214` for input wells, Graphite `#1B1C1E` for badge and form fills | Applied | `backgroundBase`, `backgroundRaised` (fields), `surfacePrimary` (badges, secondary buttons) |
| The interface is about 98 percent achromatic | Applied | No control carries a hue; color marks meaning only (section 4) |
| Primary actions are neutral Mist fills with Iron labels; no chromatic CTA | Applied | `accent` is Mist and `onAccent` is Iron; the green join and Donate buttons are neutral (section 3) |
| Coral Pulse is the one brand accent, used sparingly | Adapted | Coral marks the live state and destructive actions, never a plain control; its other Raycast uses (logo, hero) do not exist in the app |
| Don't use multiple accent colors in the same surface | Adapted | The operator allowed a small rationed set: amber, green and blue mark status only, recorded in the Muesli extension of `DESIGN.md` |
| Electric Sky appears only in hero artwork | Applied | Not used |
| Text primary Pure White, secondary Ash, muted Smoke | Adapted | White, `#B4B4B5` and `#8C8D8D`: Smoke fails 4.5:1 and Ash sat 1.21 times from the lifted Smoke (section 2) |
| Hairline borders `#363739` define edges instead of shadows | Applied | `surfaceBorder` is white at 0.19, which is `#363739` over Ink; the sidebar is separated from the page by this hairline, not a split view divider |
| Ember Hush `#452324` coral-tinted surface | Not applied | muesli has no brand-anchored content block |
| Info Blue and Success Green are washes, never status colors | Adapted | The Muesli extension gives both a status role (section 4); they stay off every control |
| Placeholder text in Ash | Adapted | The placeholder is the tertiary step, so an empty field reads clearly dimmer than a typed value while keeping 4.5:1 |

### Shape and spacing

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| 8 px radius for buttons and inputs | Applied | `cornerMedium` is 8; buttons and fields default to it |
| 6 px radius for badges | Applied | `MuesliBadge` is a 6 point rounded tag on `cornerSmall` |
| 16 to 20 px radius for cards | Applied | `cornerLarge` is 16 and `muesliCard` uses it; `cornerXL` stays 20 |
| 9999 px pills and circular icon containers | Applied as before | Capsule and circle control shapes already exist |
| 8 px spacing grid snapping to 8, 12, 16, 24, 40 | Not applied | muesli's 4 point grid (4, 6, 8, 12, 16, 20, 24, 32) serves dense app rows and 28 point targets; Raycast's grid is measured on a marketing page with 80 to 120 px section gaps |
| Card padding 24 px | Not applied | `muesliCard` leaves the inset to the page that knows its density |
| Page max width 1200 px | Not applied | muesli's page columns (720 reading, 960 and 1240) are set for windows and zoom |

### Depth

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| No drop shadows on cards or panels | Applied | Cards keep no shadow |
| The "keyboard key" stack: white 5 percent inset top highlight, white 25 percent outer ring, black 20 percent inset bottom | Adapted | Secondary and raised buttons draw a 1 point white highlight at 10 percent (16 percent with Increase Contrast) along their top edge, Raycast's `rgba(255,255,255,0.1) 0 1px 0 inset`; cards keep their single hairline ring. The full three-layer stack was left out under the restrained-depth rule |
| Download buttons take a soft lift shadow | Adapted | Primary and recording buttons keep their 1 point darker lip and inset rim, the same lift without a blurred shadow |
| Glass navigation bar with a 48 px backdrop blur | Not applied | The sidebar is a plain column, and the design rules forbid ornamental blur for its rendering cost |
| Hero gradient geometry | Not applied | It is the one place Raycast breaks its own system; an app screen has no hero |

### Type

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| Inter for all text | Applied | Inter 4.1 is bundled and registered by `AppFonts`; Nunito Sans is gone (section 5) |
| Weights 400 to 600, headings never shout with 700 | Applied | Titles are 500, headlines and section headings 600, `largeTitle` 600 (was 700) |
| Type sizes 11 to 24 for an interface | Applied | The scale in section 5 uses only Raycast sizes |
| Slightly positive letter spacing at large sizes | Not applied | The positive tracking is measured at 56 px hero sizes; app titles stop at 24 |
| OpenType features `calt`, `kern`, `liga`, `ss03` | Adapted | Inter's defaults keep `calt`, `kern` and `liga`; muesli adds tabular figures for counters and leaves the `ss03` stylistic set off |
| Geist Mono for technical micro-labels and version strings | Not applied | Code and identifiers keep the system monospaced font, as the design rules say |
| SF Pro Text only for icon glyphs and numeric callouts | Applied as before | SF Symbols keep the system symbol font |
| Icons in Mist on dark surfaces | Not applied | Icons follow the text step of the row they sit in, so a disabled or secondary row dims its icon too |

### Components

| Raycast rule | Decision | muesli |
| --- | --- | --- |
| Neutral filled button: Mist fill, Iron label, 8 px radius | Applied | `.muesli(.primary)` |
| Inset input field: dark well, 8 px radius, white text | Applied | `muesliField`: Obsidian fill, 8 point radius, white value, plus muesli's 3:1 edge and a Mist focus ring |
| Badge tag: Graphite fill, white text, 6 px radius, tight padding | Applied | The neutral `MuesliBadge` is Graphite with white text in a 6 point tag; status badges keep their status hue tints |
| Ghost link: Ash text that turns white on hover | Adapted | Links and sort menus are Mist, one step below white, and keep muesli's fill feedback and 28 point targets |
| Edge-highlight card defined by a 1 px border | Applied | `muesliCard`: Obsidian fill, `#363739` hairline, 16 point radius |
| Selected row: a single coral highlight | Not applied | Coral means live here; selection is a Mist tint, as in Raycast's list rows |
| Focus | Not specified by Raycast | A 2 point Mist ring |

---

## 7. CONTRAST

Every pair was computed with the app's own WCAG formula. Text needs 4.5:1, a field edge and a non-text control 3:1, and accent text 6:1.

| Pair | Lowest |
| --- | --- |
| textPrimary on the six surfaces | 15.15 |
| textSecondary on the six surfaces | 7.31 |
| textTertiary on the six surfaces | 4.55 |
| borderStrong on raised, base and primary | 3.23 |
| Iron on Mist, at rest, hover and pressed | 5.89 |
| Iron on the join menu segment | 5.95 |
| accentText (Mist) on every surface and accent tint | 6.97 |
| White on the badge fill | 4.74 |
| Ash switch on the six surfaces | 5.52 |
| White knob on the Ash switch | 2.74 |
| Dark ink on coral, at rest and pressed | 5.22 |
| Coral destructive text on the six surfaces and red tints | 5.20 |
| Success Green text on the six surfaces and green tints | 7.60 |
| Signal Amber text on the six surfaces | 9.58 |
| Info Blue on the six surfaces | 7.61 |
| Field value against its placeholder | 3.33 times |

No pair fails. The knob is a shape on a moving control, not text, and it also carries the system's own shadow.
