# Port status

Source: `reference/baseline_raw.sql` (90 tables, 249 functions, 1 view, 14 storage policies).
Every table in the baseline appears exactly once below. Status: `todo` / `ported` / `tested` / `dropped` (dropped needs a reason and the owner's OK).

Migration numbers are the planned files under `supabase/migrations/20261110000NNN_*.sql`.

## Tables

| Old table | New home | Migration | Status | Notes |
|---|---|---|---|---|
| hubs | hubs (platform) | 0001 | ported | Old `contact_email`, `logo_url` move to `hub_settings.branding`; old `plan` check (starter/growth/enterprise) not carried — `plan` is free text now |
| superadmins | platform_admins | 0001 | ported | Renamed; data move step 20 |
| hub_members | hub_memberships | 0001 | ported | One row per (hub, user, role). **Open:** `demo_expires_at` has no equivalent (old `has_role` refused expired demo users) |
| user_roles | hub_memberships | 0001 | ported | Merged: admin/staff/student/marketing/organization → admin/staff/student/marketing/sponsor in the user's hub |
| profiles | profiles (platform) | 0003 | ported | Old `id` column dropped (PK is `user_id`); `organization_id` moved to `organization_members` |
| programs | programs | 0002 | ported | Full columns. Anonymous reads go through `get_public_programs(slug)` |
| organizations | organizations | 0002 | ported | |
| — | organization_members (new) | 0002 | ported | Sponsor → organisation link inside the hub (was `profiles.organization_id`) |
| enrollments | enrollments | 0002 | ported | Now has `hub_id` (old: via programs). Generated columns restored. Public enrolment via `submit_public_enrollment(slug, …)`. Staff read policy comes with classrooms (module 3) |
| invoices | invoices | 0002 | ported | `currency` filled from `hub_settings` (old default 'NGN'); number from `hub_counters` |
| installments | installments | 0002 | ported | **Open:** `amount >= 1000` check is a naira floor. FK to bank_transactions added in module 2 |
| payments | payments | 0002 | ported | `unique (hub_id, payment_reference)` |
| pending_payments | pending_payments | 0002 | ported | Gained composite FKs (old table had none) |
| custom_fields | custom_fields | 0004 enrollment_fields | todo | Enrolment form fields |
| field_values | field_values | 0004 enrollment_fields | todo | |
| staff | staff | 0005 finance | todo | Needed by payroll and `get_finance_summary`; also used by classrooms |
| expenses | expenses | 0005 finance | todo | |
| payroll_runs | payroll_runs | 0005 finance | todo | |
| other_income | other_income | 0005 finance | todo | |
| recurring_expenses | recurring_expenses | 0005 finance | todo | |
| recurring_income | recurring_income | 0005 finance | todo | |
| staff_invoices | staff_invoices | 0005 finance | todo | `approve_staff_invoice` posts an expense |
| invoice_change_requests | invoice_change_requests | 0005 finance | todo | Approval path for invoice edits |
| scholarships | scholarships | 0005 finance | todo | Touches installments |
| enrollment_targets | enrollment_targets | 0005 finance | todo | `get_enrollment_performance` |
| bank_transactions | bank_transactions | 0006 bank_reconciliation | todo | Per-hub accounts; importer must not assume Moniepoint/FutureLabs |
| classrooms | classrooms | 0007 classrooms_content | todo | |
| classroom_staff | classroom_staff | 0007 | todo | |
| classroom_students | classroom_students | 0007 | todo | |
| classroom_permissions | classroom_permissions | 0007 | todo | |
| cohorts | cohorts | 0007 | todo | Adds FK `enrollments.cohort_id` |
| cohort_students | cohort_students | 0007 | todo | `trg_sync_cohort_student_to_classroom` |
| curricula | curricula | 0007 | todo | hub_id on every level |
| tracks | tracks | 0007 | todo | |
| modules | modules | 0007 | todo | |
| units | units | 0007 | todo | |
| lessons | lessons | 0007 | todo | |
| lesson_materials | lesson_materials | 0007 | todo | |
| schedules | schedules | 0007 | todo | `can_set_schedule` |
| curriculums | ? | — | todo | **Ask:** legacy v1 hierarchy (curriculums → curriculum_weeks → curriculum_lessons, old_lessons); still used by `clone_curriculum_to_cohort` and `generate_attendance_session` |
| curriculum_weeks | ? | — | todo | see curriculums |
| curriculum_lessons | ? | — | todo | see curriculums |
| old_lessons | ? | — | todo | see curriculums |
| attendance_sessions | attendance_sessions | 0008 attendance_assessment | todo | |
| attendance_records | attendance_records | 0008 | todo | `trg_block_paused_self_attendance` |
| assignments | assignments | 0008 | todo | |
| assignment_submissions | assignment_submissions | 0008 | todo | |
| assignment_resources | assignment_resources | 0008 | todo | |
| presentations | presentations | 0008 | todo | Graduation rules |
| presentation_grades | presentation_grades | 0008 | todo | |
| student_risk_flags | student_risk_flags | 0008 | todo | Daily job per hub time zone |
| dropout_cases | dropout_cases | 0008 | todo | `hub_settings.dropout_days` |
| payment_followups | payment_followups | 0009 collections | todo | |
| payment_escalations | payment_escalations | 0009 collections | todo | Ladder from `hub_settings.escalation_steps` |
| crm_leads | crm_leads | 0010 crm_email | todo | |
| lead_activities | lead_activities | 0010 | todo | |
| lead_follow_ups | lead_follow_ups | 0010 | todo | |
| lead_score_events | lead_score_events | 0010 | todo | |
| lead_scoring_rules | lead_scoring_rules | 0010 | todo | |
| lead_scoring_settings | lead_scoring_settings | 0010 | todo | |
| lead_sources | lead_sources | 0010 | todo | |
| lead_tag_assignments | lead_tag_assignments | 0010 | todo | |
| lead_tags | lead_tags | 0010 | todo | |
| marketing_campaigns | marketing_campaigns | 0010 | todo | |
| marketing_campaign_steps | marketing_campaign_steps | 0010 | todo | |
| marketing_campaign_enrollments | marketing_campaign_enrollments | 0010 | todo | |
| marketing_consent_history | marketing_consent_history | 0010 | todo | |
| marketing_email_deliveries | marketing_email_deliveries | 0010 | todo | |
| marketing_email_templates | marketing_email_templates | 0010 | todo | |
| email_contacts | email_contacts | 0010 | todo | |
| email_digests | email_digests | 0010 | todo | |
| email_digest_settings | email_digest_settings | 0010 | todo | |
| email_digest_deliveries | email_digest_deliveries | 0010 | todo | |
| email_suppressions | email_suppressions | 0010 | todo | unique (hub_id, email) |
| onboarding_settings | onboarding_settings | 0010 | todo | |
| onboarding_steps | onboarding_steps | 0010 | todo | |
| onboarding_journeys | onboarding_journeys | 0010 | todo | |
| onboarding_deliveries | onboarding_deliveries | 0010 | todo | |
| certificates | certificates | 0011 certificates | todo | |
| certificate_requests | certificate_requests | 0011 | todo | |
| notifications | notifications | 0012 activity_audit | todo | |
| activity_events | activity_events | 0012 | todo | |
| activity_report_viewers | activity_report_viewers | 0012 | todo | |
| calendar_feed_tokens | calendar_feed_tokens | 0012 | todo | Hub time zone |
| audit_logs | audit_logs | 0012 | todo | hub_id by trigger only |
| hub_invitations | hub_invitations | 0013 invitations | todo | Not in the work plan's list; slotted after module 8. Also finishes `handle_new_user` (admin-invite half) |
| pending_admin_invites | pending_admin_invites | 0013 invitations | todo | |
| staff_invitations | staff_invitations | 0013 invitations | todo | |
| _rls_policy_backup_classroom | — | — | todo → dropped? | Proposed drop: a backup of old classroom policies, not app data. Needs OK |
| project_tracker_access | — | — | dropped | Project Tracker SSO removed (owner's decision, before this port) |
| project_tracker_sso_codes | — | — | dropped | Same |

Other baseline objects

| Object | Where | Status | Notes |
|---|---|---|---|
| type app_role | — | dropped | Replaced by `hub_memberships.role` text check |
| view enrollments_needing_duplicate_review | 0002 | ported | Grouped per hub; `security_invoker` |
| storage policies (14) | storage migration (after 0013) | todo | Paths must start `<hub_id>/`. **Open:** anonymous uploads (payment evidence, student photos) have no hub in context |
| trigger on auth.users (`handle_new_user`) | 0002 | ported (partial) | Not in the dump (auth schema); recreated. Invite half in 0013 |

## Edge Functions

| Function | Status | Notes |
|---|---|---|
| calendar-feed | todo | Hub time zone; token is the credential |
| capture-lead | todo | Public; hub from slug |
| check-due-reminders | todo | Cron → `forEachActiveHub` |
| delete-user | todo | |
| delete-user-account | todo | |
| email-unsubscribe | todo | |
| generate-curriculum | todo | |
| impersonate-user | todo | Remove hard-coded superadmin email |
| invite-admin | todo | Remove hard-coded superadmin email; `redirectTo: hubUrl` |
| paystack-init | todo | Paystack secret per hub via Vault |
| paystack-verify | todo | Webhook: hub from reference/metadata |
| process-lead-follow-ups | todo | Cron |
| process-marketing-campaigns | todo | Cron |
| resend-marketing-webhook | todo | Webhook secret per hub |
| send-account-reminders | todo | |
| send-bulk-email | todo | Sender per hub |
| send-certificate-email | todo | Hub branding |
| send-demo-inquiry | todo | |
| send-demo-invite | todo | |
| send-dropout-outreach | todo | Cron |
| send-hub-invite | todo | `redirectTo: hubUrl` |
| send-notification | todo | |
| send-onboarding-emails | todo | Cron |
| send-recurring-reminders | todo | Cron |
| send-staff-invitation | todo | `redirectTo: hubUrl` |
| send-weekly-digest | todo | Cron |
| superadmin-daily-brief | todo | Platform-level or per hub? |
| unsubscribe-lead | todo | |

## Open questions (waiting on the owner)

1. **Old "superadmin" = platform admin or hub owner?** The rule maps `is_superadmin()` → `is_platform_admin()`, so in 0002 only a platform admin can call `admin_update_invoice` / `admin_delete_invoice`. In the old system the superadmin was also FutureLabs's CEO, and the same check gates the certificate fee override and CEO approvals. Should hub owners get these powers in their own hub?
2. **Demo memberships:** old `hub_members.demo_expires_at` made `has_role` false after expiry. Add `expires_at` to `hub_memberships` and check it in `current_hub_id()` / `has_hub_role()` (tenancy core change), or drop the rule?
3. **`installments.amount >= 1000`:** a naira floor. Make it a per-hub `hub_settings` value, keep it as-is, or drop it? Also: CHECK constraints still apply in replica mode, so if old rows under 1000 exist (that's why it was NOT VALID) the data move will reject them.
4. **Legacy curriculum v1 tables** (curriculums, curriculum_weeks, curriculum_lessons, old_lessons): port or drop?
5. **Anonymous storage uploads** (payment evidence, student photos): which hub check should apply to an upload with no signed-in user?
