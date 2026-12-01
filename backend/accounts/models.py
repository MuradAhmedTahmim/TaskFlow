from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    """Application user. Email is required and unique."""

    email = models.EmailField(unique=True)
    full_name = models.CharField(max_length=150, blank=True)
    bio = models.TextField(blank=True, max_length=500)
    job_title = models.CharField(max_length=100, blank=True)
    email_verified = models.BooleanField(default=False)

    REQUIRED_FIELDS = ["email"]

    class Meta:
        ordering = ["username"]

    @property
    def display_name(self) -> str:
        return self.full_name or self.username

    def __str__(self) -> str:
        return self.display_name


class EmailOTP(models.Model):
    """The current email-verification code for a user (one at a time).

    Only a keyed hash of the code is stored, never the code itself.
    """

    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name="email_otp")
    code_hash = models.CharField(max_length=64)
    created_at = models.DateTimeField()
    expires_at = models.DateTimeField()
    attempts = models.PositiveSmallIntegerField(default=0)

    def __str__(self) -> str:
        return f"OTP for {self.user}"
