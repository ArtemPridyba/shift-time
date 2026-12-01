# Gemini по уровням 02–07: фон комнаты и предметы (27.11.2026)

Образец — уровень 01: одна картинка Gemini на всю комнату (D131, D138, [gemini/raw/f1_room_v1.jpg](gemini/raw/f1_room_v1.jpg)), всё, что движется или чем пользуется героиня, — отдельные детали на зелёном поверх (Н-1…Н-14 в [gemini-kit.md](gemini-kit.md), режет `tools/cut_kit.py`). Здесь — то же для остальных уровней. Решения: D199 (как рисуем), D200 (в каком порядке).

## 0. Порядок для Бориса — одна страница

**Что нужно:** приложение Gemini (режим картинок, высокое качество, как для героини) и репозиторий на GitHub (файлы качать кнопкой «Download raw file»). Один уровень — один новый чат Gemini, все шаги уровня — в нём, чтобы стиль не уплыл.

1. **Схема.** Открыть раздел уровня ниже. Скачать из `docs/art/gemini/` его схему с номерами `levelNN_scheme.png` (уровень на один экран) или `levelNN_partK_scheme.png` (широкий уровень — по частям, у каждой части свой чат-шаг).
2. **Фон, запрос Ф.** Новый чат Gemini → приложить **только** схему → скопировать текст запроса «Ф-NN» из раздела уровня → отправить. Вторую картинку в этом сообщении не прикладывать: Gemini берёт расстановку у той, что красивее (урок Ф-1).
3. **Вид, запрос «стиль».** Если по местам, но беднее уровня 01 — в том же чате приложить `docs/art/gemini/raw/f1_room_v1.jpg` (фон уровня 01) и отправить запрос «стиль» (раздел 1).
4. **Размер.** Проверить размер файла: ширина не меньше 3840 px. Меньше — в том же чате запрос «4K» (раздел 1).
5. **Тёмная версия, запрос «Ф-т».** В том же чате, к готовой картинке — запрос «Ф-т» (раздел 1): та же комната, лампы погашены.
6. **Куда положить.** На GitHub: `docs/art/gemini/raw/` → Add file → Upload files, имена: `g03_room_v1.jpg` и `g03_room_dark_v1.jpg` (уровень 03, попытка 1; часть 2 широкого уровня — `g02_room_p2_v1.jpg`). Новая попытка — `v2`, старое не удалять. Проще — прислать обе картинки в чат Claude Code: он положит сам.
7. **Проверка.** Команда (или фраза «проверь фон 03» в чате Claude Code):
   `python3 tools/gemini_scheme.py level_03 --check docs/art/gemini/raw/g03_room_v1.jpg` (часть широкого уровня: в конце `--part 2`) → `build/backdrop/level_03_part1_check.jpg`. Годится, когда верх полов лежит на голубых линиях с точностью до полклетки, в оранжевых рамках нет ничего, кроме стены, проёмы — в пурпурных рамках, конусы света — под жёлтыми точками. Не годится — тот же запрос с поправкой «move the floor at … down by one cell» (раздел 1, «Если не то»).
8. **В игру.** Новый чат Claude Code (метка О): «Вставь фон уровня 03 из `docs/art/gemini/raw/g03_room_v1.jpg` и `_dark_v1.jpg`, как D131/D141 у уровня 01». Он скопирует картинки в `game/assets/art/backdrop/`, впишет `world.backdrop` уровня в `levels.json` (прямоугольник — из раздела уровня), строку в [log.md](log.md).
9. **Посмотреть в игре.** F5 → уровень 03 (или `tools/shots.sh level_03` — лист кадров). Смотреть: ноги героини на нарисованном полу, ничего не нарисовано дважды (картинка и код), конусы под лампами, Tab — вся комната.
10. **Предметы.** Когда фон утверждён — в том же чате Gemini запросы «П-NN-x» по одному. Приложить: утверждённый фон этого уровня (стиль) и снимок экрана из игры (F5, PrtSc), где этот предмет стоит. Положить как `p03_detector_v1.png` в `raw/`; вставит чат Claude Code: «вставь деталь П-03-д из `raw/p03_detector_v1.png`» (строка в `PIECES` `tools/cut_kit.py`, вид в `look.json`, строка в `log.md`). Посмотреть — F5.

**Порядок уровней (D200):** 03 → 05 (когда влит PR №121) → 04 (после его сессии 2 и ламп) → 06 и 07 (когда их PR влиты: сначала схема, раздел 1) → 02 — только если остаётся в игре рядом с 06 (он единственный широкий, его фон — частями и после кода).

## 1. Общие запросы

**Схема.** Строит `tools/gemini_scheme.py` из данных уровня (тайлы и узлы сцены, `ceiling` и лампы в `levels.json`), поэтому совпадает с игрой. После перестройки уровня — `python3 tools/gemini_scheme.py level_NN` (номера предметов — в `ITEMS` скрипта, сверить с карточкой). Цвета: тёмно-коричневое — зал, темнее сверху — крыша, серое — кладка, голубая линия — верх пола, зелёная — спуск или ступени, пурпурное — пустой проём, оранжевая рамка — здесь игра рисует движущееся или предмет (на картинке только стена), синяя рамка — вода (игра рисует воду, на картинке сухой бассейн), жёлтая точка на нити — лампа, белый кружок — номер из списка запроса. Схема без номеров (`levelNN_clean.png`, `levelNN_partK_clean.png`) — запасная, если Gemini перерисует кружки с цифрами.

**Размер (D199).** Картинка — 16:9, не меньше двух пикселей картинки на пиксель комнаты (камера ×1,5, иначе фон мылит; детали набора режутся так же, `TEXEL = 2`). Для комнаты в 17 клеток высотой это 3840×2160. Gemini дал меньше — запрос «4K»; не помогло — Claude Code растянет кодом, это хуже, но лучше, чем 2000 px у уровня 01.

**Запрос «стиль»** (в том же чате, приложить `raw/f1_room_v1.jpg`):

```text
Make the painting style, materials and light like this second image, the first room of the same game, but do not move or resize anything in the first one. Keep every floor, wall, doorway and empty place exactly where it is.
```

**Запрос «4K»:**

```text
Give me this exact image again at 3840x2160 pixels. Change nothing: same layout, same details, same light.
```

**Запрос «Ф-т»** (тёмная версия, к утверждённой картинке):

```text
The same image, exactly the same, but every lamp is off: no light cones, no glow, the whole hall in deep darkness, details still faintly visible. Change nothing else.
```

**Если не то** — фразы для поправки в том же чате:
- сдвинул пол — «Keep the layout of the scheme: the floor at number N must be exactly on the cyan line, move it down/up by one cell»;
- нарисовал вещь в оранжевой рамке — «Remove the [platform/door/machine] at number N: there is only the back wall, the game draws it»;
- оставил кружки, цифры, линии — приложить `levelNN_clean.png` вместо схемы с номерами и повторить запрос Ф;
- нарисовал лампы — «Paint no lamps, only their warm light cones»;
- светится что-то кроме конусов или есть бирюзовый, фиолетовый — «Nothing glows except the lamp cones; no cyan, purple or magenta anywhere».

**Начало каждого запроса Ф** (в Ф-03 уже вставлено; для остальных уровней скопировать этот блок и сразу под ним — строки уровня, одним сообщением):

```text
Repaint the attached scheme as a finished 2D game background for my side-view puzzle-platformer, 16:9, 3840x2160. Strict side view like the cross-section of a building, no perspective. The scheme is an exact layout: keep every shape in the same place and the same size. Grey is solid masonry: dark red brick walls and riveted steel floor plates on brick plinths with rust streaks. The cyan lines are the top faces of floors: the walking surface must be exactly on them, with a thin strip of the top face visible. Green lines are slopes or flights of worn brick steps: exactly along them. The dark brown area is the inside of a night factory hall: sooty red brick back wall, tall arched windows with broken panes, black cast-iron columns, iron trusses and hanging cables under the roof; the darker band at the top is the roof. Magenta rectangles are empty dark doorways in a flat steel frame, no door leaf. Orange outlines are where the game draws moving things: paint only the back wall there, nothing standing in front of it. Blue outlines are water basins: paint them dry and empty, concrete with dark wet stains and rust; the game draws the water. Small yellow dots on thin lines are lamp bulbs: paint no lamp, only a soft warm cone of light from each dot down the wall and floor, with dust in it, and deep shadows between the cones. Nothing else glows; no cyan, purple or magenta anywhere. The white circles with numbers are notes for you, listed below: leave no circles, numbers, text, lines or coloured marks in the picture. No people.
```

**Начало каждого запроса П** (детали: скопировать этот блок и сразу под ним — запрос детали, одним сообщением):

```text
Same game, same style as the room you painted. Separate pieces on one 16:9 sheet, 3840x2160, flat pure green #00FF00 background with wide empty green gaps between pieces, no green inside a piece. Strict side view, flat even neutral light like a material swatch: no cast shadow, no light source, no glow, no vignette. Parts the game moves are drawn separately, each alone. Everything the player presses, carries or rides is worn signal-yellow paint over steel with scratches and rust at the edges; the rest is black cast iron, rusty steel, red brick, concrete. No cyan, purple or magenta; nothing glows. No text, letters, numbers or logos. Sizes are in cells: one cell is 64 game pixels; the heroine is 1.4 cells tall.
```

**Что уже есть в наборе — не рисовать заново:** гермодверь выхода и маяк (Н-6), лампы и провод (Н-8), заслонка с колесом (Н-5), лифт на зубчатой колонне и платформа на цепи (Н-14), кнопка, рычаг, ящик (Н-12), трубы и колена (Н-4, Н-9). Код ставит их сам; новый вид нужен, только если Борис скажет, что не подходит.

## 2. Уровни

### Уровень 03 «Нить» — один экран, 30×17 клеток (карточка v4, D236; заход по образцу «Нырка», 30.11)

- **Схема:** [gemini/level03_scheme.png](gemini/level03_scheme.png), запасная [gemini/level03_clean.png](gemini/level03_clean.png); пересобрана 30.11 по карточке v4 и сверена со снимком всей комнаты (`tools/shots.sh level_03 --view 0,0,30,17`). Белая рамка — новое: неподвижная вещь, которую рисует картинка (ящики на поддонах).
- **Картинка:** одна, 3840×2160; в игре — `rect` `[0, 0, 30.22, 17]`, потом сдвиг по y по столбцам яркости (как у «Нырка», D248).
- **Номера:** 1 вход; 2 барабан лебёдки — код (цепь через блок под крышей к концу трапа — оранжевая линия); 3 трап мостом, вторая рамка — трап стоймя — код; 4 яма, открыта вниз; 5 кнехт троса лифта на левом полу — код (трос через яму — оранжевая линия); 6 лифт с тросами и гирей — код; 7 горелка с факелом — код; 8 стальная антресоль — нарисовать; 9, 12 ящики на поддонах — нарисовать (9 — со знаком «огонь запрещён»); 10 датчик и труба разбрызгивателей, стояк в крышу — код; 11 кнехт троса клети — код (трос по настилу в шахту — оранжевая линия); 13 рубильник — код; 14 шахта, клеть с тросами и гирей — код, шахту нарисовать; 15 выход на галерее.
- **Имена файлов:** `g03_room_v1.jpg`, `g03_room_dark_v1.jpg`.
- **Проверка:** `python3 tools/gemini_scheme.py level_03 --check docs/art/gemini/raw/g03_room_v1.jpg`.
- **Порядок в одном чате Gemini:** Ф-03 (приложить только `level03_scheme.png`, картинку уровня 01 не прикладывать) → «More depth» → «4K» → «ночь». Тёмную версию делает Gemini, не код.

