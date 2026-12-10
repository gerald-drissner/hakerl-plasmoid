# Changelog

## 1.5.1 – 2026-12-10

- A click on empty space or on a group heading closes the open task again, with its buttons (Edit, Subtask, Delete) or its delete question. So does Esc; a second Esc closes the popup as before. The same works for notes and journal entries. Before, the row stayed open until you clicked on it once more.
- Clicks on rows, buttons, the scroll bar and the mouse wheel work as before. An entry being edited stays open until Save or Cancel, and a subtask you are typing is kept.
- A popup in the panel that opens again starts with no open row.

## 1.5.0 – 2026-12-09

- Categories in colour: each category gets a fixed colour from its name, the same on every computer and after every sync (Settings → Display → Category colours → Each its own colour, the new default). Twelve muted hues; case and accents of the name do not matter.
- Own colours: under Settings → Display → Own colours, pick a category from the last sync (or type one), add it and click its colour to change it. Own colours come first, also with “Accent colour of the colour scheme”, which keeps the single colour of 1.4.
- The text of every label keeps its readable contrast, whatever the colour, as in 1.4.1.
- Changing how categories are shown or coloured no longer reloads the lists from the server.

## 1.4.1 – 2026-12-09

- Categories and due dates stay readable with any colour scheme. The labels still take their colours from the theme, but the text is now drawn lighter on dark backgrounds and darker on light ones, only as far as needed for clear contrast. Before, a strong accent colour (a deep red, say) was hard to read on its own tinted background in a dark theme, and a pale accent (yellow) almost vanished in a light one.
- The tinted background of the labels is now one solid colour mixed from the theme background and the accent, so they look the same in the popup, on the desktop and over a wallpaper.
- Category labels use a slightly heavier font weight.

## 1.4.0 – 2026-12-09

- Categories are now shown under every task, note and journal entry by default, as small rounded labels in the highlight colour of the theme, like in Hakerl Web. Before, they were off by default and the setting sat under “Each task”, so many did not find it for notes.
- New setting Display → Each entry → Categories: as small labels (default), as text (the quiet italic style of earlier versions) or hidden. The labels follow the tint strength under Display; at 0 % they show as coloured text without a background.
- A click on a category still searches for it, as long as the search button is on. In a narrow widget the labels wrap onto the next line instead of running out of the row; a single very long category is shortened with “…”.
- The section “Each task” in the display settings is now called “Each entry”, because list name, first line and categories apply to notes and journal entries as well.

## 1.3.0 – 2026-12-09

- Search: a magnifier in the header (or Ctrl+F) opens a field that filters the shown list as you type. Every word has to appear in the title, the text or the categories; case and accents do not matter, so “cafe” finds “Café”.
- Categories: a button next to the field lists the categories of the shown list with their counts. Chosen ones appear as small buttons that remove them again; with several chosen, an entry needs all of them. A click on a category under an entry searches for it too.
- The journal is searched as a whole, also beyond the days set under Content; the list itself still shows only those days.
- A subtask that matches keeps its parent task above it, shown faint. The header shows the hits, e.g. “12 of 340”, and the group headings count what is shown.
- The entry being edited stays visible whatever is typed into the search. Tooltip and notifications keep reading the full list.
- New setting Display → Search button; new help section “Search”. Esc empties the field, a second Esc closes the search.

## 1.2.0 – 2026-12-09

- Tasks, notes and journal are now three areas of equal rank under Settings → Content, all three on by default. Each can be switched off; if the last one is switched off, the tasks come back on and the page says why.
- With the tasks switched off there is no number on the panel icon, and the tooltip counts notes and journal entries.
- Without an own title the header shows the name of the only area switched on, or “Hakerl” for several.
- New languages: Spanish, French and Turkish (besides English and German).
- In a narrow widget the tabs first drop their symbols, then show symbols only with the name as tooltip; the count in the header gives way before the title.
- The desktop widget can now be made narrower (11 grid units, about 200 px at 100 % scaling, before 14) before it turns into its symbol. In that range the field for new entries puts its buttons in a second row, editors put their labels above the fields, and subtasks step in by half the distance.
- The date picker stays inside a narrow panel popup and keeps only the symbols of its side buttons there.
- New help section “Size”: how to resize on the desktop and in the panel.
- Day and month names follow the language of the desktop (Qt 6 printed them in English before).

## 1.1.0 – 2026-12-09

- Notes and journal as optional modules, off by default: the widget shows and edits VJOURNAL entries the way jtx Board stores them. Notes have no date, journal entries have one. Tabs at the top switch between tasks, notes and journal. Quick field for a new note or a journal entry for today, editor for title, text, date and categories. Fields the widget does not edit stay untouched.
- New settings page “Notes and journal”: switch the modules on, choose the lists, where new entries go, how notes are sorted and how many days of the journal are shown.
- New setting “Widget background” under Display, for the widget on the desktop: Plasma theme (frosted glass with Breeze when desktop effects are on), Plasma theme translucent, own panel with adjustable opacity, no background with shadow, no background at all.
- The “Show/Hide background” button in Plasma’s edit mode and this setting stay in step: whatever you choose in one place shows up in the other.
- Works the same from Plasma 6.0 to 6.8.

## 1.0.1 – 2026-12-09

- On first start the “Settings…” button under “Not set up yet” was cut off. The message now sits above the list instead of inside it, and the popup and the desktop widget grow until it fits.

## 1.0.0 – 2026-12-08

First release.

- Panel icon with badge, full list on the desktop
- Check off, add, edit, delete, subtasks
- Task status (no status, needs action, in progress, completed, cancelled)
- Simple recurring tasks move to their next date
- Groups by due date or list, sorting and filters
- Offline view from cache
- Sync dot with a ring until the next sync
- Quiet colour chips for due dates and status, task count per group
- Colours from the colour scheme (light and dark) or own colours, adjustable tint
- Help page in the settings
- System check in the settings with install commands for the common distributions
- Optional notifications
- Password in KWallet (Secret Service as fallback)
- English and German
