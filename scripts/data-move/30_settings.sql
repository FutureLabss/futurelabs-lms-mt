-- =============================================================================
-- 30_settings.sql — one hub_settings row per hub. The values are the constants the
-- old app hard-coded for FutureLabs (recorded in reference/PORT_STATUS.md), and
-- the old hubs.contact_email / logo_url for every other hub.
-- Invoice counters are set in 40_module_programs_enrollment_invoicing.sql, from the
-- invoices it loads. Secrets are NOT set here: set them from /platform/hubs
-- (hub-secrets function -> Vault).
-- =============================================================================
begin;

-- FutureLabs. Bank reconciliation is switched on for this hub only (decision 15);
-- every other hub starts with it off.
insert into hub_settings (hub_id, branding, currency, locale, time_zone, payment_bank,
                          email_from, certificate_template, invoice_prefix,
                          bank_reconciliation_enabled)
select h.id,
       jsonb_build_object('name', 'FutureLabs', 'primary_color', '#F57F20',
                          'contact_email', coalesce(h.contact_email, 'support@futurelabs.ng'),
                          'logo_path', '/certificates/futurelabs-logo.svg'),
       'NGN', 'en-NG', 'Africa/Lagos',
       '{"bank": "Moniepoint MFB", "account_name": "Future Labs Ltd", "account_number": "8288339819"}',
       :'futurelabs_email_from',
       '{"signatory_name": "Udim Manasseh", "signatory_title": "Founder FutureLabs",
         "signature_path": "/certificates/udim-manasseh-signature.png"}',
       'INV-',
       true
from old_public.hubs h
where h.id = '00000000-0000-0000-0000-000000000001'
on conflict (hub_id) do nothing;

-- Every other hub: the same regional defaults the old app applied to everyone,
-- its own contact email and logo, and NO bank account until its owner sets one
-- (never show FutureLabs's account). 'INV-' as before: the old numbering was one
-- global INV-000000 sequence for every hub.
insert into hub_settings (hub_id, branding, currency, locale, time_zone, invoice_prefix)
select h.id,
       jsonb_strip_nulls(jsonb_build_object('name', h.name, 'contact_email', h.contact_email,
                                            'logo_path', h.logo_url)),
       'NGN', 'en-NG', 'Africa/Lagos', 'INV-'
from old_public.hubs h
where exists (select 1 from hubs n where n.id = h.id)
  and not exists (select 1 from hub_settings s where s.hub_id = h.id);

select h.slug, s.currency, s.bank_reconciliation_enabled, s.branding->>'name' as brand
from hubs h left join hub_settings s on s.hub_id = h.id order by h.slug;
commit;