**Запрос Ф-03** (приложить только `level03_scheme.png`):

```text
Paint a finished background for a 2D side-view puzzle-platformer, 16:9, 3840x2160, over the attached layout scheme.

THE MOST IMPORTANT THING: DEPTH. The picture must read as a real deep space, like a lit theatre stage or a dollhouse cut open, never as a flat wall or a facade. The camera looks from the side and very slightly from above. There are three planes:
1. NEAR PLANE, the walkable cross-section: the floors, the pit, the steel mezzanine, the shaft and the gallery at the right. Every floor, the mezzanine deck and the top of the gallery show their top face as a strip going back into depth, about a quarter of a cell deep, with a dark front edge. Under the floors the near plane is cut open: the cut face of the foundation, massive dark concrete and rubble, plain and in shadow, darker towards the bottom of the picture. No brick facade below the floors.
2. MIDDLE: the dark floor of the hall going back into the gloom behind the near plane, with dim silhouettes of old machinery, shelves and cast-iron columns at different distances, fading into haze. Nothing here is sharp.
3. FAR PLANE: the back wall of the hall, several metres away: sooty red brick, tall arched windows with broken panes and night outside, iron trusses and hanging cables under the roof. It is darker, hazier and smaller in detail than the near plane.
Dust hangs in the air between the planes.

THE LAYOUT IS EXACT. The scheme shows where everything is; keep every edge in the same place and the same size, only add depth to it. The cyan lines are where the heroine walks: the middle of each floor's top face lies exactly on its cyan line. Grey is solid: the floors and the foundation under them, the mezzanine deck, the wall under its right end, the gallery block at the right and the side walls. The dark brown area is the open air of the hall; the darker band at the top is the roof. Magenta rectangles are empty dark doorways. Orange outlines and orange lines are where the game draws moving things, ropes and chains on top of your picture: paint there only what is behind them, nothing standing in front. White outlines are things you paint. The small yellow dots on thin lines are only notes for where the game hangs its lamps: paint no lamp there. The white circles with numbers are notes for you, listed below. Leave no circles, numbers, text, lines or coloured marks in the picture.

WHAT THIS ROOM IS. An old storehouse workshop of a night factory, abandoned for decades. Across the floor runs a deep pit, five cells wide, open down into the dark. Beyond it a steel mezzanine stands on a brick wall, and on it wooden crates are stored under a fire detector with sprinklers. At the right a narrow lift shaft goes up to a high gallery with the exit. The heroine, 1.4 cells tall, comes in at the left. In the game a winch pulls a bridge board up so the pit closes in front of her; she rewinds time so the board lies across the pit again, crosses, takes a burning torch from a gas burner and carries the fire back over the bridge in the past to a rope that ties a counterweight lift down; when time runs forward the rope burns through and the counterweight lifts her to the mezzanine. Up there any fire under the detector brings rain from the sprinklers. She turns the detector off with a switch behind the rain, sets fire to the rope that holds a cage in the shaft, jumps into the cage and rides up to the exit. This is only so you understand the room. Your picture is the building itself, still and empty: no winch, bridge board, ropes, chains, lifts, cages, counterweights, burner, torch, flame, detector, sprinkler pipes, switch, water or door leaf. The game draws them.

THE PIT is an open pit we look down into: we see its far inner wall and its side walls of old rough concrete and brick going down into darkness; no bottom is visible. Both floor edges at the pit show their top face and their cut edge.

NUMBERS:
1: the entrance, an empty dark doorway in a flat rusty steel frame, set straight into a brick wall that faces us; the floor in front of it is where the heroine starts.
2: the game draws a winch drum here, and its chain runs up over a pulley under the roof and down to the end of the bridge board (the orange lines). Paint only the back wall there.
3: the game draws a hinged bridge board at the left edge of the pit: it lies across the pit or stands upright (the second, tall outline). Paint only what is behind it: the air over the pit and the back wall.
4: the pit described above.
5: the game draws a short post with a rope on the entrance floor at the edge of the pit; the rope sags across the pit to the lift (orange line). Paint only the floor and the back wall.
6: the game draws a lift here, a cage with its cables, pulley and counterweight, that rides from the lower floor up to the mezzanine. Paint only the back wall; two thin vertical iron guide rails on it at both sides of the outline, from the lower floor up to the mezzanine top, are welcome.
7: the game draws a gas burner with a torch and its flame on the lower floor under the mezzanine. Paint only the floor and the back wall there.
8: the steel mezzanine: a riveted steel deck on cast-iron beams, its walking surface on the cyan line, its top face visible. The lower floor runs on under it in the shadow of the deck; thin iron posts may stand far behind. Its right end rests on a solid brick wall that closes the space under the deck from the shaft.
9: paint here a stack of old wooden crates on a low wooden pallet, about one cell high, as in a warehouse. On the back wall above it a round sign: a red ring with a crossed-out flame on a pale field, no letters.
10: the game draws a fire detector and a sprinkler pipe under the roof, and a riser pipe from it into the roof (the thin outline). Paint only the back wall there.
11: the game draws a short post with a rope on the deck; the rope runs along the deck, over the edge into the shaft and down to the cage (orange line). Paint only the deck and the back wall.
12: paint here a second, lower stack of wooden crates on a pallet, no sign.
13: the game draws a switch on the deck. Paint only the back wall there.
14: the lift shaft, 2 cells wide, between the wall under the mezzanine and the gallery: its back wall with two iron guide rails from the bottom to the top, a dark floor at the bottom. The game draws the cage with its cables, pulley and counterweight. Paint nothing in front of the rails.
15: the exit: an empty dark doorway in a flat rusty steel frame, set straight into a flat brick wall that faces us, the same place and size as the magenta rectangle; the wall stands on the top of the gallery and goes up to the roof. Not in a side wall, not turned at an angle. Its threshold is on the cyan line. The gallery under it is a solid block from the bottom of the picture up to the cyan line, with a visible top face and a front face with rust streaks. The game draws the door leaf and a signal lamp.

LIGHT. The picture has no light source of its own: paint no lamps, no light beams, no light cones, no glowing points and no pools of light. Light the whole room evenly and softly, like a neutral reference photo: everything visible in its true colours, soft shadows only in corners, under the floors and the deck, and deep in the pit and the shaft. The game adds its own lamps and light on top.

PALETTE. An old abandoned factory, decades without care, warm, dark and rusty: back wall dark red-brown brick #322121 to #945331, sooty and damp, patches of fallen plaster; floor tops and the deck worn reddish brown #512D29 to #6B3D33; steel black cast iron under heavy rust #281E1A to #553A29 with orange-brown rust streaks #8A4A26; concrete of the pit and the shaft old dirty warm grey-brown #4A3A32 to #7A6250 with wet stains and rust drips, never clean light grey; old dark weathered wood for the crates; foundation and deep shadows warm near-black #130E0D; roof #0A0A0B; window glass night blue-violet #1A1924; warm brown haze. No clean grey, no yellow cast; no cyan, purple or magenta anywhere. No people, no text.
```

**«More depth»** (в том же чате, к удачной картинке):

```text
More depth. Keep the layout exactly: every floor edge, the pit, the mezzanine, the wall under it, the shaft, the gallery and both doorways stay where they are, the same size. The near plane stands further out from the back wall: the back wall is further away, darker and hazier, with dust in the air in front of it; the top faces of the floors, the deck and the gallery read as surfaces going back; we look down into the pit and into the shaft. Keep the even light with no light of its own and keep the colours.
```

**«4K»** — общий запрос раздела 1.

**«Ночь»** (тёмная версия, к последней удачной; совпадать с ней должна пиксель в пиксель):

```text
The same image, exactly the same, at night with every light out: the whole hall in deep darkness, only faint cold moonlight from the windows, details still faintly visible. Change nothing else.
```

**Итог фона (30.11, D258):** `g03_room_v2.jpg` и `g03_room_dark_v2.jpg` (правка «убрать столб» над правым концом антресоли — он читался как стена перед шахтой), совпадают пиксель в пиксель. Gemini дал 2752×1536 — увеличены до 4000 px (`tools/upscale_backdrop.py --width 4000`; ×2 было бы 5504 px). Верхние грани полов у него глубже, чем у галереи, поэтому картинка не только сдвинута, но и на 4,4 % вытянута по высоте: `rect` `[0, -0.3, 30.22, 17.74]` — ноги на середине грани пола, на грани настила и на кромке галереи (замер по столбцам яркости). Створка выхода — `[1754, 261, 100, 185]`. Лампа над ямой перенесена к узлу троса лифта (x 8,6).

**Детали — лист П-03** (в том же чате Gemini, где фон; начало — «Начало запроса П» из раздела 1, сразу под ним):

```text
Request P-03: the machines of the storehouse workshop. One cell is 64 game pixels; the heroine is 1.4 cells tall. Every piece strictly from the side, flat on the sheet, its size exactly as given.
(1) a wall winch body: a cast-iron frame with a small gearbox, 1.4 cells wide and 1.4 cells tall, bolted flat to a wall, with a round empty hole 0.75 cells across in its middle;
(2) separately, the winch drum with chain wound on it: a perfect circle 0.7 cells across, seen straight on (the game turns it);
(3) separately, a grooved pulley wheel: a perfect circle 0.45 cells across with four holes, seen straight on (the game turns it);
(4) the pulley's hanger: a short black iron fork 0.3 cells wide and 0.6 cells tall with an eye on top;
(5) the bridge board: a long riveted steel board 5.8 cells long and 0.22 cells thick, lying flat, worn signal-yellow paint along its top edge, a heavy hinge eye at the left end and a ring for a chain at the right end;
(6) the lift cage: 2 cells wide and 2.65 cells tall; a worn signal-yellow steel floor plate 0.3 cells thick at the bottom, thin dark steel bars up both ends and a few in between, a crossbar on top with a hanger eye in its middle; open, we see through it;
(7) the counterweight: a cast-iron block 0.4 cells wide and 1.1 cells tall with a lifting eye on top;
(8) the rope cleat: a signal-yellow steel cleat with two horns, 0.5 cells wide and 0.2 cells tall, on a thin black steel post 0.12 cells thick and 1.25 cells tall with a foot plate;
(9) the gas burner: a cast-iron stand 0.8 cells wide and 1.4 cells tall, a gas pipe going down into the floor, a worn signal-yellow valve handwheel on its side, a burner nozzle on top with no flame, a hook on its side where a torch hangs;
(10) the hand torch: 0.65 cells long, a worn signal-yellow steel handle and a black wrapped head, no flame;
(11) the fire detector: a dull red steel box 0.5 cells wide and 0.3 cells tall on a short stem, a round lamp lens of dark unlit glass underneath;
(12) the sprinkler pipe: a straight grey steel water pipe 0.19 cells thick and 4 cells long, a small sprinkler head hanging under it every cell, drawn so it can be cut and repeated;
(13) the riser: the same pipe standing upright, 2.7 cells tall, with a 90-degree elbow at its bottom turning right.
```

