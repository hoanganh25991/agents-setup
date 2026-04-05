"""
Input Validation Module
Contains all input validation functions for authentication
"""

import re
from typing import Tuple, Optional


def validate_email(email: str) -> Tuple[bool, Optional[str]]:
    """
    Validate email format.
    Returns tuple of (is_valid, error_message)
    """
    if not email:
        return False, "Email is required"

    if not isinstance(email, str):
        return False, "Email must be a string"

    if len(email) > 254:
        return False, "Email exceeds maximum length of 254 characters"

    # RFC 5322 compliant pattern (simplified)
    pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
    if not re.match(pattern, email):
        return False, "Invalid email format"

    return True, None


def validate_password(password: str) -> Tuple[bool, Optional[str]]:
    """
    Validate password meets security requirements.
    Returns tuple of (is_valid, error_message)
    """
    if not password:
        return False, "Password is required"

    if not isinstance(password, str):
        return False, "Password must be a string"

    if len(password) < 8:
        return False, "Password must be at least 8 characters"

    if len(password) > 128:
        return False, "Password exceeds maximum length of 128 characters"

    if not re.search(r'[A-Z]', password):
        return False, "Password must contain at least 1 uppercase letter"

    if not re.search(r'[a-z]', password):
        return False, "Password must contain at least 1 lowercase letter"

    if not re.search(r'\d', password):
        return False, "Password must contain at least 1 digit"

    if not re.search(r'[!@#$%^&*(),.?":{}|<>]', password):
        return False, "Password must contain at least 1 special character"

    return True, None


def validate_login_input(email: str, password: str) -> Tuple[bool, Optional[str]]:
    """
    Validate both email and password for login.
    Returns tuple of (is_valid, error_message)
    """
    is_valid, error = validate_email(email)
    if not is_valid:
        return False, error

    is_valid, error = validate_password(password)
    if not is_valid:
        return False, error

    return True, None


def sanitize_input(value: str) -> str:
    """Sanitize input string to prevent injection attacks."""
    if not isinstance(value, str):
        return ""
    # Remove null bytes and control characters
    sanitized = re.sub(r'[\x00-\x08\x0b-\x0c\x0e-\x1f\x7f]', '', value)
    # Strip whitespace
    return sanitized.strip()
