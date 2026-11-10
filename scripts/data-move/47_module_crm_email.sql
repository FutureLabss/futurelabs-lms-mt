-- =============================================================================
-- 47_module_crm_email.sql — migration module 0010.
-- Tables: email_suppressions, lead_sources, lead_tags, lead_scoring_settings,
--         lead_scoring_rules, crm_leads, lead_activities, lead_follow_ups,
--         lead_score_events, lead_tag_assignments, marketing_email_templates,
--         marketing_campaigns, marketing_campaign_steps,
--         marketing_campaign_enrollments, marketing_consent_history,
--         marketing_email_deliveries, email_contacts, email_digests,
--         email_digest_settings, email_digest_deliveries, onboarding_settings,
--         onboarding_steps, onboarding_journeys, onboarding_deliveries
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Old and new column lists match apart from hub_id.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- email_suppressions
insert into public.email_suppressions (
  id, hub_id, normalized_email, reason, source, created_at)
select
  o.id, rh.hub_id, o.normalized_email, o.reason, o.source, o.created_at
from old_public.email_suppressions o
join move.row_hub rh on rh.tbl = 'email_suppressions' and rh.id = o.id;

-- lead_sources
insert into public.lead_sources (
  id, hub_id, name, slug, active, created_at)
select
  o.id, rh.hub_id, o.name, o.slug, o.active, o.created_at
from old_public.lead_sources o
join move.row_hub rh on rh.tbl = 'lead_sources' and rh.id = o.id;

-- lead_tags
insert into public.lead_tags (
  id, hub_id, name, color, created_at)
select
  o.id, rh.hub_id, o.name, o.color, o.created_at
from old_public.lead_tags o
join move.row_hub rh on rh.tbl = 'lead_tags' and rh.id = o.id;

-- lead_scoring_settings
insert into public.lead_scoring_settings (
  id, hub_id, warm_threshold, hot_threshold, updated_at)
select
  o.id, rh.hub_id, o.warm_threshold, o.hot_threshold, o.updated_at
from old_public.lead_scoring_settings o
join move.row_hub rh on rh.tbl = 'lead_scoring_settings' and rh.id = o.id;

-- lead_scoring_rules
insert into public.lead_scoring_rules (
  id, hub_id, event_type, label, points, max_occurrences, active, created_at,
  updated_at)
select
  o.id, rh.hub_id, o.event_type, o.label, o.points, o.max_occurrences, o.active,
  o.created_at, o.updated_at
from old_public.lead_scoring_rules o
join move.row_hub rh on rh.tbl = 'lead_scoring_rules' and rh.id = o.id;

-- crm_leads
insert into public.crm_leads (
  id, hub_id, full_name, email, phone, source_id, source_detail, utm_source,
  utm_medium, utm_campaign, utm_content, referral_detail, program_interest_id,
  lifecycle_status, score, qualification, qualification_override,
  qualification_override_reason, owner_id, marketing_consent, consented_at,
  consent_source, suppressed_at, suppression_reason, next_follow_up_at, converted_at,
  enrollment_id, created_at, updated_at)
select
  o.id, rh.hub_id, o.full_name, o.email, o.phone, o.source_id, o.source_detail,
  o.utm_source, o.utm_medium, o.utm_campaign, o.utm_content, o.referral_detail,
  o.program_interest_id, o.lifecycle_status, o.score, o.qualification,
  o.qualification_override, o.qualification_override_reason, o.owner_id,
  o.marketing_consent, o.consented_at, o.consent_source, o.suppressed_at,
  o.suppression_reason, o.next_follow_up_at, o.converted_at, o.enrollment_id,
  o.created_at, o.updated_at
from old_public.crm_leads o
join move.row_hub rh on rh.tbl = 'crm_leads' and rh.id = o.id;

-- lead_activities
insert into public.lead_activities (
  id, hub_id, lead_id, activity_type, title, details, occurred_at, created_by,
  created_at)
