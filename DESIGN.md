---
name: Trọ Tốt
description: Warm, photo-led room discovery with coral actions and custom pill navigation.
colors:
  coral: "#D14630"
  cream: "#F0F2EA"
  white: "#FFFFFF"
  ink: "#1D2C26"
  muted: "#626A63"
  peach: "#FFE3CC"
  lime: "#E2F3A8"
  border: "#D9E0D4"
  error: "#B93836"
typography:
  display:
    fontFamily: "BeVietnam"
    fontSize: "30px"
    fontWeight: 600
    lineHeight: 1.18
    letterSpacing: "-1.2px"
  headline:
    fontFamily: "BeVietnam"
    fontSize: "28px"
    fontWeight: 700
    lineHeight: 1.15
    letterSpacing: "-0.8px"
  title:
    fontFamily: "BeVietnam"
    fontSize: "23px"
    fontWeight: 700
    lineHeight: 1.2
    letterSpacing: "-0.6px"
  page-title:
    fontFamily: "BeVietnam"
    fontSize: "28px"
    fontWeight: 700
    lineHeight: 1.15
    letterSpacing: "-0.7px"
  section-title:
    fontFamily: "BeVietnam"
    fontSize: "20px"
    fontWeight: 700
    lineHeight: 1.25
    letterSpacing: "-0.4px"
  section-body:
    fontFamily: "BeVietnam"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.45
  supporting:
    fontFamily: "BeVietnam"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.45
  card-title:
    fontFamily: "BeVietnam"
    fontSize: "18px"
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: "-0.5px"
  body:
    fontFamily: "BeVietnam"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.4
  button:
    fontFamily: "BeVietnam"
    fontSize: "14px"
    fontWeight: 600
  label:
    fontFamily: "BeVietnam"
    fontSize: "13px"
    fontWeight: 600
rounded:
  inset: "16px"
  field: "18px"
  compact-card: "24px"
  panel: "24px"
  photo-panel: "24px"
  chip: "26px"
  button: "26px"
  photo-card: "30px"
  sheet: "32px"
  navigation: "32px"
spacing:
  micro: "4px"
  tight: "8px"
  compact: "12px"
  content: "16px"
  control: "20px"
  page: "20px"
  section: "24px"
  navigation-clearance: "96px"
components:
  button-primary:
    backgroundColor: "{colors.coral}"
    textColor: "{colors.white}"
    typography: "{typography.button}"
    rounded: "{rounded.button}"
    padding: "13px 20px"
  button-outline:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    typography: "{typography.button}"
    rounded: "{rounded.button}"
    padding: "13px 20px"
  button-quiet:
    backgroundColor: "transparent"
    textColor: "{colors.ink}"
    typography: "{typography.button}"
    rounded: "{rounded.button}"
    padding: "13px 20px"
  field:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    typography: "{typography.body}"
    rounded: "{rounded.field}"
    padding: "16px"
  chip:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    typography: "{typography.label}"
    rounded: "{rounded.chip}"
    padding: "12px 16px"
  chip-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
    typography: "{typography.label}"
    rounded: "{rounded.chip}"
    padding: "12px 16px"
  photo-card:
    rounded: "{rounded.photo-card}"
  photo-panel:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.photo-panel}"
    padding: "16px"
  raised-card:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.panel}"
    padding: "24px"
  navigation:
    backgroundColor: "{colors.white}"
    rounded: "{rounded.navigation}"
    padding: "6px"
  navigation-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.lime}"
    rounded: "{rounded.sheet}"
    padding: "12px 6px"
---

# Design System: Trọ Tốt

## Overview

**Creative North Star: "A warm place to find home"**

Cream surrounds real room photographs, with dark green ink for reading and coral for primary actions. White inset panels keep listing facts legible over photographs. Peach and lime give small utility surfaces a friendly, distinct identity.

This records the implemented native Flutter system in `lib/ui/design_system.dart`, `kit.dart`, `app.dart`, `screens/home_screen.dart`, `screens/main_shell.dart` and shared widgets. Numeric dimensions in this document use portable `px` notation for Flutter logical pixels (dp), not physical device pixels. The user-confirmed world excludes Material and Material You; the implementation uses custom controls over Flutter widgets and Cupertino editing/navigation primitives.

**Key Characteristics:**

- Cream canvas, white information surfaces and restrained coral actions.
- Be Vietnam Pro typography with compact headings and readable Vietnamese text.
- Real room photographs, nested rounded panels and soft raised depth.
- Floating bottom navigation with a dark selected capsule and compact icon-only mode.

## Colors

Warm neutral surfaces carry dark typography; coral marks action while soft peach and lime distinguish utilities and selection.

The sidecar's synthesized tonal ramps are panel-preview metadata, not additional runtime color tokens. Its HTML/CSS snippets translate native geometry and feedback for browser previews; the bundled Flutter fonts and product photographs remain native application assets.

### Primary

- **Coral:** primary buttons, text cursor, notification badges and selected listing actions.

### Secondary

