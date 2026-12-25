import os
import sys
import tempfile
from pathlib import Path

os.environ["DATABASE_URL"] = f"sqlite+aiosqlite:///{tempfile.mkdtemp()}/test.db"
os.environ["STAFF_SIGNUP_CODE"] = "test-code"
os.environ["ANALYTICS_EXCEL_PATH"] = f"{tempfile.mkdtemp()}/analytics.xlsx"
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
