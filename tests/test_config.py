import copy
import math

import pytest

from fhir_training_room.config import DEFAULT_PATH, load_params, validate_params

# Observed (median, 90th percentile) in days that the lognormal fits were derived from.
OBSERVED_QUANTILES = {
    "lower_body": (10.0, 37.6),
    "upper_body": (14.5, 53.0),
    "undisclosed": (8.5, 57.7),
    "other_specific": (12.0, 43.8),
    "illness": (4.5, 10.0),
}
Z90 = 1.2815515655


def test_shipped_params_are_valid():
    params = load_params(DEFAULT_PATH)
    assert params["version"]
    assert set(params["region_weights"]) == set(OBSERVED_QUANTILES)


@pytest.mark.parametrize("region", sorted(OBSERVED_QUANTILES))
def test_fits_reproduce_observed_quantiles(region):
    fit = load_params()["duration_lognormal"][region]
    median, p90 = OBSERVED_QUANTILES[region]
    assert math.exp(fit["mu"]) == pytest.approx(median, rel=0.02)
    assert math.exp(fit["mu"] + Z90 * fit["sigma"]) == pytest.approx(p90, rel=0.02)


def test_mismatched_regions_are_rejected():
    params = copy.deepcopy(load_params())
    del params["duration_lognormal"]["illness"]
    with pytest.raises(ValueError, match="same regions"):
        validate_params(params)


def test_non_positive_sigma_is_rejected():
    params = copy.deepcopy(load_params())
    params["duration_lognormal"]["illness"]["sigma"] = 0
    with pytest.raises(ValueError, match="positive sigma"):
        validate_params(params)