- **Peach:** the home filter action and default avatar surfaces.
- **Lime:** saved-room actions, the area-discovery panel and selected bottom-navigation content.

### Neutral

- **Cream:** application canvas and recessed fact panels.
- **White:** fields, cards, chips, bottom-navigation shell and photo information panels.
- **Ink:** primary text and dark selected chips/navigation.
- **Muted:** placeholders, addresses and supporting copy.
- **Border:** field outlines, compact listing borders and separators.
- **Error:** validation border and explanatory error text; a semantic state, not a decorative accent.

**The Dark Selection Rule.** Selected chips and the selected navigation capsule use ink; coral remains the primary action color.

## Typography

**Display and Body Font:** Be Vietnam Pro, registered as `BeVietnam` in Flutter. Bundled faces are regular, semibold and bold (400, 600, 700); the application does not declare a custom fallback stack.

### Hierarchy

- **Display:** the home opening line uses the display token. Its deliberate two-line composition is a home-screen treatment.
- **Headline:** the shared headline token has a larger sibling at 32 logical pixels with the same weight, tracking and line height.
- **Title:** shared screen/section emphasis uses the title token; header text also has an observed 19-pixel bold treatment and medium titles use 17-pixel semibold.
- **Card title:** featured room names use the card-title token, with a two-line limit and ellipsis.
- **Body:** the default app and field text use the body token. Supporting shared copy uses 13-pixel muted text.
- **Page and section:** AppScreenTitle uses page-title; AppSection and AppEmptyState use section-title. Their supporting copy uses supporting, while section-body records the shared AppType body style. These have slightly more breathing room than the legacy default body style.
- **Button and label:** sentence-case semibold action labels and field/chip labels use their corresponding tokens.

**The Vietnamese First Rule.** Reuse the bundled BeVietnam family and preserve accents, text scaling and wrapping when extending screens.

## Layout

The app is a vertically scrolling phone interface with safe areas and keyboard inset handling. AppLayout defines 20-pixel page gutters and 24-pixel section gaps; some photo-led home content retains 24-pixel gutters. The floating navigation shell has 16-pixel outer horizontal margins. Internal photo panels use 16-pixel padding; grouped sections use 20, and empty states use 24. Shared list rows use 16 horizontal and 12 vertical.

When AppPage has extendBody enabled and bottom navigation, the navigation overlays scrolling content rather than consuming an opaque bottom band. It supplies 96 pixels of bottom clearance through MediaQuery padding while the keyboard is closed; scroll views using AppLayout.pageInsets include that clearance and the safe-area inset. Keep the space outside the floating pill continuous with the page.

Each AppPage sets system-bar appearance from its actual background luminance: surfaces below 0.3 luminance receive light system icons; lighter surfaces receive dark icons. The cream pages therefore have dark icons and the dark gallery has light icons. The status-bar surface is transparent and the system navigation surface matches the route background.

Featured cards occupy the available content width on phones. Above an available content width of 520 logical pixels, the home carousel uses 380-pixel-wide cards. Its base height is 300 logical pixels, increasing by five times the extra scaled height of a 16-pixel text sample. Keep this as observed carousel behavior, not an application-wide breakpoint.

Shared buttons and chips have a minimum height of 48 logical pixels; icon buttons are 48 square. Bottom-navigation destinations have a minimum height of 52. Dialogs cap width at 420 and height at 80% of the viewport. Sheets cap height at 93%, follow keyboard insets and scroll their content as supplied by the screen.

## Elevation & Depth

The core system combines tonal nesting with soft raised depth. Shared AppPanel/AppCard and compact listing cards use the card shadow. Enabled primary buttons and circular icon controls use control depth. The bottom-navigation pill uses floating depth without an exterior border or surrounding band. White information panels remain inset within photos, and cream facts remain nested within white panels. Field outlines communicate editing state; they are separate from the shadow treatment of cards.

### Shadow Vocabulary

- **Card:** `0 6px 18px rgba(29,44,38,0.05098)`; shared panels, grouped sections and listing cards.
- **Control:** `0 4px 12px rgba(29,44,38,0.07059)`; enabled primary and icon actions.
- **Floating:** `0 12px 30px rgba(29,44,38,0.18824)`; the floating navigation shell.

The user requested frosted glass on 2026-12-10. `GlassPanel` is the bounded overlay material for floating navigation, map quick views and the gallery toolbar. It clips a 16-pixel backdrop blur to the surface radius, uses 84% white tint (78% ink in the gallery), and a subtle reflective sheen. The navigation retains one floating shadow and no exterior stroke. High contrast or accessible navigation switches to an opaque surface without blur. Reading cards and form fields stay opaque.

## Shapes

Fields are gently rounded rectangles; buttons and chips are pill-like. Panels use the panel and photo-panel radii, while large photo cards use the photo-card radius. Featured photo information is inset 8 logical pixels from the left, right and bottom. Its internal cream fact panel uses the inset radius. Circle silhouettes are reserved for icon actions and avatars.

