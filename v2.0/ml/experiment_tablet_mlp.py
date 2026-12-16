"""Compare neural feature sets on Dytective tablet development rows only."""

import argparse
import json

import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.metrics import average_precision_score, precision_recall_curve
from sklearn.model_selection import train_test_split
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.utils.class_weight import compute_sample_weight
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from experiment_mlp_precision import summarize
from train_mlp import FEATURE_COLUMNS, build_feature_frame, folds

# Exclude round counts, fixed positions, click-weighted global rates, and language
# proxies. These features do not require matching specific Dytective exercises.
COMPACT = (
    "Age", "accuracy_mean", "accuracy_std", "accuracy_p10", "accuracy_p25",
    "accuracy_p50", "accuracy_p75", "perfect_rounds", "low_accuracy_rounds",
)
MIN_RECALL = 0.60  # exploratory constraint, not a clinical acceptance threshold
PROFILE_COLUMNS = {"Nativelang", "Otherlang", "Gender"}
NO_PROFILE = tuple(c for c in FEATURE_COLUMNS if c not in PROFILE_COLUMNS)
NO_ROUND_COUNT = tuple(c for c in FEATURE_COLUMNS if c != "rounds_completed")
NO_PROFILE_OR_COUNT = tuple(c for c in NO_PROFILE if c != "rounds_completed")


def dytective_round_features(raw):
    """Benchmark only: round identities are not shared by the mobile test."""
    hits = raw.filter(regex=r"^Hits\d+$")
    misses = raw.filter(regex=r"^Misses\d+$").set_axis(hits.columns, axis=1)
    attempts = hits + misses
    return hits.div(attempts.where(attempts > 0)).add_prefix("dytective_")


def select_threshold(y, scores, min_recall=MIN_RECALL):
    precision, recall, thresholds = precision_recall_curve(y, scores)
    valid = np.flatnonzero(recall[:-1] >= min_recall)
    index = max(valid, key=lambda i: (precision[i], recall[i], thresholds[i]))
    return float(thresholds[index])


def fit_scores(X, y, X_predict, columns):
    # Some Dytective task IDs have no attempts in tablet training folds.
    columns = [name for name in columns if X[name].notna().any()]
    scores = []
    for seed in (42, 43, 44):
        model = Pipeline([
            ("features", ColumnTransformer([("selected", "passthrough", columns)])),
            ("impute", SimpleImputer(strategy="median")),
            ("scale", StandardScaler()),
            ("mlp", MLPClassifier(
                hidden_layer_sizes=(32, 16), alpha=0.1, max_iter=300,
                early_stopping=True, n_iter_no_change=20, random_state=seed,
            )),
        ])
        weights = np.sqrt(compute_sample_weight("balanced", y))
        model.fit(X, y, mlp__sample_weight=weights)
        scores.append(model.predict_proba(X_predict)[:, 1])
    return np.mean(scores, axis=0)


def evaluate_selected(X, y, X_test, y_test):
    """Recheck the development-selected recipe on the historical tablet holdout."""
    tablet = X["Platform"].to_numpy() == 1
    fit, threshold = train_test_split(
        np.arange(len(y)), test_size=0.25, stratify=2 * tablet + y,
        random_state=CONFIG.random_seed,
    )
    threshold = threshold[tablet[threshold]]
    tablet_test = X_test["Platform"].to_numpy() == 1
    threshold_data = X.iloc[threshold]
    evaluation_data = X_test.loc[tablet_test]
    calibration, evaluation = np.split(fit_scores(
        X.iloc[fit], y[fit], pd.concat([threshold_data, evaluation_data]),
        NO_PROFILE_OR_COUNT,
    ), [len(threshold)])
    cut = select_threshold(y[threshold], calibration)
    return {
        "n_tablet": int(tablet_test.sum()),
        "threshold": cut,
        "average_precision": float(average_precision_score(y_test[tablet_test], evaluation)),
        **summarize(y_test[tablet_test], evaluation >= cut),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--historical-holdout", action="store_true",
                        help="recheck only the variant selected in development; never fit on holdout")
    args = parser.parse_args()
    raw, labels = load_dataset()
    positional = dytective_round_features(raw)
    features = build_feature_frame(raw).join(positional)
    X, X_test, y, y_test = train_test_split(
        features, labels.to_numpy(), stratify=labels,
        test_size=CONFIG.test_size, random_state=CONFIG.random_seed,
    )
    tablet = X["Platform"].to_numpy() == 1
    strata = 2 * tablet + y
    results = {}
    with threadpool_limits(limits=1):
        if args.historical_holdout:
            print(json.dumps(evaluate_selected(X, y, X_test, y_test), indent=2))
            return
        for name, columns, tablet_only in (
            ("pooled_full", FEATURE_COLUMNS, False),
            ("pooled_no_round_count", NO_ROUND_COUNT, False),
            ("pooled_no_profile", NO_PROFILE, False),
            ("pooled_no_profile_or_count", NO_PROFILE_OR_COUNT, False),
            ("pooled_compact", COMPACT, False),
            ("tablet_compact", COMPACT, True),
            ("dytective_positional_benchmark", [*FEATURE_COLUMNS, *positional.columns], True),
        ):
            alerts = np.zeros(len(y), dtype=bool)
            ap = []
            for fold, (development, evaluation) in enumerate(folds().split(X, strata), 1):
                fit, threshold = train_test_split(
                    development, test_size=0.25, stratify=strata[development],
                    random_state=CONFIG.random_seed + fold,
                )
                if tablet_only:
                    fit = fit[tablet[fit]]
                threshold = threshold[tablet[threshold]]
                evaluation = evaluation[tablet[evaluation]]
                threshold_scores, evaluation_scores = np.split(
                    fit_scores(X.iloc[fit], y[fit], X.iloc[np.r_[threshold, evaluation]], columns),
                    [len(threshold)],
                )
                cut = select_threshold(y[threshold], threshold_scores)
                alerts[evaluation] = evaluation_scores >= cut
                ap.append(average_precision_score(y[evaluation], evaluation_scores))
            results[name] = {
                "mean_average_precision_cv": float(np.mean(ap)),
                **summarize(y[tablet], alerts[tablet]),
            }
    print(json.dumps({"n_tablet": int(tablet.sum()), "n_positive": int(y[tablet].sum()),
                      "target_recall": MIN_RECALL, "results": results}, indent=2))


if __name__ == "__main__":
    main()
