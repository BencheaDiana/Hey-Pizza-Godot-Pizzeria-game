# Pizzeria Sim — Code & Asset Audit

A pass over the whole project (Godot 4.5 / GDScript) looking for dead code, dead
assets, duplicate code, and overall cleanliness. Findings below are cross-checked
against every `.tscn`, `.gd`, and `.import` file (exact `res://` paths + UIDs +
dynamically-built load paths), so dynamic `load("res://..." + var)` references are
accounted for and not falsely flagged.

## TL;DR
The *gameplay logic* is actually fairly clean and well-commented. The problems are
almost all **clutter**: leftover files from earlier iterations that were never
deleted, plus build artifacts committed to the repo. Roughly **210 MB** of the
repo is dead weight, and there are two real correctness/structure issues
(a corrupted file and a whole superseded scene still wired in).

---

## 1. File corruption (fix first)
Two scripts contain a run of **trailing NUL bytes** at end-of-file — a sign of an
interrupted/bad save. The GDScript itself is intact *before* the NULs, but the
garbage can make tools (and potentially the Godot parser) choke.

- `saturday_scene.gd` — 627 NUL bytes after the last line
- `achievement_scene.gd` — 379 NUL bytes after the last line

Fix: re-save each file (or strip bytes after the final newline).

## 2. Dead code

### Effectively-dead scene: `weekend_scene` (the biggest one)
`weekend_scene.gd` (25 KB) is the **original combined weekend minigame**. It was
later split into `saturday_scene.gd` (the runner) and `sunday_scene.gd` (the sauce-
swirl game). All three are still instanced in `main.tscn`, but the day router only
ever calls `switch_to_scene("saturday")` or `"sunday")` (main.gd:569, main.gd:636).
**`switch_to_scene("weekend")` is never called**, so `WeekendScene` is created,
hidden, and never shown.
- Dead: `weekend_scene.gd`, `weekend_scene.tscn`, and its node in `main.tscn`.
- It also causes the duplication in §4.

### Dead scripts (no scene, no reference, no `class_name`) — old per-ingredient logic
- `cheese.gd`, `cheese_v.gd`, `hot_sauce.gd`, `sweet_sauce.gd`,
  `fluffy_dough_half.gd`, `normal_dough_half.gd`, `ingredient_basket.gd`
  (plus their `.gd.uid` files)

These are from an earlier hover/click building system; the current `building_scene`
uses a different approach with the `assets/` icons.

### Dead scenes
- `blonde_inspect.tscn`, `blonde_talk.tscn` — no reference anywhere in code or other
  scenes (the string "blonde" appears nowhere in any `.gd`).

## 3. Dead assets (~37 MB of images + ~173 MB build output)

### Build artifacts committed to git (~173 MB) — biggest single win
Not in `.gitignore`, currently tracked:
- `demo.exe` (91 MB), `demo.zip` (55 MB), `demo.pck` (27 MB), `demo.console.exe` (92 KB)

Add `demo.*` (and `export_presets.cfg` if desired) to `.gitignore` and
`git rm --cached` them.

### Placeholder / temp screenshots (~24 MB) — unreferenced
`load_temp.png`, `start_menu_temp.png`, `settings_temp.png`, `settings_temp_real.png`,
`pause_temp.png`, `basket.png` (7.1 MB!), `order_0.png`…`order_4.png`, `customer1.png`,
`desk.png`, `sprite.png`, `save_slot_bg.png`, `fanta.png`, `cola.png`.

### Duplicate / superseded art — unreferenced
A folder refactor moved art into `assets/`, but the **root-level originals were left
behind**. The code loads the `assets/` copies; these roots are dead:
- Pizza layers: `cooked_*`, `overcooked_*`, `cooked_pizza_*`, `fluffy_dough*.png`,
  `normal_dough*.png`, `cheese*_raw.png`, `oven.png`, `table.png`, `plate.png`,
  `tick.png`, `trash_can.png`, `drink_slot.png`, `pop-up.png`, `mushrooms.png`,
  `olives.png`, `pepperoni.png`, `cola.png`
