from datetime import datetime, timedelta, timezone
from types import SimpleNamespace as NS

from assessment import assess, assess_severity, distance_m, find_duplicates, risk_cells

NOW = datetime(2026, 1, 20, tzinfo=timezone.utc)


def det(kind, area=None):
    return NS(issue_type=kind, area_ratio=area)


def report(id=1, kinds=("pothole",), lat=17.45, lon=78.38, days=0, supports=0, text=None, fixed=None):
    return NS(id=id, detections=[det(k) for k in kinds], latitude=lat, longitude=lon, description=text,
              supports=[None] * supports, created_at=NOW - timedelta(days=days), resolved_at=fixed, area_zone="A")


def test_dangerous_problems_score_higher():
    assert assess_severity([det("tangled_wires")], None)[0] > assess_severity([det("garbage")], None)[0]


def test_description_raises_severity_and_says_why():
    plain, _ = assess_severity([det("pothole")], "a hole")
    worse, reasons = assess_severity([det("pothole")], "Two accidents here, near a school")
    assert worse > plain
    assert any("hurt" in r for r in reasons)


def test_scores_never_pass_100():
    kinds = [det(k, 0.9) for k in ("tangled_wires", "pothole", "garbage", "broken_divider")]
    assert assess_severity(kinds, "accident sparks school traffic")[0] == 100
    r = report(kinds=("tangled_wires", "pothole", "garbage"), days=900, supports=99, text="accident spark school deep")
    assert assess(r, [report(id=i) for i in range(2, 40)], NOW).priority_score <= 100


def test_unknown_problem_still_gets_a_score():
    a = assess(report(kinds=()), [], NOW)
    assert a.severity == "low" and a.priority_score > 0


def test_priority_rises_with_support_and_waiting_and_adds_up():
    base = assess(report(), [], NOW)
    more = assess(report(days=5, supports=2), [], NOW)
    assert more.priority_score == base.priority_score + 5 + 10
    assert more.priority_score == sum(p["points"] for p in more.priority_reasons)


def test_naive_dates_from_sqlite_are_accepted():
    r = report(days=3)
    r.created_at = r.created_at.replace(tzinfo=None)
    assert assess(r, [], NOW).priority_reasons[2]["points"] == 3


def test_distance():
    assert abs(distance_m(17.45, 78.38, 17.46, 78.38) - 1112) < 5


def test_duplicates_need_same_place_and_type():
    near, far = report(1, lat=17.4501), report(2, lat=17.46)
    other = report(3, kinds=("garbage",))
    unknown = report(4, kinds=())
    found = [r.id for r, _ in find_duplicates(17.45, 78.38, {"pothole"}, [near, far, other, unknown])]
    assert found == [4, 1]


def test_risk_grows_with_open_reports_and_drops_when_fixed():
    one = risk_cells([report(1)], NOW)[0]
    two = risk_cells([report(1), report(2)], NOW)[0]
    fixed = risk_cells([report(1, fixed=NOW)], NOW)[0]
    assert two["risk_score"] > one["risk_score"] > fixed["risk_score"]
    assert (fixed["open_count"], fixed["resolved_count"], fixed["top_issue"]) == (0, 1, None)
    assert risk_cells([], NOW) == []
