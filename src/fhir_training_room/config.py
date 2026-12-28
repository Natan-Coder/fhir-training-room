"""Load and validate the injury generator parameters."""

from pathlib import Path

import yaml

DEFAULT_PATH = Path(__file__).resolve().parents[2] / "config" / "injury_params.yaml"


def load_params(path: Path | str = DEFAULT_PATH) -> dict:
    """Read the YAML parameter file and validate it."""
    with open(path, encoding="utf-8") as f:
        params = yaml.safe_load(f)
    validate_params(params)
    return params


def validate_params(params: dict) -> None:
    """Raise ValueError if the parameters are inconsistent."""
    weights = params["region_weights"]
    durations = params["duration_lognormal"]

    if set(weights) != set(durations):
        raise ValueError(
            "region_weights and duration_lognormal must have the same regions: "
            f"{sorted(set(weights) ^ set(durations))}"
        )

    for region, weight in weights.items():
        if weight <= 0:
            raise ValueError(f"region weight must be positive: {region}")

    for region, fit in durations.items():
        if fit is None or fit["sigma"] <= 0:
            raise ValueError(f"duration fit needs a positive sigma: {region}")

    limits = params["duration_limits_days"]
    if not 1 <= limits["min"] < limits["max"]:
        raise ValueError("duration_limits_days needs 1 <= min < max")
