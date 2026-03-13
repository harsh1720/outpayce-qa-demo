"""
CardKeywords.py
===============
Custom Python keyword library for Outpayce virtual card testing.
Provides reusable utilities for the RobotFramework test suites.

Orion Train | Outpayce by Amadeus
QA Automation Demo Project
"""

import uuid
import random
import string
import json
from datetime import datetime, timedelta
from robot.api import logger
from robot.api.deco import keyword


class CardKeywords:
    """
    Custom keyword library providing helper utilities for virtual card testing.
    Encapsulates common operations used across the Orion QA test suites.
    """

    ROBOT_LIBRARY_SCOPE = "GLOBAL"
    ROBOT_LIBRARY_VERSION = "1.0.0"

    # ─────────────────────────────────────────────────────────────
    # UUID & Request ID Generation
    # ─────────────────────────────────────────────────────────────

    @keyword("Generate UUID")
    def generate_uuid(self) -> str:
        """
        Generates a unique UUID for X-Request-Id headers.
        Ensures idempotency testing by providing repeatable or unique IDs.

        Returns:
            str: A UUID4 string (e.g., '550e8400-e29b-41d4-a716-446655440000')
        """
        generated = str(uuid.uuid4())
        logger.info(f"Generated request ID: {generated}")
        return generated

    @keyword("Generate Request ID With Prefix")
    def generate_request_id_with_prefix(self, prefix: str) -> str:
        """
        Generates a traceable request ID with a test case prefix.
        Used for correlation in Splunk/Kibana log analysis.

        Args:
            prefix: Test case identifier (e.g., 'TC-CARD-001')

        Returns:
            str: Prefixed request ID (e.g., 'TC-CARD-001-a1b2c3d4')
        """
        suffix = "".join(random.choices(string.hexdigits[:16], k=8)).lower()
        request_id = f"{prefix}-{suffix}"
        logger.info(f"Generated prefixed request ID: {request_id}")
        return request_id

    # ─────────────────────────────────────────────────────────────
    # Card Validation Utilities
    # ─────────────────────────────────────────────────────────────

    @keyword("Validate Masked PAN Format")
    def validate_masked_pan_format(self, masked_pan: str) -> bool:
        """
        Validates that a PAN is correctly masked per PCI-DSS requirements.
        PCI-DSS 3.3: Only first 6 and last 4 digits may be displayed.

        Expected format: 123456******7890

        Args:
            masked_pan: The masked PAN string from the API response

        Returns:
            bool: True if valid format

        Raises:
            AssertionError: If PAN format is invalid (PCI violation)
        """
        import re
        pattern = r"^\d{6}\*{6}\d{4}$"
        if not re.match(pattern, masked_pan):
            raise AssertionError(
                f"PCI VIOLATION: Masked PAN '{masked_pan}' does not match "
                f"required format 'XXXXXX******XXXX'. "
                f"This is a PCI-DSS compliance failure!"
            )
        logger.info(f"PAN masking validated: {masked_pan}")
        return True

    @keyword("Validate No Full PAN In Response")
    def validate_no_full_pan_in_response(self, response_body: dict) -> bool:
        """
        Scans the entire API response body for any 16-digit sequences
        that could represent a full, unmasked PAN.

        Critical security check — should be run on ALL card API responses.

        Args:
            response_body: The parsed JSON response as a dict

        Returns:
            bool: True if no full PAN found

        Raises:
            AssertionError: If a 16-digit sequence is found (security violation)
        """
        import re
        response_str = json.dumps(response_body)
        # Look for any 16-digit sequence (with or without spaces/dashes)
        patterns = [
            r"\b\d{16}\b",                  # Contiguous 16 digits
            r"\b\d{4}[\s-]\d{4}[\s-]\d{4}[\s-]\d{4}\b",  # Formatted PAN
        ]
        for pattern in patterns:
            if re.search(pattern, response_str):
                raise AssertionError(
                    f"CRITICAL SECURITY VIOLATION: Full PAN detected in API response! "
                    f"Pattern: {pattern}. "
                    f"Response must be masked per PCI-DSS requirements."
                )
        logger.info("Security check passed: No full PAN detected in response")
        return True

    @keyword("Validate Card Expiry Date Format")
    def validate_card_expiry_date_format(self, expiry_date: str) -> bool:
        """
        Validates expiry date is in MM/YY format and is a future date.

        Args:
            expiry_date: Expiry date string from API (e.g., '09/27')

        Returns:
            bool: True if valid future date
        """
        import re
        if not re.match(r"^\d{2}/\d{2}$", expiry_date):
            raise AssertionError(
                f"Invalid expiry date format: '{expiry_date}'. Expected MM/YY"
            )

        month, year = int(expiry_date[:2]), int("20" + expiry_date[3:])
        now = datetime.now()
        expiry = datetime(year, month, 1)

        if expiry < now.replace(day=1):
            raise AssertionError(
                f"Card expiry date {expiry_date} is in the past!"
            )

        logger.info(f"Expiry date validated: {expiry_date}")
        return True

    # ─────────────────────────────────────────────────────────────
    # Test Data Builders
    # ─────────────────────────────────────────────────────────────

    @keyword("Build Card Issuance Payload")
    def build_card_issuance_payload(
        self,
        agency_id: str,
        currency: str = "EUR",
        spending_limit: float = 1000.00,
        card_scheme: str = "MASTERCARD",
        purpose: str = "HOTEL_PAYMENT",
        single_use: bool = False,
        expiry_months: int = 6,
    ) -> dict:
        """
        Builds a complete card issuance payload with sensible defaults.
        Avoids repetition across test cases.

        Args:
            agency_id: Travel agency identifier
            currency: ISO 4217 currency code (default: EUR)
            spending_limit: Card spending limit (default: 1000.00)
            card_scheme: MASTERCARD or VISA (default: MASTERCARD)
            purpose: Payment purpose tag
            single_use: Whether card is single-use only
            expiry_months: Card validity in months from now

        Returns:
            dict: Complete issuance payload ready for API call
        """
        payload = {
            "agencyId": agency_id,
            "currency": currency,
            "spendingLimit": spending_limit,
            "cardScheme": card_scheme,
            "purpose": purpose,
            "singleUse": single_use,
            "expiryMonths": expiry_months,
        }
        logger.info(f"Built issuance payload: {json.dumps(payload, indent=2)}")
        return payload

    @keyword("Build Authorization Payload")
    def build_authorization_payload(
        self,
        card_id: str,
        amount: float,
        currency: str = "EUR",
        merchant_id: str = "HOTEL-TEST-001",
        merchant_category: str = "LODGING",
        merchant_country: str = "FR",
        auth_type: str = "PREAUTH",
    ) -> dict:
        """
        Builds a card authorization request payload.

        Args:
            card_id: The virtual card ID to authorize against
            amount: Authorization amount
            currency: ISO 4217 currency
            merchant_id: Merchant identifier
            merchant_category: MCC category
            merchant_country: ISO 3166-1 alpha-2 country code
            auth_type: PREAUTH or FINAL

        Returns:
            dict: Authorization payload
        """
        payload = {
            "cardId": card_id,
            "amount": amount,
            "currency": currency,
            "merchantId": merchant_id,
            "merchantCategory": merchant_category,
            "merchantCountry": merchant_country,
            "authorizationType": auth_type,
        }
        logger.info(f"Built authorization payload for card {card_id}: {amount} {currency}")
        return payload

    # ─────────────────────────────────────────────────────────────
    # Log Correlation Helpers (Splunk/Kibana)
    # ─────────────────────────────────────────────────────────────

    @keyword("Log Test Step With Correlation")
    def log_test_step_with_correlation(
        self, step_name: str, correlation_id: str, details: str = ""
    ) -> None:
        """
        Logs a test step in a Splunk/Kibana-friendly structured format.
        Enables log correlation across microservices.

        Format: [ORION-QA] | step=<name> | correlation_id=<id> | <details>

        Args:
            step_name: Human-readable step description
            correlation_id: X-Correlation-Id from the request
            details: Optional additional details
        """
        timestamp = datetime.utcnow().isoformat()
        log_entry = (
            f"[ORION-QA] | timestamp={timestamp} | "
            f"step={step_name} | correlation_id={correlation_id} | "
            f"details={details}"
        )
        logger.info(log_entry)

    @keyword("Generate Supported Currencies List")
    def generate_supported_currencies_list(self) -> list:
        """
        Returns the list of currencies supported by Outpayce B2B Wallet.
        Used in parameterized multi-currency tests.

        Returns:
            list: ISO 4217 currency codes supported by the platform
        """
        # Outpayce B2B Wallet supports 43 currencies
        currencies = [
            "EUR", "USD", "GBP", "CHF", "JPY", "AUD", "CAD", "SGD",
            "HKD", "NOK", "SEK", "DKK", "NZD", "ZAR", "BRL", "MXN",
            "AED", "SAR", "QAR", "KWD", "BHD", "OMR", "JOD", "INR",
            "THB", "MYR", "IDR", "PHP", "VND", "KRW", "TWD", "CNY",
            "TRY", "PLN", "CZK", "HUF", "RON", "BGN", "HRK", "ISK",
            "ILS", "EGP", "MAD",
        ]
        logger.info(f"Supported currencies ({len(currencies)}): {currencies}")
        return currencies
