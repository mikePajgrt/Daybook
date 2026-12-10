---
name: Daybook
description: A calendar for iOS and macOS that draws every event as a station on its calendar's line.
colors:
  midnight: "#0e1a3a"
  porcelain: "#f4f1ea"
  rail-dark: "#0a1430"
  rail-light: "#eae6dd"
  station-light: "#ffffff"
  outside-ink-dark: "#8f97ad"
  outside-ink-light: "#5b6278"
  outside-ink-dark-ic: "rgba(244, 241, 234, 0.85)"
  outside-ink-light-ic: "rgba(14, 26, 58, 0.85)"
  secondary-ink-dark: "rgba(244, 241, 234, 0.62)"
  secondary-ink-light: "rgba(14, 26, 58, 0.62)"
  secondary-ink-dark-ic: "rgba(244, 241, 234, 0.8)"
  secondary-ink-light-ic: "rgba(14, 26, 58, 0.8)"
  block-secondary-ink-dark: "rgba(244, 241, 234, 0.8)"
  block-secondary-ink-light: "rgba(14, 26, 58, 0.8)"
  block-secondary-ink-dark-ic: "rgba(244, 241, 234, 0.9)"
  block-secondary-ink-light-ic: "rgba(14, 26, 58, 0.9)"
  rule-dark: "rgba(244, 241, 234, 0.16)"
  rule-light: "rgba(14, 26, 58, 0.16)"
  rule-dark-ic: "rgba(244, 241, 234, 0.32)"
  rule-light-ic: "rgba(14, 26, 58, 0.32)"
  weekend-dark: "rgba(0, 0, 0, 0.18)"
  weekend-light: "rgba(14, 26, 58, 0.05)"
  switch-on-dark: "#8d909b"
  switch-on-light: "#0e1a3a"
  line-fallback: "#8f8f94"
  line-preset-red: "#ed4545"
  line-preset-orange: "#db660d"
  line-preset-amber: "#b88000"
  line-preset-green: "#1f9959"
  line-preset-teal: "#00999e"
  line-preset-blue: "#3b82ff"
  line-preset-violet: "#a85ced"
  line-preset-pink: "#e84d99"
typography:
  period-title:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "22px"
    fontWeight: 700
  bar-title:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 600
  title:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "22px"
    fontWeight: 700
  headline:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 600
  body:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "17px"
    fontWeight: 400
  day-number:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    fontFeature: "tnum"
  detail:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "15px"
    fontWeight: 400
  event-row:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 400
    fontFeature: "tnum"
  label:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 600
  micro:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "11px"
    fontWeight: 400
    fontFeature: "tnum"
rounded:
  line-end: "4px"
  block: "4px"
  symbol-cell: "8px"
  mark-tile: "17px"
  full: "9999px"
spacing:
  hairline: "1px"
  block-gap: "2px"
  cell-inset-compact: "3px"
  cell-inset: "6px"
  row-inset: "8px"
  panel: "12px"
  popover: "16px"
  sheet: "20px"
  gate: "32px"
  target: "44px"
components:
  station-mark:
    backgroundColor: "{colors.porcelain}"
    size: "7px"
    width: "3px"
  event-row:
    textColor: "{colors.porcelain}"
    typography: "{typography.event-row}"
    height: "17px"
    padding: "0 0 0 8px"
  span-line:
    textColor: "{colors.porcelain}"
    rounded: "{rounded.line-end}"
    height: "8px"
  interchange-circle:
    backgroundColor: "{colors.porcelain}"
    textColor: "{colors.midnight}"
    typography: "{typography.day-number}"
    rounded: "{rounded.full}"
    size: "22px"
  event-block:
    textColor: "{colors.porcelain}"
    typography: "{typography.label}"
    rounded: "{rounded.block}"
    padding: "2px 3px 2px 5px"
  now-line:
    backgroundColor: "{colors.porcelain}"
    height: "2px"
    size: "11px"
  rail:
    backgroundColor: "{colors.rail-dark}"
    textColor: "{colors.porcelain}"
    width: "248px"
  row-menu-button:
    textColor: "{colors.secondary-ink-dark}"
    width: "32px"
    height: "44px"
  add-row:
    textColor: "{colors.porcelain}"
    typography: "{typography.body}"
    padding: "0 0 0 32px"
  list-row:
    backgroundColor: "{colors.midnight}"
    textColor: "{colors.porcelain}"
    typography: "{typography.body}"
  button-ink-prominent:
    backgroundColor: "{colors.porcelain}"
    textColor: "{colors.midnight}"
    typography: "{typography.body}"
    rounded: "{rounded.full}"
  button-ink-bordered:
    textColor: "{colors.porcelain}"
    typography: "{typography.body}"
    rounded: "{rounded.full}"
  symbol-cell-selected:
    backgroundColor: "{colors.porcelain}"
    textColor: "{colors.midnight}"
    rounded: "{rounded.symbol-cell}"
    height: "44px"
  line-swatch:
    rounded: "{rounded.full}"
    size: "28px"
  interchange-mark:
    backgroundColor: "{colors.midnight}"
    rounded: "{rounded.mark-tile}"
    size: "76px"
---

# Design System: Daybook

## Overview

**Creative North Star: "The Midnight Transit Diagram"**

Daybook draws a calendar the way a network map draws a city. Each calendar is a line in its own colour, each event is a station dot on that line, an event that lasts a day or more is a horizontal line with rounded ends, and today is the interchange circle. The ground is one flat colour, midnight blue in the dark appearance and porcelain in the light one, and the two swap roles as ink. There is no brand accent: every line and fill belongs to a calendar. Categories, which cut across calendars, are told apart by symbol; a category may also have a colour, and then its events' titles and its symbol are written in it; if it says so, its events' lines and fills are hatched in the calendar's colour and its own.

