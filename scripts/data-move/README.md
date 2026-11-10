# Data move: old single-tenant project → new multi-tenant project

`run.sh` runs every step against a **fresh** new project. It reads the old project
through postgres_fdw and never writes to it. It refuses a target that is the
production project. Rehearse on staging at least twice before the real cut-over.

| Step | File | What it does | Stops when |
|---|---|---|---|
| 00 | `00_setup_fdw.sql` | Attaches the old database as `old_public` / `old_auth` (read-only) | — |
| 10 | `10_users.sql` | Copies `auth.users` and identities with the same ids and password hashes, plus profiles | — |
| 20 | `20_hubs_memberships.sql` | Copies hubs (FutureLabs gets the slug `futurelabs`) and builds memberships from `hub_members`, `user_roles`, enrolments, classrooms and superadmins | Lists logins with no hub |
| 30 | `30_settings.sql` | Creates `hub_settings` (FutureLabs values from PORT_STATUS; bank reconciliation on for FutureLabs only) | — |
| 35 | `35_resolve_hubs.sql` | Works out the hub of **every** old row before anything loads | Any row has no hub, or the target already holds data |
| 40–50 | `4N_module_*.sql`, `50_module_invitations.sql` | One file per migration module, in replica mode (no triggers, notifications or FK checks) | SQL error |
| after each module | `50_validate.sql` | Checks for NULL `hub_id` and re-checks every FK between the tables loaded so far | `INVALID` |
| 60 | `60_reconcile.sql` | Compares old and new per hub: row counts, money, and the monthly finance summary | `BLOCKED` |
| 70 | `70_storage.sql` | Rewrites every old storage URL to `<new>/<bucket>/<hub_id>/<path>` and builds the copy list | `STORAGE BLOCKED` |
| 71 | `71_copy_storage.mjs` | Copies the listed files and writes the unreferenced ones to `orphans.csv` | A copy fails |
| 90 | `90_cleanup.sql` | After sign-off: drops `move`, `old_public`, `old_auth` and the FDW server | — |

## Reading the stops

- **35 "rows with no hub":** the old schema left `hub_id` NULL in 20 tables and filled the gap at write time from the caller's hub. The move doesn't guess. Decide which hub those rows belong to, add that rule to `35_resolve_hubs.sql`, and run again. Never edit the old database: it is production.
- **60 "monthly finance summary differs":** below the diff, the report lists old `staff` rows with a NULL hub. Their payroll was invisible to the old dashboard but is counted now. That money really was paid, so decide whether those rows belong in the figures.
- **50_module_invitations:** lists old demo invitations and `'member'` invitations. They are **not** loaded; re-send any pending ones with a real role.

## Rehearsing locally

The SQL was rehearsed on the local stack against a synthetic `old_public`: the old
column lists with no constraints, plus rows covering every special case. That
rehearsal is not in the repo. It is built from `reference/baseline_raw.sql`'s
table list, which is git-ignored, and it never runs the dump.
