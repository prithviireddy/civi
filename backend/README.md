# civicsafe-backend
CivicSafe Backend API

## Setup
Create a `.env` file in the project root. At minimum, set:

```env
DATABASE_URL=postgresql+asyncpg://user:password@host/dbname?ssl=require
GOOGLE_SHEET_ID=your_google_sheet_id
```

Keep the service account JSON in the project root as:

```text
hexart-civicsafe-ed0da593f434.json
```

If you want uploaded report images stored in a specific Drive folder, set `GOOGLE_DRIVE_FOLDER_ID` in `.env`. Otherwise files will be saved in the service account drive root.

## Run With uv
The project is configured for Python 3.11 through `.python-version`.

```powershell
uv sync
uv run uvicorn main:app --host 127.0.0.1 --port 8000 --reload
```

## Run With pip
If you prefer pip, create a virtual environment and install `requirements.txt`.

```powershell
py -3.11 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python -m uvicorn main:app --host 127.0.0.1 --port 8000 --reload
```

## API Docs
After the server starts, open:

- `http://127.0.0.1:8000/docs`
- `http://127.0.0.1:8000/redoc`

## Staff accounts
Set `STAFF_SIGNUP_CODE` in `.env`. Anyone signing up as an admin or authority must enter it. While it is empty, staff sign-up is off.

## How scores work
All rules are in `assessment.py` and are calculated when a report is read, so nothing needs updating in the database.

- **Severity (0-100):** the type of problem, how much of the photo it fills, and danger words in the description.
- **Priority (0-100):** severity (60), other citizens who confirmed it (20), days waiting (12), and other open reports within 500 m (8).
- **Duplicates:** an open report of the same type within 50 m. The API answers `409` with the matches; the citizen confirms one with `POST /reports/{id}/support`, or resends with `force=true`.
- **Risk map:** open and past reports combined for each square of about 1 km.

## Tests
```bash
uv run pytest
```

## Database changes
New tables and missing columns are added when the server starts. New columns are always optional, so existing data is kept.