The system is dense and quiet. Month rows take the height of their fullest day, time-grid strips grow with their lanes, and no day ends in a count of hidden events. Type is the system face at Dynamic Type text styles with tabular figures; it condenses only when a column or a single word cannot fit, and at accessibility sizes the grids give way to full-width agenda rows. Structure comes from hairlines and one step of tonal depth between ground and rail. Controls, bars, sheets and menus are the platform's own (Liquid Glass on iOS 26 and macOS 26), tinted with ink.

This record describes the SwiftUI build on branch m5-search-polish (commit eea22db); the Widgets component was recorded on branch m7-widgets (commit 77a4907). Sizes are points at the default text size; most scale with Dynamic Type. In the frontmatter a `-dark` / `-light` suffix names the two appearances of one adaptive token, and `-ic` names its value under Increased Contrast. Evidence: iPhone and iPad portrait captures in `.impeccable/review/` from one build; the Settings alerts section in `.impeccable/review/settings/` (iPhone simulator, every state, light, dark, graphite and AX extra large); the widget faces from the debug gallery on the iPhone simulator in `.impeccable/review/widgets/` and rendered on the Mac by the app tests in `.impeccable/review/widgets/mac/` (see Widgets for what those pictures do not show). The Mac has not been captured since milestone 1 and iPad landscape never; statements about them describe what the code does and are marked as not visually verified.

**Key Characteristics:**
- Two grounds, one ink each, swapped between appearances; no brand accent.
- Calendar colour appears only as line (3 pt segment, 8 pt horizontal line, a coloured checkbox, a swatch) and as the tinted fill of a time-grid block; a category's colour as event titles and its symbol, and as the second colour of a hatched shared line.
- One mark everywhere an event stands for itself: the station mark (month row, block, agenda, day sheet, detail, search).
- Every event is on screen; rows grow, strips grow, views scroll.
- System type, tabular figures, condensed width only when a column or a single word cannot fit.
- Hairlines and one tonal step instead of shadows and cards.
- Platform controls, platform motion, ink tint.

## Colors

A two-colour world: midnight and porcelain carry every surface and almost every word; the calendars bring the lines and fills, and coloured categories the titles of their events.

### Primary
- **Midnight** (`midnight`): the ground of the dark appearance and the ink of the light one; fill of the interchange circle in light.
- **Porcelain** (`porcelain`): the ground of the light appearance and the ink of the dark one; fills station dots and the interchange circle in dark.

### Neutral
- **Deep Rail** (`rail-*`): one step deeper than the ground. The sidebar, the day view's month navigator panel, the search results backdrop, and the backdrop of every list-style sheet (day sheet, calendars sheet, editors); their rows sit on it in the ground colour. The event detail (popover and sheet) is on the ground itself.
- **Station White** (`station-light`): the station dot in the light appearance, where porcelain on porcelain would vanish.
- **Secondary Ink** (`secondary-ink-*`): ink at 62%, 80% under Increased Contrast. Times, weekday names, hour labels, account headers, supporting lines, switched-off rail rows, row menu buttons, category symbols after titles.
- **Block Secondary Ink** (`block-secondary-ink-*`): ink at 80%, 90% under Increased Contrast. Time, place and category symbols inside an event block.
- **Outside Ink** (`outside-ink-*`): day numbers of the neighbouring month (never its events); opaque, 4.5:1 on the ground. Under Increased Contrast, ink at 85%.
- **Rule** (`rule-*`): ink at 16%, 32% under Increased Contrast, 1 pt.
- **Weekend Tint** (`weekend-*`): a veil over Saturday and Sunday in the month, the time grid and the agenda.
- **Switch On** (`switch-on-*`): the "on" track of every switch. Ink in light; in dark an opaque grey (ink thinned to 55% over midnight), because a porcelain track would leave the white knob at 1.13:1. Holds the knob at 3.2:1.

### Calendar lines (user data)
Line colours are not tokens; they come from the system calendar store and the user can set any colour. The system owns the rules applied to them and the eight presets it offers first.

- **Line presets** (`line-preset-*`): red, orange, amber, green, teal, blue, violet, pink. Each keeps 3:1 on both grounds. The first row of the colour picker; the system colour picker follows.
- **Line fallback** (`line-fallback`): an event whose calendar cannot be resolved.
- **Line adjustment.** Every calendar colour is drawn through `Theme.line`: if it holds less than 3:1 against the ground on screen (4.5:1 under Increased Contrast), its OKLab lightness moves toward black (light ground) or white (dark ground) just far enough; hue is kept, chroma drops only where sRGB runs out. A colour that already holds is drawn as chosen. Menu swatches use the same adjusted colour.
- **Block fill.** The adjusted line mixed 22% into the ground in OKLab, then turned to the line's own hue with at least 0.045 OKLab chroma. Lightness comes from the mix, hue from the line, so a warm colour does not go grey on midnight and every chromatic calendar's fill is recognisably its own. Greys (chroma under 0.04) keep the plain mix. Opaque.
- **Passed fills.** The block of an event that has passed uses the same rule at half strength: 11% mix, 0.0225 chroma floor. A span line that has wholly passed is the adjusted line mixed 50% into the ground in OKLab, opaque; under Increased Contrast it keeps the full line.

### Category colours (user data)
A category has no colour (`nil`, "Bez barvy") or one chosen from the same eight presets or the system colour picker. Stored as "#rrggbb" in `CategoryRecord.colorHex` (CloudKit `CD_colorHex`), synced with the category.

