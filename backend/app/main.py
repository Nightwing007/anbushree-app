from __future__ import annotations

import json
import logging
import math
import os
import smtplib
from datetime import datetime, timedelta, timezone
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from typing import Optional

from dotenv import load_dotenv
from fastapi import APIRouter, Depends, FastAPI, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import OAuth2PasswordBearer
from jose import JWTError, jwt
from passlib.context import CryptContext
from pydantic import BaseModel, ConfigDict, EmailStr, Field
from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    create_engine,
    desc,
    select,
)
from sqlalchemy.orm import Session, declarative_base, sessionmaker

load_dotenv()

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("anbushree-backend")

APP_NAME = "AnbuShree Backend"
APP_VERSION = "1.0.0"
JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY", "dev-secret-change-me")
JWT_ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_DAYS = int(os.getenv("ACCESS_TOKEN_EXPIRE_DAYS", "30"))

DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./anbushree.db")
connect_args = {"check_same_thread": False} if DATABASE_URL.startswith("sqlite") else {}
engine = create_engine(DATABASE_URL, connect_args=connect_args, future=True)
SessionLocal = sessionmaker(bind=engine, autocommit=False, autoflush=False)
Base = declarative_base()

EMAIL_HOST = os.getenv("EMAIL_HOST", "smtp.gmail.com")
EMAIL_PORT = int(os.getenv("EMAIL_PORT", "587"))

pwd_context = CryptContext(schemes=["pbkdf2_sha256"], deprecated="auto")
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/auth/login")


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(120), nullable=False)
    email = Column(String(255), nullable=False, unique=True, index=True)
    phone = Column(String(40), nullable=True)
    password_hash = Column(String(255), nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)


class Contact(Base):
    __tablename__ = "contacts"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(120), nullable=False)
    email = Column(String(255), nullable=False)
    phone = Column(String(40), nullable=True)
    is_primary = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)
    updated_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)


class Guardianship(Base):
    __tablename__ = "guardians"
    __table_args__ = (UniqueConstraint("user_id", "guardian_user_id", name="uq_guardian_link"),)

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    guardian_user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)


class Journey(Base):
    __tablename__ = "journeys"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    start_lat = Column(Float, nullable=False)
    start_lng = Column(Float, nullable=False)
    destination_lat = Column(Float, nullable=False)
    destination_lng = Column(Float, nullable=False)
    duration_minutes = Column(Integer, nullable=False)
    status = Column(String(40), default="active", nullable=False)
    sos_triggered = Column(Boolean, default=False, nullable=False)
    start_time = Column(DateTime(timezone=True), nullable=False)
    expected_end_time = Column(DateTime(timezone=True), nullable=False)
    end_time = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)
    updated_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)


class Alert(Base):
    __tablename__ = "alerts"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    message = Column(String(500), nullable=False)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    source = Column(String(80), default="manual", nullable=False)
    status = Column(String(30), default="sent", nullable=False)
    recipient_count = Column(Integer, default=0, nullable=False)
    recipient_emails_json = Column(Text, default="[]", nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: utc_now(), nullable=False)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    email: EmailStr
    phone: Optional[str] = None


