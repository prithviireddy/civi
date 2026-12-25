from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from assessment import risk_cells
from auth import get_current_user
from database import get_db
from report_views import with_details
import models, schemas

router = APIRouter(prefix="/risk", tags=["risk"])


@router.get("/map", response_model=list[schemas.RiskCell])
async def risk_map(
    db: AsyncSession = Depends(get_db),
    _:  models.User  = Depends(get_current_user),
):
    """Risk per ~1 km square. Area totals only, so any signed-in user may see it."""
    reports = (await db.scalars(with_details(select(models.Report)))).all()
    return risk_cells(reports)
