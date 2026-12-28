-- Read-only role for the assistant. It can see the analytics tables only,
-- never the raw FHIR layer. Run after db/schema.sql.
-- On a hosted database, create a login role with a password instead of nologin.

do $$
begin
  if not exists (select from pg_roles where rolname = 'assistant_ro') then
    create role assistant_ro nologin;
  end if;
end
$$;

grant usage on schema public to assistant_ro;
grant select on dim_team, dim_player, fact_game, fact_workload, fact_injury, fact_visit
  to assistant_ro;
alter role assistant_ro set statement_timeout = '5s';
