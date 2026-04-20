# AnbuShree Backend (Easy Setup)

This backend uses FastAPI and SQLite only, so there is no database server setup required.

## Quick Start (Windows PowerShell)

1. Open PowerShell in this folder.
2. Run:

   .\run.ps1

The script will:
- create a virtual environment
- install dependencies
- create .env from .env.example if missing
- run the API on port 8000

When it starts, it also prints LAN URLs like `http://192.168.x.x:8000`.
Use one of those URLs in the app on phones connected to the same Wi-Fi.

## Quick Start (Manual)

1. py -m venv .venv
2. .\.venv\Scripts\Activate.ps1
3. python -m pip install -r requirements.txt
4. Copy-Item .env.example .env
5. python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload

## Seed Demo Data

python seed_data.py

Demo account credentials:
- email: demo@anbushree.app
- password: demo123

## Notes

- EMAIL_USER and EMAIL_PASS are optional.
- If email credentials are not provided, the API simulates successful alert delivery for testing continuity.
- API root: /api
- Mobile test URL: /api/ping (should return status ok)
