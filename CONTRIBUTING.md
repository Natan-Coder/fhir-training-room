# Contributing

Ground rules for working in this repo:

- All data is synthetic. Do not add real player names, real injuries, or any real person's data.
- Do not connect to, query, or reference the private injury-tracker database used to calibrate the generator. Only coarse aggregates live in `config/injury_params.yaml`.
- The assistant's database role (`assistant_ro`, see `db/roles.sql`) is read-only and limited to the analytics tables. Do not widen its grants without a clear reason in the PR description.
- Describe any change to the data model (`docs/data-model.md`) or `db/schema.sql` in the PR description before merging.
- Do not present findings from the synthetic data as real. If a pattern is built into the generator, say so.
- Never commit secrets (`.env`, API keys). Use Codespaces secrets.
- Run `ruff check .` and `pytest` before opening a PR.
