import os
import sys
from pathlib import Path

# Import security.py/schemas.py as top-level modules
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

os.environ.setdefault("SECRET_KEY", "test-secret-not-for-prod-00000000")
os.environ.setdefault("ACCESS_TOKEN_EXPIRE_MINUTES", "60")
os.environ.setdefault("DATABASE_URL", "postgresql://unused:unused@localhost:5432/unused")
