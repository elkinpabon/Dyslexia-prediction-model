"""Compare domain weighting using a locked tablet-specific sensitivity target."""

import argparse
import json
from pathlib import Path

import joblib
import numpy as np
from scipy.stats import binomtest
from sklearn.calibration import CalibratedClassifierCV
from sklearn.impute import SimpleImputer
from sklearn.metrics import precision_recall_curve, roc_curve
from sklearn.model_selection import StratifiedKFold, train_test_split
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.utils.class_weight import compute_sample_weight
from threadpoolctl import threadpool_limits

from config import CONFIG
from data import load_dataset
from evaluate import classification_report_at_threshold as metrics
from ml_core.features import build_feature_frame


def target_rows(X):
    return ((X.Platform == 1) & X.Age.between(7, 12)).to_numpy()


def train(X, y, multiplier):
    base = make_pipeline(SimpleImputer(strategy='median'), StandardScaler(), MLPClassifier(
        hidden_layer_sizes=(32, 16), alpha=0.1, early_stopping=True, max_iter=300,
        n_iter_no_change=20, random_state=42))
    calibrated = CalibratedClassifierCV(base, method='sigmoid', cv=3, ensemble=True)
    weights = compute_sample_weight('balanced', y) * np.where(target_rows(X), multiplier, 1)
    calibrated.fit(X, y, mlpclassifier__sample_weight=weights / weights.mean())
    return calibrated


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    raw, labels = load_dataset()
    X, test, y, truth = train_test_split(build_feature_frame(raw), labels.to_numpy(),
        stratify=labels, test_size=CONFIG.test_size, random_state=CONFIG.random_seed)
    group = target_rows(X)
    target_test = target_rows(test)
    strata = group.astype(int) * 2 + y
    dev = {}
    with threadpool_limits(limits=1):
        for multiplier in [1, 2, 4]:
            oof = np.empty(len(y))
            for fit, val in StratifiedKFold(5, shuffle=True, random_state=42).split(X, strata):
                model = train(X.iloc[fit], y[fit], multiplier)
                oof[val] = model.predict_proba(X.iloc[val])[:, 1]
            _, recall, cuts = precision_recall_curve(y[group], oof[group])
            cut = float(cuts[np.flatnonzero(recall[:-1] >= 0.80)[-1]])
            dev[multiplier] = metrics(y[group], oof[group], cut)
        best = max(dev, key=lambda m: (dev[m]['precision'], -m))
        model = train(X, y, best)
        candidate_scores = model.predict_proba(test)[:, 1]
    baseline = Path(CONFIG.artifacts_root) / 'v5.1.0'
    base_card = json.loads((baseline / 'model_card.json').read_text(encoding='utf-8'))
    base_scores = joblib.load(baseline / 'pipeline.joblib').predict_proba(test)[:, 1]
    report = {'development_tablet': dev, 'selected_multiplier': best, 'holdout': {}}
    for name, mask in [('tablet_7_12', target_test), ('all', np.ones(len(test), dtype=bool))]:
        report['holdout'][name] = {
            'v5.1.0': metrics(truth[mask], base_scores[mask], base_card['decision_threshold']),
            'candidate': metrics(truth[mask], candidate_scores[mask], dev[best]['threshold']),
        }
        # Retrospective ranking check: compare both scores at the same sensitivity.
        # This is a diagnostic only; thresholds from test are never exported.
        matched_recall = report['holdout'][name]['candidate']['recall']
        fpr, tpr, _ = roc_curve(truth[mask], base_scores[mask], drop_intermediate=False)
        negatives = int((truth[mask] == 0).sum())
        report['holdout'][name]['baseline_fp_at_matched_recall_exploratory'] = int(
            round(float(fpr[tpr >= matched_recall].min()) * negatives))
        for version in ('candidate', 'v5.1.0'):
            cm = report['holdout'][name][version]['confusion_matrix']
            ci = binomtest(cm['true_positives'], cm['true_positives'] + cm['false_negatives']).proportion_ci()
            report['holdout'][name][version]['recall_ci95'] = [ci.low, ci.high]
    text = json.dumps(report, indent=2, allow_nan=False)
    if args.report:
        args.report.write_text(text + '\n', encoding='utf-8')
    print(text)


if __name__ == '__main__':
    main()