- **Which colour.** An event has one category; its title takes that category's colour. No category, or one without a colour: the title is drawn as before.
- **Title adjustment.** Never drawn raw. The line adjustment, with the text threshold, against the surface the title sits on: 4.5:1, 7:1 under Increased Contrast. On the ground (month, span titles, agenda, day sheet and search rows) it holds on the weekend veil too; in a block it holds on that block's Own Hue Fill (or its passed fill). Where even white or black cannot reach 7:1 (light fills in grey dark themes) it goes as far as the surface allows. Hue is kept.
- **Symbol.** The category's SF Symbol takes the colour through `Theme.line` (3:1, 4.5:1 under Increased Contrast) in the rail row, the category editor's name row, the detail's category row and the event's category choice. Symbols after titles and in supporting lines stay in secondary ink.
- **Shared line.** A coloured category may also override its events' calendar colour ("Šrafovat čáru barvou kategorie", `CategoryRecord.overridesCalendarColor`, CloudKit `CD_overridesCalendarColor`). The flag counts only while the category has a colour; it is kept when the colour is removed.

**The Shared Line Rule.** When an event's category overrides the calendar's colour, everything drawn in the calendar's colour for that event is hatched: the 3 pt line of its station mark, the station ring, the span line (stub and run) and the event block's left-edge line and fill. 45° bands rising to the right, equal width, alternating the calendar's colour and the category's, hard edges, no gap, no third colour, no transparency. Bands are 3 pt across on lines and rings, 6 pt in block fills (quieter behind text). Line and ring of one mark are cut from one set of bands laid over the line's frame, so they register. Each band colour follows the rule of its role: on lines and rings both through `Theme.line`; in a block both as the Own Hue Fill (passed: both as the passed fill); a wholly passed span line both as the passed mix (full under Increased Contrast). A passed station stays hollow. Text on a hatched block holds its contrast on both bands' fills: the title is adjusted against both; block secondary ink, a fixed ink, holds 4.5:1 on the fill of every preset. What stands for the calendar itself stays its plain colour: the rail checkbox, picker dots and menu swatches, the colour picker, and the detail's calendar row. Drawn with two filled `Shape`s of parallelogram bands (`HatchBands`, `HatchPaint`), masked to the mark; no canvas, no image.

### Named Rules
**The Line Is the Only Colour Rule.** Hue as a line or a fill means "this calendar"; hue on an event title or a category symbol means "this category"; a line or fill hatched in two hues means "this calendar, shared with this category" (The Shared Line Rule); nothing else takes a hue. Selection, today, the current time, search matches and filter state are drawn in ink, weight or symbol. The only other hue is the platform's destructive and error red on delete actions and form errors.

**The Title Contrast Rule.** A title in a category's colour holds 4.5:1 (7:1 under Increased Contrast) against the surface it is drawn on, by OKLab lightness alone; a passed one 3:1 (4.5:1).

**The Three to One Rule.** Every calendar line holds 3:1 against the ground in the appearance on screen, 4.5:1 under Increased Contrast, by lightness alone; hue never changes.

**The Own Hue Fill Rule.** A calendar colour used as a fill is mixed 22% into the ground in OKLab and given at least 0.045 chroma in the line's hue. Never transparency, never an sRGB mix, never full strength.

**The Passed Station Rule.** An event has passed when its end is at or before now (a zero-length event when its start is), and an all-day event when its last day is before today; an event in progress has not passed. It is drawn by hollowing the station (the ring and the line stay at full strength, the centre shows the surface behind it) and stepping the title to secondary ink, never by a hue, a grey wash or a veil over the cell. A title in a category's colour steps back in its own hue: the adjusted colour mixed into its surface in OKLab at the secondary-ink strength (62%, 80% under Increased Contrast; 80% and 90% in blocks), turned back to its own hue, then lightened or darkened only as far as it needs to hold 3:1 (4.5:1 under Increased Contrast). The hollow station stays the main carrier of "passed". Passed blocks take an 11% fill with a 0.0225 chroma floor; a wholly passed span line is mixed 50% into the ground. That span line is the one stated exception to The Three to One Rule, and only outside Increased Contrast, where it stays at full strength.

**The Colour Plus Name Rule.** A calendar is never identified by colour alone: rail rows, picker rows, the detail's calendar row, day-sheet and search rows, and VoiceOver labels carry its title beside its colour. A category's colour never replaces its symbols and names, which stay where they were; VoiceOver labels of events do not mention colour.

## Typography

**Display Font:** SF Pro, the system face (no bundled fonts)
**Body Font:** SF Pro, the system face
**Label/Mono Font:** none; figures use the system face's tabular figures

**Character:** One family doing everything, differentiated by weight, width and opacity. It reads as signage: short labels, aligned figures, no decoration.

### Hierarchy
All roles are Dynamic Type text styles unless stated; sizes are the iOS defaults.

