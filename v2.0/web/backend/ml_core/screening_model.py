"""Clasificador combinado del cribado (versión 5.3.0).

Vive en ml_core porque el artefacto exportado lo necesita para cargarse, tanto
en el entrenamiento como en el servicio.

Promedia dos familias con las mismas entradas:
- redes neuronales, que discriminan mejor;
- árboles con restricción monótona: con el resto igual, acertar más nunca sube
  el riesgo. Evitan que un rendimiento bajo y parejo pase por riesgo mínimo.
"""

from __future__ import annotations

import numpy as np
from sklearn.base import BaseEstimator, ClassifierMixin
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.impute import SimpleImputer
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.utils.class_weight import compute_sample_weight

from ml_core.features import DEMOGRAPHIC_COLUMNS, FEATURE_COLUMNS, SKILL_COLUMNS

# Dependen de la posición de cada tarea, y el orden de la app no es el de Dytective.
ORDER_COLUMNS = {
    "accuracy_trend", "accuracy_first_half", "accuracy_second_half", "accuracy_improvement",
    "accuracy_tercile_1", "accuracy_tercile_2", "accuracy_tercile_3",
}
HIGHER_IS_BETTER = {
    "global_accuracy", "accuracy_mean", "accuracy_p10", "accuracy_p25", "accuracy_p50", "accuracy_p75",
    "accuracy_p90", "worst_round_accuracy", "best_round_accuracy", "perfect_rounds", *SKILL_COLUMNS,
}
HIGHER_IS_WORSE = {"global_missrate", "missrate_mean", "missrate_p90", "low_accuracy_rounds"}

NETWORK_COLUMNS = [c for c in FEATURE_COLUMNS if c not in ORDER_COLUMNS] + SKILL_COLUMNS
TREE_COLUMNS = DEMOGRAPHIC_COLUMNS + [
    c for c in FEATURE_COLUMNS if c in HIGHER_IS_BETTER | HIGHER_IS_WORSE] + SKILL_COLUMNS


class ScreeningClassifier(ClassifierMixin, BaseEstimator):
    """Promedio de redes y árboles monótonos, con clases balanceadas al ajustar."""

    def __init__(self, n_networks=12, n_trees=6, tree_share=0.5, random_state=42):
        self.n_networks = n_networks
        self.n_trees = n_trees
        self.tree_share = tree_share
        self.random_state = random_state

    def fit(self, X, y):
        self.classes_ = np.unique(y)
        weights = compute_sample_weight("balanced", y)
        self.networks_ = [
            make_pipeline(SimpleImputer(strategy="median"), StandardScaler(), MLPClassifier(
                hidden_layer_sizes=(64, 32), alpha=1.0, early_stopping=True, max_iter=300,
                n_iter_no_change=20, random_state=self.random_state + i,
            )).fit(X[NETWORK_COLUMNS], y, mlpclassifier__sample_weight=weights)
            for i in range(self.n_networks)
        ]
        constraints = [-1 if c in HIGHER_IS_BETTER else 1 if c in HIGHER_IS_WORSE else 0 for c in TREE_COLUMNS]
        self.trees_ = [
            HistGradientBoostingClassifier(
                learning_rate=0.04, max_iter=220, max_leaf_nodes=8, l2_regularization=10,
                min_samples_leaf=25, max_features=0.4, monotonic_cst=constraints,
                random_state=self.random_state + i,
            ).fit(X[TREE_COLUMNS], y, sample_weight=weights)
            for i in range(self.n_trees)
        ]
        return self

    def predict_proba(self, X):
        networks = np.mean([m.predict_proba(X[NETWORK_COLUMNS]) for m in self.networks_], axis=0)
        trees = np.mean([m.predict_proba(X[TREE_COLUMNS]) for m in self.trees_], axis=0)
        return (1 - self.tree_share) * networks + self.tree_share * trees

    def predict(self, X):
        return self.classes_[np.argmax(self.predict_proba(X), axis=1)]
