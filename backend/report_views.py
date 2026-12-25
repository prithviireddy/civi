"""Loading reports and turning them into API responses, shared by all routers."""
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

import models, schemas
from assessment import assess


def with_details(query):
    return query.options(
        selectinload(models.Report.detections), selectinload(models.Report.supports)
    )


async def load_open(db: AsyncSession) -> list[models.Report]:
    query = select(models.Report).where(models.Report.status == models.IssueStatus.pending)
    return list((await db.scalars(with_details(query))).all())


async def load_one(db: AsyncSession, **filters) -> models.Report | None:
    query = select(models.Report).filter_by(**filters).execution_options(populate_existing=True)
    return await db.scalar(with_details(query))


def stage_of(report: models.Report) -> str:
    if report.status == models.IssueStatus.resolved:
        return "resolved"
    return "in_progress" if report.started_at else "reported"


def to_out(report: models.Report, open_reports, user: models.User) -> schemas.ReportOut:
    a = assess(report, open_reports)
    return schemas.ReportOut(
        id=report.id,
        issue_number=report.issue_number,
        latitude=report.latitude,
        longitude=report.longitude,
        area_zone=report.area_zone,
        image_url=report.image_url,
        description=report.description,
        status=report.status,
        resolved_at=report.resolved_at,
        created_at=report.created_at,
        detections=[schemas.DetectionOut.model_validate(d) for d in report.detections],
        started_at=report.started_at,
        resolution_note=report.resolution_note,
        stage=stage_of(report),
        supporters=len(report.supports),
        is_mine=report.user_id == user.id,
        severity=a.severity,
        severity_score=a.severity_score,
        severity_reasons=a.severity_reasons,
        priority_score=a.priority_score,
        priority_reasons=a.priority_reasons,
    )
