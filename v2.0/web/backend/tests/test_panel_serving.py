import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app import create_app
from app.config import TestingConfig


def test_panel_and_spa_fallback(tmp_path, monkeypatch):
    (tmp_path / "index.html").write_text("<html>panel</html>", encoding="utf-8")
    (tmp_path / "main.js").write_text("app", encoding="utf-8")
    (tmp_path / "static" / "js").mkdir(parents=True)
    (tmp_path / "static" / "js" / "main.abc.js").write_text("bundle", encoding="utf-8")
    monkeypatch.setenv("PANEL_STATIC_DIR", str(tmp_path))
    client = create_app(TestingConfig).test_client()
    assert b"panel" in client.get("/").data
    assert b"panel" in client.get("/login").data
    assert client.get("/main.js").data == b"app"
    assert client.get("/static/js/main.abc.js").data == b"bundle"
    assert client.get("/static/js/missing.js").status_code == 404
    assert client.get("/missing.js").status_code == 404
    assert client.get("/api/not-a-route", headers={"X-Api-Key": TestingConfig.API_KEY}).status_code == 404