select
  o.id, rh.hub_id, o.lead_id, o.activity_type, o.title, o.details, o.occurred_at,
  o.created_by, o.created_at
from old_public.lead_activities o
join move.row_hub rh on rh.tbl = 'lead_activities' and rh.id = o.id;

-- lead_follow_ups
insert into public.lead_follow_ups (
  id, hub_id, lead_id, owner_id, title, notes, due_at, status, completed_at,
  reminder_sent_at, created_at, updated_at)
select
  o.id, rh.hub_id, o.lead_id, o.owner_id, o.title, o.notes, o.due_at, o.status,
  o.completed_at, o.reminder_sent_at, o.created_at, o.updated_at
from old_public.lead_follow_ups o
join move.row_hub rh on rh.tbl = 'lead_follow_ups' and rh.id = o.id;

-- lead_score_events
insert into public.lead_score_events (
  id, hub_id, lead_id, rule_id, event_type, points, external_key, created_at)
select
  o.id, rh.hub_id, o.lead_id, o.rule_id, o.event_type, o.points, o.external_key,
  o.created_at
from old_public.lead_score_events o
join move.row_hub rh on rh.tbl = 'lead_score_events' and rh.id = o.id;

-- lead_tag_assignments
insert into public.lead_tag_assignments (
  id, hub_id, lead_id, tag_id, created_at)
select
  o.id, rh.hub_id, o.lead_id, o.tag_id, o.created_at
from old_public.lead_tag_assignments o
join move.row_hub rh on rh.tbl = 'lead_tag_assignments' and rh.id = o.id;

-- marketing_email_templates
insert into public.marketing_email_templates (
  id, hub_id, name, subject, html_body, active, created_at, updated_at)
select
  o.id, rh.hub_id, o.name, o.subject, o.html_body, o.active, o.created_at,
  o.updated_at
from old_public.marketing_email_templates o
join move.row_hub rh on rh.tbl = 'marketing_email_templates' and rh.id = o.id;

-- marketing_campaigns
insert into public.marketing_campaigns (
  id, hub_id, name, status, entry_rules, created_at, updated_at)
select
  o.id, rh.hub_id, o.name, o.status, o.entry_rules, o.created_at, o.updated_at
from old_public.marketing_campaigns o
join move.row_hub rh on rh.tbl = 'marketing_campaigns' and rh.id = o.id;

-- marketing_campaign_steps
insert into public.marketing_campaign_steps (
  id, hub_id, campaign_id, template_id, step_order, delay_hours, created_at)
select
  o.id, rh.hub_id, o.campaign_id, o.template_id, o.step_order, o.delay_hours,
  o.created_at
from old_public.marketing_campaign_steps o
join move.row_hub rh on rh.tbl = 'marketing_campaign_steps' and rh.id = o.id;

-- marketing_campaign_enrollments
insert into public.marketing_campaign_enrollments (
  id, hub_id, campaign_id, lead_id, status, next_step_order, next_send_at,
  stop_reason, created_at, updated_at)
select
  o.id, rh.hub_id, o.campaign_id, o.lead_id, o.status, o.next_step_order,
  o.next_send_at, o.stop_reason, o.created_at, o.updated_at
from old_public.marketing_campaign_enrollments o
join move.row_hub rh on rh.tbl = 'marketing_campaign_enrollments' and rh.id = o.id;

-- marketing_consent_history
insert into public.marketing_consent_history (
  id, hub_id, lead_id, consented, source, ip_hash, created_at)
select
  o.id, rh.hub_id, o.lead_id, o.consented, o.source, o.ip_hash, o.created_at
from old_public.marketing_consent_history o
join move.row_hub rh on rh.tbl = 'marketing_consent_history' and rh.id = o.id;