The white bottom-navigation shell uses the navigation radius; its selected capsule and sheet top corners use the sheet radius. Shared buttons use AppRadii.button and shared cards use AppRadii.card. A dialog uses the photo-card radius. Sheets have rounded top corners and a short centered drag handle.

## Components

### Buttons

Rounded, direct actions. Primary is coral/white; outline is white/ink with a fine border; quiet is transparent/ink. All share button typography and the same minimum target size. Disabled buttons fade to 42% opacity. Circular icon buttons fade to 40% when disabled.

`AppTap` scales pressed content to 0.975 over 140ms with an ease-out cubic curve, and shows a 2-pixel ink focus outline. Enter and Space activate focused controls. Press scaling becomes immediate when disabled animations are requested. There is no ripple or ink splash. Disabled-opacity animation is independently implemented and is not documented as universally reduced-motion aware.

### Chips

White/ink at rest and ink/white when selected, using the chip radius and label typography. A selected chip exposes selected semantics. Segmented controls place equal-width chips inside a white container with 4-pixel padding and the button radius. Home's room types instead form a horizontal scrolling chip row.

### Cards / Containers

`AppPanel` is a raised white surface with the panel radius and card shadow. Compact room rows share card rounding and depth, with a clipped thumbnail and metadata at 12 pixels or above. `FeaturedRoomCard` is the signature: a full photo, a top category badge, a lime circular save action and an inset white information panel containing a cream facts strip. Listing names, prices, areas and addresses come from product data.

RoomCard stacks its photo above the facts below 320 pixels of internal width or above 1.5 text scale; wider cards keep a thumbnail and facts row. The save control sits over the photo and retains a 48-pixel action target. Actions grow with their labels instead of forcing a fixed button height.

### Inputs / Fields

The shared field uses white fill by default, a 1.5-pixel border, the field radius, body text and 16-pixel internal padding. Screens may override the fill with cream. A separate semibold label appears above the field with an 8-pixel gap. Placeholder text is muted and the caret is coral. Focus switches the border to coral; errors take priority, switching the border and helper copy to error color. Helper/error copy is 12 pixels.

### Navigation

Five destinations sit inside the raised white pill shell. At viewport widths of 360 logical pixels and above, the selected destination receives twice the flex width of an inactive destination, an ink background and lime icon/label; inactive destinations show only ink icons. Below 360, all five destinations receive equal width and show icons only, retaining the selected ink/lime treatment and full Vietnamese semantics labels. At a 320-pixel viewport each compact destination is 55.2 pixels wide, preserving the 48-pixel minimum target. The selected label in the wider layout is semibold at 12 pixels and can ellipsize. A coral unread badge sits on conversations when needed. Selection styling animates for 240ms with ease-out cubic, becoming immediate for disabled animations. Page push/back transitions use Cupertino routes.

Pull-to-refresh tracks only depth-zero vertical user-drag notifications. Refresh begins when accumulated pull exceeds 64 logical pixels and the scroll ends; nested carousels, horizontal gestures and programmatic scroll updates cannot initiate it.

### Page titles, empty states and grouped sections

AppScreenTitle pairs the page-title style with supporting text separated by 8 pixels. AppEmptyState presents a raised card, a peach circular icon, a section title, explanatory copy and an optional full-width action. Guest profile uses this pattern for sign-in, followed by grouped activity explanations. AppSection groups related facts under a section title with a 16-pixel content gap; listing previews group facts, costs, amenities and contact details. These patterns also align saved rooms, conversations and listing management.

Map attribution is a bottom-right 210-by-48-pixel content-sized surface with visible 12-pixel credit text and a 48-pixel action target; it must not expand to wash out the map.

### Sheets, dialogs and notices

Sheets and dialogs use cream backgrounds and the rounded geometry described above. Dialog content is padded by 24 pixels. Transient notices use an ink surface, white 14-pixel text, panel rounding and 18-pixel padding; they appear above the keyboard/safe area and announce through live-region semantics.

Dialogs constrain their complete scrollable content, including title and final actions, to the safe area above the keyboard. Filter headings scroll with their options. At text scales above 1.5, header actions move below the title. Conversation room context and error notices scroll with the message history, preserving space for the composer on compact screens.

## Do's and Don'ts

### Do:

- **Do** reuse cream, white and ink as the structural layers, with coral for primary actions and the defined card, control and floating shadows for depth.
- **Do** keep the photo, inset white panel and cream facts strip together when extending featured listing cards.
- **Do** reuse AppTap keyboard activation, visible focus, semantics and minimum action targets.
- **Do** preserve Vietnamese accents, text scaling, safe areas and keyboard-aware forms.

### Don't:

- **Don't** introduce Material or Material You widgets, themes, ripple effects or the Material icon font.
- **Don't** surround floating navigation with an exterior border or opaque band; use the defined floating shadow over the page.
- **Don't** invent room prices, listing claims or catalog labels to fill a layout.
- **Don't** use GlassPanel blur as the default shared-card treatment or reduce compact listing metadata below its current 12-pixel baseline.
