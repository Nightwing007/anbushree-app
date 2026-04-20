# AnbuShree Feature Documentation (Frontend + Backend)

## 1. Purpose and Scope
This document catalogs the complete implemented feature set of the AnbuShree mobile safety application across:
- Frontend (Expo React Native app)
- Native Android integration (Kotlin)
- Backend API (FastAPI + MongoDB)
- Supporting configuration, deployment, and test assets

Scope is based on the current repository state in:
- frontend/
- backend/
- root-level test and validation scripts

## 2. High-Level Product Summary
AnbuShree is a personal safety app that allows a signed-in user to:
- Configure trusted contacts and guardians
- Start a timed journey with map-assisted location selection
- Receive safety checks at journey expiry
- Trigger SOS manually from UI or via Android volume-button long press
- Send location-based emergency alerts to trusted contacts/guardians
- View historical SOS alerts and journey history

## 3. Frontend Feature Inventory

### 3.1 App Shell, Routing, and Navigation
Source files:
- frontend/app/_layout.tsx
- frontend/app/index.tsx
- frontend/app/(tabs)/_layout.tsx
- frontend/app/+html.tsx

Implemented features:
- Expo Router root stack with hidden headers.
- Initial app gate at index route:
  - Redirects authenticated users to /(tabs)/home.
  - Redirects unauthenticated users to /auth/login.
- Tabbed primary navigation with 4 tabs:
  - Home
  - Contacts
  - History
  - Profile
- Web HTML wrapper (+html.tsx) includes viewport and overflow handling for Expo web rendering.

### 3.2 Authentication and Session Management
Source files:
- frontend/app/auth/login.tsx
- frontend/app/auth/signup.tsx
- frontend/contexts/AuthContext.tsx
- frontend/utils/api.ts

Implemented features:
- Signup flow:
  - Name, email, optional phone, password
  - Client-side password minimum length check (>= 6)
  - Calls /api/auth/signup
- Login flow:
  - Email + password
  - Calls /api/auth/login
- Persistent auth session:
  - Stores authToken and user in AsyncStorage
  - Rehydrates auth state on app startup
- Logout flow:
  - Clears authToken and user from AsyncStorage
  - Navigates to login
- Protected API calling pattern:
  - Axios interceptor injects Bearer token if available
- Friendly connectivity error messaging via backend helper text.

### 3.3 Backend URL Management (In-App Server Switching)
Source files:
- frontend/app/auth/login.tsx
- frontend/utils/backend.ts

Implemented features:
- Login screen includes a Server Settings modal.
- User can override backend URL at runtime (useful for LAN testing).
- URL normalization rules:
  - Adds http:// if scheme missing
  - Accepts only http/https
  - Strips trailing slash
- Save and Test button:
  - Persists override
  - Calls /api/ping to verify connectivity
- Reset to default backend URL.
- Automatic default URL inference from Expo host URI when explicit env URL is absent.

### 3.4 Home Tab: Live Location + Journey Timer + SOS Triggers
Source file:
- frontend/app/(tabs)/home.tsx

Implemented features:
- Location permission and service checks (foreground permission + GPS/service availability).
- Current location acquisition with fallback to last known location.
- Continuous live location tracking:
  - watchPositionAsync subscription
  - Balanced accuracy
  - timeInterval and distanceInterval-based updates
- Map integration (mobile native):
  - react-native-maps loaded dynamically on native platforms
  - OpenStreetMap tiles via UrlTile
  - Web fallback placeholder (map not rendered on web)
- Journey setup flow:
  - Start location and destination selection from map taps
  - Start Safe Journey with selected duration
  - Quick duration presets and custom duration input
- Active journey runtime features:
  - Visible countdown timer
  - Journey extension (+5, +10, +15)
  - Manual safe completion
- Safety-check flow:
  - Timer expiry shows Are you safe modal
  - Safe response ends journey
  - Unsafe response triggers SOS journey safety check API
- Coordinate validation hardening:
  - Numeric conversion and finite checks for map and backend values
- Resilience behavior:
  - Handles map module load failures with user-facing fallback message.

### 3.5 Contacts Tab: Emergency Contacts and Guardians
Source file:
- frontend/app/(tabs)/contacts.tsx

Implemented features:
- Dual-tab interface in one screen:
  - Guardians
  - Emergency contacts
- Guardians operations:
  - List guardians
  - Add guardian by email
  - Remove guardian
- Contacts CRUD:
  - Create contact
  - Edit contact
  - Delete contact
  - Mark/display primary contact
