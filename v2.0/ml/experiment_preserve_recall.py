"""Compare an OOF-selected decision rule to the high-sensitivity candidate."""

import json
from pathlib import Path

import joblib
import numpy as np
from sklearn.model_selection import StratifiedKFold, train_test_split
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from threadpoolctl import threadpool_limits

from experiment_target_weight import train, target_rows
from train_mlp import CONFIG, build_feature_frame, fit_calibrated, folds, load_dataset


def counts(y, alert, reference):
    positive = y == 1
    return {'tp': int(sum(alert & positive)), 'fp': int(sum(alert & ~positive)),
            'fn': int(sum(~alert & positive)),
            'lost_previous_cases': int(sum(reference & ~alert & positive)),
            'new_cases': int(sum(~reference & alert & positive))}


def age_band(age):
    # Dytective tablet uses different instruments at ages 9 and 12.
    return np.digitize(np.asarray(age), (9, 12))


def fit_veto(aux, groups, keep):
    # Reject only scores below *every* previously detected OOF positive
    # within that age band. No veto for groups with sparse evidence.
    return {int(g): float(aux[keep & (groups == g)].min()) for g in np.unique(groups)
            if (keep & (groups == g)).sum() >= 10}


def apply_veto(alert, aux, groups, rule):
    result = alert.copy()
    for g, cutoff in rule.items():
        result &= (groups != g) | (aux >= cutoff)
    return result


def conservative_rule(aux, groups, keep, rule):
    # Subtract the gap between the two lowest distinct positive scores as
    # a margin for sampling variation at the lower tail of each group.
    output = {}
    for group, cutoff in rule.items():
        support = np.unique(aux[keep & (groups == group)])
        if len(support) >= 2:
            output[group] = max(0.0, cutoff - (support[1] - support[0]))
    return output


def linear_review(X, test, y):
    # A different inductive bias from the two neural scores. Use only age
    # and performance signals, not language, platform or gender.
    cols = ['Age', 'accuracy_mean', 'accuracy_std', 'accuracy_p10', 'accuracy_p50',
            'global_accuracy', 'accuracy_trend', 'perfect_rounds', 'low_accuracy_rounds']
    model = make_pipeline(SimpleImputer(strategy='median'), StandardScaler(),
                          LogisticRegression(C=0.1, max_iter=500))
    oof = np.empty(len(y))
    for fit, val in folds().split(X, y):
        model.fit(X.iloc[fit][cols], y[fit])
        oof[val] = model.predict_proba(X.iloc[val][cols])[:, 1]
    model.fit(X[cols], y)
    return oof, model.predict_proba(test[cols])[:, 1]


def main():
    root = Path(__file__).resolve().parent
    previous = json.loads((root / 'target_weight_results.json').read_text())
    multiplier = previous['selected_multiplier']
    old_cut = previous['development_tablet'][str(multiplier)]['threshold']
    raw, labels = load_dataset()
    X, test, y, truth = train_test_split(build_feature_frame(raw), labels.to_numpy(),
        stratify=labels, test_size=CONFIG.test_size, random_state=CONFIG.random_seed)
    target = target_rows(X)
    first, second = np.empty(len(y)), np.empty(len(y))
    with threadpool_limits(limits=1):
        for fit, val in StratifiedKFold(5, shuffle=True, random_state=42).split(X, 2*target+y):
            model = train(X.iloc[fit], y[fit], multiplier)
            first[val] = model.predict_proba(X.iloc[val])[:, 1]
        for fit, val in folds().split(X, y):
            model, _ = fit_calibrated(X.iloc[fit], y[fit])
            second[val] = model.predict_proba(X.iloc[val])[:, 1]
        reference_model = train(X, y, multiplier)
    old = first[target] >= old_cut
    keep = old & (y[target] == 1)
    # Calibrate the most specific cutoff that retains *each* previously
    # detected positive in development. Include the incumbent unchanged.
    best = (counts(y[target], old, old)['fp'], 0.0, old_cut)
    for weight in np.linspace(0, 1, 11):
        score = first[target]*(1-weight) + second[target]*weight
        cut = float(score[keep].min())
        fp = counts(y[target], score >= cut, old)['fp']
        if fp < best[0]:
            best = (fp, float(weight), cut)
    _, weight, cut = best
    sub = target_rows(test)
    a = reference_model.predict_proba(test.loc[sub])[:, 1]
    model_dir = Path(CONFIG.artifacts_root) / 'v5.1.0'
    b = joblib.load(model_dir / 'pipeline.joblib').predict_proba(test.loc[sub])[:, 1]
    before = a >= old_cut
    after = (1-weight)*a + weight*b >= cut
    dev_group = age_band(X.loc[target, 'Age'])
    rule = fit_veto(second[target], dev_group, keep)
    dev_after = apply_veto((1-weight)*first[target]+weight*second[target]>=cut,
                           second[target], dev_group, rule)
    test_groups = age_band(test.loc[sub, 'Age'])
    conservative = conservative_rule(second[target], dev_group, keep, rule)
    cautious_after = apply_veto(after, b, test_groups, conservative)
    after = apply_veto(after, b, test_groups, rule)
    report = {'weight_v51': weight, 'cut': cut, 'development': {
        'before': counts(y[target], old, old),
        'after': counts(y[target], dev_after, old)}, 'veto_by_age_band': rule,
        'tablet_test': {'before': counts(truth[sub], before, before),
                        'after': counts(truth[sub], after, before)},
        'exploratory_margin': {'rule': conservative,
            'development': counts(y[target], apply_veto((1-weight)*first[target]+weight*second[target]>=cut,
                second[target], dev_group, conservative), old),
            'tablet_test': counts(truth[sub], cautious_after, before)}}
    text = json.dumps(report, indent=2)
    print(text)
    (root / 'preserve_recall_results.json').write_text(text+'\n', encoding='utf-8')

    linear, linear_test = linear_review(X, test.loc[sub], y)
    previous_dev = apply_veto((1-weight)*first[target]+weight*second[target]>=cut,
                              second[target], dev_group, conservative)
    keep_dev = previous_dev & (y[target] == 1)
    linear_rule = conservative_rule(linear[target], dev_group, keep_dev,
                                    fit_veto(linear[target], dev_group, keep_dev))
    final_dev = apply_veto(previous_dev, linear[target], dev_group, linear_rule)
    final_test = apply_veto(cautious_after, linear_test, test_groups, linear_rule)
    review = {'rule': linear_rule, 'development': counts(y[target], final_dev, previous_dev),
              'historical_tablet_before': counts(truth[sub], cautious_after, cautious_after),
              'historical_tablet_after': counts(truth[sub], final_test, cautious_after)}
    text = json.dumps(review, indent=2)
    print(text)
    (root / 'linear_review_results.json').write_text(text+'\n', encoding='utf-8')


if __name__ == '__main__':
    main()