class AuthRequestSignup(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    email: EmailStr
    phone: Optional[str] = Field(default=None, max_length=40)
    password: str = Field(min_length=6, max_length=128)


class AuthRequestLogin(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class AuthResponse(BaseModel):
    auth_token: str
    user: UserOut


class ContactCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    email: EmailStr
    phone: Optional[str] = Field(default=None, max_length=40)
    is_primary: bool = False


class ContactUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    email: Optional[EmailStr] = None
    phone: Optional[str] = Field(default=None, max_length=40)
    is_primary: Optional[bool] = None


class ContactOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    email: EmailStr
    phone: Optional[str]
    is_primary: bool


class AddGuardianRequest(BaseModel):
    email: EmailStr


class GuardianOut(BaseModel):
    guardian_id: int
    id: int
    name: str
    email: EmailStr
    phone: Optional[str]


class JourneyStartRequest(BaseModel):
    start_lat: float
    start_lng: float
    destination_lat: float
    destination_lng: float
    duration_minutes: int = Field(ge=1, le=1440)


class JourneyExtendRequest(BaseModel):
    extension_minutes: int = Field(ge=1, le=120)


class JourneySafetyCheckRequest(BaseModel):
    is_safe: bool
    message: Optional[str] = Field(default=None, max_length=500)
    latitude: Optional[float] = None
    longitude: Optional[float] = None


class JourneyOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    start_lat: float
    start_lng: float
    destination_lat: float
    destination_lng: float
    duration_minutes: int
    status: str
    sos_triggered: bool
    start_time: datetime
    expected_end_time: datetime
    end_time: Optional[datetime]


class ActiveJourneyResponse(BaseModel):
    journey: Optional[JourneyOut]


class SafetyCheckResponse(BaseModel):
    message: str
    journey: JourneyOut
    alert: Optional["AlertOut"] = None


class SosAlertRequest(BaseModel):
    message: str = Field(min_length=1, max_length=500)
    latitude: float
    longitude: float
    source: str = Field(default="manual", min_length=1, max_length=80)


class AlertOut(BaseModel):
    id: int
    message: str
    latitude: float
    longitude: float
    source: str
    status: str
    recipient_count: int
    recipient_emails: list[str]
    created_at: datetime


class ApiMessage(BaseModel):
    status: str
    message: str


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def hash_password(password: str) -> str:
    return pwd_context.hash(password)


def verify_password(plain_password: str, password_hash: str) -> bool:
    return pwd_context.verify(plain_password, password_hash)


def create_access_token(user_id: int) -> str:
    payload = {
        "sub": str(user_id),
        "exp": utc_now() + timedelta(days=ACCESS_TOKEN_EXPIRE_DAYS),
    }
    return jwt.encode(payload, JWT_SECRET_KEY, algorithm=JWT_ALGORITHM)


def get_db() -> Session:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def get_current_user(
    token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)
) -> User:
    auth_error = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, JWT_SECRET_KEY, algorithms=[JWT_ALGORITHM])
        user_id_raw = payload.get("sub")
        if user_id_raw is None:
            raise auth_error
        user_id = int(user_id_raw)
    except (JWTError, ValueError):
        raise auth_error

    user = db.get(User, user_id)
    if user is None:
        raise auth_error
    return user


def normalize_email(value: str) -> str:
    return value.strip().lower()


def validate_coordinates(latitude: float, longitude: float) -> None:
    if not math.isfinite(latitude) or not math.isfinite(longitude):
        raise HTTPException(status_code=422, detail="Coordinates must be finite numbers")


def parse_recipients(raw_json: str) -> list[str]:
    if not raw_json:
        return []
    try:
        values = json.loads(raw_json)
    except json.JSONDecodeError:
        return []
    if not isinstance(values, list):
        return []
    parsed: list[str] = []
    for value in values:
        if isinstance(value, str) and value.strip():
            parsed.append(value.strip())
    return parsed


def alert_to_out(alert: Alert) -> AlertOut:
    return AlertOut(
        id=alert.id,
        message=alert.message,
        latitude=alert.latitude,
        longitude=alert.longitude,
        source=alert.source,
        status=alert.status,
        recipient_count=alert.recipient_count,
        recipient_emails=parse_recipients(alert.recipient_emails_json),
        created_at=alert.created_at,
    )


def collect_recipient_emails(user_id: int, db: Session) -> list[str]:
    recipients: list[str] = []

    contact_emails = db.query(Contact.email).filter(Contact.user_id == user_id).all()
    recipients.extend([row[0] for row in contact_emails if row[0]])

    guardian_emails = (
        db.query(User.email)
        .join(Guardianship, Guardianship.guardian_user_id == User.id)
        .filter(Guardianship.user_id == user_id)
        .all()
    )
    recipients.extend([row[0] for row in guardian_emails if row[0]])

    deduped: list[str] = []
    seen: set[str] = set()
    for email in recipients:
        normalized = normalize_email(email)
        if normalized not in seen:
            deduped.append(normalized)
            seen.add(normalized)
    return deduped


