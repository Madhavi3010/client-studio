# Client Studio: project handoff (for Claude Code)

## What this is
"Client Studio" is a perfume-manufacturing **client portal + manufacturer dashboard**, built as a single-file interactive prototype: `olfactory-portal.html` (~94 KB, ~478 lines, vanilla JS, no build step, no framework). Two modes: **demo** (sample data embedded in the file, nothing saved) and **cloud** (sign in; data loaded from and saved to Supabase, see below).

- Live site: https://madhavi3010.github.io/client-studio/ (GitHub Pages from `main`)

- Published prototype (Claude artifact): https://claude.ai/artifact/TRecUtj2tjTxFA6oMGdkv4 (version 38 at time of writing)
- Owner: Madhavi (Chotu). Prefers direct, concise answers and complete, ready-to-use code files (not partial diffs).
- Reference sites she asked to match: https://everfumed.com/interactive/ and https://everfumed.com/fragrance-wheel/ (wheel look and drill-down animation).

## Files
| File | Purpose |
|---|---|
| `olfactory-portal.html` | The whole app. Edit this. |
| `supabase/*.sql`, `supabase/SETUP.md` | Database schema, security rules, sample data, user setup |
| `data/sales-upload-template.csv` | Upload template (Perfume, City, Month, Units) |
| `sample-sales-upload.csv`, `upload-A/B/C-*.csv` | Test uploads (columns: Perfume, City, Units). A boosts sweet notes, B fresh notes, C woody/amber (Oud Noir). |
| `client-portal.html` | Older earlier version, not in use. |

## Roles and tabs
Role switch in header (`S.role`): `t1/t2/t3` = three client tenants (default `t1` Aroma Retail Ltd), `m` = manufacturer.
- **Client tabs:** Overview (map) · Olfactory graph · My fragrances · Sales by region · New ideas
- **Manufacturer tabs:** Overview · Olfactory graph · Insights · Clients · Compose ideas · Admin (signed-in manufacturer only; the only tab when the database has no perfumes yet)
- Header: Live pause/resume, role select, "Upload your data". Top strip: Design option (Maison / Sage) and Mode (Light / Dark).

## Architecture (all in one `<script>`)
- Global state `S`: `mode, role, tab, fam, gr, hs, ui, gz, gs, gn, j, pid, sty, min, cc, cj, msg, last`.
  - `gz` = zoomed family index (-1 none), `gs` = zoomed subcategory index, `gn` = selected note, `j` = selected city index, `pid` = selected perfume id, `fam` = selected family filter, `gr` = region filter for graph.
- `render()` rebuilds the header chips and the current tab view into `#v`, then calls `post()` (count-up numbers, `[title]` to `data-tip`, sortable tables, scroll reveal, moves the `.gd` guide strip to the end of the page, wheel animation, listeners).
- View functions: `mapv` (Overview), `graphv` (wheel), `cv` (client tabs port/works/idea), `mv` (manufacturer tabs), plus helpers `heat, radar, scat, pyr, mix, concept, ideas, GD`.
- **Data:** `N` (27 notes: name, family f, layer l = t/h/b, weight w, intensity i), `F` (7 families: Citrus, Fresh, Floral, Gourmand, Woody, Amber, Musk), `FC` family colours, `R` (14 cities), `MKT` (demand per city per family, sample benchmark), `T` tenants with perfumes (`id, n, t/h/b notes, u[] units per city`).
- Helpers: `nw(p)` note weights (top .2, heart .3, base .5), `fw` family weights per perfume, `port(t)` portfolio mix, `heav` strength, `pos(p)` map position (warmth, intensity).
- Event handling: one delegated click handler using `e.target.closest('[data-a]')`. Actions: tab, ui, mode, gz, gs, gnote, gsel, gback, zoomc, pf (pick perfume), sty, live, sample, upok, upno, req, send. Second handler for graph hover/select (`[data-hn],[data-hp],[data-hf]` via `gset`). Tooltip IIFE shows `#gtip` for graph items and any `[data-tip]` (tooltip text is plain text, not HTML).
- Live feed: a timer adds simulated orders; `livePatch()` only updates the Overview. It must not re-render other tabs (it caused flicker).

