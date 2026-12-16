import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from experiment_mlp_precision import select_alert_threshold, summarize  # noqa: E402


def test_threshold_requires_at_least_five_alerts_and_counts_ties():
    scores = np.array([0.9, 0.8, 0.7, 0.6, 0.5, 0.5, 0.4])
    labels = np.array([1, 1, 1, 0, 1, 1, 0])
    assert select_alert_threshold(labels, scores) == 0.5
    assert select_alert_threshold(labels, scores, zero_false_alerts=True) is None


def test_no_alerts_do_not_count_as_perfect_precision():
    result = summarize(np.array([1, 0]), np.array([False, False]))
    assert result["precision"] is None
    assert result["recall"] == 0
    assert result["false_negatives"] == 1