- Data loading strategy:
  - Fetches contacts and guardians in parallel
  - Refreshes data after mutations
- User confirmations for destructive actions.

### 3.6 History Tab: SOS Alert History
Source file:
- frontend/app/(tabs)/history.tsx

Implemented features:
- Fetch and display SOS alert history from backend.
- Timestamp formatting for readable date/time display.
- Displays:
  - Alert message
  - Coordinates
  - Recipient count
  - Status (Sent/Failed)
- Manual refresh button.
- OpenStreetMap URL generation for each alert location (currently logged to console in openMap handler).

### 3.7 Profile Tab
Source file:
- frontend/app/(tabs)/profile.tsx

Implemented features:
- Displays current user identity from auth context:
  - Name
  - Email
  - Optional phone
- Safety status card UI.
- Settings and support menu rows (presentational placeholders).
- Functional logout confirmation dialog and action.
- App version label.

### 3.8 Root-Level SOS Event Handling (JS Side)
Source file:
- frontend/app/_layout.tsx

Implemented features:
- Listens to native VolumeSOS event on Android.
- Applies app-level debounce/cooldown to prevent duplicate sends.
- Runtime prerequisites before sending SOS:
  - User must be logged in (authToken exists)
  - Foreground location permission granted
  - Location services enabled
  - Current or last-known location available
- Sends SOS through backend API with custom message.
- User feedback alerts for success/failure and unmet prerequisites.

### 3.9 Frontend Networking Layer
Source files:
- frontend/utils/api.ts
- frontend/utils/backend.ts

Implemented features:
- Centralized typed API wrappers for:
  - Contacts
  - Guardians
  - Journeys
  - SOS/alerts
- Request interceptor:
  - Dynamic baseURL assignment
  - Token injection
- Response interceptor:
  - Converts no-response/network failures into friendly actionable error.

### 3.10 Frontend Configuration and Build Metadata
Source files:
- frontend/app.json
- frontend/app.config.js
- frontend/eas.json
- frontend/package.json

Implemented features:
- Expo app identity and platform config:
  - App name, scheme, icon, orientation
  - Android package: com.nightwing.anbushree
- Location plugin configuration and permission text.
- Dynamic app config support for optional Google Maps key injection via env (legacy compatibility path).
- EAS build profiles:
  - development
  - preview (APK/internal)
  - production (AAB)
- npm scripts:
  - start
  - android / ios / web
  - lint
  - reset-project

### 3.11 Frontend Support/Scaffolding Assets
Source files:
- frontend/scripts/reset-project.js
- frontend/components/index.ts
- frontend/README.md

Implemented features:
- Reset-project utility script (create-expo-app scaffold helper).
- components/index.ts placeholder export (keeps lint/include patterns valid).
- Expo template README retained.

## 4. Native Android Feature Inventory

### 4.1 Volume-Button Long-Press SOS (Native)
Source file:
- frontend/android/app/src/main/java/com/nightwing/anbushree/MainActivity.kt

Implemented features:
- Captures hardware volume key events via dispatchKeyEvent.
- Long-press trigger model:
  - Hold volume up or down for approximately 2 seconds.
- Native cooldown (~8 seconds) to reduce repeated accidental triggers.
- Emits VolumeSOS event to React Native bridge when trigger conditions are met.
- Cleans up handler callbacks on activity destroy.

### 4.2 Android App Host Configuration
Source files:
- frontend/android/app/src/main/AndroidManifest.xml
- frontend/android/app/src/main/java/com/nightwing/anbushree/MainApplication.kt

Implemented features:
- Required permissions declared:
  - INTERNET
  - ACCESS_FINE_LOCATION
  - ACCESS_COARSE_LOCATION
  - VIBRATE
  - plus additional storage/system permissions currently present
- Deep link scheme: anbushree
- Cleartext traffic enabled (supports local/LAN http backend during development/testing).
- Expo splash/update metadata declarations.
- Main application and package bootstrap for RN/Expo host.

## 5. Backend Feature Inventory

### 5.1 Backend Platform and Runtime
Source files:
- backend/server.py
- backend/requirements.txt
- backend/Procfile

Implemented features:
- FastAPI application with APIRouter under /api.
- MongoDB integration with Motor AsyncIOMotorClient.
- JWT authentication via python-jose.
- Password hashing via passlib bcrypt.
- Email delivery via aiosmtplib.
- Railway/Cloud-ready startup command in Procfile.