## Olfactory wheel (hardest part)
- SVG, viewBox `4 4 992 992`, centre 500. Rings: hub r150, family ring 156–312, notes ring 318–462. Angles are measured clockwise from the top.
- 3 drill levels like Everfumed: overview (7 equal family sectors, subcategory arcs and note arcs outside), family zoom (`S.gz`), subcategory zoom (`S.gs`). Hub click = back one level (`gback`). Breadcrumb `.bc` (a div, not `<nav>`).
- Taxonomy `WTX`: Citrus (Bergamot, Lemon, Grapefruit, Mandarin) · Fresh (Aquatic[Marine accord], Aromatic[Mint], Green[Green tea]) · Floral (White Floral[Jasmine, Tuberose, Orange blossom], Rose, Iris) · Gourmand (Vanilla, Tonka bean, Coffee, Caramel) · Woody (Sandalwood, Cedar, Vetiver, Patchouli, Oud) · Amber (Spicy[Saffron, Cardamom], Amber, Labdanum) · Musk (White musk, Ambroxan). This grouping is my own, not Everfumed's; Everfumed has 6 families (has Incense, we do not).
- Animation: `graphv()` builds a model array `WM` of arcs (key, r0, r1, a0, a1, par, hid). `wcap()` stores the old SVG + model before navigation; `wheelAnim()` morphs new arcs from old/parent geometry (~600 ms easeInOutCubic) and cross-fades the old layer. Keys: `f<i>`, `n:<name>`, `s:<f>:<i>`.
- Note shading: `used[note]` is weighted by each perfume's **units** (`ws`), shading `NT()` is scaled to the best note. So uploads change the ring colours.
- Search box: suggestion dropdown (families, groups, notes) via `gsug/gpick`.
- Hover on a perfume circle shows a Top/Heart/Base triangle in the tooltip.