- **Period title** (bold 22 pt, fixed; Mac toolbar): the period, then the year in regular weight and secondary ink. Not visually verified on Mac.
- **Bar title** (headline, semibold 17 pt; iPad bar, growing only to xxLarge): the period in its longest form that fits. On iPhone the navigation bar's inline title, short form.
- **Title** (bold, title2): the event name in the detail, the first-run headline. Title3 for the editor's title field (semibold), the agenda's day number (bold) and the Mac rail's "Daybook" (bold).
- **Headline** (semibold, 17 pt): the navigator's month name; "Dříve" above past search results.
- **Body** (regular, 17 pt): rail names, add rows, form rows, titles in the day sheet, agenda and search.
- **Day number** (semibold callout 16 pt; footnote 13 pt in columns under 130 pt): tabular, month cells and grid headers.
- **Detail** (regular subheadline 15 pt): supporting lines in the detail, day sheet and search rows; search day headers.
- **Event row** (regular caption 12 pt; caption2 11 pt and condensed under 130 pt; subheadline on Mac): time and title in a month cell.
- **Label** (semibold caption 12 pt): weekday header, block titles, section labels in the detail. Sentence case, no tracking.
- **Micro** (regular caption2 11 pt, tabular): hour labels, time and place in a block. Semibold for the title set into a span line.

### Times
One time format per locale, from `TimeText`: the locale's hours and minutes ("8:30" in Czech, "08:30" in British English) on the hour axis, in rows, blocks, the detail and search. A range is two times joined by an en dash with no spaces ("13:00–14:30"); an event crossing midnight writes each end with its date, joined by a spaced en dash.

### Named Rules
**The Tabular Figures Rule.** Every number that sits in a column uses tabular figures. In a month row the time is right-aligned in a slot as wide as "00:00", so titles share one left edge.

**The No Broken Words Rule.** Text never breaks inside a word. Rail names, add rows and block titles wrap between words; a title that cannot wrap holds one line with a tail ellipsis; a block's time shows as a range, then a start, then not at all; a place shows only if its first word fits.

**The Condense Only When a Word Cannot Fit Rule.** Grids condense as a whole below 130 pt columns. A wrapping name condenses only when its longest single word is wider than its column; otherwise it stays at standard width and wraps.

**The Weight Not Colour Rule.** Emphasis inside text, such as the matched letters of a search, is semibold, never a hue.

## Layout

**Shell, regular width (iPad; Mac by code).** A split view: the rail at 248 pt (220 to 320) and the calendar in the detail column. iPad bar, leading to trailing: the period title, the filter indicator when the rail is hidden, then back / Today / forward, the view switcher, search and a plus. The bar is measured, not guessed, and chooses the first arrangement that fits in this priority: the longest title form (full weekday and month down to numerals), then the filter's longest form ("Skryto: N", then the count, then the symbol), then the switcher as a segmented control, then a menu titled with the view and an up-down chevron, then the menu without the chevron. While any category is marked hidden, an eye follows the filter (its width is reserved in the same measurement). The plus is always icon-only on iPad. While search is open the period controls leave and the title reads "Hledání". Mac: a fixed 22 pt title item, a "Skryto: …" chip (the hidden item's name when one, the count when several), segmented switcher, the eye while a category is hidden, search, and "Událost" with a plus; the toolbar is opaque ground. Mac and iPad landscape are not visually verified.

**Shell, compact width (iPhone).** Top bar: the calendars button, the title, back / Today / forward. Bottom bar: segmented switcher, search, plus; while a category is hidden, the eye before search, and at accessibility sizes the switcher then becomes the view menu so search and the plus keep their room. The calendars and categories list rises as a sheet (medium and large detents). While a filter hides anything the calendars button becomes the filter symbol.

**Hidden categories eye.** A plain bar button, shown only while some category is marked hidden: `eye.slash` while their events are kept off the calendar, `eye` while it shows them. Not remembered; every launch starts closed. VoiceOver hears "Události skrytých kategorií" with "skryté" or "zobrazené"; the pointer, the action and ⇧⌘. (also in the View menu). Search ignores it.

**Filter indicator.** iPad with the rail on screen: the filter symbol and count at the rail's top; with the rail hidden: beside the title, tapping it opens the rail. VoiceOver and the pointer get the names ("Skryté: Práce a Porady").

**Rail.** A list: the day view's month navigator first when the day has no room for it beside itself, then calendars grouped by account, "+ Nový kalendář", then the categories section ending in "+ Nová kategorie" and the storage line. Rows share one trailing column: calendar locks and category menu buttons centre on one line (the menu symbol drawn 32 pt wide, 10 pt into the trailing inset; 44 pt target).

**Month.** A weekday header over seven equal columns with no gutters. A week row is the day number (28 pt) plus one 17 pt row per lane of its fullest day plus a 6 pt foot. Spare height is shared in proportion to need. Spans sit in shared lanes under the day numbers; timed events stack below. The month is one continuous scroll of the focused month and three either side; the title and the outside ink of day numbers follow the month owning most of the viewport. Events are drawn alike in every month: grey on an event means only that it has passed. iPhone opens on today's week.

**Time grid (week and day).** A 46 pt hour gutter, 52 pt per hour, day columns never under 110 pt; week shows seven (three on iPhone) and pages a day at a time when fewer fit, the gutter staying. Blocks are never shorter than half an hour; overlaps share the column with 2 pt gaps. All-day lanes 20 pt above the grid, growing with their lanes; in paged columns each label slides to the visible edge. The grid opens one hour before now on today's period, 7:00 otherwise. Regular width: a 300 pt month navigator on the rail colour beside the day when the day keeps 400 pt.

**Accessibility sizes.** The time grid always, and the month when its columns are under 130 pt, become the agenda: one full-width row per day, a 64 pt column with the day number (34 pt interchange circle for today) and weekday, then each event with its station mark, title, time and its category's name. Rail rows move captions and locks under the name and the menu button to the checkbox's line; bars over scrolling lists become opaque.

**Insets.** Cell content 6 pt (3 pt narrow); event rows 8 pt (4 pt narrow); panels 12 pt; popover content 16 pt (popover 360 pt wide, up to 560 tall); sheet content 20 pt; first-run screen 32 pt around a 440 pt measure.

