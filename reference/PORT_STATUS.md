# Port status

Source: `reference/baseline_raw.sql` (90 tables, 249 functions, 1 view, 14 storage policies).
Every table in the baseline appears exactly once below. Status: `todo` / `ported` / `tested` / `dropped` (dropped needs a reason and the owner's OK).

Migration numbers are the planned files under `supabase/migrations/20261110000NNN_*.sql`.

## Tables

| Old table | New home | Migration | Status | Notes |
|---|---|---|---|---|
| hubs | hubs (platform) | 0001 | ported | Old `contact_email`, `logo_url` move to `hub_settings.branding`; old `plan` check (starter/growth/enterprise) not carried — `plan` is free text now |
| superadmins | platform_admins | 0001 | ported | Renamed; data move step 20 |
| hub_members | hub_memberships | 0001 | ported | One row per (hub, user, role). `demo_expires_at` dropped with its rule (owner's decision, 2026-11-09) |
| user_roles | hub_memberships | 0001 | ported | Merged: admin/staff/student/marketing/organization → admin/staff/student/marketing/sponsor in the user's hub |
| profiles | profiles (platform) | 0003 | ported | Old `id` column dropped (PK is `user_id`); `organization_id` moved to `organization_members` |
| programs | programs | 0002 | tested | Full columns. Anonymous reads go through `get_public_programs(slug)` |
| organizations | organizations | 0002 | tested | |
| — | organization_members (new) | 0002 | tested | Sponsor → organisation link inside the hub (was `profiles.organization_id`) |
| enrollments | enrollments | 0002 | tested | Now has `hub_id` (old: via programs). Generated columns restored. Public enrolment via `submit_public_enrollment(slug, …)`. Staff read policy comes with classrooms (module 3) |
| invoices | invoices | 0002 | tested | `currency` filled from `hub_settings` (old default 'NGN'); number from `hub_counters` |
| installments | installments | 0002 | tested | `amount >= 1000` NOT VALID kept as-is (owner's decision). The data move drops it around the load and re-adds it NOT VALID, as in the old DB. FK to bank_transactions added in module 2 |
| payments | payments | 0002 | tested | `unique (hub_id, payment_reference)` |
| pending_payments | pending_payments | 0002 | tested | Gained composite FKs (old table had none) |
| custom_fields | custom_fields | 0004 enrollment_fields | tested | Key unique per hub. Old shared fields (hub_id NULL) are copied into each hub by the data move. Anonymous reads via `get_public_custom_fields(slug)` |
| field_values | field_values | 0004 enrollment_fields | tested | Upserts conflict on (hub_id, enrollment_id, field_id): app upserts must change. Old anonymous insert/update policies dropped (owner's decision; no caller) |
| staff | staff | 0005 finance | tested | Hub staff/managers read the list (old: any active classroom staff); own record by signed-in email |
| expenses | expenses | 0005 finance | tested |  |
| payroll_runs | payroll_runs | 0005 finance | tested | Child of staff; unique (hub_id, staff_id, pay_month) |
| other_income | other_income | 0005 finance | tested |  |
| recurring_expenses | recurring_expenses | 0005 finance | tested | `post_recurring_expense` now looks the template up in the current hub only (old lookup by id could post another hub's template) |
| recurring_income | recurring_income | 0005 finance | tested | Same hub fix in `post_recurring_income` |
| staff_invoices | staff_invoices | 0005 finance | tested | Owner approves (old superadmin). Gained composite FKs to staff and expenses (old: none) |
| invoice_change_requests | invoice_change_requests | 0005 finance | tested | Child of invoices; owner approves/rejects |
| scholarships | scholarships | 0005 finance | tested | Owner or training manager. `funded_by` defaults to the hub's name; floor message uses the hub currency; restored installment dated in the hub's time zone. `list_scholarships` moves to 0007 (joins cohorts) |
| enrollment_targets | enrollment_targets | 0005 finance | tested |  |
| bank_transactions | bank_transactions | 0006 bank_reconciliation | tested | Key (hub_id, account_number, transaction_ref); composite FK to bank_accounts. Reconciliation functions now owners/admins only (students are hub members now); `confirm_bank_match` also checks the installment's hub |
| — | bank_accounts (new) | 0006 bank_reconciliation | tested | Accounts a hub reconciles; a statement can only be imported into the hub that registered the account |
| classrooms | classrooms | 0007 classrooms_content | tested | One classroom per programme, per hub. Programme -> classroom auto-enrolment triggers kept |
| classroom_staff | classroom_staff | 0007 classrooms_content | tested | Child of classrooms; composite FK to staff |
| classroom_students | classroom_students | 0007 classrooms_content | tested | Child of classrooms |
| classroom_permissions | classroom_permissions | 0007 classrooms_content | tested | Child of classroom_staff |
| cohorts | cohorts | 0007 classrooms_content | tested | Root; composite FKs to programme, classroom, primary tutor. Adds FK `enrollments.cohort_id`. Staff holding can_edit_cohorts in any classroom of the hub write cohorts (as before) |
| cohort_students | cohort_students | 0007 classrooms_content | tested | `trg_sync_cohort_student_to_classroom` kept and tested; `final_graduation_status` generated |
| curricula | curricula | 0007 classrooms_content | tested | hub_id + classroom_id on every level; composite FK (hub_id, classroom_id, parent) keeps classroom_id true; one flat policy shape for all five levels |
| tracks | tracks | 0007 classrooms_content | tested | see curricula |
| modules | modules | 0007 classrooms_content | tested | see curricula |
| units | units | 0007 classrooms_content | tested | see curricula |
| lessons | lessons | 0007 classrooms_content | tested | see curricula |
| lesson_materials | — | — | dropped | Attached only to the dropped v1 lesson tables (`old_lessons`, `curriculum_lessons`); new lessons carry `resources`/`video_url`/`external_link` (owner's decision, 2026-11-10) |
| schedules | schedules | 0007 classrooms_content | tested | Write policy = the `can_set_schedule` rule as flat helper sets; hub admins read only (CLAUDE.md) |
| curriculums | — | — | dropped | Legacy v1 hierarchy, replaced by curricula → … → lessons (owner's decision, 2026-11-09). `clone_curriculum_to_cohort` is dropped with them (works only on these tables; its one caller, `CurriculumBuilder.tsx`, is not used anywhere and goes in the app step). `generate_attendance_session` is ported without its one `old_lessons` update |
| curriculum_weeks | — | — | dropped | see curriculums |
| curriculum_lessons | — | — | dropped | see curriculums |
| old_lessons | — | — | dropped | see curriculums |
| attendance_sessions | attendance_sessions | 0008 attendance_assessment | tested | Code unique per hub; `lesson_id` kept as a historical uuid (v1 FK gone); generation now avoids codes used by closed sessions too |
| attendance_records | attendance_records | 0008 attendance_assessment | tested | Carries its session's classroom (composite FK); `trg_block_paused_self_attendance` comes with module 5 |
| assignments | assignments | 0008 attendance_assessment | tested | `lesson_id`/`curriculum_lesson_id` kept as historical uuids (v1 FKs gone) |
| assignment_submissions | assignment_submissions | 0008 attendance_assessment | tested | Carries its assignment's classroom so staff policies stay flat |
| assignment_resources | assignment_resources | 0008 attendance_assessment | tested | Hub members read (old: any signed-in user) |
| presentations | presentations | 0008 attendance_assessment | tested |  |
| presentation_grades | presentation_grades | 0008 attendance_assessment | tested | Carries its presentation's classroom |
| student_risk_flags | student_risk_flags | 0008 attendance_assessment | tested | `refresh_student_risk_flags(p_hub_id)` for per-hub 08:30 local runs; refresh/notify path tested in module 8 |
| dropout_cases | dropout_cases | 0008 attendance_assessment | tested | Token unique per hub + plain index; every '21 days' = `hub_settings.dropout_days`; reply-to from hub branding/email_from; detect/choose paths tested in module 8 |
| payment_followups | payment_followups | 0009 collections | tested | Holds (promise/written-off) pause overdue reminders; promise date checked against the hub's local date. Written-off stays collections-only |
| payment_escalations | payment_escalations | 0009 collections | tested | Child of installments; one message per (hub, installment, step). Ladder per hub (decision 11) |
| crm_leads | crm_leads | 0010 crm_email | tested | `normalized_email` generated; CRM team = owner/admin/marketing; enrolling converts the same hub's lead only |
| lead_activities | lead_activities | 0010 crm_email | tested |  |
| lead_follow_ups | lead_follow_ups | 0010 crm_email | tested |  |
| lead_score_events | lead_score_events | 0010 crm_email | tested | `record_lead_score_event` now checks CRM access before writing |
| lead_scoring_rules | lead_scoring_rules | 0010 crm_email | tested |  |
| lead_scoring_settings | lead_scoring_settings | 0010 crm_email | tested |  |
| lead_sources | lead_sources | 0010 crm_email | tested |  |
| lead_tag_assignments | lead_tag_assignments | 0010 crm_email | tested |  |
| lead_tags | lead_tags | 0010 crm_email | tested |  |
| marketing_campaigns | marketing_campaigns | 0010 crm_email | tested |  |
| marketing_campaign_steps | marketing_campaign_steps | 0010 crm_email | tested |  |
| marketing_campaign_enrollments | marketing_campaign_enrollments | 0010 crm_email | tested |  |
| marketing_consent_history | marketing_consent_history | 0010 crm_email | tested |  |
| marketing_email_deliveries | marketing_email_deliveries | 0010 crm_email | tested | provider_message_id unique per hub + plain index (webhook lookup) |
| marketing_email_templates | marketing_email_templates | 0010 crm_email | tested |  |
| email_contacts | email_contacts | 0010 crm_email | tested |  |
| email_digests | email_digests | 0010 crm_email | tested |  |
| email_digest_settings | email_digest_settings | 0010 crm_email | tested | Gains an id (was keyed by hub_id alone); keeps unique (hub_id) |
| email_digest_deliveries | email_digest_deliveries | 0010 crm_email | tested | provider_message_id unique per hub + plain index (webhook lookup) |
| email_suppressions | email_suppressions | 0010 crm_email | tested | One list per hub, unique (hub_id, normalized_email); suppress/unsubscribe now service-role only (were callable by anyone) |
| onboarding_settings | onboarding_settings | 0010 crm_email | tested | Gains an id (was keyed by hub_id alone); keeps unique (hub_id) |
| onboarding_steps | onboarding_steps | 0010 crm_email | tested |  |
| onboarding_journeys | onboarding_journeys | 0010 crm_email | tested |  |
| onboarding_deliveries | onboarding_deliveries | 0010 crm_email | tested | Steps due at 09:00 hub time (was Africa/Lagos); provider_message_id unique per hub + plain index |
| certificates | certificates | 0011 certificates | tested | Owner = old CEO (approve, fee override with reason); code unique per hub + plain index, generator keeps codes globally unique for old printed links; verify returns the hub's branding + certificate_template |
| certificate_requests | certificate_requests | 0011 certificates | tested | Approvers = owner or training manager; requesters = tutors, managers, hub admins; one pending request per enrollment per hub |
| notifications | notifications | 0012 activity_audit | tested | Hub from request, else from enrollment_id; users see each hub's notifications only in that hub |
| activity_events | activity_events | 0012 activity_audit | tested | Written only by trg_activity_* (12 ported; trg_activity_cohort_announcements dropped, its table is not in the schema) |
| activity_report_viewers | activity_report_viewers | 0012 activity_audit | tested | Report is the hub owner's (decision 1); the owner grants it to the hub's admins |
| calendar_feed_tokens | calendar_feed_tokens | 0012 activity_audit | tested | One token per (hub, user); UIDs end @<hub slug>; times in the hub's zone; legacy cohort_schedules branch dropped (table not in schema) |
| audit_logs | audit_logs | 0012 activity_audit | tested | hub_id by trigger: request hub, else the logged entity's hub (scheduler / anonymous token pages) |
| hub_invitations | hub_invitations | 0013 invitations | tested | Token unique per hub + plain index; read by token only via get_hub_invitation (old policy let anyone list all); only the invited person accepts; is_demo dropped (decision 2) |
| pending_admin_invites | pending_admin_invites | 0013 invitations | tested | Per hub (old: global, superadmin); becomes an admin membership at sign-up |
| staff_invitations | staff_invitations | 0013 invitations | tested | Child of classrooms; read by token via get_staff_invitation; accepting grants staff membership in that hub |
| _rls_policy_backup_classroom | — | — | dropped | Backup of old classroom policies, not app data (owner's decision, 2026-11-09) |
| project_tracker_access | — | — | dropped | Project Tracker SSO removed (owner's decision, before this port) |
| project_tracker_sso_codes | — | — | dropped | Same |

Other baseline objects

| Superseded functions | — | dropped | `switch_hub_context`, `get_my_hub_context`, `list_hubs`, `get_my_hub_id` (tenancy core: `get_my_hubs()` + hub host); `has_role`, `is_superadmin` (→ `has_hub_role`, `is_platform_admin`); per-row `*_hub_id` / `*_classroom_id` lookups (flat policies); Project Tracker functions |

| Object | Where | Status | Notes |
|---|---|---|---|
| type app_role | — | dropped | Replaced by `hub_memberships.role` text check |
| pg_cron jobs (11, not in the dump) | 0015 scheduled_jobs | tested | Daily SQL jobs per hub at local 04:00 / 08:15 / 08:30 / 08:45 via `run_hub_daily_jobs()` + `hub_job_runs`; Edge Function jobs via `call_edge_function()` with URL + secret from Vault |
| — | hub_job_runs (new) | tested | One row per (hub, job, local date) |
| view enrollments_needing_duplicate_review | 0002 | ported | Grouped per hub; `security_invoker` |
| storage policies (14) + buckets | 0014 storage | tested | Buckets created in the migration (were dashboard-made), public as before, plus `branding`. Paths start `<hub_id>/`; anonymous insert-only under an open hub (decision 6); submissions `<hub_id>/<user_id>/…`; 'anyone updates student photos' narrowed to uploader/admins |
| trigger on auth.users (`handle_new_user`) | 0002, 0013 | tested | Not in the dump (auth schema); recreated. 0013 adds the pending-admin-invite half |

## Edge Functions

| Function | Status | Notes |
|---|---|---|
| calendar-feed | ported | Hub from the token row; hub time zone; UIDs unchanged for slug `futurelabs` |
| capture-lead | ported | Public; hub from `get_public_hub(hub_slug)`; now accepts trial hubs; CORS stays `*` (embedded on hub websites) |
| check-due-reminders | ported | Cron per hub at 08:00 hub time (`hub_job_runs` claim); `overdue_escalations_due(p_hub_id)`; owner/admin can run it for their hub |
| delete-user | ported | Hub-scoped: removes the membership; deletes the sign-in only if no hub uses it |
| delete-user-account | ported | Owner/admin; every lookup by hub; sign-in deleted only when no other membership remains |
| email-unsubscribe | ported | Hub from the signed token (`{h, e}`) |
| generate-curriculum | ported | Now requires a hub member (owner/admin/manager/staff); `GOOGLE_AI_KEY` stays a platform key |
| impersonate-user | ported | Platform admins only; target must be a member of `x-hub-id`; link lands on the hub host (step 11) |
| invite-admin | ported | Hub owner or platform admin (decision 1: admin invites are the owner's; `create_admin_invite` checks again); `redirectTo: hubUrl` (step 11) |
| paystack-init | ported | Secret from Vault `paystack_secret_key`; reference `PSK-<hub_id>-…`; `metadata.hub_id` |
| paystack-verify | ported | Hub from the reference (fallback `x-hub-id` for old refs); verified with that hub's secret; invoice must belong to the enrolment in that hub |
| process-lead-follow-ups | ported | Cron, one pass per hub |
| process-marketing-campaigns | ported | Cron, one pass per hub |
| resend-marketing-webhook | ported | Delivery row by message id → hub → verify with that hub's Vault `resend_webhook_secret` |
| send-account-reminders | ported | Owner/admin; classroom must be in the hub; links via `hubUrl` |
| send-bulk-email | ported | Owner/admin; every query by hub; `money()` for {{outstanding}} |
| send-certificate-email | ported | Hub branding; link `hubUrl(slug, /certificate/…)` |
| send-demo-inquiry | ported | Platform contact form (`PLATFORM_CONTACT_EMAIL`, `PLATFORM_NAME`, `rootUrl`) |
| send-demo-invite | ported | **Disabled (410)**: it made anyone a permanent admin of a fixed hub once demo expiry was dropped |
| send-dropout-outreach | ported | Cron per hub at 09:00 hub time; WhatsApp via the hub's Twilio secrets |
| send-hub-invite | ported | Platform admins; everything read from the invitation row for the token |
| send-notification | ported | Hub from body `hub_id` / `x-hub-id` (service role) or `requireHub` (owner/admin); hub branding, currency, bank details |
| send-onboarding-emails | ported | Cron per hub (SQL works out 09:00 hub time) or owner/admin |
| send-recurring-reminders | ported | Cron per hub at 08:00 hub time; owner/admin run covers only their hub |
| send-staff-invitation | ported | Owner/admin; links via `hubUrl` |
| send-weekly-digest | ported | Cron per hub or owner/admin; sender per hub |
| superadmin-daily-brief | ported | Per hub, to that hub's owners (decision 1), 07:00 hub time |
| unsubscribe-lead | ported | Hub from the delivery row |

## Decisions (owner, 2026-11-09)

1. Old superadmin powers → **hub owner** in their own hub: `is_superadmin()` → `has_hub_role('owner')` (platform admins pass too). Applies to `admin_update_invoice`, `admin_delete_invoice`, the certificate fee override and CEO approvals.
2. Demo-membership expiry: **dropped**.
3. `installments.amount >= 1000`: **kept** as-is (NOT VALID).
4. Legacy curriculum v1 tables: **dropped**.
5. `_rls_policy_backup_classroom`: **dropped**.
6. Anonymous storage uploads: insert-only under an existing hub's id prefix.
7. `baseline_raw.sql` / `schema_export.csv`: kept out of the repo (`.gitignore`).
8. Extra tables placed as listed above; finance is migration 0005.
9. `field_values`: the old anonymous insert/update policies are **dropped** (no caller).
10. Finance months: **keep UTC** until the data move reconciles, then move to the hub time zone (see Follow-ups).
11. Escalation ladder: `hub_settings.escalation_steps` (fixed steps) + new `hub_settings.escalation_repeat_days` (every N days after the last step; null = no repeat). Adds one column to the tenancy-core `hub_settings` (migration 0009).
12. New hubs default to the current ladder `{1,3,7,10,14,21,30,37,44,51,60}` + 14 (so the existing hub keeps it exactly).
13. Pause thresholds stay fixed for every hub: warning from day 7, pause at 30+ days overdue and 7+ days after a day-7+ warning, guardian WhatsApp from day 30, nothing automated after day 90.
14. `lesson_materials`: **dropped** with the v1 curriculum tables (2026-11-10).
15. Bank reconciliation is a **per-hub switch** (2026-11-10): `hub_settings.bank_reconciliation_enabled`, off by default, changed only by a platform admin (or service role). Off: the hub reads no `bank_accounts`/`bank_transactions` and the reconciliation RPCs return nothing / refuse. Added to module 0006.

## App (steps 10–12)

- **Roles (step 11):** `useAuth()` keeps only the session. Role checks are `useHub().hasRole(...)`; old `isSuperadmin` → `hasRole('owner')` (decision 1); "Preview as student" and hub management → platform admins. The hard-coded superadmin email is gone from the app and functions.
- **Formatting (step 12):** money, dates and numbers go through `src/lib/hubFormat.ts` (`formatMoney`, `hubLocale`, `hubTimeZone`, `currencySymbol`, `useHubFormat`). `HubProvider` sets the active hub's format; on public hub pages it comes from `get_public_hub`. Mechanical date calls keep their old behaviour (locale only, no time zone added) so day-only dates don't shift.
- **Branding (step 12):** bank details on the student invoice come from `hub_settings.payment_bank` (a hub without it shows "ask the front desk"); the support email from `branding.contact_email` (hidden if unset); the certificate's logo, signatory, signature and accent colour from `certificate_template` + `branding.primary_color` (paths are site paths, full URLs or objects in the `branding` bucket). Invoice currency defaults to the hub's.
- `DemoPage` and the unrouted `Index` page were removed (demo expiry was dropped, decision 2; neither page had a route after step 10).
- `check-tenant-literals` now also exempts `src/test/` (the test hub fixture carries the first hub's NGN/en-NG/Lagos settings so existing expectations hold).

## Edge Functions (step 13)

- Shared: `_shared/hub.ts` (`requireHub`, `isCron`/`requireCron`, `forEachActiveHub` with full hub info), `_shared/hubInfo.ts` (`loadHub`, `money`, `formatDate`, `hubToday`, `toE164` with the dial code from the hub locale's region), `_shared/email.ts` (`sendEmail(hub, …)`: sender = `hub_settings.email_from`, else `<hub name> <slug>@<EMAIL_SENDING_DOMAIN>` (2026-12-10), else `<hub name> <EMAIL_FROM_ADDRESS>`; reply-to defaults to `branding.contact_email`), `_shared/whatsapp.ts` (Twilio per hub from Vault), `_shared/urls.ts` (`hubUrl`/`rootUrl`).
- Per-hub Vault secrets (`set_hub_secret`): `paystack_secret_key`, `twilio_account_sid`, `twilio_auth_token`, `twilio_whatsapp_number`, `resend_webhook_secret`.
- Platform env (not per hub): `ROOT_DOMAIN`, `CRON_SECRET` (= Vault `crm_cron_secret`), `RESEND_API_KEY`, `EMAIL_SENDING_DOMAIN`, `EMAIL_FROM_ADDRESS`, `UNSUBSCRIBE_SECRET`, `PLATFORM_CONTACT_EMAIL`, `PLATFORM_NAME`, `GOOGLE_AI_KEY`. No longer read: `FRONTEND_URL`, `MARKETING_FROM`, `PAYMENTS_REPLY_TO`, `RESEND_WEBHOOK_SECRET`, `PAYSTACK_SECRET_KEY`, `TWILIO_*`.
- Behaviour changes: daily jobs run at a fixed hub-local hour (same hour for Lagos; recurring reminders ~20 min earlier than the old 08:30); `send-notification` and `check-due-reminders` now need an owner/admin token, the service-role key or the cron secret (they accepted anyone before); new-enrolment alerts go to the hub's `contact_email` plus its owners (they went to two fixed addresses).

## Platform onboarding (step 14)

- Migration 0017: `platform_list_hubs`, `platform_create_hub` (hub + settings + owner invitation, one transaction), `platform_invite_owner`, `platform_set_hub_status`, `platform_update_hub_settings` (allow-listed keys only, including the reconciliation switch), `hub_secret_names` (service role). All check `is_platform_admin()` and are audited in the hub (`details.hub_id`).
- Edge Function `hub-secrets`: owner or platform admin sets/clears a hub's Vault secret; GET reports which are set, never values.
- `/platform/hubs` (`src/pages/admin/HubsPage.tsx`): create hub, invite/resend owner, status, settings (brand, money, certificate) and secrets. The Supabase fetch wrapper now keeps an explicit `x-hub-id` on the root domain so this page can address one hub.
- Platform sidebar (2026-12-09, migrations 0018–0020): `/platform/*` has its own layout (`PlatformLayout`) with Hubs, Scheduled jobs (`platform_job_status`: ok / failed / missed / waiting per hub and daily job, in the hub's zone; its job list mirrors `run_hub_daily_jobs` and the Edge Functions that claim `hub_job_runs`), Platform admins (`platform_add_admin` needs an existing sign-in; the last admin can't be removed; `platform_admins` is now read-only to the client) and Audit log (`platform_audit_logs` for actions with no hub, plus the hub-level platform actions in `audit_logs`).
- Not built: a settings page **inside** a hub for its owner (RLS already lets owners/admins update their `hub_settings` row; the reconciliation column is guarded). Follow-up if owners should edit branding themselves.

## Checks (step 15)

- `tsc --noEmit -p tsconfig.app.json`: 0 errors. `vitest`: 223 pass (11 skipped, unchanged). pgTAP: 296/296. Playwright: 14/14 against the local stack only (`playwright.config.ts` reads `supabase status` and refuses any non-loopback URL; Vite on port 8090, never reusing a server it did not start; `e2e/global-setup.ts` seeds two hubs).
- New e2e `e2e/two-hubs.spec.ts`: one person, admin in two hubs, two tabs at once: each tab reads only its own host's hub, including after the other tab was used and after a reload; a person without membership is sent to the hub picker.
- Bugs found while making checks pass: upsert conflict targets lacked `hub_id` (field values, assignment submissions, presentation grades, payroll runs: every unique key includes `hub_id` now, so those upserts would have failed); storage uploads did not start with `<hub_id>/` (every upload would have been refused by the 0014 policies; `hubStorageFolder()`); sponsors read their organisations from `organization_members` (not `profiles.organization_id`); tenant inserts pass the current `hub_id`.
- Owner decisions (2026-11-10): the cohort Schedule/Announcements/Chat tabs are **removed** (their tables never existed, in production or here); the e2e "demo page renders" test is **deleted** with the demo page (decision 2).
- Signed-out visitors to an unknown path on a hub host get a 404 instead of a login prompt; the login inputs carry `name` attributes.

## Open questions

From step 13 (code works as described; these are policy calls):
1. **Paystack currency:** the old code always charged NGN, even on a USD invoice. Kept as "charge in the hub's currency" (TODO in `paystack-init`). Charge a USD invoice in USD?
2. **Paystack as evidence:** `paystack-verify` still sets `paid_at = now()` and leaves `paid_at_actual`/`paid_at_source` empty, as before. Fill them (`paid_at_source = 'paystack'`) at verify time?
3. **Daily brief revenue:** a Paystack payment writes a `payments` row and marks its installment paid; the brief sums both legs, so such a payment counts twice on that day. Same as before and as `get_finance_summary`. Intended?
4. **Resend webhook secret:** all mail goes through one platform Resend account, which normally has one webhook secret, so every hub's Vault `resend_webhook_secret` would hold the same value. Make it a platform secret, or will hubs bring their own Resend accounts?
5. **Marketing role:** may `marketing` members send digest/onboarding tests and bulk email? Currently owner/admin only.
6. **Deleting sign-ins:** a hub admin's delete removes the person from the hub and deletes the sign-in only when no hub uses it. Or reserve sign-in deletion for platform admins?
7. **Demo invites:** `send-demo-invite` is disabled. Remove it, or rebuild later as "platform admin creates a sandbox hub"?
8. **Dropout WhatsApp opt-in:** outreach ignores the `whatsapp_ok` flag, as the baseline did. Respect it?

From steps 17–18 (only matter if the staging run hits them):
9. **Rows with no hub:** if `35_resolve_hubs` stops on rows whose hub can't be worked out, where do they go? The old schema's own fallback was FutureLabs (its column defaults and `set_hub_id` triggers), but the move won't apply that without your say-so.
10. **Payroll the old dashboard never showed:** paid payroll on staff rows with NULL `hub_id` was left out of the old finance summary. Count it in the hub of the staff's programme (as the move now does), or leave it out?
11. **Old 'member' invitations:** they carried no role and are not loaded. Fine to drop them, re-sending any still-pending ones with a real role?

## Follow-ups (scheduled, not blocking)

- **Vault, per environment (not in git):** `select vault.create_secret('<https://<project-ref>.supabase.co>', 'project_url'); select vault.create_secret('<random>', 'crm_cron_secret');` — until both exist, scheduled Edge Function calls are skipped.
- **Old leaked token:** the old migration `20260515000001` committed a JWT in the `daily-due-reminders` cron header. Check which key it is and rotate it if it is still valid.

- **Private receipts:** payment-evidence and payment-receipts are public buckets (as before). Move them to private buckets with signed URLs in the app.

- **App/types from module 5**: `HubSettings` (src/hubs/HubProvider.tsx) gains `escalation_repeat_days`; `check-due-reminders` must call `overdue_escalations_due(p_hub_id)` per hub (forEachActiveHub) and use the hub's ladder for wording.

- **App changes from module 3**: the public enrolment page must use `get_public_cohorts(slug)` (anonymous visitors cannot read `cohorts`; in production that list was always empty for them); `CurriculumBuilder.tsx` (v1, unused) goes.


- **After the staging run of 60 reconciles:** switch finance month bucketing (`get_finance_summary`, `get_enrollment_performance`, and `useMonthDetail` with them) from UTC to the hub's `time_zone`, in its own migration.

## Data-move notes (steps 16–18)

- **Step 17 done:** one file per migration module (`40_module_programs_enrollment_invoicing` … `50_module_invitations`), replica mode, listed in order in `run.sh`. Column lists cover every column the old and new tables share (generated columns excluded); the comparison found no type differences and no column the new schema requires that the old one lacked, except `classroom_id` on tracks/modules/units/lessons/assignment_submissions/presentation_grades (carried from the parent). Before anything loads, `35_resolve_hubs.sql` decides every old row's hub: its own `hub_id`, else its parent's, else (notifications, calendar tokens, audit entries, admin invites) the person's old `hub_members` hub, which was unique per user. **It stops if any row is left without a hub**: the old schema let 20 tables hold NULL `hub_id`, filled from the caller's hub or simply FutureLabs, and the move does not guess. `50_validate` checks FKs only between tables already loaded, so a module isn't failed for a parent that loads later.
- Fixes found while writing step 17: `10_users` kept the bare profile `handle_new_user` had just made, losing every old phone number (it now overwrites). The old `30` read `old_public.invoices.hub_id`, which never existed (counters now come from the loaded invoices, in module 40). The old template's per-hub invoice prefix (`RHE-`) would have changed RhemaHub's numbering: every hub keeps `INV-`, as the old global sequence had it.
- Shared custom fields: one copy per hub with the id `md5(old id || hub id)`; each hub's values point at that hub's copy. Old `'member'` and demo invitations are listed, not loaded. `bank_accounts` come from the accounts in the old ledger, with name and format left empty.
- **Step 18 done:** `60_reconcile.sql` compares, per hub: row counts (old side from the resolver, minus the rows the modules leave out on purpose), money (enrolment cached totals, paid installments, payments), and **every month** from the first finance row to now. The monthly figures are the old `get_finance_summary` body over `old_public` with the hub passed in, against the new function called per hub (as a platform admin, `x-hub-id` set). A suspended hub can't be summarised and is listed. Any difference blocks.
- What 60 can catch: an old `staff` row with NULL `hub_id` had its payroll left out of the old dashboard (it filtered on `staff.hub_id`), but the resolver places it in its programme's hub, so the new summary counts it. 60 blocks and lists those staff, and the owner decides.
- **Storage:** `70_storage.sql` finds old-project storage URLs in any text/jsonb column, rewrites each to `<new>/<bucket>/<hub_id>/<path>` using the hub of the row that holds it (replica mode, so `updated_at` and activity events are untouched), and keeps the copy list. `71_copy_storage.mjs` copies those files, is idempotent, and lists unreferenced old files in `orphans.csv` without copying them. Both refuse the production project as a target.
- **Rehearsed locally**, on the local stack only, against a synthetic `old_public`: the old column lists with no constraints, plus rows for every case above, never `baseline_raw.sql` itself. Every module loads and validates; 60 reconciles to the month and blocks on the NULL-hub payroll case; RLS on the moved rows shows each person only their hub; replica mode wrote no notifications or activity events; every rewritten URL serves its file. Not run against any real database: `run.sh` is yours to run on staging.

- **Step 16 done:** `10_users.sql` and `20_hubs_memberships.sql` use the real old columns (`profiles.user_id`, `hub_members.hub_role`, `enrollments.user_id` with the hub from `programs.hub_id`), add memberships from `classroom_students`/`classroom_staff` for people with no `hub_members` row, and make each old superadmin the **owner** of their hub (decision 1) as well as a platform admin. Not executed: there is no copy of the old database locally (run.sh is yours to run on staging).
- Old `profiles` keys on `user_id` (it also has its own `id`): 10_users selects `p.user_id`.
- Old `enrollments.user_id` (not `student_user_id`), and old enrollments have no `hub_id`: take it from `programs.hub_id`.
- Old `invoices` has no `amount_paid` / `issued_at`; 40 and 60 must use `enrollments.amount_paid` and the real columns.
- Shared `custom_fields` (hub_id NULL): copy into every hub, repoint each hub's `field_values`.
- `profiles.organization_id` → `organization_members`.
- `installments_amount_not_placeholder`: drop before loading installments, re-add NOT VALID after.
- `bank_accounts`: create one row per distinct (hub_id, account_number) found in old `bank_transactions` (data, not a feature decision) before loading the ledger.
- Importer for the existing hub's statements now takes its old built-ins as arguments: `--hub <its id> --format moniepoint-pdf --own-account <second account> --own-name "<name as printed>"` (one `--own-name` per printed variant).
- Old `hubs.contact_email` → `hub_settings.branding.contact_email` (dropout outreach reply-to).
- Attendance codes and dropout tokens are unique per hub now; old values were globally unique, so they load as-is.
- Calendar event UIDs are now `<kind>-<id>@<hub slug>`. Give the existing hub the slug `futurelabs` so its subscribers' event UIDs stay identical.
- Calendar tokens: old tokens were one per user; load each into the hub of that user's membership (old `hub_members.hub_id`).
- Old `hub_invitations.hub_role = 'member'` carried no role: map pending ones to the role the inviter meant (likely `staff`) or drop them; old `is_demo` invitations are dropped with the demo rule.
- Old `pending_admin_invites` had no hub: load each into the inviter's hub (`invited_by` → old `hub_members.hub_id`).
- Switch bank reconciliation **on** for the existing hub (`bank_reconciliation_enabled = true`) in the data move; every other hub starts off.
- Existing hub's settings for step 12: `branding = {name: 'FutureLabs', primary_color: '#F57F20', contact_email: 'support@futurelabs.ng', logo_path: '/certificates/futurelabs-logo.svg'}`, `certificate_template = {signatory_name: 'Udim Manasseh', signatory_title: 'Founder FutureLabs', signature_path: '/certificates/udim-manasseh-signature.png'}`, `payment_bank = {bank: 'Moniepoint MFB', account_name: 'Future Labs Ltd', account_number: '8288339819'}`, `currency 'NGN'`, `locale 'en-NG'`, `time_zone 'Africa/Lagos'` (values the old app hard-coded).
- Storage: copy every object to `<hub_id>/<old path>` (assignment-submissions: `<hub_id>/<user_id>/…`) and rewrite the stored URLs (`enrollments.payment_evidence_url`, `pending_payments.evidence_url`, `assignment_submissions.file_url`/`image_url`, `staff_invoices.evidence_url`, photo field values).