- Duplicated inside `assets/` too: `assets/straw.png`, `assets/glass_back.png`,
  `assets/glass_front.png` (real ones live in `assets/glass/`); `assets/S.png`,
  `assets/L.png`, `assets/x1..x6.png`, `assets/cherry_juice.png`,
  `assets/{cherry,lime,peach}_label.png`, etc. (real ones in `assets/ticket/` and
  `assets/glass/`)
- `assets/1.png`…`assets/6.png`, `assets/counter.png`, `assets/empty_ticket.png`,
  `assets/bake_bg.png`, `assets/normal_cheese_icon.png`, `assets/vegan_cheese_icon.png`,
  `assets/drink_machine_btn_empty.png`
- Unused ingredient art for never-spawned toppings: `assets/ham.png`,
  `assets/pineapple.png`, `assets/corn.png`, `assets/pepper.png`, `assets/cherry.png`,
  `assets/lime.png`, `assets/peach.png` (orders only ever use pepperoni/mushroom/olive;
  ham+pineapple exist only in the unreachable "Aloha" achievement check)

### Transitively dead (only referenced by the dead code in §2) — ~390 KB
All of `assets/characters/*` (blonde body/face parts: `full_blonde_neutral.png`,
`talking_body_blonde.png`, `blonde_*`, `dress_pink_blue.png`, eyes/brows/mouths, arms)
— used only by the dead blonde scenes. Plus root `cheese*.png`, `hot_sauce*.png`,
`sweet_sauce*.png`, `*_dough_half*.png` — used only by the dead ingredient scripts.

### Obvious junk
- `home_undertale - Copy.m4a` — a literal "- Copy" duplicate of `home_undertale.m4a`
  (and both appear unused; `home_undrtl.mp3` is the live track)
- `sweet sauce.aseprite` — source art file (has a space in the name)
- `assets/weekend/saturday_TEMP/saturday_bg.jpg` — unused (folder name still says TEMP)

## 4. Duplicate code
- **Drag-and-drop handler** is copy-pasted between `drink_glass.gd` and
  `ticket_card.gd` (identical `_gui_input`/`_input` press→threshold→drag block).
  Candidate for a small shared `Draggable` base class or component.
- **The sauce-swirl minigame** (`_sp_*`: trail, accuracy, reward math) is duplicated
  between `weekend_scene.gd` and `sunday_scene.gd`; the **runner** is duplicated
  between `weekend_scene.gd` and `saturday_scene.gd`. Deleting `weekend_scene`
  (§2) removes this duplication for free.

## 5. Is the code clean? — mostly yes, with caveats
What's good:
- `global.gd` is a sensible single source of truth (scoring, save/load, rank/season
  helpers) and is genuinely well-commented.
- Styling is centralized in `UiTheme` (`ui_theme.gd`) instead of being repeated.
- Asset loading is data-driven (`topping_texture_path`, ticket/pizza path builders)
  rather than giant `match` blocks.
- Naming is consistent (`snake_case`), comments explain the non-obvious bits
  (cook clock, snap-back, physics-frame sync), and there are **no** TODO/FIXME/HACK
  markers left lying around.

What hurts cleanliness:
- The repo root is a **dumping ground** — ~90 loose files (scripts, scenes, art,
  audio, build output) all in one directory. Moving art to `assets/`, scripts to
  `scripts/`, and scenes to `scenes/` would help a lot.
- Several superseded systems were left in place instead of deleted (§2/§3) — the
  single clearest signal of "not clean."
- `main.gd` (24 KB) and `weekend_scene.gd` (25 KB) are large; the scene-switch logic
  in `main.gd` is a long `if/elif` ladder that could be a dictionary dispatch.
- A few leftover debug `print()` calls in `global.gd` (the per-order score dump) and
  `main.gd`.

Net: the **logic** is clean and readable; the **repository** is cluttered. Clearing
§1–§4 would take the project from "messy but fine" to genuinely tidy, and shrink the
repo by ~210 MB.

---
*Nothing here was changed — this is read-only analysis. Happy to do the cleanup
(delete dead files, fix the two corrupted scripts, update `.gitignore`, de-duplicate
the drag/minigame code) if you want.*