**Targets.** 44 pt on touch: swatches, symbol cells, navigator days, day headers, row menu buttons, the day number's hit area on iPad. iPhone: a tap anywhere in a month day opens its sheet. iPad: a tap on an event opens its detail popover, the day number opens the day view, a double tap on empty space creates an event. Mac: a click marks an event at once (one marked event in the app) and a double click opens its detail popover; Return opens the marked event, Esc or a click on empty space clears the mark; a click on the day number (month, week header) opens the day view after the double-click interval, and a double click on it or on a day's empty space creates an event that day (in the time grid at the half hour under the pointer).

### Named Rules
**The Nothing Hidden Rule.** A day shows every event of its enabled calendars and categories. Rows grow, strips grow, views scroll; no cell ends in "+3 more", a dot or a count. When a filter hides something, the shell says so. The one exception is a widget, which has a fixed size: when its events do not fit, its last row says how many more there are ("Ještě 3 události", secondary ink) and opens that day in Daybook; the lock-screen agenda shows at most three rows and no count. Nowhere else.

**The Rows Before Columns Rule.** When columns cannot hold a title at the current text size, the layout becomes full-width rows. It does not shrink type and it does not drop events.

**The Title First Rule.** Where a bar must give way, the period title keeps its longest form first; controls take compact forms before the title shortens.

## Elevation & Depth

Flat. The build declares no shadow. Depth is one tonal step: rail and list-sheet backdrops are deeper than the ground, and their rows return to the ground colour. Everything else is separated by 1 pt rules.

Sheets, popovers, bars, menus and bar buttons use the platform's own material (Liquid Glass) and are not restyled, except that sheet backgrounds are set to the rail or ground colour and some bars are made opaque (the Mac toolbar, the agenda's bar, list sheets at accessibility sizes) so text never blurs through them.

### Named Rules
**The One Step Rule.** There are two surface levels, ground and rail. A new surface is one of them; it does not introduce a third tone, a gradient or a shadow.

## Shapes

The geometry is a diagram's: straight segments, true circles, small radii only where a line ends.

- **Lines** are square-cut: 3 pt wide vertically, 8 pt tall horizontally. A span line's ends round (4 pt) only where the event really starts or ends.
- **Stations** are 7 pt circles with a 1.5 pt ring in the line colour, overhanging the 3 pt line.
- **The interchange** is a filled ink circle around today's number (22 pt month, 26 pt grid header, 32 pt navigator, 34 pt agenda and medium widget, 20 pt widget headings) and, at 11 pt with a 2 pt ground ring, at the head of the now line.
- **Today's cell** in the month is outlined in ink: a square-cut 1.5 pt line (2 pt under Increased Contrast) inside the cell's edges, drawn above the rules and the span lines, with the interchange circle 3 pt inside its top-leading corner. No tint, no hue.
- **Selection** is an ink ring (1.5 pt in the navigator, 2 pt round a chosen swatch), or, in the symbol grid, an ink-filled 8 pt rounded cell with the symbol reversed out.
- **A marked event** (Mac) is an ink ring with 4 pt corners, 1.5 pt (2 pt under Increased Contrast): round a month row or span line 3 pt in from the cell's rules (1 pt narrow), open where a span runs on into the next week; along a block's edge over its fill and under its station; 4 pt outside an agenda row. Ink only, never a hue or a fill, so it holds on passed and hatched events; VoiceOver reads it as selected.
- **Blocks** are rectangles with 4 pt corners.
- **The interchange mark** sits on a midnight tile with the platform's continuous icon corner (17 pt at 76 pt) and a rule-coloured hairline.
- Grouped sections, sheets, buttons and bar controls keep the platform's own shapes (capsule buttons, inset rounded list sections).

## Components

### Station Mark
The signature. A 3 pt piece of the calendar's line with a 7 pt station dot centred on it. It stands for an event in month rows, the agenda, the day sheet, search results, and the detail's calendar row (22 pt tall there); in a block the dot sits 4 pt from the top. A passed event's station is hollow (see Passed Stations). On a shared line the 3 pt line and the ring are hatched (The Shared Line Rule); the station white centre is not.

