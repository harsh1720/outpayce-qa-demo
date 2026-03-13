"""
AuthKeywords.py
===============
OAuth2 token management and authentication helpers
for the Outpayce Orion platform QA automation suite.

Orion Train | Outpayce by Amadeus
"""

import time
import json
import base64
from datetime import datetime
from robot.api import logger
from robot.api.deco import keyword


class AuthKeywords:
    """
    Handles OAuth2 Bearer token lifecycle for API test authentication.
    The Outpayce platform uses OAuth2 client_credentials grant type.
    """

    ROBOT_LIBRARY_SCOPE = "GLOBAL"

    def __init__(self):
        self._token_cache = {}

    @keyword("Get OAuth2 Bearer Token")
    def get_oauth2_bearer_token(
        self,
        token_url: str,
        client_id: str,
        client_secret: str,
        scope: str = "cards:issue cards:read authorizations:process",
    ) -> str:
        """
        Retrieves an OAuth2 bearer token using client_credentials grant.
        Implements token caching to avoid unnecessary token requests.

        Args:
            token_url: OAuth2 token endpoint URL
            client_id: Client application ID
            client_secret: Client secret
            scope: Requested OAuth2 scopes

        Returns:
            str: Bearer token for Authorization header
        """
        import requests

        cache_key = f"{client_id}:{scope}"

        # Return cached token if still valid (with 60s buffer)
        if cache_key in self._token_cache:
            cached = self._token_cache[cache_key]
            if cached["expires_at"] > time.time() + 60:
                logger.info(f"Using cached OAuth2 token (expires in "
                            f"{int(cached['expires_at'] - time.time())}s)")
                return cached["token"]

        # Request new token
        credentials = base64.b64encode(
            f"{client_id}:{client_secret}".encode()
        ).decode()

        response = requests.post(
            token_url,
            headers={
                "Authorization": f"Basic {credentials}",
                "Content-Type": "application/x-www-form-urlencoded",
            },
            data={
                "grant_type": "client_credentials",
                "scope": scope,
            },
        )

        if response.status_code != 200:
            raise RuntimeError(
                f"Failed to obtain OAuth2 token: "
                f"{response.status_code} {response.text}"
            )

        token_data = response.json()
        access_token = token_data["access_token"]
        expires_in = token_data.get("expires_in", 3600)

        # Cache the token
        self._token_cache[cache_key] = {
            "token": access_token,
            "expires_at": time.time() + expires_in,
        }

        logger.info(
            f"New OAuth2 token obtained. "
            f"Scopes: {scope}. "
            f"Expires in: {expires_in}s"
        )
        return access_token

    @keyword("Decode And Log JWT Claims")
    def decode_and_log_jwt_claims(self, token: str) -> dict:
        """
        Decodes JWT token payload (without verification) for debugging.
        Logs key claims: sub, scope, exp, iat.

        Args:
            token: JWT Bearer token string

        Returns:
            dict: Decoded JWT claims
        """
        try:
            # JWT payload is the second segment, base64-encoded
            parts = token.split(".")
            if len(parts) != 3:
                raise ValueError("Not a valid JWT token format")

            # Add padding if needed
            payload_b64 = parts[1]
            padding = 4 - len(payload_b64) % 4
            if padding != 4:
                payload_b64 += "=" * padding

            claims = json.loads(base64.b64decode(payload_b64).decode())

            exp_time = datetime.fromtimestamp(claims.get("exp", 0))
            logger.info(f"JWT Claims — sub: {claims.get('sub')} | "
                        f"scope: {claims.get('scope')} | "
                        f"expires: {exp_time.isoformat()}")
            return claims
        except Exception as e:
            logger.warn(f"Could not decode JWT: {e}")
            return {}

    @keyword("Verify Token Has Required Scopes")
    def verify_token_has_required_scopes(
        self, token: str, required_scopes: list
    ) -> bool:
        """
        Verifies an OAuth2 token contains the required scopes for a test.

        Args:
            token: JWT Bearer token
            required_scopes: List of scope strings that must be present

        Returns:
            bool: True if all scopes present

        Raises:
            AssertionError: If any required scope is missing
        """
        claims = self.decode_and_log_jwt_claims(token)
        token_scopes = claims.get("scope", "").split()

        missing = [s for s in required_scopes if s not in token_scopes]
        if missing:
            raise AssertionError(
                f"OAuth2 token missing required scopes: {missing}. "
                f"Token scopes: {token_scopes}"
            )

        logger.info(f"All required scopes present: {required_scopes}")
        return True
