-- fhir-training-room schema. All data is synthetic.
-- Raw layer: every FHIR resource as JSONB. Analytics layer: flattened tables.
-- See docs/data-model.md.

-- Raw layer
create table if not exists fhir_resource (
  resource_type text not null,
  id            text not null,
  resource      jsonb not null,
  loaded_at     timestamptz not null default now(),
  primary key (resource_type, id)
);
create index if not exists fhir_resource_resource_idx
  on fhir_resource using gin (resource jsonb_path_ops);

-- Analytics layer
create table if not exists dim_team (
  team_id text primary key,
  name    text not null
);

create table if not exists dim_player (
  player_id   text primary key,
  team_id     text not null references dim_team,
  given_name  text not null,
  family_name text not null,
  birth_date  date not null,
  position    text not null check (position in ('C','LW','RW','D','G')),
  shoots      text not null check (shoots in ('L','R'))
);

create table if not exists fact_game (
  game_id      text primary key,
  game_date    date not null,
  home_team_id text not null references dim_team,
  away_team_id text not null references dim_team,
  check (home_team_id <> away_team_id)
);

create table if not exists fact_workload (
  player_id   text not null references dim_player,
  game_id     text not null references fact_game,
  toi_minutes numeric(4,1) not null check (toi_minutes between 0 and 90),
  shifts      int check (shifts >= 0),  -- null for goalies
  primary key (player_id, game_id)
);

create table if not exists fact_injury (
  injury_id           text primary key,
  player_id           text not null references dim_player,
  icd10_code          text not null,
  description         text not null,
  body_region         text not null
    check (body_region in ('head','upper-body','lower-body','core','systemic')),
  mechanism           text not null
    check (mechanism in ('contact','non-contact','equipment','unknown')),
  availability_status text not null
    check (availability_status in ('day-to-day','out','ir')),
  clinical_status     text not null
    check (clinical_status in ('active','recurrence','resolved')),
  onset_date          date not null,
  abatement_date      date,
  check (abatement_date is null or abatement_date >= onset_date)
);

create table if not exists fact_visit (
  visit_id   text primary key,
  player_id  text not null references dim_player,
  injury_id  text references fact_injury,
  visit_date date not null,
  visit_type text not null
    check (visit_type in ('evaluation','treatment','return-to-play'))
);