### Event Row
One 17 pt line: station mark, time in secondary ink (in the "00:00" slot), title in ink (or its category's colour), then the event's category symbol when title and symbol fit together. Inset 8 pt, gaps 6 pt; under 130 pt columns inset 4 pt, gaps 4 pt, no time, condensed type. Rows on days of the neighbouring month are drawn the same; only a passed event steps back.

### Span Line
An all-day or multi-day event: a short stub (10 pt, 6 pt narrow), the title set into it in semibold micro type with the category symbol when it fits, then the line runs on to the event's end. A one-day event is the stub and title alone. On a shared line stub and run are hatched, each from its own origin; the title between them hides the seam.

### Event Block
A timed event in week and day: the line down the left edge (inset 2 pt) with a station dot at the top, on the Own Hue Fill. Title semibold label in ink (or its category's colour, held against this block's fill), wrapping between words as many lines as the block holds; time and place in micro type and block secondary ink, the category symbol after the time where both fit. Condensed as a grid, not per block. On a shared line the left-edge line and ring are hatched at 3 pt and the fill at 6 pt in both colours' Own Hue Fills; the title holds on both.

### Now Line
On today's column: an 11 pt interchange circle and a 2 pt ink line, updated every minute. The month has no now line: its rows take their height only from events, so today's cell splits into passed and upcoming rows by the passed treatment alone.

### Passed Stations
An event that is over (The Passed Station Rule) keeps its place and its line; only its station and title step back.
- **Month row, agenda, day sheet:** hollow station, title in secondary ink (a coloured title steps back in its hue, see The Passed Station Rule), time and category symbol unchanged. The same on a day of the neighbouring month, whose events are otherwise in full ink: there only the day number takes outside ink, so the neighbouring month (day numbers) and the past (events) stay distinct.
- **Span line:** wholly passed, the line is the 50% passed mix and the title is in secondary ink; under Increased Contrast only the title changes. A span still in progress is unchanged.
- **Event block:** hollow station, title in block secondary ink (still semibold), the passed 11% fill; the left-edge line stays at full strength. Text holds 4.5:1 on it. A hatched block takes both colours' passed fills.
- **Clock:** demo mode judges against its fixed time; otherwise the app checks at each minute and on return to the app, and redraws only when an event actually changed state. No animation.
- **Unchanged:** search (past days already sit under "Dříve"), the detail, the navigator, day numbers, VoiceOver labels.
- **Light appearance:** station white on porcelain is close to the ground, so a hollow station reads more weakly than in dark; the secondary-ink title carries the difference.

### Rail Rows
- **Calendar:** a large checkbox symbol (filled square with check when on, empty square when off) in the calendar's adjusted line colour, the name in ink (secondary ink when off), "sdílený" under it in caption, a lock in the trailing column for read-only calendars. One tap toggles; the context menu offers show only, show all and change colour.
- **Category:** the checkbox in ink (secondary when off), the category's symbol in a 22 pt column (in the category's adjusted colour when it has one, on or off; otherwise ink, secondary when off), the name wrapping between words in ink, and a `ellipsis.circle` menu button in secondary ink in the trailing column offering rename, change symbol, change colour, "Skrytá", show only, show all and delete (the same items as the context menu). A category marked hidden carries an `eye.slash` in secondary ink after its name, on or off. "Bez kategorie" has the same columns and no menu.
- **Add row:** a plus in a 24 pt column, 8 pt gap, the title in its own column wrapping between words, in ink.
- **Not saved:** when categories cannot sync, a warning row at the top of the categories section (and atop the category editor): a filled triangle and a semibold title in ink, the advice in secondary ink. It replaces the sync footer.

### Category Symbols
An event has at most one category. After a title (month row, span, block, search row) its SF Symbol is drawn filled, in secondary ink (block secondary ink in blocks), whatever the category's colour, only when title and symbol fit whole; it never takes room from the title. In full-width rows (agenda, day sheet) symbol and name are written together as a supporting line in secondary ink; in the detail and the category choice the symbol takes the category's colour (see Category colours) and the name stays ink. Older data may store several categories on one event; it is resolved on read (the occurrence's own before the series', then the first in sidebar order) and nothing is deleted until the event's category is next chosen.

### Interchange Circle
Today's number reversed out of a filled ink circle. On a calendar surface nothing else is a filled ink shape.

### Month Navigator
A small month drawn in the system's marks: 32 pt cells (44 pt targets on touch), today in the interchange circle, the shown day in an ink ring, both bold; neighbouring days in outside ink; chevrons page the month. Beside the day on its rail-coloured panel, or at the top of the rail.

### Search Results
Results grouped by day on the rail backdrop, rows in the ground colour; upcoming days first, then past days under a "Dříve" heading. A row: station mark, title (in its category's colour when it has one) with matched letters in semibold, the time (or "Celý den", or both dates), the place, a matched fragment from a note or attendee after a small symbol (one line, tail ellipsis), then the calendar's name and the category symbol, all supporting lines in secondary ink. A switch above the results includes switched-off calendars and categories; with no results, the empty state offers it as a bordered ink button.

### Widgets
Two widget kinds, from one extension on iOS, iPadOS and macOS. They draw the app's diagram at a glance size; what they show follows the app's visibility (switched-off calendars and categories, hidden categories, hidden called-off meetings never appear) and comes from the snapshot the app writes.

- **"Příští událost"**: the lock-screen rectangle, the line above the clock ("Řádek") and the circle ("Kulatý") on iPhone and iPad; the small size on the home screen and the Mac. The next event is the nearest timed event today that has not started, else the one in progress that started last, else tomorrow's first, else "Nic v plánu" (the circle "–"). All-day events are never "next".
- **"Agenda"**: the lock-screen rectangle ("Dnešní agenda") on iPhone and iPad; medium and large everywhere. On the lock screen, today's timed events that are not over and nothing else; only when none is left (none today, or all over) its all-day events, never the two together; "Nic v plánu" when there are neither. Medium: today's timed events that are not over, then the all-day ones; when rows run out timed events win, and the all-day rows that fit are drawn first, as in the app. Large: today (always headed, "Nic v plánu" when empty) and up to six more days, empty days left out.

**Faces.**
- *Small*: today's interchange circle (20 pt) and weekday, then the next event as a block beside a stretched station mark: when in caption secondary ink ("13:00–14:30", "Teď, do 14:30", "Zítra 8:00", shortened rather than cut), the title in semibold subheadline (two lines, in its category's colour), the place in caption secondary; then one or two more rows and the count. One tap target: the next event, or today.
- *Medium*: a column with today's interchange circle (34 pt, bold title3 number) over the abbreviated weekday, 12 pt gap, then rows. The column opens today; each row its event; the count today.
- *Large*: days under headings (interchange circle for today, the bold number in a slot as wide for other days, then "Dnes", "Zítra" or the weekday in semibold caption; 8 pt between days, 3 pt between rows). Headings open their day, rows their event, the count the first day it covers.
- *Lock rectangle, next event*: a stretched station mark beside the time (headline, accentable), the title (body, up to two lines) and the place (caption, secondary).
- *Lock rectangle, agenda*: up to three rows in footnote, no count.
- *Line and circle*: "13:00 Návrh API" (the system sets the line's font); the circle the start time in semibold title3, "Teď" or "Zítra" over it when it is not later today, hours over minutes when one line does not fit. No ring: a ring reads as a gauge.

**Row.** Caption type (footnote on the lock screen): the station mark, the start time right-aligned in a "00:00" slot in secondary ink with tabular figures, 6 pt gaps, the title in ink or its category's colour on one line with a tail ellipsis, the category symbol after it when both fit (secondary ink of the face's ink). An all-day row is drawn as the app's Span Line: a stub of the event's line (8 pt tall, 4 pt rounded start only where the event starts that day, hatched on a shared line) across the mark and time columns, then the semibold title, so every title in a face shares one left edge. The station and stub grow with the text up to twice their size. A passed event keeps the Passed Station treatment, though the content rules leave only events that are not over.