**Итог листа (30.11, D258):** `raw/p03_pieces_v1.jpg` — годятся 12 деталей из 13; трап вдвое толще тела — второй лист `raw/p03_pieces_v2.jpg` (тот же трап, «длина в 26 раз больше толщины»). Колено стояка Gemini повернул влево — так и надо (труба приходит слева), запрос «вправо» был ошибкой. Головки на листе стоят реже, чем в игре: код подгоняет толщину трубы под шаг головок. Нарезка — `PIECES` в `tools/cut_kit.py` (`winch_body` … `ramp_board`).

Сверено с телами в игре: барабан 44 px, блоки 24–28 px, трап 373×14 px, клеть 128×170 px (пол 20, прутья 150), гиря 24×70 px, кнехт 30×12 px на стойке 8 px, факел 40 px, датчик 32×20 px, труба 12 px с головками через 64 px, стояк 8 px. Рубильник — рычаг набора (Н-12), выход — гермодверь (Н-6), лампы — Н-8: не заказывать.

### Уровень 02 «Поток» — широкий, 70×17 клеток, три части

Возможно, заменит его 06 «новый 02 на один экран» — тогда этот раздел не нужен (D200). Единственный широкий уровень: фон частями — только после кода (раздел 3).

- **Схема:** вся комната [gemini/level02_scheme.png](gemini/level02_scheme.png); части [part1](gemini/level02_part1_scheme.png), [part2](gemini/level02_part2_scheme.png), [part3](gemini/level02_part3_scheme.png) (без номеров — `_clean`). Части перекрываются на 10 клеток.
- **Картинки:** три по 3840×2160; `rect` — `[0, 0, 30.22, 17]`, `[19.89, 0, 30.22, 17]`, `[39.78, 0, 30.22, 17]`. Игра пока кладёт на уровень одну картинку — несколько частей потребуют кода (D199).
- **Номера:** 1 вход; 2 кнопка 1 — набор (Н-12); 3 бассейн 1; 4 поплавок 1 — код; 5 шлюз — код; 6 бассейн 2; 7 штурвал вентиля на дне — код; 8 поплавок 2 — код; 9 труба с фланцем — код; 10 приямок; 11 дверь приямка — код; 12 кнопка 2 — набор; 13, 16 заслонки тоннеля — код; 14 насосная — код; 15 тоннель (вода); 17 выход.

**Запрос Ф-02, часть K** (приложить `level02_partK_scheme.png`; для частей 2 и 3 вторым — утверждённую предыдущую часть): «Начало запроса Ф» из раздела 1, затем:

```text
This room: a pump hall with water basins, one long hall painted in three parts. This picture is part K of 3. (For parts 2 and 3:) The second attached image is the part to the left of it, already approved: the left third of the new picture shows the same place as the right third of that one, so make the walls, windows, columns and light continue it seamlessly; use it only for this.
1: the entrance, an empty doorway in the left wall.
3, 6, 10: concrete water basins with steel edges, dry, wet stains on their walls, a tide line, rust.
4, 5, 7, 8, 9, 11, 13, 16: the game draws floats, a sluice gate, a valve wheel, a pipe and gates; paint only the back wall or the basin wall there.
12, 2: the game draws buttons; paint the floor as it is.
14: the game draws a pump room on the slab: paint only a dirty tiled back wall with cable trays.
15: a low flooded tunnel under a rock-and-concrete slab, its slopes going down and up along the green lines, dark wet walls.
17: the exit doorway at the right.
```

**Детали 02:**

- **П-02-а. Поплавки** (4, 8). Код: `objects/water_float.gd`; ширина 3 клетки. Героиня на них стоит — жёлтые.
  ```text
  Request P-02-a: a floating pontoon 3 cells long and 0.5 cells tall: a riveted steel box with a worn signal-yellow deck and rubber fenders at its ends, seen from the side, its lower part dark with water.
  ```
- **П-02-б. Шлюз, дверь приямка, заслонки** (5, 11, 13, 16). Код: `objects/door.gd`, `objects/water_gate.gd`. Шлюз 0,5×1, дверь приямка 1×2, заслонки 1×2 клетки.
  ```text
  Request P-02-b: three sliding steel gates, each a separate piece: (1) a small sluice plate 0.5 by 1 cell with a rubber seal; (2) a door 1 by 2 cells of riveted steel with a wheel lock, worn; (3) a heavy flood gate 1 by 2 cells with vertical ribs that slides into the floor, rusty, a seal along its top edge.
  ```
- **П-02-в. Штурвал и труба** (7, 9). Код: `objects/burst_pipe.gd`, вентиль — `objects/pipe_plug.gd`. Штурвал героиня носит — жёлтый.
  ```text
  Request P-02-c: (1) a valve wheel with four spokes and a short stem, worn signal-yellow, a perfect circle 0.8 cells across seen straight on; (2) a thick riveted water pipe that can be cut at any length, a 90-degree elbow, and an open pipe flange with bolt holes; (3) a round pressure gauge 0.5 cells across with a red zone on the dial and, separately, its needle.
  ```
- **П-02-г. Насосная** (14). Код: `objects/pump_room.gd`, `objects/fault_fx.gd`. Искры, дым, мигание ламп — код.
  ```text
  Request P-02-d: a pump room set, separate pieces: (1) a wall control panel 1 by 1.5 cells with a green and a red lamp, both unlit, a big switch and gauges; (2) an electric motor 2 cells long on a base, its cooling fan separately as a perfect circle 0.8 cells across (the game spins it); (3) a centrifugal pump 1.5 cells with pipe flanges; (4) a fat cable that can be cut at any length.
  ```

### Уровень 04 «Плиты» — один экран, 30×17 клеток (карточка D219, вагонетка D237/D240; заход по образцу «Нырка», 30.11)

- **Схема:** [gemini/level04_scheme.png](gemini/level04_scheme.png), запасная [gemini/level04_clean.png](gemini/level04_clean.png). Карточка — [levels/04.md](../levels/04.md).
- **Картинка:** две, ровно освещённая и ночная, 16:9; в игре — `rect` `[0, 0, 30.22, 17]` (поправка по y — по столбцам яркости). Камера ×1,5 (у 04 нет `camera_zoom`: вагонетке нужен ближний вид), картинку увеличивает `tools/upscale_backdrop.py --width 4000`, как у 03.
- **Номера:** 1 вход; 2 трафарет — код; 3 плита A — код; 4 заслонка A — код; 5 часы — код; 6 плита 2, 7 плита 1 — код; 8 шлагбаум — код; 9 вагонетка на стоянке в шахте — код; 10 балка подъёмника под мостками — код; 11 пути на эстакаде, стрелки 1–3, упоры — код; 12 плита B — код; 13 тоннель и станция — нарисовать; 14 выход; 15 яма до дна. Оранжевые линии без номеров — тяги от плит к стрелкам, их рисует код.
- **Имена файлов:** `g04_room_v1.jpg`, `g04_room_dark_v1.jpg`; детали — `p04_sheet_v1.png`.
- **Проверка:** `python3 tools/gemini_scheme.py level_04 --check docs/art/gemini/raw/g04_room_v1.jpg`.

**Запрос Ф-04** (новый чат, приложить только `level04_scheme.png`):

```text
Paint a finished background for a 2D side-view puzzle-platformer, 16:9, 3840x2160, over the attached layout scheme.

THE MOST IMPORTANT THING: DEPTH. The picture must read as a real deep space, like a lit theatre stage or a dollhouse cut open, never as a flat wall or a facade. The camera looks from the side and very slightly from above. There are three planes:
1. NEAR PLANE, the walkable cross-section: the floors, the walkway, the masonry blocks, the tunnel and the walls. Every floor and the walkway show their top face as a worn strip going back into depth, about a quarter of a cell deep, with a dark front edge. Where the near plane is cut open below a floor, we see the cut face of massive dark concrete and rubble, plain and in shadow. No brick facade below the floors.
2. MIDDLE: the open pit of the hall under the walkway, going down out of the bottom of the picture into black, with dim silhouettes of old steel trestles, girders and abandoned machinery at different distances, fading into haze. Nothing here is sharp.
3. FAR PLANE: the back wall of the hall, several metres away: sooty red brick, tall arched windows with broken panes and night outside, iron trusses and hanging cables under the roof. It is darker, hazier and smaller in detail than the near plane.
Dust hangs in the air between the planes.

THE LAYOUT IS EXACT. The scheme shows where everything is; keep every edge in the same place and the same size, only add depth to it. The cyan lines are where the heroine walks: the middle of each floor's top face lies exactly on its cyan line. Grey is solid: floors, the walkway, the masonry blocks, the walls and the foundation. The dark brown area is the open air of the hall; the darker band at the top is the roof. Magenta rectangles are empty dark doorways. Orange outlines and orange lines are where the game draws moving things, rails and rods on top of your picture: paint there only what is behind them, nothing standing in front. The small yellow dots on thin lines are lamp bulbs: paint no lamp. The white circles with numbers are notes for you, listed below. Leave no circles, numbers, text, lines or coloured marks in the picture.

WHAT THIS ROOM IS. The old ore-cart hall of a night factory, two tiers. Upper tier: the heroine, 1.4 cells tall, enters at the top left through a low corridor cut through a massive masonry block, then walks out onto a long concrete walkway that crosses the high hall to a shaft at the right wall. Lower tier: under the walkway the hall drops into an open pit; a mine-cart track on steel trestles runs from the shaft at the right down a slope and to the left over the pit, with three switches and three dead-end branches, into a low tunnel at the bottom left with a small station and the exit. In the game pressure plates in the floor throw the switches and open a shutter, and the heroine rides a small cart through the switches; when the player rewinds time, the plates act in the past. This is only so you understand the room. Your picture is the building itself, still and empty: no plates, no shutter, no rails, no trestles, no switches, no cart, no hoist, no barrier, no clock, no door leaf, no signs or text. The game draws all of these on top of your picture, exactly where the scheme shows them.

NUMBERS:
1: the entrance: an empty dark doorway in a flat rusty steel frame, set straight into the back wall of the corridor and facing us, at its left end, with the corridor floor in front of it.
2: the game writes a painted stencil sign here on the corridor's back wall. Paint there a plain, even patch of old plaster on the brick, with no marks on it.
3: the game draws a pressure plate set in the corridor floor. Paint only the plain floor there.
4: the game draws a steel shutter that closes the corridor and slides up into the masonry above it. Paint only the corridor's back wall there; a narrow dark slot in the underside of the masonry block above it is welcome.
5: the game hangs a large factory clock on the far wall of the hall here. Paint only the bare wall.
6 and 7: the game draws two more pressure plates in the walkway. Paint only the walkway's top face there.
8: the game draws a barrier at the end of the walkway. Paint only the hall behind it.
9: the shaft between the end of the walkway and the right wall: open air from the roof down into the pit. The game draws the cart parked here and a folding step on the right wall. Paint only the shaft's walls in shadow.
10: under the walkway the game draws a steel beam with a hoist. Paint only the plain underside of the walkway slab and the hall behind.
11: the game draws the whole cart track here: rails on riveted girders, steel trestle posts standing down into the pit, three switches and buffer stops. Paint only the empty pit and the far wall behind them: no rails, no trestles, no beams in front.
12: the game draws a pressure plate on the end of the third dead-end track. Paint nothing there.
13: the tunnel: a low brick tunnel cut into the masonry at the bottom left, its back wall facing us, its floor top on the cyan line, its mouth opening to the right into the pit. This is the station where the cart stops.
14: the exit: an empty dark doorway in a flat rusty steel frame, set straight into the back wall of the tunnel and facing us, its threshold on the cyan line. The game draws the door leaf and a small signal lamp above it.
15: the pit: open, going down past the bottom edge of the picture into black. No pit floor is visible.

LIGHT. The picture has no light source of its own: paint no lamps, no light beams, no light cones, no glowing points and no pools of light; the yellow dots are only notes. Light the whole room evenly and softly, like a neutral reference photo: everything visible in its true colours, soft shadows only in corners, under the floors, inside the tunnel and deep in the pit. The game adds its own lamps and light on top.
PALETTE. An old abandoned factory, decades without care, warm, dark and rusty: back wall dark red-brown brick #322121 to #945331, sooty and damp, patches of fallen plaster; floor and walkway tops worn reddish brown #512D29 to #6B3D33; steel black cast iron under heavy rust #281E1A to #553A29 with orange-brown rust streaks #8A4A26; concrete old dirty warm grey-brown #4A3A32 to #7A6250 with wet stains, cracks and rust drips, never clean light grey; foundation and deep shadows warm near-black #130E0D; roof #0A0A0B; window glass night blue-violet #1A1924; warm brown haze. No clean grey, no yellow cast. Nothing glows; no cyan, purple or magenta anywhere. No people, no text.
DOORWAYS. Both doorways (1 and 14) face us straight on: set flat into a back wall that faces the camera, like a door seen from the front, not turned sideways and not in a side wall.
```