### 5.2 Environment and Startup Behavior
Source file:
- backend/server.py

Implemented features:
- Environment variable discovery with multiple fallback names for Mongo URI and DB name.
- Local-runtime fallback defaults when not in cloud runtime.
- URI format validation (must start mongodb:// or mongodb+srv://).
- Cloud runtime sanity warning when localhost DB URI is detected.
- Configurable CORS policy:
  - Wildcard mode
  - Comma-separated explicit origins mode

### 5.3 Authentication and Authorization
Source file:
- backend/server.py

Implemented features:
- Signup endpoint with duplicate email prevention.
- Login endpoint with password verification.
- Token issuance with expiry window (~30 days).
- Bearer token dependency for protected routes.
- Current-user endpoint (/auth/me).

### 5.4 Contacts Management API
Source file:
- backend/server.py

Implemented features:
- GET /api/contacts
- POST /api/contacts
- PUT /api/contacts/{contact_id}
- DELETE /api/contacts/{contact_id}
- Ownership checks ensure user can only mutate own contacts.

### 5.5 Guardians Management API
Source file:
- backend/server.py

Implemented features:
- GET /api/guardians
- POST /api/guardians
- DELETE /api/guardians/{guardian_id}
- Guardian add flow enforces:
  - Guardian must be an existing registered user
  - Duplicate guardian links are blocked

### 5.6 Journey Tracking API
Source file:
- backend/server.py

Implemented features:
- POST /api/journeys/start
- GET /api/journeys/active
- POST /api/journeys/end
- POST /api/journeys/extend
- POST /api/journeys/safety-check
- GET /api/journeys/history

Journey behavior implemented:
- Single active journey per user enforcement.
- Duration-based journey model with status transitions.
- Extend API validation:
  - extension_minutes constrained to 1..120
- Safety-check behavior:
  - is_safe=true -> mark completed
  - is_safe=false -> mark sos_triggered + dispatch SOS notifications

### 5.7 SOS Alert and Alert History API
Source file:
- backend/server.py

Implemented features:
- POST /api/sos/alert
- GET /api/alerts/history

SOS alert behavior:
- Requires authenticated user.
- Requires at least one emergency contact.
- Sends alert emails with:
  - Emergency message
  - Coordinates
  - OpenStreetMap location link
  - Timestamp
- Persists alert record including recipient list and status.

### 5.8 Email Delivery System
Source file:
- backend/server.py

Implemented features:
- HTML and plain-text emergency templates.
- Gmail SMTP configuration defaults (smtp.gmail.com:587).
- Uses EMAIL_USER and EMAIL_PASS env credentials when provided.
- If credentials are missing, logs warning and returns success path for demo/test continuity.

### 5.9 Health and Diagnostics Endpoints
Source file:
- backend/server.py

Implemented features:
- GET /api/health
  - Returns service status, timestamp, DB ping status, email-configured indicator
- GET /api/ping
  - Lightweight connectivity check used by frontend Server Settings modal

## 6. Backend API Endpoint Catalog

| Area | Method | Route | Auth Required | Purpose |
|---|---|---|---|---|
| Auth | POST | /api/auth/signup | No | Create account + issue token |
| Auth | POST | /api/auth/login | No | Login + issue token |
| Auth | GET | /api/auth/me | Yes | Get current user profile |
| Contacts | GET | /api/contacts | Yes | List contacts |
| Contacts | POST | /api/contacts | Yes | Create contact |
| Contacts | PUT | /api/contacts/{contact_id} | Yes | Update contact |
| Contacts | DELETE | /api/contacts/{contact_id} | Yes | Delete contact |
| Guardians | GET | /api/guardians | Yes | List guardians |
| Guardians | POST | /api/guardians | Yes | Add guardian by email |
| Guardians | DELETE | /api/guardians/{guardian_id} | Yes | Remove guardian |
| Journeys | POST | /api/journeys/start | Yes | Start journey |
| Journeys | GET | /api/journeys/active | Yes | Get active journey |
| Journeys | POST | /api/journeys/end | Yes | End active journey |
| Journeys | POST | /api/journeys/extend | Yes | Extend journey duration |
| Journeys | POST | /api/journeys/safety-check | Yes | Safety response and optional SOS |
| Journeys | GET | /api/journeys/history | Yes | List historical journeys |
| SOS | POST | /api/sos/alert | Yes | Send emergency alert now |
| Alerts | GET | /api/alerts/history | Yes | List historical alert events |
| Ops | GET | /api/health | No | Service and DB health |
| Ops | GET | /api/ping | No | Connectivity probe |

## 7. Data Model and Collection Mapping

Primary MongoDB collections used by server.py:
- users
- contacts
- guardians
- journeys
- alerts

Key persisted entities:
- User: identity + hashed password + profile metadata
- Contact: emergency notification target
- Guardian: trusted registered user link
- Journey: start/destination/duration/status timeline
- Alert: SOS dispatch event with recipient and status tracking

## 8. End-to-End Functional Flows

### 8.1 User Onboarding
1. User signs up on frontend.
2. Backend creates user and returns JWT.
3. Frontend stores token and profile in AsyncStorage.
4. User is redirected to Home tab.

### 8.2 Journey Safety Flow
1. User grants location permission.
2. User selects start/destination on map and starts journey with timer.
3. Timer runs in-app with live countdown.
4. User can extend or mark safe.
5. On expiry, safety modal asks confirmation.
6. Unsafe response triggers backend safety-check SOS path.

### 8.3 Manual SOS Flow
1. User presses in-app SOS or long-presses volume button.
2. App validates login + location availability.
3. Backend receives coordinates and message.
4. Backend sends emergency emails and stores alert record.
5. User can review sent alert in History tab.

### 8.4 Guardian and Contact Administration
1. User opens Contacts tab.
2. Adds/removes contacts and guardians.
3. These entities become recipients in SOS and journey-unsafe flows.

## 9. Configuration Reference

### 9.1 Frontend Environment / Runtime Inputs
- EXPO_PUBLIC_BACKEND_URL
- EXPO_PUBLIC_GOOGLE_MAPS_API_KEY (optional path in dynamic config)
- GOOGLE_MAPS_API_KEY (optional path in dynamic config)

### 9.2 Backend Environment Inputs
- MONGO_URL / MONGODB_URL / MONGODB_URI / DATABASE_URL
- DB_NAME / MONGO_DB_NAME / MONGODB_DB_NAME
- JWT_SECRET_KEY
- EMAIL_USER
- EMAIL_PASS
- CORS_ORIGINS
- HOST
- PORT
- RELOAD
- RAILWAY_ENVIRONMENT / RAILWAY_PROJECT_ID (runtime detection)

## 10. Build, Packaging, and Deployment Support

Implemented artifacts:
- Backend Procfile for cloud launch.
- EAS build profiles for preview and production.
- Android package identity configured in Expo app config.
- Release APK generation workflow available via Gradle in frontend/android.

## 11. Seed Data and Test Assets

### 11.1 Seed Utility
Source:
- backend/seed_data.py

Features:
- Creates demo user account if absent.
- Creates sample emergency contacts if absent.

### 11.2 Test and Validation Scripts
Sources:
- auth_test.py
- backend_test.py
- manual_journey_test.py
- test_result.md

Coverage represented in repository artifacts:
- Endpoint auth-protection checks
- Backend journey and guardian flow checks
- Manual journey end test flow
- Structured historical testing notes in test_result.md

## 12. Current Functional Notes and Gaps
- History screen map action currently generates/logs an OpenStreetMap link but does not open an external map app/browser directly.
- Profile settings/support rows are currently UI placeholders (logout is the primary functional action).
- Optional Google Maps API key injection remains in config, but Home currently uses OpenStreetMap tile rendering path.

## 13. Repository Module Map (Quick Reference)

Backend core:
- backend/server.py
- backend/seed_data.py
- backend/requirements.txt
- backend/Procfile

Frontend core:
- frontend/app/_layout.tsx
- frontend/app/index.tsx
- frontend/app/auth/login.tsx
- frontend/app/auth/signup.tsx
- frontend/app/(tabs)/home.tsx
- frontend/app/(tabs)/contacts.tsx
- frontend/app/(tabs)/history.tsx
- frontend/app/(tabs)/profile.tsx
- frontend/contexts/AuthContext.tsx
- frontend/utils/api.ts
- frontend/utils/backend.ts

Native Android integration:
- frontend/android/app/src/main/java/com/nightwing/anbushree/MainActivity.kt
- frontend/android/app/src/main/java/com/nightwing/anbushree/MainApplication.kt
- frontend/android/app/src/main/AndroidManifest.xml

Config and delivery:
- frontend/app.json
- frontend/app.config.js
- frontend/eas.json
- frontend/package.json

---
Generated from current codebase implementation to provide a complete backend + frontend feature catalog.
