from app.main import Contact, SessionLocal, User, hash_password


def seed() -> None:
    db = SessionLocal()
    try:
        demo_email = "demo@anbushree.app"
        demo_user = db.query(User).filter(User.email == demo_email).first()
        if demo_user is None:
            demo_user = User(
                name="Demo User",
                email=demo_email,
                phone="9999999999",
                password_hash=hash_password("demo123"),
            )
            db.add(demo_user)
            db.commit()
            db.refresh(demo_user)
            print("Created demo user: demo@anbushree.app / demo123")

        existing_contacts = db.query(Contact).filter(Contact.user_id == demo_user.id).count()
        if existing_contacts == 0:
            db.add_all(
                [
                    Contact(
                        user_id=demo_user.id,
                        name="Primary Contact",
                        email="primary@example.com",
                        phone="8888888888",
                        is_primary=True,
                    ),
                    Contact(
                        user_id=demo_user.id,
                        name="Backup Contact",
                        email="backup@example.com",
                        phone="7777777777",
                        is_primary=False,
                    ),
                ]
            )
            db.commit()
            print("Added sample emergency contacts")
    finally:
        db.close()


if __name__ == "__main__":
    seed()
