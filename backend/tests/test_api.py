import io
import sqlite3

import pytest
from fastapi.testclient import TestClient
from PIL import Image

import database
from main import app
from routers import detection_router


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as c:
        yield c


@pytest.fixture(autouse=True)
def no_models(monkeypatch):
    monkeypatch.setattr(detection_router, "yolo_models", [])


def join(client, name, role="citizen", code=None):
    email = f"{name}@example.com"
    r = client.post("/auth/register", json={"email": email, "password": "pw123456", "role": role, "staff_code": code})
    if r.status_code != 201 and r.json()["detail"] != "Email already registered":
        return r
    token = client.post("/auth/login", data={"username": email, "password": "pw123456"}).json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def photo(color="red"):
    buf = io.BytesIO()
    Image.new("RGB", (40, 30), color).save(buf, "JPEG")
    return buf.getvalue()


def send(client, who, lat=17.40, lon=78.40, category="pothole", data=None, **extra):
    return client.post("/reports/", headers=who, files={"file": ("a.jpg", data or photo(), "image/jpeg")},
                       data={"lat": lat, "lon": lon, "category": category, **extra})


def test_staff_need_the_code(client):
    for code in (None, "", "wrong", "é"):
        assert join(client, "sneaky", "admin", code).status_code == 403
    assert "Authorization" in join(client, "boss", "admin", "test-code")


def test_staff_signup_is_off_without_a_configured_code(client, monkeypatch):
    from config import settings
    monkeypatch.setattr(settings, "STAFF_SIGNUP_CODE", "")
    assert join(client, "sneaky2", "authority", "").status_code == 403


def test_full_flow(client):
    asha, ravi = join(client, "asha"), join(client, "ravi")
    crew, boss = join(client, "crew", "authority", "test-code"), join(client, "boss", "admin", "test-code")

    first = send(client, asha, description="deep hole near a school")
    assert first.status_code == 201, first.text
    first = first.json()
    assert first["issue_number"] == f"CIV-{first['id']:06d}"
    assert first["created_at"].endswith(("Z", "+00:00"))
    assert first["stage"] == "reported" and first["is_mine"]
    assert client.get(f"/api/images/{first['id']}").content == photo()

    # Same place and type: ask, do not create.
    clash = send(client, ravi, lat=17.4001)
    assert clash.status_code == 409
    match = clash.json()["detail"]["matches"][0]
    assert match["report"]["id"] == first["id"] and match["same_photo"] and match["distance_m"] == 11
    assert client.get("/reports/my", headers=ravi).json() == []

    # Confirming twice counts once, and it shows in their list.
    for _ in range(2):
        ok = client.post(f"/reports/{first['id']}/support", headers=ravi)
        assert ok.status_code == 200 and ok.json()["supporters"] == 1
    assert ok.json()["priority_score"] == first["priority_score"] + 5
    assert [r["is_mine"] for r in client.get("/reports/my", headers=ravi).json()] == [False]
    assert client.post(f"/reports/{first['id']}/support", headers=asha).status_code == 400
    assert client.post("/reports/9999/support", headers=ravi).status_code == 404

    # Different after all, or a different problem.
    assert send(client, ravi, force="true").status_code == 201
    assert send(client, ravi, category="garbage").status_code == 201

    queue = client.get("/authority/reports", headers=crew).json()
    scores = [r["priority_score"] for r in queue]
    assert len(queue) == 3 and scores == sorted(scores, reverse=True)

    n = {"issue_number": first["issue_number"]}
    assert client.patch("/authority/start", headers=crew, json=n).json()["stage"] == "in_progress"
    done = client.patch("/authority/resolve", headers=crew, json={**n, "note": "Filled"}).json()
    assert done["stage"] == "resolved" and done["resolution_note"] == "Filled"
    assert client.patch("/authority/resolve", headers=crew, json=n).status_code == 400
    assert client.post(f"/reports/{first['id']}/support", headers=ravi).status_code == 400

    stats = client.get("/analytics/", headers=boss).json()
    assert (stats["total_reports"], stats["pending_count"], stats["resolved_count"]) == (3, 2, 1)
    assert sum(stats["severity_distribution"].values()) == 2
    assert len(stats["daily_reports"]) == 14 and stats["daily_reports"][-1]["count"] == 3
    assert client.get("/risk/map", headers=asha).json()[0]["open_count"] == 2


def test_roles_are_enforced(client):
    asha, crew = join(client, "asha"), join(client, "crew", "authority", "test-code")
    assert client.get("/authority/reports", headers=asha).status_code == 403
    assert client.patch("/authority/start", headers=asha, json={"issue_number": "x"}).status_code == 403
    assert client.get("/reports/all", headers=crew).status_code == 403
    assert client.post("/reports/1/support", headers=crew).status_code == 403
    for path in ("/risk/map", "/reports/my", "/authority/reports", "/analytics/"):
        assert client.get(path).status_code == 401


def test_bad_input_is_explained(client):
    asha = join(client, "asha")
    assert send(client, asha, data=b"not a photo").status_code == 422
    assert send(client, asha, lat="abc").status_code == 422
    assert send(client, asha, lat="nan").status_code == 422
    assert send(client, asha, lat=999).status_code == 422
    assert send(client, asha, category="ufo").status_code == 422


def test_old_database_is_upgraded(tmp_path):
    """A database made by the first release gains the new columns and keeps its rows."""
    from sqlalchemy import create_engine
    path = tmp_path / "old.db"
    old = sqlite3.connect(path)
    old.executescript("""
        CREATE TABLE reports (id INTEGER PRIMARY KEY, issue_number VARCHAR NOT NULL, user_id INTEGER NOT NULL,
          latitude FLOAT NOT NULL, longitude FLOAT NOT NULL, area_zone VARCHAR, image_url VARCHAR, description VARCHAR,
          status VARCHAR NOT NULL, resolved_at DATETIME, created_at DATETIME);
        CREATE TABLE detections (id INTEGER PRIMARY KEY, report_id INTEGER NOT NULL, issue_type VARCHAR NOT NULL);
        INSERT INTO reports VALUES (1,'CIV-000001',1,17.4,78.4,'A',NULL,NULL,'pending',NULL,'2026-01-01');
    """)
    old.commit()
    engine = create_engine(f"sqlite:///{path}")
    for _ in range(2):  # safe to run on every start
        with engine.begin() as conn:
            database.Base.metadata.create_all(conn)
            database.add_missing_columns(conn)
    row = old.execute("SELECT issue_number, started_at, image_hash FROM reports").fetchone()
    assert row == ("CIV-000001", None, None)