-- marketing_email_deliveries
insert into public.marketing_email_deliveries (
  id, hub_id, campaign_enrollment_id, campaign_step_id, lead_id, provider_message_id,
  status, error_message, sent_at, delivered_at, opened_at, clicked_at, bounced_at,
  created_at, recipient_email, rendered_subject, rendered_html)
select
  o.id, rh.hub_id, o.campaign_enrollment_id, o.campaign_step_id, o.lead_id,
  o.provider_message_id, o.status, o.error_message, o.sent_at, o.delivered_at,
  o.opened_at, o.clicked_at, o.bounced_at, o.created_at, o.recipient_email,
  o.rendered_subject, o.rendered_html
from old_public.marketing_email_deliveries o
join move.row_hub rh on rh.tbl = 'marketing_email_deliveries' and rh.id = o.id;

-- email_contacts
insert into public.email_contacts (
  id, hub_id, email, full_name, list_name, source, created_by, created_at)
select
  o.id, rh.hub_id, o.email, o.full_name, o.list_name, o.source, o.created_by,
  o.created_at
from old_public.email_contacts o
join move.row_hub rh on rh.tbl = 'email_contacts' and rh.id = o.id;

-- email_digests
insert into public.email_digests (
  id, hub_id, subject, body, status, scheduled_for, send_immediately, audience,
  recipient_count, sent_count, failed_count, created_by, created_at, updated_at,
  sent_at)
select
  o.id, rh.hub_id, o.subject, o.body, o.status, o.scheduled_for, o.send_immediately,
  o.audience, o.recipient_count, o.sent_count, o.failed_count, o.created_by,
  o.created_at, o.updated_at, o.sent_at
from old_public.email_digests o
join move.row_hub rh on rh.tbl = 'email_digests' and rh.id = o.id;

-- email_digest_settings: keyed by hub_id in the old schema; gains its own id
insert into public.email_digest_settings (
  hub_id, enabled, include_contacts, contact_lists, include_leads,
  excluded_lead_statuses, staff_ids, updated_by, updated_at)
select
  o.hub_id, o.enabled, o.include_contacts, o.contact_lists, o.include_leads,
  o.excluded_lead_statuses, o.staff_ids, o.updated_by, o.updated_at
from old_public.email_digest_settings o
where exists (select 1 from hubs h where h.id = o.hub_id);

-- email_digest_deliveries
insert into public.email_digest_deliveries (
  id, hub_id, digest_id, normalized_email, full_name, recipient_kind, status,
  attempts, claimed_at, provider_message_id, error_message, sent_at, created_at,
  delivered_at, opened_at, clicked_at, bounced_at, complained_at)
select
  o.id, rh.hub_id, o.digest_id, o.normalized_email, o.full_name, o.recipient_kind,
  o.status, o.attempts, o.claimed_at, o.provider_message_id, o.error_message,
  o.sent_at, o.created_at, o.delivered_at, o.opened_at, o.clicked_at, o.bounced_at,
  o.complained_at
from old_public.email_digest_deliveries o
join move.row_hub rh on rh.tbl = 'email_digest_deliveries' and rh.id = o.id;

-- onboarding_settings: keyed by hub_id in the old schema; gains its own id
insert into public.onboarding_settings (
  hub_id, enabled, updated_by, updated_at)
select
  o.hub_id, o.enabled, o.updated_by, o.updated_at
from old_public.onboarding_settings o
where exists (select 1 from hubs h where h.id = o.hub_id);

-- onboarding_steps
insert into public.onboarding_steps (
  id, hub_id, delay_days, subject, body, active, created_by, created_at, updated_at,
  from_name, reply_to)
select
  o.id, rh.hub_id, o.delay_days, o.subject, o.body, o.active, o.created_by,
  o.created_at, o.updated_at, o.from_name, o.reply_to
from old_public.onboarding_steps o
join move.row_hub rh on rh.tbl = 'onboarding_steps' and rh.id = o.id;

