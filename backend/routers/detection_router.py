import asyncio
import hashlib
import io
import os
import uuid
import numpy as np
from fastapi import APIRouter, Depends, File, Form, UploadFile, HTTPException
from fastapi.concurrency import run_in_threadpool
from fastapi.encoders import jsonable_encoder
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import or_, select
from PIL import Image, ImageOps

from database import get_db
from google_storage import upload_image_to_drive
from assessment import ISSUE_TYPES, find_duplicates
from auth import get_current_user
from report_views import load_one, load_open, to_out, with_details
import models, schemas

router = APIRouter(prefix="/reports", tags=["reports"])

CONFIDENCE_THRESHOLDS = {
    "broken": 0.75,                # Divider model
    "Not Working": 0.65,            # Streetlight model
    "tangled_broken_wires": 0.85,  # Wires model
    "pothole": 0.80,               # Potholes model
    "garbage": 0.60,               # Garbage model
}
DEFAULT_THRESHOLD = 0.70


# ── YOLO model loading ────────────────────────────────────────────────────────

MODEL_BASENAMES = [
    "dividers_best.pt",
    "garbage_best.pt",
    "potholes_best.pt",
    "streetlight_best.pt",
    "wires_best.pt",
]


# Search locations (in order): project root, ./models, ./routers
def find_model_paths():
    candidates = []
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    possible_dirs = [root, os.path.join(root, "models"), os.path.join(root, "routers")]
    for d in possible_dirs:
        for name in MODEL_BASENAMES:
            p = os.path.join(d, name)
            if os.path.exists(p):
                candidates.append(p)
    return candidates

CLASS_MAPPING = {
    "broken":               "broken_divider",
    "Not Working":          "broken_streetlight",
    "tangled_broken_wires": "tangled_wires",
}

yolo_models = []
_ultralytics_available = True
try:
    # defer heavy import until module import time, but guard against ImportError
    from ultralytics import YOLO
except Exception:
    _ultralytics_available = False

if _ultralytics_available:
    model_paths = find_model_paths()
    for p in model_paths:
        try:
            yolo_models.append(YOLO(p))
        except Exception:
            # skip models that fail to load, keep service running
            continue


# Expose loaded-models info for easier debugging
@router.get("/models")
async def models_info():
    """Return a summary of which .pt files were discovered and class maps."""
    if not _ultralytics_available:
        return {"models_loaded": 0, "details": [], "error": "ultralytics not installed in runtime environment"}

    info = []
    for m in yolo_models:
        try:
            # Convert name map keys to strings (JSON-friendly) and device to str
            name_map = None
            try:
                nm = m.names
                # nm can be dict[int->str] or list-like; normalize to dict[str->str]
                if isinstance(nm, dict):
                    name_map = {str(k): v for k, v in nm.items()}
                else:
                    name_map = {str(i): v for i, v in enumerate(nm)}
            except Exception:
                name_map = None

            device = None
            try:
                dev = getattr(m, "device", None)
                if dev is not None:
                    device = str(dev)
            except Exception:
                device = None

            info.append({"name_map": name_map, "device": device})
        except Exception:
            info.append({"name_map": None})
    return {"models_loaded": len(yolo_models), "details": info}


# ── Helpers ───────────────────────────────────────────────────────────────────

def get_area_name(lat: float, lon: float) -> str:
    areas = {
        "West Hyderabad (HITEC/Gachibowli)":        (17.4000, 17.5500, 78.2000, 78.4000),
        "Kukatpally Area":                           (17.4700, 17.5500, 78.3500, 78.4300),
        "Central Hyderabad (Banjara/Jubilee)":       (17.3800, 17.4800, 78.4000, 78.5000),
        "North Hyderabad (Secunderabad/Kompally)":   (17.4800, 17.5800, 78.4300, 78.5500),
        "Medchal/Kandlakoya (CMRGI Zone)":           (17.5800, 17.6500, 78.4000, 78.5500),
        "South Hyderabad (Old City/Airport)":        (17.2000, 17.3800, 78.3500, 78.5500),
        "East Hyderabad (Uppal/LB Nagar)":           (17.3000, 17.5000, 78.5500, 78.7000),
        "Outer Ring Road Zone":                      (17.2000, 17.6500, 78.2000, 78.7000),
    }
    for area, (min_lat, max_lat, min_lon, max_lon) in areas.items():
        if min_lat <= lat <= max_lat and min_lon <= lon <= max_lon:
            return area
    return "Outside Hyderabad"


