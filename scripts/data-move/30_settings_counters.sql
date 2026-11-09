-- =============================================================================
-- 30_settings_counters.sql — one hub_settings row per hub (today's constants as
-- values) and one hub_counters row per hub at that hub's highest invoice number.
-- Secrets are NOT set here: run set_hub_secret() from the onboarding function.
-- =============================================================================
begin;

-- FutureLabs: values that are constants in siteConfig.ts today
insert into hub_settings (hub_id, branding, currency, locale, time_zone, payment_bank,
                          email_from, certificate_template, invoice_prefix)
values ('00000000-0000-0000-0000-000000000001',
        '{"name": "FutureLabs", "primary_color": "#F57F20", "logo_path": "00000000-0000-0000-0000-000000000001/branding/logo.png"}',
        'NGN', 'en-NG', 'Africa/Lagos',
        '{"bank": "Moniepoint MFB", "account_name": "FutureLabs", "account_number": "8288339819"}',
        :'futurelabs_email_from',
        '{"signatory_name": "Udim Manasseh", "signatory_title": "Founder",
          "logo_path": "00000000-0000-0000-0000-000000000001/branding/logo.png",
          "signature_path": "00000000-0000-0000-0000-000000000001/branding/signature.png"}',
        'INV-')
on conflict (hub_id) do nothing;

-- Every other hub (RhemaHub): same regional defaults, NO bank account until its
-- owner sets one in the setup wizard (never show FutureLabs's account).
insert into hub_settings (hub_id, branding, currency, locale, time_zone, invoice_prefix)
select h.id, jsonb_build_object('name', h.name), 'NGN', 'en-NG', 'Africa/Lagos',
       upper(left(regexp_replace(h.slug, '[^a-z0-9]', '', 'g'), 3)) || '-'
from hubs h
where not exists (select 1 from hub_settings s where s.hub_id = h.id);

-- Counters continue from each hub's highest existing invoice number
insert into hub_counters (hub_id, name, last_value)
select h.id, 'invoice',
       coalesce(max(nullif(regexp_replace(i.invoice_number, '\D', '', 'g'), '')::bigint), 0)
from hubs h
left join old_public.invoices i on i.hub_id = h.id
group by h.id
on conflict (hub_id, name) do update set last_value = excluded.last_value;

commit;
