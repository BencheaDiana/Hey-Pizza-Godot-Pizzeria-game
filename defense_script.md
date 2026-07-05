# Hey Pizza! — Defense Script (~9–10 minutes)

Pace guide: ~40 seconds per slide, shorter on title/contents/thank-you. Times in brackets are cumulative.

## Slide 1 — Title [0:20]
Good morning. My name is Diana-Alexandra Benchea, and today I will present my bachelor's thesis: *Hey Pizza!* — a two-dimensional restaurant simulator developed from scratch in the Godot Engine, coordinated by Lect. dr. Moruz Mihai Alex.

## Slide 2 — Contents [0:35]
My presentation follows the structure of the thesis: the motivation, the games that inspired the project, the game itself, the technologies used, the system architecture and its key systems, testing and code quality, and finally conclusions and future work.

## Slide 3 — Motivation [1:20]
The motivation is double-sided. Mainstream gaming is dominated by fast, competitive, conflict-driven titles — and this excludes many players. At the same time, cozy games like Stardew Valley and the Papa's series prove that engagement does not require conflict. So the central question of my thesis is: can a complete, real-time game be built with disciplined software engineering, while remaining warm, low-stress, and inclusive? These two demands pull in different directions, and the whole project is about satisfying both at once.

## Slide 4 — Similar Games [2:00]
I looked at four reference titles. Papa's Pizzeria defines the time-management blueprint I build on, but with punishing timers. Overcooked and Cook, Serve, Delicious! show how fun a cooking loop can be, but they rely on pressure and stress. Stardew Valley has the beloved cozy feel, but it is not a restaurant time-manager. Hey Pizza! sits at the intersection: it keeps the satisfying loop and wraps it in a forgiving, pastel, cozy design.

## Slide 5 — Hey Pizza! The Game [2:45]
The core loop has four stations. The player takes randomised customer orders, builds the pizza with the requested dough, sauce, cheese and toppings, bakes it in a time-driven oven simulation, and serves it together with a pour-accuracy drink minigame. Around this loop sits a full progression layer: an in-game economy with shop upgrades, a rank system, twenty-eight-day seasons with seasonal toppings, achievements, multi-slot saves, and two weekend minigames.

## Slide 6 — Technologies [3:25]
The game is built on Godot 4.5 — fully open-source, with the GL Compatibility renderer, so it runs smoothly even on low-end hardware. All code is statically-typed GDScript: type annotations catch errors before the game runs and document each function's contract. Drag-and-drop relies on Godot's 2D physics. Persistence uses human-readable JSON, and the whole project is under Git, where Godot's text-based scene format keeps the history legible.

## Slide 7 — System Architecture [4:10]
The architecture has two axes. Vertically, the scene tree: a Main coordinator owns each gameplay station as a standalone scene. Horizontally, a single autoload singleton called Global — the single source of truth. It holds all shared state *and* the rules that operate on it: order generation, scoring, the economy. The stations never reference each other; they communicate only through Global, which keeps them fully decoupled.

## Slide 8 — Navigation & Persistence [4:55]
Navigation is an explicit state machine. All stations are instantiated once at startup, and switching scenes simply toggles visibility — so there are no loading times. Hidden stations have their processing disabled, so they cost nothing per frame. Persistence reduces to serializing Global into JSON, with multiple save slots. Deserialization is defensive: missing keys fall back to safe defaults, so saves from older versions of the game still load correctly.

## Slide 9 — Drag & Drop Framework [5:40]
Dragging is the game's main verb, so I abstracted it once. The DraggableControl base class implements the press–threshold–drag–drop state machine — a textbook Template Method: subclasses like order tickets and drink glasses override only small hooks. The pizza is the physics case: an Area2D whose drop is resolved by the physics engine, inspecting the ovens, bins and plates it overlaps.

## Slide 10 — The Pause-Aware Game Clock [6:25]
Cooking is measured against an explicit game clock that advances only while the game is actively played. The result: ovens keep cooking while the player works at another station — a single clock delta reconciles the whole absence — but food can never burn during a pause. It is one design decision that is simultaneously a correctness mechanism and a kindness to the player. That is the thesis in miniature.

## Slide 11 — Scoring, Economy & Progression [7:10]
Every served order is graded out of one hundred on four equal axes: patience, build accuracy, bake quality, and the drink. The economy is deliberately forgiving: tips grow linearly above a score of fifty, and there is no punishment below it. Long-term progression is driven by cumulative points through quadratically growing rank thresholds, plus seasons, upgrades and achievements — all implemented on Global, so the game's policy lives in exactly one place.

## Slide 12 — Testing, Debugging & Code Quality [7:55]
Real-time games resist full automation, so testing is layered. First, manual playtesting — every station runs standalone in the editor. Second, a deterministic core — scoring, ranks and seasons are pure functions, so they are repeatably verifiable. Third, structural checks on scenes and resources. One representative bug: pizzas were dropping onto invisible targets, because Godot keeps the physics areas of hidden scenes alive. The fix filters overlaps by owning scene — reproduce, isolate, fix.

## Slide 13 — The Game in Action [8:25]
Here is the game in action: the baking station with its four ovens, the end-of-day results, the multi-slot save screen, and the shop. All functional objectives set in the thesis were met in full — and I am happy to show a live demo.

## Slide 14 — Conclusions & Future Work [9:10]
To conclude: the result is a complete, playable simulator built from first principles, on a documented architecture with reusable patterns. The main lesson is that good engineering and player-centred design are not in tension — the same decisions served both. The next steps are turning the inclusive orientation into concrete accessibility features, moving to data-driven content, a mobile port, and formal playtesting.

## Slide 15 — Thank You [9:20]
Thank you for your attention — I am happy to answer your questions.
