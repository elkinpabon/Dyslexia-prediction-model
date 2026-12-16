import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from train_mobile_mlp import external_gate, load_cohort, main, require_disjoint  # noqa: E402
from ml_core import InferenceService  # noqa: E402


def cohort(path, prefix, size, invert=False):
    records = []
    for i in range(size):
        label = i % 2
        hits = int(bool(label) == invert)
        records.append({
            "participant_id": f"{prefix}-{i}", "protocol_version": "fixture",
            "reference_label": label,
            "screening": {
                "user": {"age": 9, "gender": "Female", "native_lang": True, "other_lang": False},
                "activities": [{"name": "screening_test", "rounds": [
                    {"clicks": 1, "hits": hits, "misses": 1 - hits} for _ in range(32)
                ]}],
            },
        })
    path.write_text("\n".join(json.dumps(record) for record in records), encoding="utf-8")
    return records


@pytest.mark.parametrize("invert", [False, True])
def test_training_export_and_backend_loading_with_synthetic_fixture(tmp_path, monkeypatch, invert):
    development, external, output = (tmp_path / name for name in ("dev.jsonl", "ext.jsonl", "v6.0.0"))
    source = cohort(development, "dev", 100)
    cohort(external, "ext", 100, invert=invert)
    monkeypatch.setattr(sys, "argv", ["train_mobile_mlp.py", "--development", str(development),
        "--external", str(external), "--protocol", "fixture", "--min-recall", "0.6", "--output", str(output)])
    assert main() == (2 if invert else 0)
    if invert:
        assert not output.exists()
    else:
        backend = InferenceService(str(output))
        assert backend.is_ready, backend.load_error
        payload = source[1]["screening"]
        assert backend.predict(payload["user"], payload["activities"][0]["rounds"])["prediction"] is True


def test_external_gate_rejects_perfect_precision_on_too_few_alerts():
    report = {"confusion_matrix": {"true_positives": 3, "false_positives": 0, "false_negatives": 0}}
    assert not external_gate(report, 0.6)["passed"]


def test_rejects_wrong_round_count_and_shared_participant(tmp_path):
    path = tmp_path / "dev.jsonl"
    records = cohort(path, "dev", 2)
    records[0]["screening"]["activities"][0]["rounds"].pop()
    path.write_text("\n".join(map(json.dumps, records)), encoding="utf-8")
    with pytest.raises(ValueError, match="32 rondas"):
        load_cohort(path, "fixture")
    with pytest.raises(ValueError, match="participantes compartidos"):
        require_disjoint({"p-1"}, {"p-1", "p-2"})