**Ф-т-04** (тот же чат, к утверждённой картинке):

```text
The same image, exactly the same, at night with every light out: the whole hall in deep darkness, only faint cold moonlight from the windows, details still faintly visible. Change nothing else.
```

**Если не то:** как у «Нырка» — правка по одному сообщению в том же чате, плохое — «Undo that change»; не больше двух кругов, остальное правит код (проходы — разметкой прямо на картинке).

**Попытка 1 (30.11, `raw/g04_room_v1.jpg`, 2752×1536):** верх по местам (вход, коридор, пол коридора и мостков на голубой линии, пятно штукатурки под трафарет, зал с окнами), проходы лицом к нам, стиль и палитра — то, что нужно. Не так: потолок коридора на 1,4 клетки выше (низ блока на y 3,6 вместо 5 — заслонка A уезжала бы в воздух); мостки толще на 0,7 клетки (балку подъёмника из схемы он принял за часть плиты); тоннель со станцией и кладка под ним тянутся до x 12,5 вместо 7 (тупик 3 и плита B — на кладке); под концом мостков бетонный столб, шахта у правой стены — стена: прыгать в вагонетку «некуда» (Борис). Правка — одним сообщением по разметке на картинке `gemini/level04_fix_mark.png` (красное — открыть, жёлтое — сплошная кладка):

```text
Keep everything exactly: the style, the colours, the depth, the corridor, the walkway top, both doorways and the hall with its windows. In this copy I marked areas to change; change only them.
RED areas become open space: the dark air of the hall and the open pit going down into black, with the far wall and dim trestle silhouettes in the haze behind, like the open pit in the middle of the picture. Remove every wall, pier, column, block and rubble inside the red. At the left, the red strip over the tunnel belongs to the tunnel: its brick back wall goes up to the top of that strip, so the tunnel is taller; the tunnel and its floor end where the big red area begins, and there the tunnel opens into the pit. Under the walkway the red strip makes the slab thinner: its underside is the top edge of the red. At the right, between the end of the walkway and the right wall, the red is an open vertical shaft from the roof down into the pit, nothing solid in it; the right wall stays a solid wall right of the red.
The YELLOW area becomes solid: the massive masonry block above the corridor comes down to the bottom edge of the yellow, so the corridor is lower, with a flat concrete soffit just above the top of the entrance doorway.
Leave no red or yellow in the picture.
```

**Попытка 2 (правка 1, `raw/g04_room_v2.jpg`):** шахта открыта, столб у конца мостков (на нём встанет шлагбаум), зал и коридор — хорошо; тёмная щель над заслонкой A на месте. Ещё не так: потолок коридора на 0,8 клетки выше (y 4,2); пол станции и кладка под ним до x 10,6 (в игре — яма с x 7, героиня упала бы там, где нарисован пол); под стоянкой вагонетки бетонная тумба (x 24–28 от y 9,3) — подъёмник везёт вагонетку на y 10,6 сквозь неё; низ мостков на 0,4 клетки ниже. Правка 2 (последняя) — по `gemini/level04_fix_mark_v2.png`:

```text
Keep everything exactly as in this picture: the style, the colours, the depth, the corridor, the walkway top, the column at the end of the walkway, both doorways, the windows and the open shaft. I marked a few areas once more; change only them.
RED areas become open space: the dark air of the hall and the open pit going down into black, with dim trestle silhouettes in the haze behind, like the open pit in the middle of the picture. At the left, the tunnel floor, the rubble and the masonry end exactly at the left edge of the big red area: the tunnel mouth opens there into the pit, and nothing solid continues to the right of it. Under the walkway the red strip makes the slab thinner: its underside is the top edge of the red. At the right, remove the concrete block under the shaft completely: the shaft is open from the roof down into the pit; the game draws the cart and its rails there.
The YELLOW area becomes solid: the masonry block above the corridor comes down to the bottom edge of the yellow, so the corridor is lower, its flat soffit just above the top of the entrance doorway.
Leave no red or yellow in the picture.
```

**Детали П-04** — в чате утверждённого фона, отдельным сообщением: «Начало запроса П» из раздела 1, сразу под ним текст ниже. Код: `objects/time_plate.gd`, `rail_switch.gd`, `rails.gd`, `rail_stop.gd`, `minecart.gd`, `wall_clock.gd`. Рычаг, кнопка, лампы, гермодверь, маяк, ящик, заслонка с колесом (Н-5) уже в наборе — не заказываем.

```text
Request P-04: the pieces of the ore-cart hall. One cell is 64 game pixels.
(1) a pressure plate: a flat tread plate 3 cells long and 0.2 cells thick, worn signal-yellow riveted steel with rust at the edges, seen strictly from the side: its front edge and a thin strip of its top;
(2) its housing: a cast-iron frame set into a floor, 3.2 cells long and 0.25 cells tall, with a dark slot along the top that the plate sinks into;
(3) a straight track piece: a steel rail on top of a riveted black steel girder 0.22 cells tall, 4 cells long, rusty, drawn so it can be cut and repeated at any length;
(4) a trestle post: a vertical riveted steel post 0.16 cells wide and 4 cells tall with a foot plate at the bottom and a cap plate at the top, drawn so it can be repeated in length;
(5) a buffer stop for the end of a track: a heavy black steel block 0.7 cells long and 0.6 cells tall with two round spring buffers facing left, worn red and white stripes on its face;
(6) a rail switch box: a small cast-iron box 0.45 cells square, bolted at rail level;
(7) separately, the switch blade: a worn signal-yellow steel bar 1.25 cells long and 0.1 cells thick with a round pivot at its left end (the game turns it);
(8) the cart: a small riveted steel ore tub 1.5 cells long and 0.85 cells tall, worn signal-yellow with rust, open on top, slightly narrower at the bottom, strictly from the side, without wheels;
(9) separately, its wheel: a black steel cart wheel with a flange, a perfect circle 0.31 cells across, seen straight on (the game turns it);
(10) the hoist beam: a rusty black steel I-beam 0.3 cells tall and 4 cells long, drawn so it can be repeated at any length;
(11) the hoist trolley that runs under that beam: a small steel carriage 0.8 cells wide and 0.35 cells tall; separately its two wheels, each a perfect circle 0.2 cells across;
(12) a heavy hoist hook on a small pulley block, 0.5 cells tall;
(13) a straight vertical strip of steel chain, 0.12 cells wide and 2 cells long, drawn so it can be repeated;
(14) a barrier: a vertical steel bar 0.4 cells wide and 2.5 cells tall, worn signal-yellow with black diagonal hazard stripes;
(15) a folding step for a wall: a worn signal-yellow steel step 0.65 cells wide and 0.2 cells thick with a hinge bracket at its right end;
(16) a factory wall clock: round, 1.1 cells across, a black cast-iron rim and an old cracked pale enamel face with plain tick marks, no numbers and no hands;
(17) separately, its two black hands: an hour hand 0.35 cells and a minute hand 0.5 cells long, each with its pivot hole at one end (the game turns them).
```

**Лист П-04, попытка 1 (`raw/p04_sheet_v1.jpg`):** Gemini подмешал за детали комнату из чата (окна, мостки, туман), зелёный не сплошной — по цвету не вырезать. Кузов, колёса, тележка, крюк, цепь, коробка и перо стрелки, часы и стрелки — хорошие. Плита, рама, рельс на балке, стойка и двутавр — в 2,5–5 раз толще тела в игре; упор и ступенька — в три четверти. Второй лист — **новый чат**, приложить только `p04_sheet_v1.jpg`:

```text
Redraw this sheet as a clean sheet of separate game pieces, in the same painting style and colours.
1) The background is flat pure green #00FF00 everywhere, edge to edge: no room, no walls, no windows, no floor, no fog, no glow and no shadow around the pieces. Wide empty green gaps between the pieces, no green inside a piece.
2) Strict side view for every piece, no three-quarter view: the buffer stop and the folding step are seen exactly from the side, flat.
3) Fix the proportions, these are too thick now: the yellow plate is 15 times longer than it is thick; its cast-iron frame is 13 times longer than tall; the rail on its girder is 18 times longer than tall; the trestle post is 25 times taller than wide, with only small foot and cap plates; the hoist I-beam is 13 times longer than tall; the barrier bar is 6 times taller than wide.
4) Keep the cart tub, all the wheels, the trolley, the hook, the chain, the switch box and its blade, the clock and its two hands as they are.
Flat even light, no text, no numbers, no logos.
```


### Уровень 05 «Кран» — один экран, 30×17 клеток

Артём переделал уровень на один экран (PR №121, D215): уступ слева вверху, кран на наклонном рельсе через весь зал, дверь у рельса за плитой на двух цепях, три куска потолка, пол без ямы. Комната темнее обычной (`world.darkness`).

- **Схема:** [gemini/level05_scheme.png](gemini/level05_scheme.png), запасная [gemini/level05_clean.png](gemini/level05_clean.png) (собраны из ветки PR №121). `rect` — `[0, 0, 30.22, 17]`.
- **Номера:** 1 вход на уступе; 2 кран у уступа — код; 3 наклонный рельс крана — код; 4 дверь и плита на цепях — код, на фоне — проём; 5, 6, 7 куски потолка — код; 8 кран у упора — код; 9 пол, куда ложатся куски.

**Запрос Ф-05** (приложить `level05_scheme.png`): «Начало запроса Ф» из раздела 1, затем:

