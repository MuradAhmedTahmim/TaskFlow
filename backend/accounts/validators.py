import re

from django.core.exceptions import ValidationError

# Kept in sync with frontend/lib/widgets/password_rules.dart.
RULES = [
    (re.compile(r"[A-Z]"), "password_no_upper", "The password must contain at least 1 uppercase letter."),
    (re.compile(r"\d"), "password_no_digit", "The password must contain at least 1 number."),
    (re.compile(r"[^A-Za-z0-9\s]"), "password_no_symbol", "The password must contain at least 1 special character."),
]


class PasswordComplexityValidator:
    """Requires an uppercase letter, a digit and a special character.

    Length is checked by Django's MinimumLengthValidator (8 characters).
    """

    def validate(self, password, user=None):
        errors = [ValidationError(msg, code=code) for pattern, code, msg in RULES if not pattern.search(password)]
        if errors:
            raise ValidationError(errors)

    def get_help_text(self):
        return "Your password must contain an uppercase letter, a number and a special character."