**Count row.** "Ještě N událostí" (plural forms from the catalog; "1 more event" in English) in caption secondary ink, starting at the titles' edge with no station, wrapping between words. It appears only when something did not fit. This is the widgets' exception to The Nothing Hidden Rule.

**Fitting.** As many rows as the size and the text size allow, chosen by trying the fullest layout first; type never shrinks. The small face gives up, in order: the rows after the next event (the count takes their place), the place, the title's second line, the heading. Lock faces drop the place, then the title's second line; the next event's last form is one line, and the time comes first in it: the short time with the whole title, then with as many whole words as fit and "…", then the time alone ("13:00", "Teď", "Zítra 8:00", then "Zítra"); the title never shows without its time, and VoiceOver still reads both whole. At accessibility sizes the lock agenda keeps titles whole: fewer rows, then the first event alone with its time under its title, and only then one cut row. On the lock screen the text grows no further than accessibility size 2 (AX2): beyond it the rectangle and the circle have no line left to give up and their text would be cut at the edge. The cap holds for every lock face, the prompt and the hidden face (the line above the clock is set by the system in its own font); the home-screen and Mac sizes are not capped, they give up rows instead.

**Inks.** Three, from the system's rendering mode.
- *Full colour* (home screen, Notification Center, the Mac desktop in front): the snapshot's theme ground and ink, calendar lines and stubs through the line adjustment, category title colours and hatching, and the snapshot's forced appearance (Settings, Vzhled) for the face and its background.
- *Accented* (tinted and clear home screen) and *vibrant* (lock screen, the Mac desktop behind windows): the system's primary and secondary ink only; lines, stations and stubs are `.widgetAccentable()`, no hatching, no theme ground, no forced appearance. Shape carries what hue did: station versus stub, filled versus hollow station, the interchange circle with the number cut out of it (it shows the wallpaper).

**Prompt.** While the snapshot is unknown or calendar access is missing: "Otevřete Daybook" (headline) and "Widget pak ukáže nejbližší události." (caption, secondary) on the default theme's ground; the circle shows a calendar symbol, the line the words. Nothing of the user's calendars: no event, count or colour. A tap opens the app.

**Hidden content.** While the system hides widget content (a locked device with widget access off, the Always-On display), every face is replaced by a neutral one that is the same for every day: a closed lock in secondary ink and the widget's name in semibold caption where the heading sits (headline on the lock rectangle, the name alone on the line, the calendar symbol in the circle), on the theme's ground. No station, line, tint, row, count or date. VoiceOver says only the widget's name; every tap opens only the app.

**Taps** (spec 5.5): the lock faces and the small face are one target (the next event; "Dnešní agenda" today); medium and large rows, headings and the count have their own links, the rest opens today. In the app an event that is gone or hidden at that moment opens only its day, never a detached detail.

**VoiceOver.** Rows and the next event read the app's sentence for an event (time or "celý den", title, calendar, category), after "Probíhá" or "Zítra" when it applies; day headings are headers and read the full date; stations, stubs, the interchange circle and category symbols are hidden.

**Evidence and limits.** Seen: the debug gallery (`-demo -demo-widgets <page>`) on the iPhone 17 Pro simulator (iOS 26.2) for all five themes in light and dark, the tinted and lock pages, the prompt, the hidden faces, 13:30 and 23:30, hiding, the forced appearance, English, accessibility sizes and Increased Contrast; and the small, medium and large faces rendered on the Mac by the app tests in full colour and a grey stand-in for the vibrant ink. The gallery stands in for the system: the wallpaper, the tinted and clear treatment, the lock screen's vibrancy, the line's font and the circle's disc are the system's on a device. No face has yet been seen on a device or on the Mac desktop. With the cap the lock faces fit their shapes at every text size in the gallery (AX1, AX2, and AX3 and AX5 drawn as AX2); only the hidden rectangle's name is shortened with "…" from AX1 ("Příští udá…"), as its one line allows.