```text
Paint a finished background for a 2D side-view puzzle-platformer, aspect ratio 3:2, at least 3840 px wide, over the attached layout scheme.

THE MOST IMPORTANT THING: DEPTH. The picture must read as a real deep space, like a lit theatre stage or a dollhouse cut open, never as a flat wall or a facade. The camera looks from the side and very slightly from above. There are three planes:
1. NEAR PLANE, the walkable cross-section: the floor of the upper hall, the thick concrete slab between the two storeys, the floor of the boiler room, the outer walls, the narrow shaft wall at the upper right and the foundation. Every floor shows its top face as a worn strip going back into depth, about a quarter of a cell deep, with a dark front edge. Where the near plane is cut open, at the slab between the storeys and at the foundation, we see the cut face of massive dark concrete and rubble, plain and in shadow. No brick facade on the cut faces.
2. MIDDLE: the air of both storeys with dim silhouettes of old machinery at different distances in the haze: idle pipes, valves, a disused boiler, girders, chains. Nothing here is sharp, and nothing stands where the scheme has an orange outline.
3. FAR PLANE: the back walls of both storeys, several metres away: sooty red brick, brick pilasters, iron roof trusses and hanging cables under the roof of the upper hall, one tall arched window with broken panes and night outside high in the upper hall; in the boiler room a lower, darker brick wall with soot above the furnace place and old pipe brackets. It is darker, hazier and smaller in detail than the near plane.
Dust hangs in the air between the planes.

THE LAYOUT IS EXACT. The scheme shows where everything is; keep every edge in the same place and the same size, only add depth to it. The cyan lines are where the heroine walks: the middle of each floor's top face lies exactly on its cyan line. Grey is solid: the outer walls, the slab between the storeys, the shaft wall at the upper right, the small exit platform at the right and the foundation. The dark brown area is open air; the darker band at the top is the roof. The slab between the storeys has three open shafts through it: one under number 4, one under number 9, and one under the exit platform at the right above number 25. Paint each shaft as a dark open well through the slab, its cut concrete sides in shadow; the heroine and the machines go up and down through them. The two low steps in the boiler room floor (under 14 and under 17) are shallow pits in the floor. Magenta rectangles are empty dark doorways. Orange outlines and orange lines are where the game draws machines, levers, carts, rails and pipes on top of your picture: paint there only what is behind them, nothing standing in front. Blue outlines are where the game draws water: paint there only the dry, empty basin or tank wall behind it. The small yellow dots on thin lines are lamp bulbs: paint no lamp. The white circles with numbers are notes for you, listed below. Leave no circles, numbers, text, lines or coloured marks in the picture.

WHAT THIS ROOM IS. An old two-storey factory building at night, cut open so we see both storeys at once. Upper storey: the crane hall, a high hall with a long concrete floor, a crane cab and a cart track along the floor, a status board on the wall, and at the right a narrow brick shaft wall going from the roof down to the floor, with the exit door on a small platform beyond it. Lower storey: the boiler room, a lower, darker space with a furnace, a pump, a sump in the floor at the left, a cart track along the floor rising gently to the right, and a cage lift at the right. The heroine, 1.4 cells tall, starts in the cage at the lower right, works the machines on both storeys, rides the cage and the crane through the shafts and leaves through the door at the upper right. When the player rewinds time, the machines run backwards. This is only so you understand the room. Your picture is the building itself, still and empty: no machines, no cab, no levers, no plates, no carts, no rails, no pipes, no rope, no stone, no cage, no boards, no water, no door leaf, no signs or text. The game draws all of these on top of your picture, exactly where the scheme shows them.

NUMBERS:
1: the game draws a water tank on the left wall of the upper hall. Paint only the brick wall behind it, with old rust stains where a tank has stood for years.
2: the game draws the crane cab here, with two levers and a pressure plate inside. Paint only the hall behind it.
3: the game draws a small cart at the dead end of the track. Paint only the floor.
4: the game draws a cradle hanging over the crane's shaft. Paint the shaft below it open and dark, through the slab.
5: the game draws a lever. Paint only the floor and the wall.
6: the game hangs a status board on the wall here. Paint there a plain, even patch of old plaster on the brick, with no marks on it.
7: the game draws a wooden barrier. Paint only the floor and the wall behind it.
8: the game draws a pressure plate set in the floor. Paint only the plain floor.
9: the game draws a pan hanging over its shaft. Paint the shaft below it open and dark, through the slab.
10: the game draws a large pulley here at the top of the shaft wall. Paint only the top of the brick shaft wall and the roof.
11: the exit: an empty dark doorway in a flat rusty steel frame, set straight into a brick wall that faces us, its threshold on the cyan line of the small platform at the right. The game draws the door leaf.
12: the game draws the rails of the upper hall along this line. Paint only the floor.
13: the game draws a water pipe along this line, from the tank down through the slab into the boiler room. Paint only the walls behind it.
14: the game draws a sump with water here. Paint a dry, dark concrete basin sunk into the floor.
15: the game draws a pump. Paint only the wall and the floor behind it.
16: the game draws a furnace. Paint only the brick wall behind it, blackened with old soot above it.
17: the game draws a small station with a cart in the shallow pit. Paint only the pit and the wall.
18: the game draws a pressure plate, a buffer stop and a pipe joint. Paint only the floor.
19: the game draws a rope hanging from the slab and a heavy stone on it. Paint only the open air of the boiler room and the underside of the slab.
20: the game hangs a second status board here. Paint there a plain, even patch of old plaster on the brick, with no marks on it.
21: the game draws the rails of the boiler room along this line. Paint only the floor.
22: the game draws a cart. Paint only the floor.
23: the game draws a wall torch. Paint only the wall.
24: the game draws a lever. Paint only the floor and the wall.
25: the game draws a cage lift; above it is the third shaft through the slab. Paint only the wall and floor behind the cage.

LIGHT. The picture has no light source of its own: paint no lamps, no light beams, no light cones, no glowing points and no pools of light; the yellow dots are only notes. Light the whole building evenly and softly, like a neutral reference photo: everything visible in its true colours, soft shadows only in corners, under the slab, inside the shafts and in the floor pits. The game adds its own lamps and light on top.
PALETTE. An old abandoned factory, decades without care, warm, dark and rusty: back walls dark red-brown brick #322121 to #945331, sooty and damp, patches of fallen plaster; floor tops worn reddish brown #512D29 to #6B3D33; steel black cast iron under heavy rust #281E1A to #553A29 with orange-brown rust streaks #8A4A26; concrete old dirty warm grey-brown #4A3A32 to #7A6250 with wet stains, cracks and rust drips, never clean light grey; foundation and deep shadows warm near-black #130E0D; roof #0A0A0B; window glass night blue-violet #1A1924; warm brown haze. No clean grey, no yellow cast. Nothing glows; no cyan, purple or magenta anywhere. No people, no text.
DOORWAY. The exit (11) faces us straight on: set flat into a wall that faces the camera, like a door seen from the front, not turned sideways and not in a side wall.
```

**Детали 05:**

- **П-05-а. Кран и рельс** (2, 3, 8). Код: `objects/collapse.gd`. Кран 3 клетки; героиня в нём едет — жёлтая кромка; педаль — жёлтая.
  ```text
  Request P-05-a: (1) a small crane cab 3 cells long and 1.6 cells tall hanging from a trolley: a steel platform with a worn signal-yellow edge and railing, a foot pedal, open to the front; (2) separately, the trolley's two wheels, perfect circles 0.4 cells across; (3) a heavy I-beam rail that can be cut at any length and laid at a slope; (4) an end stop for the rail with a rubber buffer.
  ```
- **П-05-б. Плита на цепях и куски потолка** (4, 5–7). Код: `objects/collapse.gd` (`collapse.gate`).
  ```text
  Request P-05-b: (1) a heavy concrete slab 2.8 cells wide and 2.4 cells tall with exposed rebar and two lifting eyes on top; (2) a chain that can be cut at any length, and one chain broken end; (3) three ceiling chunks of brick and concrete with ragged edges, about 2 cells wide and 0.8 cells thick, a broken truss stub on one; (4) twelve small rubble pieces.
  ```

### Уровень 06 «новый 02 на один экран» — заготовка

Ветка `claude/level-06-flow-one-screen` есть, PR на 27.11 ещё нет. Когда PR уровня влит: добавить уровень в `ITEMS` `tools/gemini_scheme.py` (номера — по его карточке `docs/levels/later/06_flow_screen.md`), `python3 tools/gemini_scheme.py level_06`, дописать сюда номера и запрос Ф-06 по образцу 03 (одна картинка, `rect` печатает скрипт). Детали — брать из 02: поплавки (П-02-а), шлюз и заслонки (П-02-б), штурвал и труба (П-02-в), насосная (П-02-г) — какие останутся в уровне; кнопка — набор.

### Уровень 07 «новый 04 на один экран» — заготовка

Так же, как 06 (ветка `claude/level-07-plates`): схема — после PR, `python3 tools/gemini_scheme.py level_07`. Детали — из 04: плиты (П-04-а), рельсы и стрелки (П-04-б), вагонетка и подъёмник (П-04-в); заслонки — набор (Н-5).

### Уровень 02 «Нырок» (сцена `level_09`) — один экран, 30×17 клеток (С6, 29.11)

- **Схема:** [gemini/level09_scheme.png](gemini/level09_scheme.png), запасная [gemini/level09_clean.png](gemini/level09_clean.png). Карточка — [levels/02.md](../levels/02.md).
- **Картинка:** одна, 3840×2160; в игре — `rect` `[0, 0, 30.22, 17]`. Камера показывает всю комнату (D232, зум 1), так что картинка видна целиком, 2 пикселя картинки на пиксель экрана.
- **Номера:** 1 вход; 2 бак R; 3 задвижка V1 на дне R — код; 4 ступени в R — нарисовать; 5 насос P1 — код; 6 мостки, рычаг V2 — код; 7 насос P2 — код; 8 бак M; 9 поплавок-мост FM — код; 10 уступ; 11 бак T; 12 поплавок-лифт F — код; 13 выход на башне. Оранжевые линии без номеров — трубы насосов, их рисует код (стрелки, бег воды).
- **Почему запрос длинный** (Борис, 29.11): Gemini рисует комнату цельной, только когда понимает, что в ней происходит. Поэтому сначала — что это за зал и как в нём ходит вода, потом по номерам: что это, что тут делает игра и что рисовать ему. Вещи, которые рисует код, названы без цвета, чтобы он их не нарисовал.
- **Имена файлов:** `g09_room_v1.jpg`, `g09_room_dark_v1.jpg` (по сцене `level_09`, чтобы не спутать со старым 02 «Поток», у которого `g02_…`).
- **Проверка:** `python3 tools/gemini_scheme.py level_09 --check docs/art/gemini/raw/g09_room_v1.jpg`.

**Запрос Ф-09** (приложить только `level09_scheme.png`):