# YOLO models are not safe to share between threads, so photos take turns.
_model_lock = asyncio.Lock()


def read_photo(contents: bytes) -> np.ndarray:
    # Phone cameras store rotation separately; apply it so the models see it upright.
    rgb = np.array(ImageOps.exif_transpose(Image.open(io.BytesIO(contents))).convert("RGB"))
    # Ultralytics expects arrays in blue-green-red order.
    return np.ascontiguousarray(rgb[:, :, ::-1])


def detect_issues(img_np: np.ndarray) -> dict[str, dict]:
    """Run every model and keep the strongest result for each issue type."""
    height, width = img_np.shape[:2]
    found: dict[str, dict] = {}
    for model in yolo_models:
        for r in model(img_np, conf=0.4, verbose=False):
            for box in r.boxes:
                class_name = model.names[int(box.cls[0])]
                confidence = float(box.conf[0])
                if confidence < CONFIDENCE_THRESHOLDS.get(class_name, DEFAULT_THRESHOLD):
                    continue
                issue = CLASS_MAPPING.get(class_name, class_name)
                if issue not in ISSUE_TYPES:
                    continue  # e.g. the streetlight model's "Working" class
                x1, y1, x2, y2 = (float(v) for v in box.xyxy[0])
                area = (x2 - x1) * (y2 - y1) / (width * height)
                best = found.setdefault(issue, {"confidence": 0.0, "area_ratio": 0.0})
                best["confidence"] = max(best["confidence"], confidence)
                best["area_ratio"] = max(best["area_ratio"], min(1.0, area))
    return found


# ── Citizen: submit an issue ──────────────────────────────────────────────────