## Upload flow
`startUp → uprun → upHTML → upsave` (cloud: `cloudSave`). Header matching via `SYN` synonyms (perfume/product/sku, city/region/market, units/qty, month/date/period). CSV parsed by `csv()`; Excel by SheetJS (`readXL`, loaded on demand from jsdelivr). Month parsed by `pmonth()` (2026-11, 2026-11-15, 15/11/2026 = dd/mm/yyyy, 11/2026, Nov 2026); no month column = current month. Preview + column mapping + "Confirm and save". Demo: replaces units in memory. Cloud (`cloudSave`): stores the original file in Storage bucket `uploads/<client_id>/<ts>-<name>` first, inserts an `uploads` row (with `file_path`, `months`; falls back without them if 006 isn't run), upserts `sales` on (perfume_id, city_id, month); if the sales step fails it deletes the uploads row and the file. Then reloads.

Upload history: `loadUploads()` → `UPL` (latest 100). `uplist(false)` = "Your uploads" on Sales by region (client); `uplist(true)` = "Recent uploads" in Admin (all clients). Download via `createSignedUrl` (60 s) on `[data-a=dlup]`.

## Cloud (Supabase, free plan)
- Project URL `https://lvaxbkhkypvvmkisbsvi.supabase.co`, publishable key in the file (safe for browser code). **Never put the secret key or DB password in this repo.**
- SQL in `supabase/`: `schema.sql` (tables + Row Level Security + storage bucket + `set_share`), `seed.sql` (generated from the embedded sample data), `add-user.sql`, `002-share-setting.sql`, `003-grants.sql`, `004-ideas.sql`, `005-admin.sql`, `006-upload-history.sql`, `007-demand-source.sql` (one-off updates for projects created before those existed), `SETUP.md`.
- Security: client logins see only their `client_id` rows; manufacturer sees all (`is_manufacturer()`, `my_client()` helpers). A trigger blocks sales attached to another client's perfume.
- App: `authUI()` login overlay (or "View the demo"), `start()` reads `profiles`, `loadCloud()` pages through clients/perfumes/perfume_notes/sales and rebuilds `T`; keeps every month in `SER[perfume_id][YYYY-MM-01] = units per city (null = no number)` and `MONTHS`; `applyMonth()` sets each `p.u` for `S.mon` ('' = latest month that has a number for that perfume + city). Clients with no perfumes are skipped. `ME` = signed-in profile (null in demo). The simulated live feed is off when signed in (`lev()` returns), the sample-upload button is hidden, and client logins can't switch company.
- Admin tab (`admv`, actions via `aact`): add/rename clients (ids `t<n>` via `nextCl`), add/edit/delete perfumes (form state `ED`, ids via `nextPid`, saved atomically by RPC `admin_save_perfume`; delete cascades sales after a confirm), logins list via RPC `admin_users` with access dropdown `[data-acc]` → RPC `admin_set_access` (can't remove own manufacturer access). Logins themselves are created in the Supabase dashboard (creating users needs the secret key). `ALLC` = all clients, including ones with no perfumes (which `T` skips).
- Ideas: table `ideas` (kind `request` client→manufacturer, `suggestion` manufacturer→client; `concept` jsonb; status new/in_progress/done/declined). `loadIdeas()` fills `inbox` (suggestions by client) and `reqs` (requests, newest first); `cloudIdea()` inserts; manufacturer changes status via `[data-idst]` select in Compose ideas; clients see "Your requests" with status under New ideas. Clients may only insert `request` rows for their own company with status `new`. Demo mode keeps these in memory.

## Market demand
- Signed in: `loadDemand()` overwrites `MKT` from table `market_demand` (share 0–1, numeric(4,3)) and reads `app_settings` key `demand_source` into `DSRC`. Demo keeps the built-in sample. `dsrc()` caption ("Demand figures: <source>, updated <date>" or "sample benchmark") sits under every what-the-city-wants chart (Overview side + manufacturer, My fragrances radar, New ideas).
- Admin "Market demand" (`demv`): city × family % grid (draft `DMD`, source draft `DMS`), live row totals (`data-dt`), Scale every city to 100% (`normdm`), Download/Upload CSV (`dldm`, `dmCSV`; accepts % or 0–1 fractions), Save (`savedm` in `aact`: source required, every row within ±0.5 of 100, upserts 98 rows + setting).

## Overview card
- "Sales by family" card on Overview has an **All cities | <selected city>** switch (`S.fsc` 'all'|'city', action `fsc`); in `mapv` `ga`/`gt`/`gw` are the shown family totals, top family and wording. Clicking a bar still filters the map (`S.fam`).

## Sales over time
- `trendv(t)` on Sales by region: line chart of monthly units (filters `S.tp` perfume, `S.tc` city), headline latest vs previous month, warning when a month has fewer perfume–city numbers than the previous one, hover tooltips (`.hx` hit areas with `data-tip`, CSS crosshair), "Show as a table". Drawn at the real container width (12px text). `monthSel()` picker (`S.mon`) also on manufacturer Insights.
- Demo: `demoSeries()` makes 6 months ending this month from the sample units; the live feed and demo uploads write into `SER`.

## Backup
- `.github/workflows/backup.yml`: Mondays 02:17 UTC + manual. `pg_dump --schema=public` via Docker `postgres:18` using secret `SUPABASE_DB_URL` (Session pooler URI; GitHub runners have no IPv6 for the direct host), removes `CREATE SCHEMA public;`, encrypts with gpg AES256 using secret `BACKUP_PASSPHRASE`, uploads as artifact (90 days). Nothing is committed (public repo). Restore steps in `supabase/BACKUP.md`. Not included: auth users, Storage files.

## Theming
CSS variables on `:root`; `data-ui="maison|sage"` and `data-theme="light|dark"` on `<html>` (four looks). Mode stored in `localStorage` key `cs-mode` (try/catch). Family colours (`FC`) are the Orion palette. Wheel tints come from `mw()` which mixes toward the surface colour (white in light, dark surface in dark). The map canvas reads CSS variables in `mapInit`, so it re-themes on render.

## Gotchas
- No dark theme was originally requested, then light + dark was requested later. Default is light.
- Scroll-reveal sections stay invisible until scrolled, so full-page screenshots miss them: scroll to the bottom first.
- The sticky `.ds` header covers elements; in Playwright use `page.evaluate(el.click())` for covered elements, real mouse clicks for handlers that need them.
- The global `nav` CSS affects any `<nav>` element, so do not use `<nav>` for breadcrumbs.
- `.gd` guide strip ("What you're seeing / How to use it / What to do next") is moved to the end of each page by `post()`.
- My fragrances wheel/map (`port`, `pos`) are built from ingredients, not sales. Only bubble sizes follow sales. Weighting by units is an open option.

## Known issues / backlog
1. ~~Positioning map labels overlap~~ fixed: `scat()` places each label at the first free spot around its bubble (real width via `tw()` canvas measure).
2. ~~Phone width~~ fixed: the My fragrances detail card (`.pdet`) uses `minmax(0,1fr)` on small screens. No overflow at 390px on any view.
3. ~~Dark mode / contrast checks~~ done (2026-12): every view × Maison/Sage × light/dark × client/manufacturer (incl. zoomed wheel, Admin) passes WCAG AA text contrast. Light-mode tokens were darkened slightly to pass (`--mu`, `--ac`, `--gd`, `--ok`, `--wn`, `--bad`); chart series colours (`--c1..4`, `FC`) unchanged. Heat-map shading is 45% max in dark mode. Text never uses a family colour (use a swatch). The wheel fades non-matching notes to 18% while hovering: that is intended.
4. Wheel animation is a close, not frame-exact, copy of Everfumed (inspected from DOM snapshots).
5. No photos or "read the guide" content from Everfumed. Demand data: editable in Admin (still the sample until the manufacturer saves real figures with a source).
6. Production work: split into modules/components (the user's main stack is Angular 17 + ASP.NET Core + SQL Server), replace sample data with an API, real file parsing/validation, real auth and tenant isolation, and server-side anonymisation for manufacturer insights.

## How to work on it
- Edit `olfactory-portal.html` directly. Quick syntax check: extract the last `<script>` and run `node --check`.
- Test with Playwright (headless Chromium): load the file, click `nav button` by index, `set_input_files('#up', csv)`, screenshot.
- Keep answers short; deliver complete files.
