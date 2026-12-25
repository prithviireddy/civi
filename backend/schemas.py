from datetime import datetime
from typing import Annotated, List, Optional

from pydantic import AfterValidator, BaseModel, EmailStr, Field

from assessment import as_utc
from models import UserRole, IssueStatus

# Always sent with a UTC offset, so clients never guess the timezone.
UtcDatetime = Annotated[datetime, AfterValidator(as_utc)]


# ── Auth ──────────────────────────────────────────────────────────────────────

class UserRegister(BaseModel):
    email:     EmailStr
    password:  str
    full_name: Optional[str] = None
    role:      UserRole = UserRole.citizen
    staff_code: Optional[str] = None   # required for admin and authority


class UserOut(BaseModel):
    id:         int
    email:      EmailStr
    full_name:  Optional[str]
    role:       UserRole
    created_at: UtcDatetime

    class Config:
        from_attributes = True


class Token(BaseModel):
    access_token: str
    token_type:   str = "bearer"


# ── Detections ────────────────────────────────────────────────────────────────

class DetectionOut(BaseModel):
    id:         int
    issue_type: str
    source:     Optional[str] = None
    confidence: Optional[float] = None

    class Config:
        from_attributes = True


# ── Reports ───────────────────────────────────────────────────────────────────

class ReportOut(BaseModel):
    id:           int
    issue_number: str          # e.g. CIV-000042
    latitude:     float
    longitude:    float
    area_zone:    Optional[str]
    image_url:    Optional[str]
    description:  Optional[str]
    status:       IssueStatus
    resolved_at:  Optional[UtcDatetime]
    created_at:   UtcDatetime
    detections:   List[DetectionOut]
    started_at:       Optional[UtcDatetime] = None
    resolution_note:  Optional[str] = None
    stage:            str              # reported, in_progress or resolved
    supporters:       int
    is_mine:          bool
    severity:         str              # low, medium, high or critical
    severity_score:   int
    severity_reasons: List[str]
    priority_score:   int
    priority_reasons: List[dict]       # label, points, max


class DuplicateMatch(BaseModel):
    distance_m: int
    same_photo: bool
    report:     ReportOut

    class Config:
        from_attributes = True


# ── Authority: resolve an issue ───────────────────────────────────────────────

class ResolveRequest(BaseModel):
    issue_number: str          # authority supplies the visible issue number
    note: Optional[str] = Field(default=None, max_length=500)


class StartRequest(BaseModel):
    issue_number: str


# ── Risk map ──────────────────────────────────────────────────────────────────

class RiskCell(BaseModel):
    south: float
    west:  float
    north: float
    east:  float
    area_zone:      str
    risk_score:     int
    risk:           str
    open_count:     int
    resolved_count: int
    top_issue:      Optional[str]


# ── Analytics (admin only) ────────────────────────────────────────────────────

class AnalyticsSummary(BaseModel):
    total_reports:            int
    pending_count:            int
    resolved_count:           int
    top_areas:                dict
    top_issues_globally:      dict
    time_of_day_distribution: dict
    severity_distribution:    dict     # open reports only
    in_progress_count:        int
    average_resolution_hours: Optional[float]
    daily_reports:            List[dict]   # last 14 days: date, count