```text
Repaint the attached scheme as a finished 2D game background for my side-view puzzle-platformer, 16:9, 3840x2160. Strict side view like the cross-section of a building, no perspective. The scheme is an exact layout: keep every shape in the same place and the same size. Grey is solid masonry: dark red brick walls and riveted steel floor plates on brick plinths with rust streaks. The cyan lines are the top faces of floors: the walking surface must be exactly on them, with a thin strip of the top face visible. Green lines are slopes or flights of worn brick steps: exactly along them. The dark brown area is the inside of a night factory hall: sooty red brick back wall, tall arched windows with broken panes, black cast-iron columns, iron trusses and hanging cables under the roof; the darker band at the top is the roof. Magenta rectangles are empty dark doorways in a flat steel frame, no door leaf. Orange outlines are where the game draws moving things: paint only the back wall there, nothing standing in front of it. Blue outlines are water basins: paint them dry and empty, concrete with dark wet stains and rust; the game draws the water. Small yellow dots on thin lines are lamp bulbs: paint no lamp, only a soft warm cone of light from each dot down the wall and floor, with dust in it, and deep shadows between the cones. Nothing else glows; no cyan, purple or magenta anywhere. The white circles with numbers are notes for you, listed below: leave no circles, numbers, text, lines or coloured marks in the picture. No people.

WHAT THIS ROOM IS. The old pump hall of the same night factory. Three open water tanks are sunk into the floor in a row, and one and the same water is pumped from tank to tank by two pumps that sit in the foundation under the floor. The heroine (1.4 cells tall) enters at the top left, walks over the tanks and leaves through a door high on a brick tower at the right. In the game the water rises and falls, and it runs backwards when the player rewinds time: at the start the water of the first tank drains away down a sewer; the heroine rewinds, dives to a valve at the bottom of that tank while it is still full and turns it; then the water is pumped into the second tank, where it lifts a wide float that becomes a bridge, and then into the deep third tank, where it lifts a float lift up to the exit door. This is only so you understand the room. Your picture is the building itself, still and empty: no water, no floats, no valves, no lever, no pumps, no pipes, no door leaf; the game draws all of these on top of your picture, exactly where the scheme shows them.

THE TANKS. Each tank is an open rectangular concrete tank with a worn riveted steel lip at its rim, cut open like a cross-section: we see its back wall and its flat bottom on the cyan line. Paint them dry, with dark wet stains, rust drips and a clear tide line of old water just under each rim, so the player sees that water stood here. The tank bottoms are as dark as the rest of the floor.

1: the entrance, an empty dark doorway in the left wall; the floor to its right is where the heroine starts.
2: tank R, 7 cells wide and 3 deep. Here the water drains away at the start.
3: the game draws a valve handwheel on the bottom of R that sends the water either down the sewer or on to tank M. Paint only the bare back wall and bottom of the tank there; a dark round pipe opening low in the back wall behind it is welcome.
4: a flight of worn concrete steps inside R exactly along the green line, from the bottom of the tank up to its right rim, built solid against the tank's right wall, so the heroine can walk down to the valve and back up.
5: below the floor, in the foundation, the game draws pump P1 and its pipes (the orange lines): from the bottom of R down to the sewer at the bottom edge of the picture, and across to tank M. Paint plain dark foundation masonry there: no pump, no pipes.
6: a short brick pier between R and M with a riveted steel walkway plate on top, on the cyan line. The game draws a lever here that starts the second pump. Paint only the back wall behind it.
7: under the walkway, in the foundation, the game draws pump P2 that lifts the water from M into T. Plain dark masonry there, no machine.
8: tank M, the same size as R. On its back wall two thin vertical iron guide rails from the bottom to the rim, at both ends of the orange outline 9, where the float rides up and down.
9: the game draws a wide flat steel pontoon float here; it lies on the bottom of the empty tank and rises with the water up to the rim, and then it is the bridge over M. Paint nothing there, only the tank's back wall and bottom.
10: a narrow brick ledge between M and T, at the same height as the floors.
11: tank T, a deep narrow shaft of a tank, 3 cells wide and 7 deep, its bottom near the lower edge of the picture. Two iron guide rails run down its back wall from the rim to the bottom, for the float lift.
12: the game draws a float lift here, a steel platform as wide as the tank, lying on its bottom; water pumped into T lifts it to the rim, and from it the heroine steps up to the exit. Paint nothing there, only the shaft.
13: the exit: an empty dark doorway in a flat steel frame, in the wall above a tall solid brick tower at the right; its threshold is on the cyan line. The game draws a heavy door leaf and a small signal lamp in it.
Lamps hang over the entrance, over the bottom of R, over the walkway, over M and over T and the exit: only their warm cones, as said above.
```

Дальше — общие запросы раздела 1: «стиль» (приложить `raw/f1_room_v1.jpg`), «4K», «Ф-т» (тёмная версия). Предметы этого уровня — код, П-запросы пока не нужны.

**Попытка 1 (29.11, `raw/g09_room_v1.jpg`):** по местам почти точно (полы, баки, ступени, проёмы — в пределах трети клетки), но плоская, как фасад: всё в одной плоскости, кирпич стены переходит прямо в фундамент, у полов нет верхней грани, конусы света — треугольники на стене, баки — рамки в стене. У уровня 01 объём дают: два плана (ближний срез и дальняя стена за тёмным воздухом), верхние грани полов, свет пятнами на полу, чернота под полом. Отсюда запрос «объём» — в том же чате, приложить `raw/f1_room_v1.jpg`:

```text
Keep the layout of the first picture exactly: every floor edge, tank, step, doorway and the tower stay where they are, the same size. But it is too flat, like a painted facade. Repaint it with real depth, like the second image, the first room of the same game:
- Two planes. The near plane is a cut-away cross-section: the floors, the walkway, the ledge, the tanks and the tower. The far plane is the back wall of the hall, several metres behind, darker and hazier, separated from the near plane by dark air and dust. Between them we see the dark floor of the hall going back into depth, with dim silhouettes of old machinery and columns in the gloom.
- A slight view from above: every floor, the walkway, the ledge, the tank rims and the top of the tower show their top face as a strip going back into depth, about a quarter of a cell deep, lit by the lamps, with a darker front edge; the walking line stays where it is now. The tanks are open pits: we look into them and see their far inner wall and their bottom as a surface going back, not a frame on a wall.
- Light with volume: each lamp throws a beam through dusty air that lands as a bright pool on the floor or on the tank bottom under it; the light falls off fast; the back wall gets only a faint glow; the corners and everything below the floors sink into near black.
- Below the floors there is no brick facade: it is the cut face of the foundation, massive dark concrete and rubble in deep shadow, plain and darker than the hall.
- The tower at the right is a solid block like the block at the right of the second image: a lit top face and a front face with rust streaks.
Keep the arched windows, trusses, cables and colours. Paint no lamps, no water, no floats, no valves, no pumps, no pipes, no door leaf, no people, no text.
```

Запрос «объём» с картинкой уровня 01 не помог (Борис, 29.11): картинка 01 сбивает Gemini. Причина плоскости — в нашем же общем начале запроса: «strict side view, no perspective» и «grey is dark red brick walls» — он и нарисовал кирпичный фасад без глубины. Отсюда запрос Ф-09 v2: новый чат, приложить только `level09_scheme.png`, объём — с первой строки, без картинки 01. Файл — `g09_room_v2.jpg`.

**Запрос Ф-09 v2:**

```text
Paint a finished background for a 2D side-view puzzle-platformer, 16:9, 3840x2160, over the attached layout scheme.

THE MOST IMPORTANT THING: DEPTH. The picture must read as a real deep space, like a lit theatre stage or a dollhouse cut open, never as a flat wall or a facade. The camera looks from the side and very slightly from above. There are three planes:
1. NEAR PLANE, the walkable cross-section: the floors, the tanks, the walkway, the ledge and the tower. Every floor, rim and top shows its top face as a lit strip going back into depth, about a quarter of a cell deep, with a dark front edge. Under the floors the near plane is cut open: the cut face of the foundation, massive dark concrete and rubble, plain and in deep shadow, almost black at the bottom of the picture. No brick facade below the floors.
2. MIDDLE: the dark floor of the hall going back into the gloom behind the tanks, with dim silhouettes of old machinery, pipes and cast-iron columns at different distances, fading into haze. Nothing here is sharp or bright.
3. FAR PLANE: the back wall of the hall, several metres away: sooty red brick, tall arched windows with broken panes and night outside, iron trusses and hanging cables under the roof. It is darker, hazier and smaller in detail than the near plane.
Dust hangs in the air between the planes.

THE LAYOUT IS EXACT. The scheme shows where everything is; keep every edge in the same place and the same size, only add depth to it. The cyan lines are where the heroine walks: the middle of each floor's top face lies exactly on its cyan line. The green line is a flight of steps: exactly along it. Grey is solid: floors, the walls of the tanks, the tower and the foundation. The dark brown area is the open air of the hall; the darker band at the top is the roof. Magenta rectangles are empty dark doorways in a flat steel frame, no door leaf. Orange outlines and orange lines are where the game draws moving things and pipes on top of your picture: paint there only what is behind them, nothing standing in front. Blue outlines are the insides of water tanks: paint them dry and empty; the game draws the water. The small yellow dots on thin lines are lamp bulbs: paint no lamp. The white circles with numbers are notes for you, listed below. Leave no circles, numbers, text, lines or coloured marks in the picture.

WHAT THIS ROOM IS. The old pump hall of a night factory. Three open water tanks are sunk into the floor in a row, and one and the same water is pumped from tank to tank by two pumps hidden in the foundation. The heroine, 1.4 cells tall, enters at the top left, crosses over the tanks and leaves through a door high on a brick tower at the right. In the game the water rises and falls, and it runs backwards when the player rewinds time: at the start the water of the first tank drains away into a sewer; the heroine rewinds, dives to a valve on the bottom of that tank while it is still full and turns it; then the water is pumped into the second tank and lifts a wide float that becomes a bridge, and then into the deep third tank, where it lifts a float lift up to the exit. This is only so you understand the room. Your picture is the building itself, still and empty: no water, floats, valves, lever, pumps, pipes or door leaf. The game draws them.

THE TANKS are open concrete pits with a worn riveted steel lip on the rim. We look down into them: we see their far inner wall and their bottom as a surface going back into depth; the near wall is cut away. Dry, with dark wet stains, rust drips and a clear tide line of old water just under each rim, so the player sees that water stood here.

NUMBERS:
1: the entrance, an empty dark doorway in the left wall; the floor to its right is where the heroine starts.
2: tank R, 7 cells wide and 3 deep.
3: the game draws a valve handwheel on the bottom of R. Paint only the tank's inner wall and bottom there; a dark round pipe opening low in the inner wall behind it is welcome.
4: worn concrete steps inside R exactly along the green line, from the bottom of the tank up to its right rim, built solid against its right wall; each step shows its top face.
5: in the foundation under R the game draws pump P1 and its pipes. Paint plain dark foundation there.
6: a short pier between R and M with a riveted steel walkway on top. The game draws a lever here.
7: in the foundation under the walkway the game draws pump P2. Plain dark foundation there.
8: tank M, the same size as R. Two thin vertical iron guide rails on its far inner wall, at both ends of the orange outline 9, from the bottom to the rim.
9: the game draws a wide flat float here that rises with the water and becomes the bridge. Paint nothing there.
10: a narrow ledge between M and T, at the same height as the floors.
11: tank T, a deep narrow shaft, 3 cells wide and 7 deep. Two iron guide rails run down its far inner wall for the float lift.
12: the game draws the float lift here. Paint nothing there.
13: the exit: an empty dark doorway in a flat steel frame above a tall solid brick tower at the right; the tower is a solid block with a lit top face and a front face with rust streaks. Its threshold is on the cyan line.

LIGHT. Paint no lamps, only their light. From each yellow dot a soft warm beam falls through dusty air and lands as a bright pool on the top face of the floor or on the tank bottom below it; the light falls off fast. The back wall gets only a faint warm glow. Deep shadows between the beams; the corners and everything below the floors sink into near black. Nothing else glows; no cyan, purple or magenta anywhere. No people, no text.
```