### Sheets, Popover and Forms
Day sheet, calendars sheet, event editor, calendar editor, category editor: rail backdrop, rows in ground, platform grouped style, Cancel and confirm in the bar. Event detail: on the ground, popover on Mac and iPad, sheet on iPhone. Its title is bold title type; facts are rows of a secondary-ink symbol and a value; the calendar is a station mark beside its name and account; section labels are semibold label type in secondary ink; links are ink and underlined. The category editor: name (the chosen symbol before the field in the chosen colour), symbols, "Barva" (a labelled "Bez barvy" choice with an empty crossed swatch, then the Line Swatch presets, the system colour picker and the "Šrafovat čáru barvou kategorie" switch, off and disabled while "Bez barvy" is chosen; "Změnit barvu…" opens the editor scrolled to it), "Automatické zařazení" (one plain text field for title prefixes separated by ";", placeholder "Kuba:; Ema:", no autocapitalisation or autocorrection; under it the normalised list in secondary ink, „Kuba:“, „Ema:“; a prefix another category already has, compared without case and diacritics, gets a red warning row naming that category and disables Uložit; the footer in secondary ink says a new or renamed event without a category gets this one when its title starts with a prefix), the "Skrytá" switch (its label's eye open or closed with the state), storage. The event's category choice (the event editor's "Kategorie" page and the detail's "Přiřadit kategorii" / "Změnit kategorii"): a single choice, "Bez kategorie" first and then every category, the chosen row marked with a filled ink check circle and read as selected; tapping the chosen category again clears it. For an occurrence of a recurring event, "Celá série" / "Jen tato událost" above it: in "Jen tato událost" the series' category is chosen by default ("z celé série"), another one overrides it for that occurrence, and "Bez kategorie" is offered only when the series has none. A hidden category's name is followed by `eye.slash`. The event context menu offers the same choice as an inline picker.

Settings, Daybook's alerts: one section with the switch "Upozornění Daybooku" (Switch On) and no header, since the switch names it. When the system refuses notifications, a row under the switch says so in secondary ink and, on iOS, offers "Otevřít Nastavení" (ink bordered), which opens Daybook's page in the system's notification settings; the Mac names the way in words, as there is no public link. The footer holds two separate sentences: Daybook alerts only to events that are not switched off or hidden and plans them itself, and the system Calendar alerts too. Seen on the iPhone simulator only; the Mac section is described from the code.

### Buttons and Switches
- **Ink bordered:** the platform's bordered button tinted with ink (Upravit, Pozvat účastníky, Nový kalendář, the search empty state).
- **Ink prominent:** bordered-prominent, ink fill with the label in the ground colour, large. The first-run action only.
- **Destructive:** bordered, system red, always behind a confirmation dialog.
- **Bar buttons:** untinted platform controls. Menus, disclosure groups and form controls are tinted ink.
- **Switches:** tinted Switch On.

### Line Swatch
28 pt circles of the presets in 44 pt targets, one row of eight where the form is wide enough, else two of four; the chosen one in a 2 pt ink ring. For a category, a "Bez barvy" row comes first: an empty swatch crossed by a secondary-ink rule, ringed when chosen, with its name beside it. In menus and pickers a 12 pt dot of the adjusted line colour precedes the calendar's name.

### First Run
The interchange mark (76 pt, scaling with title2, at most 120 pt), a bold title2 headline, the explanation in secondary ink, centred in a 440 pt measure, and the ink prominent button below. When it does not fit (accessibility sizes) the text scrolls and the button stays pinned at the bottom on the ground above a rule. The same diagram, drawn by `scripts/make-app-icon.swift`, is the app icon: midnight tile, red, green and blue preset lines with white stations, a porcelain interchange circle.

### Motion
Platform motion only. Switching a calendar or category re-lays out with the system's default spring, so month rows and blocks close up; under Reduce Motion the content crossfades instead. Day / week / month, and calendar / search results, crossfade at the system's default timing. Sheets, popovers, menus and the rail move as the system moves them.

## Do's and Don'ts

### Do:
- **Do** draw calendar colour only as line, checkbox, swatch or the Own Hue Fill, always through the line adjustment for the ground on screen; category colour only as event titles and category symbols.
- **Do** mark selection, today, the current time, search matches and filter state in ink, weight or symbol.
- **Do** use the station mark wherever a row stands for one event.
- **Do** put new list sheets on the rail colour with rows in the ground colour; reading surfaces (the detail) go on the ground.
- **Do** write every time through `TimeText`, and set aligned figures tabular.
- **Do** give new rail rows the shared trailing column, a 44 pt target and names that wrap between words.
- **Do** provide the agenda fallback for any new grid at accessibility sizes.
- **Do** give every adaptive colour an Increased Contrast value, and check text on a block against 4.5:1 and any new preset against 3:1 on both grounds.
- **Do** build new metrics as scaled metrics tied to a text style.
- **Do** mark an event that has passed by hollowing its station and stepping its title to secondary ink, or a coloured title back toward its surface in its own hue, holding 3:1 (4.5:1 under Increased Contrast).
- **Do** draw a category's colour on a title only through the title adjustment against the surface it sits on: 4.5:1, 7:1 under Increased Contrast; on a hatched block against both bands.

### Don't:
- **Don't** hide events behind a count, a dot or a "more" link in any view. The widgets' last-row count is the only exception (The Nothing Hidden Rule).
- **Don't** give the interface a hue of its own; a blue control or highlight reads as a calendar line.
- **Don't** draw a category's colour as a line, fill, checkbox or tint of supporting text except as the bands of a shared line, or let it replace the category's symbol or name.
- **Don't** hatch what stands for the calendar itself (rail checkbox, swatches, the detail's calendar row), and don't hatch with a third colour, a gap or transparency.
- **Don't** fill with a calendar colour at full strength, by opacity, or by an sRGB mix.
- **Don't** grey out, veil or recolour past days or events, and don't add a now line to the month.
- **Don't** add shadows, gradients or a third surface tone.
- **Don't** round the end of a span line where the event continues.
- **Don't** let text break inside a word, or condense text that would fit by wrapping.
- **Don't** let the category symbol take room from a title.
- **Don't** replace the navigator, the station mark or the interchange circle with system pickers or badges that bring their own accent.
