"""Email verification with 6-digit one-time codes."""

import hashlib
import hmac
import secrets
from datetime import timedelta

from django.conf import settings
from django.core.mail import EmailMultiAlternatives
from django.utils import timezone
from django.utils.html import escape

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
    minutes = int(CODE_TTL.total_seconds() // 60)
    name = user.display_name
    subject = f"{code} is your TaskFlow verification code"
    text = (
        f"Hi {name},\n\n"
        f"Your TaskFlow verification code is: {code}\n\n"
        f"It expires in {minutes} minutes. If you did not create a TaskFlow account, you can ignore this email.\n\n"
        "- TaskFlow"
    )
    spaced = " ".join(code)
    html = f"""\
<div style="font-family:Segoe UI,Roboto,Arial,sans-serif;background:#f5f6fa;padding:32px 12px">
  <div style="max-width:460px;margin:0 auto;background:#ffffff;border-radius:14px;overflow:hidden;border:1px solid #e5e7eb">
    <div style="background:linear-gradient(135deg,#4338ca,#6366f1,#0ea5e9);padding:22px 28px;color:#fff;font-size:20px;font-weight:700">
      TaskFlow
    </div>
    <div style="padding:28px;color:#111827">
      <p style="margin:0 0 12px;font-size:16px">Hi {escape(name)},</p>
      <p style="margin:0 0 20px;color:#4b5563;font-size:15px">Use this code to verify your email address:</p>
      <div style="font-size:34px;font-weight:700;letter-spacing:6px;text-align:center;background:#eef2ff;color:#4338ca;
                  border-radius:10px;padding:16px 0;margin:0 0 20px">{spaced}</div>
      <p style="margin:0;color:#6b7280;font-size:13px">This code expires in {minutes} minutes.
        If you did not create a TaskFlow account, you can ignore this email.</p>
    </div>
  </div>
</div>"""
    msg = EmailMultiAlternatives(subject, text, settings.DEFAULT_FROM_EMAIL, [user.email])
    msg.attach_alternative(html, "text/html")
    msg.send()
