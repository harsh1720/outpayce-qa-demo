*** Settings ***
Documentation     Environment configuration for Outpayce Orion QA Suite.
...               Supports: local (mock), dev, staging environments.

*** Variables ***
# ── Environment Selection ──────────────────────────────────────
${ENV}                  local    # Options: local | dev | staging

# ── Base URLs per environment ─────────────────────────────────
${BASE_URL_LOCAL}       http://localhost:8080
${BASE_URL_DEV}         https://orion-api.dev.outpayce.amadeus.com
${BASE_URL_STAGING}     https://orion-api.staging.outpayce.amadeus.com

# ── Resolved Base URL (set dynamically based on ${ENV}) ───────
${BASE_URL}             ${BASE_URL_LOCAL}

# ── OAuth2 Configuration ──────────────────────────────────────
${TOKEN_URL}            ${BASE_URL}/oauth2/token
${CLIENT_ID}            qa-automation-client
${CLIENT_SECRET}        qa-secret-local-only
${ACCESS_TOKEN}         test-bearer-token-local    # Overridden in CI

# ── Test Timeouts ─────────────────────────────────────────────
${DEFAULT_TIMEOUT}      10s
${LONG_TIMEOUT}         30s

# ── Logging ───────────────────────────────────────────────────
${LOG_LEVEL}            INFO
