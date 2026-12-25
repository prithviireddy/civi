from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select

from database import get_db
from auth import require_authority
from report_views import load_one, load_open, to_out, with_details
import models, schemas

router = APIRouter(prefix="/authority", tags=["authority"])


async def _get_open(db: AsyncSession, issue_number: str) -> models.Report:
    report = await load_one(db, issue_number=issue_number.strip().upper())
    if report is None:
        raise HTTPException(status_code=404, detail=f"Issue {issue_number} not found")
    if report.status == models.IssueStatus.resolved:
        raise HTTPException(status_code=400, detail="Issue is already resolved")
    return report


@router.get("/reports", response_model=list[schemas.ReportOut])
async def work_queue(
    db:   AsyncSession = Depends(get_db),
    user: models.User  = Depends(require_authority),
):
    """Every report: open ones first by priority, then the most recently fixed."""
    reports = (await db.scalars(with_details(select(models.Report)))).all()
    still_open = [r for r in reports if r.status == models.IssueStatus.pending]
    out = [to_out(r, still_open, user) for r in reports]
    todo = sorted((r for r in out if r.stage != "resolved"), key=lambda r: -r.priority_score)
    done = sorted((r for r in out if r.stage == "resolved"), key=lambda r: r.resolved_at, reverse=True)
    return todo + done


@router.patch("/start", response_model=schemas.ReportOut)
async def start_work(
    body: schemas.StartRequest,
    db:   AsyncSession = Depends(get_db),
    user: models.User  = Depends(require_authority),
):
    """Tell the citizen that work has begun. Safe to repeat."""
    report = await _get_open(db, body.issue_number)
    if report.started_at is None:
        report.started_at = datetime.now(timezone.utc)
        await db.commit()
    return to_out(await load_one(db, id=report.id), await load_open(db), user)


@router.patch("/resolve", response_model=schemas.ReportOut)
async def resolve_issue(
    body: schemas.ResolveRequest,
    db:   AsyncSession = Depends(get_db),
    user: models.User  = Depends(require_authority),
):
    """
    Authority-only endpoint. Supply the issue_number (e.g. CIV-000042)
    to mark the report as resolved, with an optional note for the citizen.
    """
    report = await _get_open(db, body.issue_number)
    report.status          = models.IssueStatus.resolved
    report.resolved_at     = datetime.now(timezone.utc)
    report.resolution_note = (body.note or "").strip() or None
    await db.commit()
    return to_out(await load_one(db, id=report.id), await load_open(db), user)
