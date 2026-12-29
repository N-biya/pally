# Backups and restore (SEC-03)

The `.github/workflows/backup.yml` workflow runs by hand only. Its weekly schedule is off because this repository is public, which makes workflow artifacts downloadable by other GitHub users. Move the output to private storage before turning the schedule back on.

1. `pg_dump` 17, matching the hosted Postgres 17.11, dumps the `public`, `auth` and `storage` schemas in custom format.
2. The dump is piped straight into `age`, encrypted to the backup public key.
3. The result is uploaded as a workflow artifact and kept for 30 days.

The dump is never stored unencrypted, and the age private key never goes into GitHub.

Payment-proof image files are not in the dump; `storage` holds only their metadata rows. The images themselves can be re-uploaded by sellers. A file-level copy is a v2 item.

## One-time setup
1. Install `age` on your computer and create the key pair:
   ```bash
   age-keygen -o parchi-backup.key    # prints "Public key: age1…"
   ```
   Keep `parchi-backup.key` **offline**, for example on a USB drive and in a password manager. Without it, the backups can't be read.
2. Add two GitHub repository secrets:
   - `BACKUP_AGE_RECIPIENT`: the `age1…` public key.
   - `SUPABASE_DB_URL`: in the Supabase dashboard, go to Connect → Session pooler and copy the URI with the database password filled in.
3. Actions → *Encrypted backup* → **Run workflow**. Check that an artifact named `backup-<run id>` appears.

## Restore
```bash
# 1. Download the artifact zip from the workflow run, unzip it, then decrypt:
age --decrypt -i parchi-backup.key parchi-YYYY-MM-DD.dump.age > parchi.dump

# 2. Look before you touch anything:
pg_restore --list parchi.dump | head

# 3a. Rehearsal: restore into a local Supabase (`supabase start`) or a fresh
#     Postgres 17, never straight onto production:
pg_restore --no-owner --no-privileges --clean --if-exists \
  -d "postgresql://postgres:postgres@127.0.0.1:54322/postgres" parchi.dump

# 3b. Real disaster: restore into a NEW Supabase project, check the data,
#     then point app/env/*.json at it. Migrations in supabase/migrations
#     recreate grants and RLS if needed (`supabase db push`).

# 4. Delete the decrypted dump:
rm parchi.dump
```

Check after a restore:
```sql
select count(*) from public.businesses;
select count(*) from public.orders;
select count(*) from auth.users;
```
Then run `supabase/tests/rls_security_test.sql` against the restored database. It must end with `ALL SECURITY TESTS PASSED`.

## Status
- Workflow written. It has not run successfully yet: the schedule is off (see the top of this page) and the two secrets are needed.
- **The restore test has not been done yet.** The acceptance criteria ask for one restore on a local Supabase, which needs Docker, and this machine doesn't use Docker. Do the rehearsal (step 3a) once on a machine with Docker, or into a spare free Supabase project, then record the date here.