def send_alert_emails(
    sender_name: str,
    message: str,
    latitude: float,
    longitude: float,
    recipients: list[str],
    timestamp: datetime,
) -> bool:
    if not recipients:
        return False

    email_user = os.getenv("EMAIL_USER", "").strip()
    email_pass = os.getenv("EMAIL_PASS", "").strip()
    if not email_user or not email_pass:
        logger.warning("EMAIL_USER/EMAIL_PASS missing, simulating successful email delivery")
        return True

    map_link = (
        f"https://www.openstreetmap.org/?mlat={latitude}&mlon={longitude}"
        f"#map=18/{latitude}/{longitude}"
    )
    subject = f"SOS Alert: {sender_name} may need help"
    text_body = (
        f"Emergency alert from {sender_name}.\n\n"
        f"Message: {message}\n"
        f"Coordinates: {latitude}, {longitude}\n"
        f"Map: {map_link}\n"
        f"Time: {timestamp.isoformat()}\n"
    )
    html_body = f"""
        <html>
          <body>
            <h2>Emergency Alert</h2>
            <p><strong>{sender_name}</strong> may need immediate help.</p>
            <p><strong>Message:</strong> {message}</p>
            <p><strong>Coordinates:</strong> {latitude}, {longitude}</p>
            <p><a href=\"{map_link}\">Open Location</a></p>
            <p><strong>Time:</strong> {timestamp.isoformat()}</p>
          </body>
        </html>
    """

    try:
        mime = MIMEMultipart("alternative")
        mime["Subject"] = subject
        mime["From"] = email_user
        mime["To"] = ", ".join(recipients)
        mime.attach(MIMEText(text_body, "plain"))
        mime.attach(MIMEText(html_body, "html"))

        with smtplib.SMTP(EMAIL_HOST, EMAIL_PORT, timeout=20) as smtp:
            smtp.starttls()
            smtp.login(email_user, email_pass)
            smtp.sendmail(email_user, recipients, mime.as_string())
        return True
    except Exception:
        logger.exception("Failed sending alert emails")
        return False


def create_alert(
    db: Session,
    current_user: User,
    message: str,
    latitude: float,
    longitude: float,
    source: str,
) -> Alert:
    validate_coordinates(latitude, longitude)

    contact_count = db.query(Contact).filter(Contact.user_id == current_user.id).count()
    if contact_count < 1:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="At least one emergency contact is required before sending SOS",
        )

    recipients = collect_recipient_emails(current_user.id, db)
    if not recipients:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No valid recipients found in emergency contacts/guardians",
        )

    now = utc_now()
    sent = send_alert_emails(
        sender_name=current_user.name,
        message=message,
        latitude=latitude,
        longitude=longitude,
        recipients=recipients,
        timestamp=now,
    )

    alert = Alert(
        user_id=current_user.id,
        message=message,
        latitude=latitude,
        longitude=longitude,
        source=source,
        status="sent" if sent else "failed",
        recipient_count=len(recipients),
        recipient_emails_json=json.dumps(recipients),
        created_at=now,
    )
    db.add(alert)
    db.commit()
    db.refresh(alert)
    return alert


def get_active_journey(db: Session, user_id: int) -> Optional[Journey]:
    return (
        db.query(Journey)
        .filter(Journey.user_id == user_id, Journey.status == "active")
        .order_by(desc(Journey.created_at))
        .first()
    )


cors_origins_raw = os.getenv("CORS_ORIGINS", "*").strip()
if cors_origins_raw in {"", "*"}:
    allowed_origins = ["*"]
else:
    allowed_origins = [origin.strip() for origin in cors_origins_raw.split(",") if origin.strip()]

