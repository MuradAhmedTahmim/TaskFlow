from django.contrib.auth import get_user_model
from django.db import transaction
from django.db.models import Q
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenObtainPairView

from .otp import OTPError, issue_code, seconds_until_resend, verify_code
from .serializers import (
    ChangePasswordSerializer,
    LoginSerializer,
    RegisterSerializer,
    UserProfileSerializer,
    UserSummarySerializer,
)

User = get_user_model()


def tokens_for(user):
    refresh = RefreshToken.for_user(user)
    return {"refresh": str(refresh), "access": str(refresh.access_token)}


class RegisterView(generics.CreateAPIView):
    serializer_class = RegisterSerializer
    permission_classes = [permissions.AllowAny]

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            # If the email cannot be sent, the account is not created.
            with transaction.atomic():
                user = serializer.save()
                resend_in = issue_code(user, force=True)
        except OTPError:
            raise
        except Exception:
            return Response(
                {"detail": "We could not send the verification email. Please try again later."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        return Response(
            {
                "detail": "Account created. Enter the 6-digit code we emailed you.",
                "email": user.email,
                "verification_required": True,
                "resend_in": resend_in,
            },
            status=status.HTTP_201_CREATED,
        )


def _unverified_user(email):
    email = (email or "").strip()
    return User.objects.filter(email__iexact=email, email_verified=False).first() if email else None


class VerifyEmailView(APIView):
    """POST {email, otp}: checks the code and, if right, signs the user in."""

    permission_classes = [permissions.AllowAny]

    def post(self, request):
        user = _unverified_user(request.data.get("email"))
        if user is None:
            return Response({"otp": ["This code is not valid."], "reason": "invalid"}, status=status.HTTP_400_BAD_REQUEST)
        try:
            verify_code(user, str(request.data.get("otp", "")))
        except OTPError as e:
            return Response({"otp": [e.message], "reason": e.code}, status=status.HTTP_400_BAD_REQUEST)
        return Response({**tokens_for(user), "user": UserProfileSerializer(user).data})


class ResendCodeView(APIView):
    """POST {email}: sends a new code, at most once a minute.

    Answers the same way for unknown or already-verified emails, so it cannot
    be used to find out which addresses have accounts.
    """

    permission_classes = [permissions.AllowAny]

    def post(self, request):
        user = _unverified_user(request.data.get("email"))
        if user is None:
            return Response({"detail": "If that account needs verifying, a new code is on its way.", "resend_in": 60})
        try:
            resend_in = issue_code(user)
        except OTPError as e:
            return Response(
                {"detail": e.message, "reason": e.code, "resend_in": seconds_until_resend(user)},
                status=status.HTTP_429_TOO_MANY_REQUESTS,
            )
        except Exception:
            return Response(
                {"detail": "We could not send the email. Please try again later."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        return Response({"detail": "A new code has been sent to your email.", "resend_in": resend_in})


class LoginView(TokenObtainPairView):
    serializer_class = LoginSerializer


class LogoutView(APIView):
    """Blacklists the given refresh token so it can no longer be used."""

    def post(self, request):
        token = request.data.get("refresh")
        if not token:
            return Response({"refresh": ["This field is required."]}, status=status.HTTP_400_BAD_REQUEST)
        try:
            RefreshToken(token).blacklist()
        except TokenError:
            return Response({"detail": "Invalid or expired token."}, status=status.HTTP_400_BAD_REQUEST)
        return Response(status=status.HTTP_205_RESET_CONTENT)


class MeView(generics.RetrieveUpdateDestroyAPIView):
    """View, update or delete the signed-in user's own account.

    DELETE needs the current password in the body ({"password": "..."}).
    Projects the user owns are deleted with their tasks; in other projects the
    user's tasks become unassigned (see the model on_delete rules).
    """

    serializer_class = UserProfileSerializer

    def get_object(self):
        return self.request.user

    def destroy(self, request, *args, **kwargs):
        password = request.data.get("password") or ""
        if not password:
            return Response({"password": ["Enter your password to confirm."]}, status=status.HTTP_400_BAD_REQUEST)
        if not request.user.check_password(password):
            return Response({"password": ["Password is incorrect."]}, status=status.HTTP_400_BAD_REQUEST)
        request.user.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


class ChangePasswordView(APIView):
    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        request.user.set_password(serializer.validated_data["new_password"])
        request.user.save(update_fields=["password"])
        return Response({"detail": "Password updated."})


class UserLookupView(generics.ListAPIView):
    """Search users by username, name or email (used for adding project members)."""

    serializer_class = UserSummarySerializer

    def get_queryset(self):
        query = self.request.query_params.get("search", "").strip()
        if len(query) < 2:
            return User.objects.none()
        return (
            User.objects.filter(is_active=True, email_verified=True)
            .filter(Q(username__icontains=query) | Q(full_name__icontains=query) | Q(email__icontains=query))
            .order_by("username")[:20]
        )

    def list(self, request, *args, **kwargs):
        return Response(self.get_serializer(self.get_queryset(), many=True).data)
