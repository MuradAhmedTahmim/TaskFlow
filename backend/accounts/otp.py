"""Email verification with 6-digit one-time codes."""

import hashlib
import hmac
import secrets
from datetime import timedelta

from django.conf import settings
from django.core.mail import EmailMultiAlternatives
from django.template.loader import render_to_string
from django.utils import timezone

from .models import EmailOTP

CODE_LENGTH = 6
CODE_TTL = timedelta(minutes=10)
RESEND_COOLDOWN = timedelta(seconds=60)
MAX_ATTEMPTS = 5


class OTPError(Exception):
    """Raised with a user-facing message (and a machine-readable code)."""

    def __init__(self, message, code):
        super().__init__(message)
        self.message = message
        self.code = code


def _hash(user_id, code):
    key = settings.SECRET_KEY.encode()
    return hmac.new(key, f"{user_id}:{code}".encode(), hashlib.sha256).hexdigest()


def seconds_until_resend(user):
    otp = EmailOTP.objects.filter(user=user).first()
    if not otp:
        return 0
    remaining = (otp.created_at + RESEND_COOLDOWN - timezone.now()).total_seconds()
    return max(0, int(remaining + 0.999))


def issue_code(user, *, force=False):
    """Create (or replace) the user's code and email it.

    Respects the resend cooldown unless [force] is set. Returns the number of
    seconds until another code may be requested.
    """
    wait = seconds_until_resend(user)
    if wait and not force:
        raise OTPError(f"Please wait {wait} seconds before requesting a new code.", "resend_too_soon")

    code = f"{secrets.randbelow(10 ** CODE_LENGTH):0{CODE_LENGTH}d}"
    now = timezone.now()
    EmailOTP.objects.update_or_create(
        user=user,
        defaults={"code_hash": _hash(user.pk, code), "created_at": now, "expires_at": now + CODE_TTL, "attempts": 0},
    )
    _send_email(user, code)
    return int(RESEND_COOLDOWN.total_seconds())


def verify_code(user, code):
    """Mark the user's email verified if [code] is right. Raises OTPError otherwise."""
    otp = EmailOTP.objects.filter(user=user).first()
    if otp is None:
        raise OTPError("No active code. Please request a new one.", "no_code")
    if timezone.now() > otp.expires_at:
        otp.delete()
        raise OTPError("This code has expired. Please request a new one.", "expired")
    if otp.attempts >= MAX_ATTEMPTS:
        raise OTPError("Too many incorrect attempts. Please request a new code.", "too_many_attempts")

    if not hmac.compare_digest(otp.code_hash, _hash(user.pk, (code or "").strip())):
        otp.attempts += 1
        otp.save(update_fields=["attempts"])
        left = MAX_ATTEMPTS - otp.attempts
        if left <= 0:
            raise OTPError("Too many incorrect attempts. Please request a new code.", "too_many_attempts")
        raise OTPError(f"Incorrect code. {left} attempt{'s' if left != 1 else ''} left.", "invalid")

    otp.delete()
    user.email_verified = True
    user.save(update_fields=["email_verified"])


def _send_email(user, code):
    subject, text, html = render_verification_email(user.display_name, code)
    msg = EmailMultiAlternatives(subject, text, settings.DEFAULT_FROM_EMAIL, [user.email])
    msg.attach_alternative(html, "text/html")
    msg.send()


def render_verification_email(name, code):
    """Returns (subject, plain text, HTML) for a verification email."""
    minutes = int(CODE_TTL.total_seconds() // 60)
    subject = f"{code} is your TaskFlow verification code"
    text = (
        f"Hello, {name}!\n\n"
        "Welcome to TaskFlow. Use this code to verify your email address:\n\n"
        f"    {code}\n\n"
        f"It expires in {minutes} minutes. Keep it private: TaskFlow will never ask you for it.\n"
        "If you did not create a TaskFlow account, you can ignore this email.\n\n"
        "- TaskFlow"
    )
    html = render_to_string("emails/verify_email.html", {
        "name": name,
        "code": code,
        "digits": list(code),
        "minutes": minutes,
        "year": timezone.localdate().year,
    })
    return subject, text, html