app = FastAPI(title=APP_NAME, version=APP_VERSION)
app.add_middleware(
    CORSMiddleware,
    allow_origins=allowed_origins,
    allow_credentials=False if allowed_origins == ["*"] else True,
    allow_methods=["*"],
    allow_headers=["*"],
)

router = APIRouter(prefix="/api")


@app.on_event("startup")
def on_startup() -> None:
    Base.metadata.create_all(bind=engine)


@router.get("/ping")
def ping() -> dict[str, str]:
    return {"status": "ok", "message": "pong"}


@router.get("/health")
def health(db: Session = Depends(get_db)) -> dict[str, object]:
    db_ok = True
    try:
        db.execute(select(1))
    except Exception:
        db_ok = False

    return {
        "service": APP_NAME,
        "status": "ok" if db_ok else "degraded",
        "timestamp": utc_now().isoformat(),
        "database_ok": db_ok,
        "email_configured": bool(os.getenv("EMAIL_USER") and os.getenv("EMAIL_PASS")),
    }


@router.post("/auth/signup", response_model=AuthResponse)
def signup(payload: AuthRequestSignup, db: Session = Depends(get_db)) -> AuthResponse:
    existing = db.query(User).filter(User.email == normalize_email(payload.email)).first()
    if existing:
        raise HTTPException(status_code=400, detail="Email already registered")

    user = User(
        name=payload.name.strip(),
        email=normalize_email(payload.email),
        phone=payload.phone.strip() if payload.phone else None,
        password_hash=hash_password(payload.password),
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    return AuthResponse(auth_token=create_access_token(user.id), user=UserOut.model_validate(user))


@router.post("/auth/login", response_model=AuthResponse)
def login(payload: AuthRequestLogin, db: Session = Depends(get_db)) -> AuthResponse:
    user = db.query(User).filter(User.email == normalize_email(payload.email)).first()
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid email or password")

    return AuthResponse(auth_token=create_access_token(user.id), user=UserOut.model_validate(user))


@router.get("/auth/me", response_model=UserOut)
def me(current_user: User = Depends(get_current_user)) -> UserOut:
    return UserOut.model_validate(current_user)


@router.get("/contacts", response_model=list[ContactOut])
def list_contacts(
    current_user: User = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[ContactOut]:
    contacts = (
        db.query(Contact)
        .filter(Contact.user_id == current_user.id)
        .order_by(desc(Contact.is_primary), desc(Contact.created_at))
        .all()
    )
    return [ContactOut.model_validate(contact) for contact in contacts]


@router.post("/contacts", response_model=ContactOut)
def create_contact(
    payload: ContactCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ContactOut:
    if payload.is_primary:
        (
            db.query(Contact)
            .filter(Contact.user_id == current_user.id, Contact.is_primary == True)
            .update({Contact.is_primary: False})
        )

    contact = Contact(
        user_id=current_user.id,
        name=payload.name.strip(),
        email=normalize_email(payload.email),
        phone=payload.phone.strip() if payload.phone else None,
        is_primary=payload.is_primary,
        updated_at=utc_now(),
    )
    db.add(contact)
    db.commit()
    db.refresh(contact)
    return ContactOut.model_validate(contact)


@router.put("/contacts/{contact_id}", response_model=ContactOut)
def update_contact(
    contact_id: int,
    payload: ContactUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ContactOut:
    contact = db.get(Contact, contact_id)
    if contact is None or contact.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Contact not found")

    if payload.is_primary is True:
        (
            db.query(Contact)
            .filter(
                Contact.user_id == current_user.id,
                Contact.id != contact_id,
                Contact.is_primary == True,
            )
            .update({Contact.is_primary: False})
        )

    if payload.name is not None:
        contact.name = payload.name.strip()
    if payload.email is not None:
        contact.email = normalize_email(payload.email)
    if payload.phone is not None:
        contact.phone = payload.phone.strip() if payload.phone.strip() else None
    if payload.is_primary is not None:
        contact.is_primary = payload.is_primary

    contact.updated_at = utc_now()
    db.commit()
    db.refresh(contact)
    return ContactOut.model_validate(contact)


@router.delete("/contacts/{contact_id}", response_model=ApiMessage)
def delete_contact(
    contact_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ApiMessage:
    contact = db.get(Contact, contact_id)
    if contact is None or contact.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Contact not found")

    db.delete(contact)
    db.commit()
    return ApiMessage(status="success", message="Contact deleted")


@router.get("/guardians", response_model=list[GuardianOut])
def list_guardians(
    current_user: User = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[GuardianOut]:
    links = (
        db.query(Guardianship)
        .filter(Guardianship.user_id == current_user.id)
        .order_by(desc(Guardianship.created_at))
        .all()
    )

    response: list[GuardianOut] = []
    for link in links:
        guardian_user = db.get(User, link.guardian_user_id)
        if guardian_user:
            response.append(
                GuardianOut(
                    guardian_id=link.id,
                    id=guardian_user.id,
                    name=guardian_user.name,
                    email=guardian_user.email,
                    phone=guardian_user.phone,
                )
            )
    return response


@router.post("/guardians", response_model=GuardianOut)
def add_guardian(
    payload: AddGuardianRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> GuardianOut:
    guardian_user = db.query(User).filter(User.email == normalize_email(payload.email)).first()
    if guardian_user is None:
        raise HTTPException(status_code=404, detail="Guardian user not found")
    if guardian_user.id == current_user.id:
        raise HTTPException(status_code=400, detail="You cannot add yourself as guardian")

    duplicate = (
        db.query(Guardianship)
        .filter(
            Guardianship.user_id == current_user.id,
            Guardianship.guardian_user_id == guardian_user.id,
        )
        .first()
    )
    if duplicate:
        raise HTTPException(status_code=400, detail="Guardian already added")

    link = Guardianship(user_id=current_user.id, guardian_user_id=guardian_user.id)
    db.add(link)
    db.commit()
    db.refresh(link)

    return GuardianOut(
        guardian_id=link.id,
        id=guardian_user.id,
        name=guardian_user.name,
        email=guardian_user.email,
        phone=guardian_user.phone,
    )


@router.delete("/guardians/{guardian_id}", response_model=ApiMessage)
def remove_guardian(
    guardian_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ApiMessage:
    link = db.get(Guardianship, guardian_id)
    if link is None or link.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Guardian link not found")

    db.delete(link)
    db.commit()
    return ApiMessage(status="success", message="Guardian removed")


@router.post("/journeys/start", response_model=JourneyOut)
def start_journey(
    payload: JourneyStartRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> JourneyOut:
    validate_coordinates(payload.start_lat, payload.start_lng)
    validate_coordinates(payload.destination_lat, payload.destination_lng)

    existing = get_active_journey(db, current_user.id)
    if existing:
        raise HTTPException(status_code=400, detail="An active journey already exists")

    now = utc_now()
    journey = Journey(
        user_id=current_user.id,
        start_lat=payload.start_lat,
        start_lng=payload.start_lng,
        destination_lat=payload.destination_lat,
        destination_lng=payload.destination_lng,
        duration_minutes=payload.duration_minutes,
        status="active",
        sos_triggered=False,
        start_time=now,
        expected_end_time=now + timedelta(minutes=payload.duration_minutes),
        end_time=None,
        updated_at=now,
    )
    db.add(journey)
    db.commit()
    db.refresh(journey)
    return JourneyOut.model_validate(journey)


@router.get("/journeys/active", response_model=ActiveJourneyResponse)
def active_journey(
    current_user: User = Depends(get_current_user), db: Session = Depends(get_db)
) -> ActiveJourneyResponse:
    journey = get_active_journey(db, current_user.id)
    if journey is None:
        return ActiveJourneyResponse(journey=None)
    return ActiveJourneyResponse(journey=JourneyOut.model_validate(journey))


@router.post("/journeys/end", response_model=JourneyOut)
def end_journey(
    current_user: User = Depends(get_current_user), db: Session = Depends(get_db)
) -> JourneyOut:
    journey = get_active_journey(db, current_user.id)
    if journey is None:
        raise HTTPException(status_code=404, detail="No active journey found")

    now = utc_now()
    journey.status = "completed"
    journey.end_time = now
    journey.updated_at = now
    db.commit()
    db.refresh(journey)
    return JourneyOut.model_validate(journey)


@router.post("/journeys/extend", response_model=JourneyOut)
def extend_journey(
    payload: JourneyExtendRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> JourneyOut:
    journey = get_active_journey(db, current_user.id)
    if journey is None:
        raise HTTPException(status_code=404, detail="No active journey found")

    journey.duration_minutes += payload.extension_minutes
    journey.expected_end_time = journey.expected_end_time + timedelta(
        minutes=payload.extension_minutes
    )
    journey.updated_at = utc_now()
    db.commit()
    db.refresh(journey)
    return JourneyOut.model_validate(journey)


@router.post("/journeys/safety-check", response_model=SafetyCheckResponse)
def safety_check(
    payload: JourneySafetyCheckRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SafetyCheckResponse:
    journey = get_active_journey(db, current_user.id)
    if journey is None:
        raise HTTPException(status_code=404, detail="No active journey found")

    now = utc_now()
    alert_out: Optional[AlertOut] = None
    if payload.is_safe:
        journey.status = "completed"
        journey.end_time = now
        journey.updated_at = now
        db.commit()
        db.refresh(journey)
        return SafetyCheckResponse(
            message="Journey marked safe",
            journey=JourneyOut.model_validate(journey),
            alert=None,
        )

    journey.status = "sos_triggered"
    journey.sos_triggered = True
    journey.end_time = now
    journey.updated_at = now
    db.commit()
    db.refresh(journey)

    latitude = payload.latitude if payload.latitude is not None else journey.destination_lat
    longitude = payload.longitude if payload.longitude is not None else journey.destination_lng
    alert = create_alert(
        db=db,
        current_user=current_user,
        message=payload.message or "Unsafe response during journey safety check",
        latitude=latitude,
        longitude=longitude,
        source="journey_safety_check",
    )
    alert_out = alert_to_out(alert)

    return SafetyCheckResponse(
        message="Unsafe response received, SOS dispatched",
        journey=JourneyOut.model_validate(journey),
        alert=alert_out,
    )


@router.get("/journeys/history", response_model=list[JourneyOut])
def journey_history(
    current_user: User = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[JourneyOut]:
    journeys = (
        db.query(Journey)
        .filter(Journey.user_id == current_user.id)
        .order_by(desc(Journey.start_time))
        .all()
    )
    return [JourneyOut.model_validate(journey) for journey in journeys]


@router.post("/sos/alert", response_model=AlertOut)
def sos_alert(
    payload: SosAlertRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> AlertOut:
    alert = create_alert(
        db=db,
        current_user=current_user,
        message=payload.message,
        latitude=payload.latitude,
        longitude=payload.longitude,
        source=payload.source,
    )
    return alert_to_out(alert)


@router.get("/alerts/history", response_model=list[AlertOut])
def alert_history(
    current_user: User = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[AlertOut]:
    alerts = (
        db.query(Alert)
        .filter(Alert.user_id == current_user.id)
        .order_by(desc(Alert.created_at))
        .all()
    )
    return [alert_to_out(alert) for alert in alerts]


app.include_router(router)


if __name__ == "__main__":
    import uvicorn

    host = os.getenv("HOST", "0.0.0.0")
    port = int(os.getenv("PORT", "8000"))
    reload = os.getenv("RELOAD", "true").strip().lower() == "true"
    uvicorn.run("app.main:app", host=host, port=port, reload=reload)
