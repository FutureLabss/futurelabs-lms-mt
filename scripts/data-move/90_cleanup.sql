-- =============================================================================
-- 90_cleanup.sql — after cut-over is signed off: drop the move's working schema
-- and the link to the old project. Keep the run logs.
-- =============================================================================
drop schema if exists move cascade;
drop schema if exists old_public cascade;
drop schema if exists old_auth cascade;
drop server if exists old_lms cascade;
