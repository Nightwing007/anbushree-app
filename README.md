# AnbuShree Flutter + FastAPI

This repository contains:
- mobile: Flutter app implementing AnbuShree safety flows
- backend: FastAPI API with SQLite-only storage for easy setup

## 1) Backend quick start

Windows PowerShell:

1. cd backend
2. .\run.ps1

Linux/macOS:

1. cd backend
2. chmod +x run.sh
3. ./run.sh

Optional seed data:

- cd backend
- .\.venv\Scripts\python.exe seed_data.py (Windows)
- source .venv/bin/activate && python seed_data.py (Linux/macOS)

## 2) Flutter app quick start

1. cd mobile
2. flutter pub get
3. flutter run

Default backend URLs used by app:
- Android emulator: http://10.0.2.2:8000
- iOS simulator/desktop: http://127.0.0.1:8000
- Web: http://<current-host>:8000

You can also change backend URL from Login screen -> Server Settings.

## 3) Implemented major feature groups

- Auth: signup, login, persistent session, logout
- Home: location tracking, map selection, journey timer, extensions, safety check modal
- SOS: manual SOS, native Android volume long-press SOS trigger
- Contacts: guardians add/remove, emergency contacts CRUD and primary marker
- History: SOS alert history + journey history with map links
- Profile: user info, status card, placeholders, logout

## 4) Theme

The Flutter app uses an orange-and-white visual language (mostly white surfaces with orange accents).
