"""Replay public Dytective tablet data against a private Flask test instance."""

import json
from pathlib import Path
from unittest.mock import patch

import joblib
import numpy as np
import pandas as pd
from sklearn.model_selection import train_test_split

from config import CONFIG
from data import load_dataset
from app import create_app
from app.config import Config, TestingConfig
from ml_core.features import APP_SKILLS, build_feature_frame, build_skill_frame


def replay():
    raw, labels = load_dataset()
    _, test = train_test_split(np.arange(len(raw)), stratify=labels,
                               test_size=CONFIG.test_size, random_state=CONFIG.random_seed)
    test = raw.iloc[test].query('Platform == 1 and 7 <= Age <= 12')
    client = create_app(TestingConfig).test_client()
    headers = {'X-Api-Key': TestingConfig.API_KEY}
    version = client.get('/api/health').json['data']['model_version']
    model_dir = Path(Config.ML_ARTIFACTS_DIR)
    model = joblib.load(model_dir / 'pipeline.joblib')
    card = json.loads((model_dir / 'model_card.json').read_text(encoding='utf-8'))
    assert version == card['version']
    # Comprueba el transporte: el servicio lee las tareas en las posiciones de la app.
    features = build_feature_frame(test).set_index(test.index).join(build_skill_frame(test, APP_SKILLS))
    reference = model.predict_proba(features[card['feature_columns']])[:, 1]
    login = client.post('/api/admin/login', json={'username': TestingConfig.ADMIN_USERNAME,
                        'password': TestingConfig.ADMIN_PASSWORD}, headers=headers)
    headers['Authorization'] = 'Bearer ' + login.json['data']['token']
    counts = {'tp': 0, 'fp': 0, 'fn': 0, 'tn': 0}
    # Patch the test process only; do not change the rate limit of a running server.
    with patch.object(Config, 'RATE_LIMIT_MAX_REQUESTS', len(test) + 10):
        for (index, row), expected in zip(test.iterrows(), reference):
            rounds = []
            for i in range(1, 33):
                hits, misses = row[f'Hits{i}'], row[f'Misses{i}']
                if pd.isna(hits) and pd.isna(misses):
                    hits = misses = 0
                if pd.isna(hits) or pd.isna(misses):
                    raise ValueError('Par de conteos incompleto; no se debe inventar una respuesta')
                rounds.append({'hits': hits, 'misses': misses, 'clicks': hits + misses, 'score': hits})
            payload = {'user': {'age': int(row.Age), 'gender': 'Male' if row.Gender else 'Female',
                                'native_lang': bool(row.Nativelang), 'other_lang': bool(row.Otherlang)},
                       'activities': [{'name': 'screening_test', 'rounds': rounds}]}
            response = client.post('/api/predict', headers=headers, json=payload)
            assert response.status_code == 200, response.json
            data = response.json['data']
            assert data['model']['version'] == version and data['trace']['rounds_used'] == 32
            assert data['probability'] == round(float(expected), 4)
            positive = bool(data['prediction'])
            assert positive == (expected >= card['decision_threshold'])
            counts[('tp' if positive else 'fn') if labels.loc[index] else ('fp' if positive else 'tn')] += 1
    return {'model': version, 'matched_predictions': len(test), **counts}


if __name__ == '__main__':
    print(json.dumps(replay(), indent=2))
