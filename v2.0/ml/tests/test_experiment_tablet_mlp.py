import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from experiment_tablet_mlp import dytective_round_features, select_threshold  # noqa: E402


def test_threshold_does_not_trade_away_recall_for_perfect_precision():
    labels = np.array([1, 0, 1, 0, 1])
    scores = np.array([0.9, 0.8, 0.7, 0.6, 0.5])
    assert select_threshold(labels, scores, min_recall=0.60) == 0.7


def test_round_without_attempts_is_missing_not_incorrect():
    raw = pd.DataFrame({"Hits1": [0, 1], "Misses1": [0, 3]})
    values = dytective_round_features(raw)["dytective_Hits1"]
    assert np.isnan(values.iloc[0])
    assert values.iloc[1] == 0.25
