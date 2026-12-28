# Data model: synthetic hockey athletic-training records in FHIR

Status: draft v0.1. All data in this project is synthetic. No real people are represented.

## 1. Scope and principles

- A fictional league of 8 teams and about 176 players (22 per team: 2 goalies, 20 skaters).
- The domain is an athletic-training room: players get injured, are evaluated and treated, and are cleared to return.
- FHIR is used for clinical-style records (players, teams, visits, injuries, workload). Games are not a FHIR concept, so the schedule lives in a plain table.
- Generator output is FHIR R4 (4.0.1) JSON. It is loaded as-is into Postgres (JSONB), then flattened into analytics tables.
- The assistant never touches the raw FHIR table. It reads only the flattened tables, through a read-only role.

## 2. Resources

| Resource | Represents | Key fields | Links to |
|---|---|---|---|
| `Organization` | Team | `identifier`, `name`, `type` | none |
| `Patient` | Player | `identifier`, `name`, `birthDate`, `managingOrganization`, extensions: `player-position`, `shoots` | `Organization` |
| `Encounter` | Training-room visit (not a game) | `status` = finished, `class` = AMB, `type` (local visit-type code), `subject`, `period`, `serviceProvider`, `reasonReference` | `Patient`, `Organization`, `Condition` |
| `Condition` | Injury | `clinicalStatus`, `verificationStatus`, `category`, `code` (ICD-10-CM), `bodySite` (local), `subject`, `onsetDateTime`, `abatementDateTime`, extensions: `availability-status`, `injury-mechanism` | `Patient` |
| `Observation` | Per-game workload metric | `status`, `category` = activity, `code` (local), `subject`, `performer`, `effectiveDateTime`, `valueQuantity`, extension: `game-id` | `Patient`, `Organization` |

Stretch (not in v0.1): `CarePlan` for rehab (`addresses` -> `Condition`), `Practitioner` for trainers and team doctors.

Design note: games are not modeled as `Encounter`. An Encounter is a clinical contact, so only training-room visits use it. Game load is an Observation tied to a game by the `game-id` extension.

```
Organization (team) <--managingOrganization-- Patient (player)
                                                 ^   ^   ^
                       Condition (injury) -------+   |   |
                       Encounter (visit) ------------+   |   (reasonReference -> Condition)
                       Observation (workload) -----------+   (extension game-id -> fact_game)
```

## 3. Terminology

Standard systems:
- ICD-10-CM (`http://hl7.org/fhir/sid/icd-10-cm`) for injury codes. It is public. SNOMED CT is deliberately not used because it needs a license.
- HL7 `condition-clinical`, `condition-ver-status`, `condition-category`, `observation-category`, and `v3-ActCode` for status, category, and encounter class.
- UCUM (`http://unitsofmeasure.org`) for units.

Local code systems, base `https://example.org/fhir/CodeSystem/`:

| CodeSystem | Codes |
|---|---|
| `hockey-metrics` | `toi` (time on ice, UCUM `min`), `shifts` (UCUM `{shifts}`, skaters only) |
| `body-region` | `head`, `upper-body`, `lower-body`, `core`, `systemic` (illness) |
| `visit-type` | `evaluation`, `treatment`, `return-to-play` |

Local extension value sets, base `https://example.org/fhir/StructureDefinition/`:

| Extension | On | Values |
|---|---|---|
| `availability-status` | Condition | `day-to-day`, `out`, `ir` |
| `injury-mechanism` | Condition | `contact`, `non-contact`, `equipment`, `unknown` |
| `player-position` | Patient | `C`, `LW`, `RW`, `D`, `G` |
| `shoots` | Patient | `L`, `R` |
| `game-id` | Observation | string |

Starter injury code list. Verify each code against the current ICD-10-CM release before use. The 7th character `A` means initial encounter.

| Code | Description | Region |
|---|---|---|
| `S06.0X0A` | Concussion without loss of consciousness | head |
| `S93.401A` | Sprain of unspecified ligament of right ankle | lower-body |
| `S83.411A` | Sprain of medial collateral ligament of right knee | lower-body |
| `S76.311A` | Strain of posterior thigh muscle group, right thigh (hamstring) | lower-body |
| `S76.211A` | Strain of adductor muscle, right thigh (groin) | lower-body |
| `S43.50XA` | Sprain of unspecified acromioclavicular joint | upper-body |
| `S62.101A` | Fracture of unspecified carpal bone, right wrist | upper-body |
| `J06.9` | Acute upper respiratory infection, unspecified | systemic |
| `A08.4` | Viral intestinal infection, unspecified | systemic |

## 4. Example resources

```json
{
  "resourceType": "Condition",
  "id": "cond-0001",
  "extension": [
    {"url": "https://example.org/fhir/StructureDefinition/availability-status", "valueCode": "out"},
    {"url": "https://example.org/fhir/StructureDefinition/injury-mechanism", "valueCode": "contact"}
  ],
  "clinicalStatus": {"coding": [{"system": "http://terminology.hl7.org/CodeSystem/condition-clinical", "code": "active"}]},
  "verificationStatus": {"coding": [{"system": "http://terminology.hl7.org/CodeSystem/condition-ver-status", "code": "confirmed"}]},
  "category": [{"coding": [{"system": "http://terminology.hl7.org/CodeSystem/condition-category", "code": "encounter-diagnosis"}]}],
  "code": {"coding": [{"system": "http://hl7.org/fhir/sid/icd-10-cm", "code": "S83.411A", "display": "Sprain of medial collateral ligament of right knee, initial encounter"}]},
  "bodySite": [{"coding": [{"system": "https://example.org/fhir/CodeSystem/body-region", "code": "lower-body"}]}],
  "subject": {"reference": "Patient/pl-0042"},
  "onsetDateTime": "2026-11-14",
  "recordedDate": "2026-11-14"
}
```

