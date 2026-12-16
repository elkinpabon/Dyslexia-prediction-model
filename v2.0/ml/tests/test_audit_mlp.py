import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from audit_mlp import describe_thresholds  # noqa: E402


def test_no_counts_empty_alert_set_or_splits_tied_scores():
    report = describe_thresholds(np.array([0, 1]), np.array([0.9, 0.9]))
    assert report["max_precision_observed"]["precision"] == 0.5
    assert report["best_recall_at_minimum_precision"] is None
    assert report["best_recall_at_minimum_precision_and_zero_false_positives"] is None


def test_reports_false_negatives_even_with_perfect_precision():
    report = describe_thresholds(np.array([1, 0, 1]), np.array([0.9, 0.8, 0.7]))
    point = report["best_recall_at_minimum_precision_and_zero_false_positives"]
    assert point["precision"] == 1.0
    assert point["false_positives"] == 0
    assert point["false_negatives"] == 1