@router.post("/", response_model=schemas.ReportOut, status_code=201)
async def submit_report(
    file:        UploadFile = File(...),
    lat:         str        = Form(...),
    lon:         str        = Form(...),
    description: str        = Form(""),        # optional free-text
    category:    str        = Form(""),        # what the citizen says it is
    force:       bool       = Form(False),     # submit even if it looks like a duplicate
    db:          AsyncSession = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """
    Returns 409 with `detail.matches` when an open report nearby looks like the
    same problem. The citizen can support that report, or resend with force=true.
    """
    if current_user.role != models.UserRole.citizen:
        raise HTTPException(status_code=403, detail="Only citizens can submit reports")

    try:
        lat_f, lon_f = float(lat), float(lon)
    except ValueError:
        raise HTTPException(status_code=422, detail="lat/lon must be numeric")
    if not (-90 <= lat_f <= 90 and -180 <= lon_f <= 180):
        raise HTTPException(status_code=422, detail="That location is not valid")
    if category and category not in ISSUE_TYPES:
        raise HTTPException(status_code=422, detail="Unknown problem type")

    contents = await file.read()
    try:
        img_np = await run_in_threadpool(read_photo, contents)
    except Exception:
        raise HTTPException(status_code=422, detail="That file is not a photo we can read")

    async with _model_lock:
        found = await run_in_threadpool(detect_issues, img_np)

    detections = [models.Detection(issue_type=t, source="ai", **d) for t, d in found.items()]
    if category and category not in found:
        detections.insert(0, models.Detection(issue_type=category, source="citizen"))
    issue_types = {d.issue_type for d in detections}

    image_hash = hashlib.sha256(contents).hexdigest()
    if not force:
        open_reports = await load_open(db)
        nearby = find_duplicates(lat_f, lon_f, issue_types, open_reports)
        if nearby:
            matches = [
                schemas.DuplicateMatch(
                    distance_m=metres,
                    same_photo=r.image_hash == image_hash,
                    report=to_out(r, open_reports, current_user),
                )
                for r, metres in nearby[:3]
            ]
            raise HTTPException(status_code=409, detail=jsonable_encoder({
                "code": "possible_duplicate",
                "message": "This may already be reported",
                "matches": matches,
            }))

    # Determine MIME type
    file_ext = os.path.splitext(file.filename or ".jpg")[1].lower()
    if file_ext not in {".jpg", ".jpeg", ".png", ".gif", ".webp"}:
        file_ext = ".jpg"
    mime_type = file.content_type or ("image/png" if file_ext == ".png" else "image/jpeg")

    report = models.Report(
        issue_number=f"new-{uuid.uuid4().hex}",  # replaced below, once the ID is known
        user_id=current_user.id,
        latitude=lat_f,
        longitude=lon_f,
        area_zone=get_area_name(lat_f, lon_f),
        image_url=None,  # Will be set after image is stored
        description=description.strip() or None,
        status=models.IssueStatus.pending,
        image_hash=image_hash,
        detections=detections,
    )
    db.add(report)
    await db.flush()
    # Based on the row ID, so two reports sent together can never share a number.
    report.issue_number = f"CIV-{report.id:06d}"

    # Store the image in database and get the URL
    try:
        report.image_url = await upload_image_to_drive(
            contents,
            file.filename or f"report_{uuid.uuid4().hex}{file_ext}",
            mime_type=mime_type,
            report_id=report.id,
            db=db,
        )
    except Exception as exc:
        await db.rollback()
        raise HTTPException(status_code=500, detail=f"Failed to upload report image: {exc}")

    await db.commit()
    return to_out(await load_one(db, id=report.id), await load_open(db), current_user)


# ── Citizen: confirm someone else's report ────────────────────────────────────

@router.post("/{report_id}/support", response_model=schemas.ReportOut)
async def support_report(
    report_id:    int,
    db:           AsyncSession = Depends(get_db),
    current_user: models.User  = Depends(get_current_user),
):
    """Add this citizen to an open report. Safe to repeat."""
    if current_user.role != models.UserRole.citizen:
        raise HTTPException(status_code=403, detail="Only citizens can confirm reports")
    report = await load_one(db, id=report_id)
    if report is None:
        raise HTTPException(status_code=404, detail="Report not found")
    if report.status == models.IssueStatus.resolved:
        raise HTTPException(status_code=400, detail="This report is already resolved")
    if report.user_id == current_user.id:
        raise HTTPException(status_code=400, detail="This is your own report")

    if all(s.user_id != current_user.id for s in report.supports):
        db.add(models.Support(report_id=report_id, user_id=current_user.id))
        try:
            await db.commit()
        except IntegrityError:  # a double tap got there first
            await db.rollback()
            await db.refresh(current_user)
    return to_out(await load_one(db, id=report_id), await load_open(db), current_user)


# ── Citizen: view reports they made or confirmed ──────────────────────────────

@router.get("/my", response_model=list[schemas.ReportOut])
async def my_reports(
    db:           AsyncSession = Depends(get_db),
    current_user: models.User  = Depends(get_current_user),
):
    if current_user.role != models.UserRole.citizen:
        raise HTTPException(status_code=403, detail="Only citizens have personal report history")

    supported = select(models.Support.report_id).where(models.Support.user_id == current_user.id)
    query = (
        select(models.Report)
        .where(or_(models.Report.user_id == current_user.id, models.Report.id.in_(supported)))
        .order_by(models.Report.created_at.desc(), models.Report.id.desc())
    )
    reports = (await db.scalars(with_details(query))).all()
    open_reports = await load_open(db)
    return [to_out(r, open_reports, current_user) for r in reports]


# ── Admin: view ALL issues (with optional status filter) ──────────────────────

@router.get("/all", response_model=list[schemas.ReportOut])
async def all_reports(
    status:       str | None  = None,          # ?status=pending or ?status=resolved
    db:           AsyncSession = Depends(get_db),
    current_user: models.User  = Depends(get_current_user),
):
    if current_user.role != models.UserRole.admin:
        raise HTTPException(status_code=403, detail="Admin access required")

    query = select(models.Report).order_by(models.Report.created_at.desc(), models.Report.id.desc())
    if status:
        try:
            status_enum = models.IssueStatus(status)
        except ValueError:
            raise HTTPException(status_code=422, detail="status must be 'pending' or 'resolved'")
        query = query.where(models.Report.status == status_enum)

    reports = (await db.scalars(with_details(query))).all()
    open_reports = await load_open(db)
    return [to_out(r, open_reports, current_user) for r in reports]
