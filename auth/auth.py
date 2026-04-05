"""
Authentication Module - JWT Implementation
Auth method: JWT tokens with 24h expiry
"""

import jwt
import re
from datetime import datetime, timedelta
from typing import Dict, Optional, Tuple

from .validation import validate_email, validate_password

SECRET_KEY = "dev-secret-key-change-in-production"
ALGORITHM = "HS256"
TOKEN_EXPIRY_HOURS = 24


def generate_token(user_id: str, email: str) -> str:
    """Generate JWT token with 24h expiry."""
    expiry = datetime.utcnow() + timedelta(hours=TOKEN_EXPIRY_HOURS)

    payload = {
        "user_id": user_id,
        "email": email,
        "exp": expiry,
        "iat": datetime.utcnow()
    }

    token = jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)
    return token


def verify_token(token: str) -> Optional[Dict]:
    """Verify JWT token and return payload if valid."""
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return payload
    except jwt.ExpiredSignatureError:
        return None
    except jwt.InvalidTokenError:
        return None


def authenticate_user(email: str, password: str) -> Optional[str]:
    """Authenticate user and return JWT token."""
    # Validate inputs
    email_valid, email_error = validate_email(email)
    if not email_valid:
        raise ValueError(f"Email validation failed: {email_error}")

    password_valid, password_error = validate_password(password)
    if not password_valid:
        raise ValueError(f"Password validation failed: {password_error}")

    # TODO: Add password validation against database
    user_id = "12345"  # Mock user lookup
    return generate_token(user_id, email)