-- onboarding_journeys
insert into public.onboarding_journeys (
  id, hub_id, enrollment_id, normalized_email, full_name, status, stop_reason,
  started_at)
select
  o.id, rh.hub_id, o.enrollment_id, o.normalized_email, o.full_name, o.status,
  o.stop_reason, o.started_at
from old_public.onboarding_journeys o
join move.row_hub rh on rh.tbl = 'onboarding_journeys' and rh.id = o.id;

-- onboarding_deliveries
insert into public.onboarding_deliveries (
  id, hub_id, journey_id, step_id, due_at, status, subject, attempts, claimed_at,
  provider_message_id, error_message, sent_at, created_at, delivered_at, opened_at,
  clicked_at, bounced_at, complained_at)
select
  o.id, rh.hub_id, o.journey_id, o.step_id, o.due_at, o.status, o.subject, o.attempts,
  o.claimed_at, o.provider_message_id, o.error_message, o.sent_at, o.created_at,
  o.delivered_at, o.opened_at, o.clicked_at, o.bounced_at, o.complained_at
from old_public.onboarding_deliveries o
join move.row_hub rh on rh.tbl = 'onboarding_deliveries' and rh.id = o.id;

insert into move.loaded values ('email_suppressions'), ('lead_sources'), ('lead_tags'), ('lead_scoring_settings'), ('lead_scoring_rules'), ('crm_leads'), ('lead_activities'), ('lead_follow_ups'), ('lead_score_events'), ('lead_tag_assignments'), ('marketing_email_templates'), ('marketing_campaigns'), ('marketing_campaign_steps'), ('marketing_campaign_enrollments'), ('marketing_consent_history'), ('marketing_email_deliveries'), ('email_contacts'), ('email_digests'), ('email_digest_settings'), ('email_digest_deliveries'), ('onboarding_settings'), ('onboarding_steps'), ('onboarding_journeys'), ('onboarding_deliveries');

select tbl, count(*) as rows from (
  select 'email_suppressions' as tbl from public.email_suppressions
  union all
  select 'lead_sources' as tbl from public.lead_sources
  union all
  select 'lead_tags' as tbl from public.lead_tags
  union all
  select 'lead_scoring_settings' as tbl from public.lead_scoring_settings
  union all
  select 'lead_scoring_rules' as tbl from public.lead_scoring_rules
  union all
  select 'crm_leads' as tbl from public.crm_leads
  union all
  select 'lead_activities' as tbl from public.lead_activities
  union all
  select 'lead_follow_ups' as tbl from public.lead_follow_ups
  union all
  select 'lead_score_events' as tbl from public.lead_score_events
  union all
  select 'lead_tag_assignments' as tbl from public.lead_tag_assignments
  union all
  select 'marketing_email_templates' as tbl from public.marketing_email_templates
  union all
  select 'marketing_campaigns' as tbl from public.marketing_campaigns
  union all
  select 'marketing_campaign_steps' as tbl from public.marketing_campaign_steps
  union all
  select 'marketing_campaign_enrollments' as tbl from public.marketing_campaign_enrollments
  union all
  select 'marketing_consent_history' as tbl from public.marketing_consent_history
  union all
  select 'marketing_email_deliveries' as tbl from public.marketing_email_deliveries
  union all
  select 'email_contacts' as tbl from public.email_contacts
  union all
  select 'email_digests' as tbl from public.email_digests
  union all
  select 'email_digest_settings' as tbl from public.email_digest_settings
  union all
  select 'email_digest_deliveries' as tbl from public.email_digest_deliveries
  union all
  select 'onboarding_settings' as tbl from public.onboarding_settings
  union all
  select 'onboarding_steps' as tbl from public.onboarding_steps
  union all
  select 'onboarding_journeys' as tbl from public.onboarding_journeys
  union all
  select 'onboarding_deliveries' as tbl from public.onboarding_deliveries
) x group by tbl order by tbl;
commit;
