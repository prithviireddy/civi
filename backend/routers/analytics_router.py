from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func
from collections import Counter
from datetime import datetime, timedelta, timezone

from database import get_db
from assessment import as_utc, assess
from auth import require_admin
from report_views import load_open
from analytics_exporter import export_analytics_log
import models, schemas

IST = timezone(timedelta(hours=5, minutes=30))

router = APIRouter(prefix="/analytics", tags=["analytics"])


def time_period(hour: int) -> str:
    if 5  <= hour < 12: return "Morning"
    if 12 <= hour < 17: return "Afternoon"
    if 17 <= hour < 21: return "Evening"
    return "Night"


@router.get("/", response_model=schemas.AnalyticsSummary)
async def get_analytics(
    db: AsyncSession = Depends(get_db),
    _:  models.User  = Depends(require_admin),
):
    # Totals
    total    = await db.scalar(select(func.count()).select_from(models.Report))
    pending  = await db.scalar(
        select(func.count()).select_from(models.Report)
        .where(models.Report.status == models.IssueStatus.pending)
    )
    resolved = await db.scalar(
        select(func.count()).select_from(models.Report)
        .where(models.Report.status == models.IssueStatus.resolved)
    )

    # Area distribution
    area_rows = await db.execute(
        select(models.Report.area_zone, func.count().label("n"))
        .group_by(models.Report.area_zone)
        .order_by(func.count().desc())
    )
    top_areas = {(row.area_zone or "Unknown area"): row.n for row in area_rows}

    # Issue type distribution
    issue_rows = await db.execute(
        select(models.Detection.issue_type, func.count().label("n"))
        .group_by(models.Detection.issue_type)
        .order_by(func.count().desc())
    )
    top_issues = {row.issue_type: row.n for row in issue_rows}

    # Time-of-day distribution
    report_times = await db.execute(select(models.Report.created_at, models.Report.resolved_at))
    time_counts: Counter = Counter()
    day_counts: Counter = Counter()
    hours_to_fix = []
    for created, fixed in report_times:
        local = as_utc(created).astimezone(IST)
        time_counts[time_period(local.hour)] += 1
        day_counts[local.date()] += 1
        if fixed:
            hours_to_fix.append((as_utc(fixed) - as_utc(created)).total_seconds() / 3600)
    today = datetime.now(IST).date()
    days = [today - timedelta(days=n) for n in range(13, -1, -1)]

    open_reports = await load_open(db)
    severities = Counter(assess(r, open_reports).severity for r in open_reports)

    await export_analytics_log(db)

    return schemas.AnalyticsSummary(
        total_reports=total or 0,
        pending_count=pending or 0,
        resolved_count=resolved or 0,
        top_areas=top_areas,
        top_issues_globally=top_issues,
        time_of_day_distribution=dict(time_counts),
        severity_distribution={s: severities[s] for s in ("critical", "high", "medium", "low")},
        in_progress_count=sum(1 for r in open_reports if r.started_at),
        average_resolution_hours=round(sum(hours_to_fix) / len(hours_to_fix), 1) if hours_to_fix else None,
        daily_reports=[{"date": d.isoformat(), "count": day_counts[d]} for d in days],
    )
