# Supabase setup (free plan)

1. **Tables and security:** SQL Editor → New query → paste `schema.sql` → Run. (Projects set up before 2026-12-01: also run `002-share-setting.sql`, `003-grants.sql`, `004-ideas.sql`, `005-admin.sql`, `006-upload-history.sql` and `007-demand-source.sql`.)
2. **Sample data:** new query → paste `seed.sql` → Run.
3. **Logins:** Authentication → Users → Add user → Create new user (tick *Auto confirm*). Your first manufacturer login needs `add-user.sql` once; after that, give access from the app's **Admin** tab.
4. Check: Table Editor should show 7 families, 27 notes, 14 cities, 3 clients, 13 perfumes, 182 sales rows.

## Security rules (enforced by the database)
- A **client** login sees and edits only its own company's perfumes, sales and uploads.
- A **manufacturer** login sees and manages everything.
- Notes, families, cities and market demand are readable by any logged-in user; only the manufacturer can change them.
- A sale can't be attached to another client's perfume.

## Keys
- The **publishable** key (`sb_publishable_...`) goes in the website code. That's safe.
- The **secret** key (`sb_secret_...`) and the database password must never be put in code, in this repo, or in chat.

## Upload format
CSV or Excel, one row per perfume, city and month. Template: `data/sales-upload-template.csv`.

| Column | Example | Also accepted as |
|---|---|---|
| Perfume | Oud Noir | Product, SKU, Fragrance |
| City | Mumbai | Region, Market, Location |
| Month | 2026-11 | Date, Period (any date in the month) |
| Units | 120 | Qty, Quantity, Pcs |

Uploading the same perfume + city + month again replaces the old number.

## Backups
See `BACKUP.md` for the free weekly encrypted backup (GitHub Action) and how to restore.