```json
{
  "resourceType": "Observation",
  "id": "obs-0001-toi",
  "status": "final",
  "extension": [{"url": "https://example.org/fhir/StructureDefinition/game-id", "valueString": "g-0112"}],
  "category": [{"coding": [{"system": "http://terminology.hl7.org/CodeSystem/observation-category", "code": "activity"}]}],
  "code": {"coding": [{"system": "https://example.org/fhir/CodeSystem/hockey-metrics", "code": "toi"}]},
  "subject": {"reference": "Patient/pl-0042"},
  "performer": [{"reference": "Organization/team-03"}],
  "effectiveDateTime": "2026-11-12",
  "valueQuantity": {"value": 19.4, "unit": "min", "system": "http://unitsofmeasure.org", "code": "min"}
}
```

## 5. Postgres layout

Raw layer: one table holding every FHIR resource as JSONB.

```sql
create table fhir_resource (
  resource_type text not null,
  id            text not null,
  resource      jsonb not null,
  loaded_at     timestamptz not null default now(),
  primary key (resource_type, id)
);
create index on fhir_resource using gin (resource jsonb_path_ops);
```

Analytics layer: flattened from the raw layer plus the generated schedule.

```sql
create table dim_team (
  team_id text primary key,
  name    text not null
);

create table dim_player (
  player_id   text primary key,
  team_id     text not null references dim_team,
  given_name  text not null,
  family_name text not null,
  birth_date  date not null,
  position    text not null check (position in ('C','LW','RW','D','G')),
  shoots      text not null check (shoots in ('L','R'))
);

create table fact_game (
  game_id      text primary key,
  game_date    date not null,
  home_team_id text not null references dim_team,
  away_team_id text not null references dim_team,
  check (home_team_id <> away_team_id)
);

create table fact_workload (
  player_id   text not null references dim_player,
  game_id     text not null references fact_game,
  toi_minutes numeric(4,1) not null check (toi_minutes between 0 and 90),
  shifts      int check (shifts >= 0),  -- null for goalies
  primary key (player_id, game_id)
);

create table fact_injury (
  injury_id           text primary key,
  player_id           text not null references dim_player,
  icd10_code          text not null,
  description         text not null,
  body_region         text not null check (body_region in ('head','upper-body','lower-body','core','systemic')),
  mechanism           text not null check (mechanism in ('contact','non-contact','equipment','unknown')),
  availability_status text not null check (availability_status in ('day-to-day','out','ir')),
  clinical_status     text not null check (clinical_status in ('active','recurrence','resolved')),
  onset_date          date not null,
  abatement_date      date,
  check (abatement_date is null or abatement_date >= onset_date)
);

create table fact_visit (
  visit_id   text primary key,
  player_id  text not null references dim_player,
  injury_id  text references fact_injury,
  visit_date date not null,
  visit_type text not null check (visit_type in ('evaluation','treatment','return-to-play'))
);
```

Read-only role for the assistant. It can see the analytics tables only, never the raw layer.

```sql
create role assistant_ro nologin;  -- on Supabase, create a login role with a password instead
grant usage on schema public to assistant_ro;
grant select on dim_team, dim_player, fact_game, fact_workload, fact_injury, fact_visit to assistant_ro;
alter role assistant_ro set statement_timeout = '5s';
```

## 6. Generator parameters (seeded, reproducible)

- 8 teams, 22 players each (2 G, 12 forwards, 8 D). Birth dates give ages 18 to 40.
- Each pair of teams plays 8 times: 56 games per team, 224 games total.
- About 20 players dress per team per game, so roughly 9,000 player-games and about 18,000 Observations (TOI for everyone, shifts for skaters).
- About 100 injuries per season, with recovery times drawn per injury type (for example concussion 7 to 28 days, hamstring 10 to 35).
- Each injury gets an evaluation visit, 2 to 6 treatment visits, and a return-to-play visit when it resolves.
- Names come from random given-name and family-name lists. The generator must exclude any full name found in a real-player roster (your NHL project's roster table works as the blocklist).

## 7. Data-quality tests (pytest)

1. All references resolve (no orphaned Patient, Organization, or Condition links).
2. Identifiers are unique within each resource type.
3. Every injury code is in the allowed ICD-10-CM list.
4. `abatement_date >= onset_date`.
5. No workload rows for a player while his injury is `out` or `ir`.
6. Every injury has at least one evaluation visit, and all visits fall inside the injury window.
7. TOI is 0 to 90 minutes, and goalie TOI is at most 90 (overtime).
8. No generated full name matches the real-roster blocklist.
9. Row counts in the analytics tables match the raw layer.
10. A sample of generated resources passes the HL7 validator (CI).

## 8. Out of scope for v0.1

- Real players, real injuries, or any real person's health data.
- Any analytical claim from the data (it is synthetic, so no "workload predicts injury" findings).
- `CarePlan`, `Practitioner`, FHIR profiles authored in FSH, and a full FHIR server.

## 9. Open questions

- Source of the existing injuries table in your Supabase project (real or synthetic), and whether it should be mapped in or kept out.
- Whether the read-only FHIR search API is in v0.1 or deferred to a stretch goal.
