"""Severity, priority, duplicate and area-risk rules.

Everything here is a pure function of data already on the report, so scores are
always current and each one can explain itself. Nothing is stored.
"""
from dataclasses import dataclass, field
from datetime import datetime, timezone
from math import asin, cos, radians, sin, sqrt

# How dangerous each problem is by itself, 0-100.
BASE_SEVERITY = {
    "tangled_wires": 70,
    "pothole": 50,
    "broken_divider": 48,
    "broken_streetlight": 40,
    "garbage": 32,
}
DEFAULT_SEVERITY = 30
ISSUE_LABELS = {
    "tangled_wires": "Tangled wires",
    "pothole": "Pothole",
    "broken_divider": "Broken divider",
    "broken_streetlight": "Broken streetlight",
    "garbage": "Garbage",
}
ISSUE_TYPES = set(BASE_SEVERITY)

# Words in the description that point to extra danger.
DANGER_WORDS = {
    "someone being hurt": (18, ("accident", "injur", "hurt", "fell", "died", "death")),
    "electrical danger": (18, ("spark", "shock", "live wire", "electrocut", "fire")),
    "a school or hospital nearby": (12, ("school", "hospital", "college", "clinic")),
    "a serious road hazard": (10, ("block", "traffic", "deep", "flood", "waterlog")),
}

DUPLICATE_RADIUS_M = 50
NEIGHBOUR_RADIUS_M = 500
CELL_DEGREES = 0.01  # about 1.1 km


@dataclass
class Assessment:
    severity_score: int
    severity: str
    severity_reasons: list[str]
    priority_score: int
    priority_reasons: list[dict] = field(default_factory=list)


def as_utc(value: datetime) -> datetime:
    """SQLite returns naive datetimes; they are always UTC."""
    return value if value.tzinfo else value.replace(tzinfo=timezone.utc)


def distance_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    p1, p2 = radians(lat1), radians(lat2)
    a = sin((p2 - p1) / 2) ** 2 + cos(p1) * cos(p2) * sin(radians(lon2 - lon1) / 2) ** 2
    return 2 * 6_371_000 * asin(min(1.0, sqrt(a)))


def band(score: int) -> str:
    if score >= 75:
        return "critical"
    if score >= 55:
        return "high"
    if score >= 40:
        return "medium"
    return "low"


def assess_severity(detections, description: str | None) -> tuple[int, list[str]]:
    """How dangerous the problem itself is."""
    types = {d.issue_type for d in detections}
    if types:
        worst = max(types, key=lambda t: BASE_SEVERITY.get(t, DEFAULT_SEVERITY))
        score = BASE_SEVERITY.get(worst, DEFAULT_SEVERITY)
        reasons = [ISSUE_LABELS.get(worst, worst.replace("_", " ").capitalize())]
    else:
        score, reasons = DEFAULT_SEVERITY, ["Problem type not identified"]

    if len(types) > 1:
        score += 8 * (len(types) - 1)
        reasons.append(f"{len(types)} problems in one place")

    largest = max((d.area_ratio or 0 for d in detections), default=0)
    if largest >= 0.35:
        score += 15
        reasons.append("Fills much of the photo")
    elif largest >= 0.12:
        score += 7
        reasons.append("Clearly visible in the photo")

    text = (description or "").lower()
    for reason, (points, words) in DANGER_WORDS.items():
        if any(w in text for w in words):
            score += points
            reasons.append(f"Description mentions {reason}")
    return min(100, score), reasons


def assess(report, open_reports, now: datetime | None = None) -> Assessment:
    """Severity plus how urgently the report should be handled.

    Priority = severity (up to 60) + people affected (20) + waiting time (12)
    + other open problems nearby (8).
    """
    now = now or datetime.now(timezone.utc)
    severity, severity_reasons = assess_severity(report.detections, report.description)
    supporters = len(report.supports)
    # A resolved report stops ageing on the day it was fixed.
    end = as_utc(report.resolved_at) if report.resolved_at else now
    days = max(0, (end - as_utc(report.created_at)).days)
    nearby = sum(
        1 for o in open_reports
        if o.id != report.id
        and distance_m(report.latitude, report.longitude, o.latitude, o.longitude) <= NEIGHBOUR_RADIUS_M
    )
    parts = [
        {"label": f"Severity {severity} of 100", "points": round(severity * 0.6), "max": 60},
        {"label": f"{supporters} other {'person' if supporters == 1 else 'people'} confirmed it",
         "points": min(20, supporters * 5), "max": 20},
        {"label": f"{'Waited' if report.resolved_at else 'Waiting'} {days} {'day' if days == 1 else 'days'}",
         "points": min(12, days), "max": 12},
        {"label": f"{nearby} other open {'report' if nearby == 1 else 'reports'} within 500 m",
         "points": min(8, nearby * 2), "max": 8},
    ]
    return Assessment(
        severity_score=severity,
        severity=band(severity),
        severity_reasons=severity_reasons,
        priority_score=sum(p["points"] for p in parts),
        priority_reasons=parts,
    )


def find_duplicates(lat, lon, issue_types: set[str], open_reports) -> list[tuple[object, int]]:
    """Open reports close by that could be the same problem, nearest first.

    When either report has no known type, distance alone is enough to ask.
    """
    matches = []
    for r in open_reports:
        metres = distance_m(lat, lon, r.latitude, r.longitude)
        if metres > DUPLICATE_RADIUS_M:
            continue
        theirs = {d.issue_type for d in r.detections}
        if issue_types and theirs and not issue_types & theirs:
            continue
        matches.append((r, round(metres)))
    return sorted(matches, key=lambda m: m[1])


def risk_cells(reports, now: datetime | None = None) -> list[dict]:
    """Group reports into ~1 km squares and score each 0-100.

    Open reports combine so that one serious problem or many small ones both
    raise the score without passing 100. Fixed reports count for a little,
    because problems tend to come back to the same place.
    """
    open_reports = [r for r in reports if r.resolved_at is None]
    cells: dict[tuple[int, int], list] = {}
    for r in reports:
        key = (int(r.latitude // CELL_DEGREES), int(r.longitude // CELL_DEGREES))
        cells.setdefault(key, []).append(r)

    result = []
    for (row, col), members in cells.items():
        safe, counts, open_count = 1.0, {}, 0
        for r in members:
            priority = assess(r, open_reports, now).priority_score
            if r.resolved_at is None:
                open_count += 1
                safe *= 1 - 0.7 * priority / 100
                for t in {d.issue_type for d in r.detections}:
                    counts[t] = counts.get(t, 0) + 1
            else:
                safe *= 1 - 0.08 * priority / 100
        score = round(100 * (1 - safe))
        areas = [r.area_zone for r in members if r.area_zone]
        result.append({
            "south": round(row * CELL_DEGREES, 4),
            "west": round(col * CELL_DEGREES, 4),
            "north": round((row + 1) * CELL_DEGREES, 4),
            "east": round((col + 1) * CELL_DEGREES, 4),
            "area_zone": max(set(areas), key=areas.count) if areas else "Unknown area",
            "risk_score": score,
            "risk": band(score),
            "open_count": open_count,
            "resolved_count": len(members) - open_count,
            "top_issue": max(counts, key=counts.get) if counts else None,
        })
    return sorted(result, key=lambda c: -c["risk_score"])
