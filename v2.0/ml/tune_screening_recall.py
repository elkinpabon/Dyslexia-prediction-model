"""Versiona un nuevo punto de decisión para la red congelada v5.0.0."""

import json
from pathlib import Path
from shutil import copyfile

import joblib
import numpy as np
from sklearn.metrics import precision_recall_curve
from sklearn.model_selection import train_test_split
from threadpoolctl import threadpool_limits

from train_mlp import CONFIG, MODEL_VERSION, build_feature_frame, fit_calibrated, folds, load_dataset
from evaluate import classification_report_at_threshold


def main():
    root = Path(CONFIG.artifacts_root)
    source, output = root / f"v{MODEL_VERSION}", root / "v5.1.0"
    raw, labels = load_dataset()
    X, test, y, truth = train_test_split(build_feature_frame(raw), labels.to_numpy(),
        stratify=labels, test_size=CONFIG.test_size, random_state=CONFIG.random_seed)
    oof = np.empty(len(y))
    with threadpool_limits(limits=1):
        for fit, val in folds().split(X, y):
            model, _ = fit_calibrated(X.iloc[fit], y[fit])
            oof[val] = model.predict_proba(X.iloc[val])[:, 1]
    ppv, recall, cuts = precision_recall_curve(y, oof)
    index = np.flatnonzero(recall[:-1] >= 0.80)[-1]
    cut = float(cuts[index])  # highest eligible threshold: fewest false alerts
    card = json.loads((source / 'model_card.json').read_text(encoding='utf-8'))
    scores = joblib.load(source / 'pipeline.joblib').predict_proba(test)[:, 1]
    old = card['decision_threshold']
    groups = {'all': np.ones(len(test), dtype=bool),
              'tablet_7_12': ((test.Platform == 1) & test.Age.between(7, 12)).to_numpy()}
    comparison = {key: {version: classification_report_at_threshold(truth[mask], scores[mask], threshold)
                        for version, threshold in [('5.0.0', old), ('5.1.0', cut)]}
                  for key, mask in groups.items()}
    card.update(version='5.1.0', decision_threshold=cut, threshold_selection={
        'criterion': 'Mayor umbral con sensibilidad OOF >= 0.80',
        'oof_recall': float(recall[index]), 'oof_precision': float(ppv[index])},
        test_metrics=comparison['all']['5.1.0'], recall_comparison=comparison,
        test_by_native_language={str(g): classification_report_at_threshold(
            truth[test.Nativelang == g], scores[test.Nativelang == g], cut) for g in (0, 1)})
    card['risk_bands']['low_upper'] = min(card['risk_bands']['low_upper'], cut)
    output.mkdir(exist_ok=True)
    copyfile(source / 'pipeline.joblib', output / 'pipeline.joblib')
    (output / 'model_card.json').write_text(json.dumps(card, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps(comparison, indent=2))


if __name__ == '__main__':
    main()