**v2 тоже не то** (Борис, 29.11): объём есть, но дальняя стена теряется, баки слишком светлые, всё «свежее и новое» — ушёл стиль заброшенной ржавой фабрики, который был у v1. Новая генерация по длинному запросу меняет всё сразу. Поэтому дальше — **правка v1 по шагам** (как заслонка 22.11: одна правка — одно сообщение): новый чат, приложить только `raw/g09_room_v1.jpg`, сообщения по одному, после каждого смотреть, плохое — «Undo that change» и следующая. Удачный итог — `g09_room_v3.jpg`.

Сообщение 1 (с картинкой):

```text
This is the background of my 2D side-view game. I like its style exactly as it is: an abandoned, broken, rusty night factory, soot, damp, decay, nothing new or clean. The layout is exact and must not change: every floor edge, tank, step, doorway, window and the tower stay where they are, the same size. The only problem: it looks flat, like a painted facade. I will ask for small changes one at a time; change only what I ask, keep everything else.
First change: everything below the walking level, the brick and the stone blocks under the floors, around and under the tanks and under the tower, sinks into deep shadow, darker and darker downwards, almost black at the bottom edge. It is the cut-away foundation in the dark, not a lit wall. Keep everything above the walking level exactly as it is.
```

Сообщение 2:

```text
Next change, keep the style and the layout: the floors, the walkway, the ledge, the tank rims and the top of the tower get a visible top face, a narrow worn rusty strip going back into depth, as seen very slightly from above, catching a little of the lamp light. Do not move their edges.
```

Сообщение 3:

```text
Next change, keep the style and the layout: the three tanks become open pits we look into. Their bottom is a narrow dirty floor going back into depth, their inner back wall is in shadow, darker than the hall wall above. Keep the stains, rust drips and tide lines; nothing gets brighter or cleaner.
```

Сообщение 4:

```text
Next change, keep the style and the layout: the back wall with the windows feels further away: slightly darker and hazier, with dust in the air in front of it. The light beams hang in the air between it and us and end as dim pools of light on the floors. Keep it old, sooty and broken.
```

### Уровень 05 «Напарница» (сцена `level_12`) — 52×34 клетки, два этажа (1.12)

- **Схема:** [gemini/level12_scheme.png](gemini/level12_scheme.png) (номера), без номеров — [gemini/level12_clean.png](gemini/level12_clean.png); как уровень выглядит в игре — [gemini/level12_shot.png](gemini/level12_shot.png). Номера — `ITEMS["level_12"]` в `tools/gemini_scheme.py`, места — из `tools/level_12_layout.json`. Карточка — [levels/05.md](../levels/05.md).
- **Картинка:** две, ровно освещённая и ночная, 3:2 (комната 52×34 — не 16:9).
- **Номера:** 1 бак C — вода, код; 2 кабина крана с рычагами T, H и плитой D2 — код; 3 тележка G в тупике — код; 4 люлька UP над шахтой крана — код; 5 рычаг U; 6 табло зала; 7 барьер B; 8 плита D3; 9 чаша P над её шахтой; 10 блок на стене шахты; 11 выход — дверь E (проём рисует картинка, створку — код); 12 рельсы зала; 13 стояк воды от C вниз; 14 сборник A — вода; 15 насос M; 16 печь F; 17 станция DOWN с тележкой W2; 18 плита D1, упор и стык; 19 верёвка R и камень K; 20 табло котельной; 21 рельсы котельной; 22 тележка V; 23 факел; 24 рычаг S; 25 клеть L, героиня начинает в ней. Всё, кроме 11, рисует код: на картинке там только стена и пол.
- **Имена файлов:** `g12_room_v1.jpg`, `g12_room_dark_v1.jpg`.
- **Проверка:** `python3 tools/gemini_scheme.py level_12 --check docs/art/gemini/raw/g12_room_v1.jpg`.

**Запрос Ф-05** (новый чат, приложить только `level12_scheme.png`):

```text
Paint a finished background for a 2D side-view puzzle-platformer, aspect 3:2, at least 3840 px wide, over the attached layout scheme.

THE MOST IMPORTANT THING: DEPTH. The picture must read as a real deep space, like a lit theatre stage or a dollhouse cut open, never as a flat wall. The camera looks from the side and very slightly from above. NEAR PLANE: the floors, the thick middle floor slab between the two storeys, the walls and the foundation; every floor shows its top face as a worn strip going back into depth, about a quarter of a cell deep, with a dark front edge; where a slab is cut open we see the cut face of massive dark concrete. FAR PLANE: the back walls of both storeys, several metres away: sooty red brick, iron trusses under the roof, cables, pipes, a tall arched window with night outside in the upper hall; darker and hazier than the near plane. Dust hangs in the air.

THE LAYOUT IS EXACT. Keep every edge of the scheme in the same place and the same size, only add depth to it. The cyan lines are where the heroine walks: the middle of each floor's top face lies exactly on its cyan line. Grey is solid: walls, the middle floor slab, the shaft wall at the upper right, the foundation. The dark brown area is open air; the darker band at the top is the roof. The middle slab has three open shafts going through it (under 4, under 9, and under the exit platform at the right): paint them as dark open shafts with the slab's cut faces at their sides.

WHAT THIS ROOM IS. An old two-storey factory hall at night. Upper storey: the crane hall, a long concrete floor with an overhead crane and a cart track. Lower storey: the boiler room, with a furnace, a pump, a sump, a cart track along the floor and a cage lift at the right.

NUMBERS. Orange outlines and orange lines are things the game draws itself: paint there only the plain back wall and floor, nothing in front.
1: a water tank high on the left wall (the game draws it and its water). Paint only the brick wall behind it.
2: the game draws the crane cab with its levers. Paint only the hall behind.
3: the game draws a small cart at the dead end. Paint only the floor.
4: the game draws a cradle hanging over the crane's shaft. Paint the shaft open and dark.
5, 7, 8: a lever, a wooden barrier and a pressure plate, drawn by the game. Paint only the floor and wall.
6 and 20: the game hangs a status board on the wall here. Paint only a plain, even patch of old plaster on the brick, with no marks on it.
9: the game draws a pan hanging over its shaft. Paint the shaft open and dark.
10: the game draws a pulley here. Paint only the top of the shaft wall.
11: the exit: an empty dark doorway in a flat rusty steel frame, set straight into a brick wall that faces us, its threshold on the cyan line of the small platform at the right. The game draws the door leaf.
12 and 21: the game draws the rails. Paint only the floor.
13: the game draws a water pipe along this line. Paint only the wall behind it.
14: the game draws a sump with water here. Paint a dry, dark concrete basin sunk into the floor.
15, 16: the game draws a pump and a furnace. Paint only the wall and the floor behind them, a little sooty around 16.
17, 18, 22, 23, 24: carts, plates, a torch and a lever, drawn by the game. Paint only the floor and wall.
19: the game draws a rope and a hanging stone. Paint only the open air of the boiler room.
25: the game draws a cage lift; the heroine starts in it. Paint only the wall and floor behind.

LIGHT. The picture has no light source of its own: paint no lamps, no cables, no light cones and no glowing points; the yellow dots are only notes. Light the whole room evenly and softly, like a neutral reference photo. The game adds its own lamps at the yellow dots.
PALETTE. An old abandoned factory, decades without care, warm, dark and rusty: dark red-brown sooty brick, patches of fallen plaster; floors worn reddish brown; black cast iron under heavy orange-brown rust with rust streaks; old dirty warm grey-brown concrete with wet stains and cracks. No blue or grey modern factory look.
DOORWAY. The exit (11) faces us straight on, set flat into a wall that faces the camera, not turned sideways.
Leave no numbers, outlines or coloured lines of the scheme in the picture.
```

**Ф-т-05** (тот же чат, к утверждённой картинке):

```text
The same image, exactly the same, at night with every light out: the whole building in deep darkness, only faint cold moonlight from the window, details still faintly visible. Change nothing else.
```

**Попытка 1 (1.12, `raw/g12_room_v1.jpg`, 2000×1342):** верх по местам: пол зала на голубой линии, шахта под 4 и под 9, стена шахты, окно, пятна штукатурки под табло, проход выхода лицом к нам. Не так: лишняя дыра в полу зала и висящая бетонная колонна у 19; шахта клети справа закрыта перекрытием (у выхода стена вместо подъёма); полка поперёк котельной; пол котельной идёт в гору вправо, справа приподнят и с ямой у клети (там, где начинает героиня), а должен быть ровным на голубой линии; ямы 14 и 17 слишком глубокие. Правка — разметкой [gemini/level12_fix_mark.png](gemini/level12_fix_mark.png), как у 04 (тот же чат, приложить только её):

```text
Keep everything exactly: the style, the colours, the depth, the brick walls, the window, the roof trusses, the upper hall floor, the slab between the storeys, the shaft wall at the upper right, the exit doorway and the two plaster patches. In this copy I marked areas to change; change only them.
RED areas become open space: the air of the room with the plain sooty brick back wall behind it, exactly like the wall right next to each red area. Remove every column, box, shaft, ledge, shelf and floor inside the red.
- The tall red block under the upper floor, left of the middle: no hollow concrete column hangs there; it is open air of the boiler room down to the back wall.
- The long thin red band across the boiler room: there is no ledge or gallery; the back wall goes straight down there.
- The red area at the right of the slab, between the concrete shaft wall and the small exit platform: it is an open dark shaft right through the slab, from the upper hall down into the boiler room, with the cut concrete sides of the slab in shadow. A cage lift goes up and down through it. The exit platform at the far right stays, small, under the doorway.
- The big red wedge over the boiler room floor at the bottom right: the boiler room floor is completely FLAT and level from the furnace to the right wall. Its top face lies exactly at the bottom edge of the red, at the same height as the floor at the left of the red. No slope, no ramp, no raised part at the right.
YELLOW areas become solid: plain dark concrete and rubble of the foundation, like the foundation next to them.
- The yellow block in the slab, left of the middle: the slab is solid and whole there, no hole in the upper floor; only the one shaft at its left stays open.
- The yellow area at the bottom right: no pit in the floor there; the flat floor goes on over it.
- The two yellow areas at the bottom left: the two pits in the floor are shallow, about knee deep, their bottoms at the top edge of the yellow.
Leave no red or yellow in the picture.
```

**Попытка 2 (1.12, `raw/g12_room_v1b.jpg` — ответ Gemini на разметку):** убрал колонну у 19 и яму у клети, но закрыл шахту крана под 4, не открыл шахту клети и оставил пол котельной в горку. Дальше — кодом, как у 04 (D273): **`raw/g12_room_v2.jpg`** — шахта крана взята из попытки 1, шахта клети вырезана по образцу шахты чаши, пол котельной опущен на голубую линию (сдвиг столбцов картинки ниже шва). Осталось как есть: полка поперёк котельной (дальний план), ямы 14 и 17 глубже схемы. Её и вставлять.

