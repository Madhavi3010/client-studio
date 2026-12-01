# Weekly backup (free)

A GitHub Action (`.github/workflows/backup.yml`) runs **every Monday at 02:17 UTC** (07:47 in India) and on demand.
It copies the database (all tables, security rules, functions and data in the `public` schema), **encrypts it with your passphrase**, and keeps the encrypted file on the run for **90 days** (about 13 weekly backups).

Nothing is added to the repository files. The repository is public, so the file is only stored encrypted; without your passphrase it is unreadable.

**Not included:**
- **Logins (passwords):** these live in Supabase Auth. Restoring into the same project keeps them; a new project needs the logins created again.
- **Original uploaded files in Storage:** their sales numbers *are* in the backup.

## One-time setup (5 minutes)

### 1. Get the database connection string
1. Supabase → your project → **Connect** (top of the page).
2. Choose **Session pooler**. GitHub can't reach the "Direct connection" address.
3. Copy the URI. It looks like
   `postgresql://postgres.lvaxbkhkypvvmkisbsvi:[YOUR-PASSWORD]@aws-0-<region>.pooler.supabase.com:5432/postgres`
4. Replace `[YOUR-PASSWORD]` with your **database password**. If you've forgotten it: **Project Settings → Database → Reset database password**.

### 2. Choose a backup passphrase
Make up a long passphrase (for example 5 random words) and **store it in your password manager**. Without it, the backups can't be opened, and nobody can recover it for you.

### 3. Save both as GitHub secrets
GitHub → repository **Settings → Secrets and variables → Actions → New repository secret**:

| Name | Value |
|---|---|
| `SUPABASE_DB_URL` | the connection string from step 1 |
| `BACKUP_PASSPHRASE` | your passphrase from step 2 |

Secrets are never shown in logs and can't be read back, even by you.

### 4. Test it
GitHub → **Actions → Weekly database backup → Run workflow**. After about a minute the run turns green, and the encrypted file `client-studio-backup-YYYY-MM-DD.sql.gpg` appears under **Artifacts** at the bottom of the run page.

If it fails, open the run and read the red step:
- *"Add SUPABASE_DB_URL and BACKUP_PASSPHRASE"*: a secret is missing or misspelt.
- *"password authentication failed"* or *"could not translate host name"*: check that the connection string is the **Session pooler** one and the password is right.

## Restoring

1. Download the artifact (a `.zip`) from the run, and unzip it to get the `.sql.gpg` file.
2. Decrypt it:
   - **Windows:** install [Gpg4win](https://www.gpg4win.org/). Right-click the file → *Decrypt*, or in a terminal run `gpg -d client-studio-backup-2026-12-07.sql.gpg > backup.sql`
   - **Mac/Linux:** `gpg -d client-studio-backup-2026-12-07.sql.gpg > backup.sql`
   
   Enter your passphrase when asked.
3. Load it into a project:
   - **Into a new, empty Supabase project:** SQL Editor → paste the contents of `backup.sql` → Run. Then create the logins again, and link them in the app's Admin tab (or with `add-user.sql` for the first manufacturer).
   - **Into the existing project** (to undo damage): it first needs the old tables removed. Ask for help before doing this, because it replaces live data.

`backup.sql` is readable text with all client data in it. Delete it once you're done.
