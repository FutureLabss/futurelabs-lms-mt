-- =============================================================================
-- 20261110000016_reserved_hub_slugs.sql
-- Sub-domains that can never be hub slugs (each hub is served at <slug>.<root>).
-- Must stay identical to RESERVED_SUBDOMAINS in src/hubs/resolveHub.ts; the
-- vitest test src/test/hubs/reservedSlugs.test.ts compares the two lists.
-- =============================================================================
alter table public.hubs
  add constraint hubs_slug_not_reserved check (slug <> all (array[
    'www', 'app', 'api', 'admin', 'platform', 'auth', 'login', 'mail', 'static',
    'assets', 'cdn', 'status', 'docs', 'help', 'support', 'staging', 'dev', 'test'
  ]));
