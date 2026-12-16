import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from benchmark_dytective_transfer import desktop_partitions  # noqa: E402


def test_no_tablet_rows_can_enter_training_or_threshold_selection():
    platform = np.tile([0, 0, 1, 1], 20)
    labels = np.tile([0, 1, 0, 1], 20)
    fit, threshold = map(set, desktop_partitions(platform, labels))
    assert fit.isdisjoint(threshold)
    assert fit | threshold == set(np.flatnonzero(platform == 0))
    assert set(labels[list(fit)]) == set(labels[list(threshold)]) == {0, 1}