## 3. Что делает Claude Code, когда картинка готова

- Проверка: `python3 tools/gemini_scheme.py level_NN --check raw/…jpg [--part K]`.
- Фон на один экран — как у 01 (D141): `world.backdrop` уровня (`lit`, `dark`, `rect`, `cone`, `painted`) в `levels.json`; узлы, чьё неподвижное уже на картинке, — в `painted`.
- Фон из частей — сначала код: `world.backdrop` со списком картинок (каждая со своим `rect`), сжатие текстур для веба (несжатые 4K-картинки: 33 МБ видеопамяти каждая, у 02 их было бы шесть). Пока кода нет — части не вставлять (D199).
- Деталь — строка в `PIECES` `tools/cut_kit.py` (`TEXEL = 2`), путь в `look.json`, строка в `log.md`; объект рисует картинку вместо кода.

**v2 после «more depth» (29.11, `raw/g09_room_v2.jpg`) — берём её:** объём «в сотни раз лучше» (Борис), расстановка по схеме (полы, баки, ступени, проёмы — в пределах трети клетки; башня выхода на полклетки левее, тёмный проём под мостками). Плохо: цвет серый, стальной, «новая фабрика»; ламп нет — свет идёт из-под крыши, а не из точек схемы, где код вешает лампы. Правим её в том же чате, по одному сообщению (плохое — «Undo that change»):

Цвет и возраст:

```text
Keep this picture exactly: the same layout, the same depth, the same composition, every edge where it is. Change only the colours and the age of the materials: this is an old abandoned factory, decades without care, not a new one. The back wall is dark red brick, sooty and damp, with patches of fallen plaster. Every steel part, the trusses, columns, the walkway plate, the tank rims, the guide rails, the door frames and the tower, is covered in heavy orange-brown rust with rust streaks running down. The concrete of the tanks and floors is old and dirty, yellow-brown, with dark wet stains, cracks, moss and rust drips, not clean grey. The haze in the air is warm amber and brown, not grey or blue. The whole picture in warm tones: deep browns, rust orange, dark brick red and black, lit by warm amber light like old tungsten bulbs.
```

Лампы:

```text
Keep everything else exactly. Fix the lamps: the light must not come from under the roof. Five lamps hang on long thin cables from the roof trusses, and each cable ends at a bulb point at its yellow dot of the scheme: 1 over the entrance floor, a little above the top of the entrance doorway; 2 over the left part of the first tank, hanging low, about the height of a person above the floor; 3 over the riveted walkway, at the height of the top of the entrance doorway; 4 over the middle of the second tank, hanging low; 5 over the deep third tank left of the tower, the highest, at the height of the top of the exit doorway. Paint no cable and no lamp body or shade, only a small soft warm glow at that point: the game draws the lamp and its cable there. From each bulb point a warm amber cone of light opens downwards through the dusty air and lands as a pool of light on the floor or on the tank bottom below it. Above the bulbs it is dark: no light under the roof.
```

Мостки (если мешает тёмный проём под ними):

```text
Keep everything else exactly. Under the riveted walkway between the first and the second tank there must be no opening: fill it with the same solid dark foundation as around it.
```

Проходы (Борис, 29.11: в v2 вход и выход стоят боком, а у нас проход — в стене лицом к нам; створку выхода код рисует плоской):

```text
Keep everything else exactly. Fix the two doorways: both must face us, flat in a wall that faces the camera, like a door seen straight from the front, not turned sideways and not in a side wall. The entrance at the left: a dark empty doorway in a flat steel frame, set straight into a brick wall that faces us, with the floor in front of it. The exit at the right: a dark empty doorway in a flat steel frame, set straight into the front of the brick wall above the tower, its threshold on the top of the tower, facing us. Both openings are plain dark rectangles of the same place and size as now, no door leaf: the game draws the door.
```

Порядок: цвет → лампы → проходы → мостки; потом «Ф-т» (тёмная версия).

Лампы (Борис, 29.11: по прежнему запросу вышли чёрные полосы проводов без ламп — лампу и провод рисует код, как у уровня 01, на картинке их быть не должно; запрос «Лампы» выше поправлен):

```text
Keep everything else exactly. Remove the black lamp cables completely: the game draws each lamp and its cable on top of the picture. Leave only the light: at each bulb point a small soft warm glow, and from it the warm amber cone of light down through the dusty air to a pool of light on the floor or the tank bottom, exactly where they are now.
```

### «Нырок», заход 4 (29.11, опрос Бориса: 10 вопросов)

Решено: на картинке **нет своего света** — комната освещена ровно, без конусов и точек; свет даёт игра (конусы под нашими лампами, тёмная версия — Gemini «свет выключен»). Палитра — **цвета уровня 01 словами и кодами** (сняты с `f1_room_v1.jpg`: стена #322121…#945331, верх пола #512D29…#6B3D33, ржавый блок #281E1A…#553A29, тени #130E0D, крыша #0A0A0B, окна #1A1924), картинку 01 не прикладывать. Выход — **по разметке на картинке** `gemini/level09_exit_mark.png` (жёлтое — плоская стена лицом к нам над башней, пурпурное — проём); вход не трогаем. Пробуем **оба пути**: правка v2 (чат А) и новая генерация (чат Б); берём лучшую. Трубы, насосы, V1, V2, поплавки — **детали Gemini на зелёном** (запрос П-09). Всё сразу, один PR.

**Чат А — правка v2.** Новый чат, сообщение 1 — приложить `raw/g09_room_v2.jpg`:

```text
This is the background of my 2D side-view game. Keep the picture exactly: the layout, the depth, every edge, every object and the composition. Change only the light: remove all painted light. No light beams from the roof, no light cones, no glowing points, no pools of light, no bright spots. Light the whole room evenly and softly, like a neutral reference photo: everything visible in its true colours, soft shadows only in corners, under the floors and deep inside the tanks. The game adds its own lamps and light cones on top later, so the picture must have no light source of its own.
```

Сообщение 2 (палитра):

```text
Keep everything exactly, change only the colours, to the palette of the first room of the same game: an old abandoned factory, decades without care. Back wall: dark red-brown brick, from #322121 in shadow to #945331, sooty and damp, with patches of fallen plaster. Floors and the walkway top: worn reddish brown, #512D29 to #6B3D33. Steel (trusses, columns, tank rims, guide rails, door frames, the tower's iron): black cast iron under heavy rust, #281E1A to #553A29, with orange-brown rust streaks #8A4A26. Tank concrete: old dirty warm grey-brown, #4A3A32 to #7A6250, with dark wet stains, moss and rust drips, never clean light grey. Foundation and deep shadows: warm near-black #130E0D. Roof: #0A0A0B. Window glass: dark night blue-violet #1A1924. The haze is warm brown, not grey. Warm, dark and rusty: no clean grey, no yellow cast.
```

Сообщение 3 (выход) — приложить `level09_exit_mark.png`:

```text
Keep everything exactly. In this copy I marked one place. Inside the yellow area there must be a flat brick wall that faces us straight on, like the back wall: not a side wall, not seen at an angle. It stands on the top of the tower and goes up to the roof. The magenta rectangle is the exit: paint there an empty dark doorway in a flat rusty steel frame set straight into that wall, facing us, its threshold on the tower top, the same place and size as the magenta rectangle. Remove the old doorway in the side wall. Leave no yellow or magenta in the picture.
```

Сообщение 4 (тёмная версия, к последней удачной):

```text
The same image, exactly the same, at night with every light out: the whole hall in deep darkness, only faint cold moonlight from the windows, details still faintly visible. Change nothing else.
```

**Чат Б — новая генерация.** Новый чат, приложить только `level09_scheme.png`, текст — запрос Ф-09 v2 выше, но абзац LIGHT заменить на этот (и дописать два абзаца ниже); потом «More depth…» при нужде; потом сообщения 3 (выход, но разметку делает Claude по новой картинке) и 4 чата А.

```text
LIGHT. The picture has no light source of its own: paint no lamps, no light beams, no light cones, no glowing points and no pools of light; the yellow dots are only notes. Light the whole room evenly and softly, like a neutral reference photo: everything visible in its true colours, soft shadows only in corners, under the floors and deep inside the tanks. The game adds its own lamps and light on top.
PALETTE. An old abandoned factory, decades without care, warm, dark and rusty: back wall dark red-brown brick #322121 to #945331, sooty and damp, patches of fallen plaster; floor tops worn reddish brown #512D29 to #6B3D33; steel black cast iron under heavy rust #281E1A to #553A29 with orange-brown rust streaks #8A4A26; tank concrete old dirty warm grey-brown #4A3A32 to #7A6250 with wet stains, moss and rust drips, never clean light grey; foundation and deep shadows warm near-black #130E0D; roof #0A0A0B; window glass night blue-violet #1A1924; warm brown haze. No clean grey, no yellow cast.
EXIT. The exit doorway (13) faces us straight on: a flat brick wall facing the camera stands on the top of the tower and goes up to the roof, and the doorway is set straight into it, not in a side wall and not turned at an angle.
```

**Детали П-09** — в чате, где получился утверждённый фон (стиль), отдельным сообщением: начало «Начало запроса П» из раздела 1, сразу под ним:

```text
Request P-09: the pieces of the pump hall. One cell is 64 game pixels.
(1) pump casing: a squat cast-iron centrifugal pump seen from the side, a round casing 1.0 cell across with a flanged inlet on the left and a flanged outlet on top, bolted to a small base; in the middle of the casing a round dark opening 0.7 cells across, empty;
(2) separately, its impeller: a perfect circle 0.7 cells across with three curved blades, seen straight on (the game turns it);
(3) a straight steel water pipe 0.25 cells thick and 4 cells long, rusty, with a bolted flange joint in the middle, drawn so it can be cut and repeated at any length;
(4) a 90-degree elbow of the same pipe, with flanges at both ends;
(5) a pipe end with a wall flange, where the pipe enters a concrete wall;
(6) a valve body: a heavy cast-iron gate valve 1 cell wide on a short pipe, with a spindle on top and no wheel;
(7) separately, its handwheel: a worn signal-yellow steel handwheel with four spokes, a perfect circle 0.8 cells across, seen straight on (the game turns it);
(8) a lever stand: a small cast-iron box 0.6 cells wide with a slot on top;
(9) separately, its handle: a worn signal-yellow steel lever 0.9 cells long with a black rubber grip;
(10) a direction plate: a small rusty steel plate 0.5 cells wide with a painted pale arrow pointing right (the game turns it);
(11) the bridge float: a riveted steel pontoon 4 cells long and 0.45 cells tall in worn signal-yellow paint with rust at the edges, a flat walkable top with anti-slip plates, guide shoes at both ends;
(12) the lift float: the same pontoon 3 cells long and 0.45 cells tall.
```

Код (Claude): картинка со своим светом больше не нужна; конусы — `world.backdrop.cone` под лампами; в уровнях с толчками (01, 05) конус пока не качается вместе с лампой — доделать в коде фона (`world_backdrop.gd`, `lamp_at` из `WorldLight` каждый кадр).
