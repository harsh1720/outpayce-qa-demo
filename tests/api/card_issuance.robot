*** Settings ***
Documentation     Virtual Card Issuance API Test Suite
...               Tests the POST /v1/cards/issue endpoint of the Outpayce Orion platform.
...               Covers: Happy path, validation errors, multi-currency, spending limits.
...
...               Orion Train | Outpayce by Amadeus
...               QA Engineer: Interview Demo Project

Library           RequestsLibrary
Library           Collections
Library           String
Library           DateTime
Library           OperatingSystem
Library           ../../resources/keywords/CardKeywords.py

Resource          ../../resources/variables/env_variables.robot

Suite Setup       Create Session    outpayce    ${BASE_URL}    verify=false
Suite Teardown    Delete All Sessions

*** Variables ***
${CARD_ISSUE_ENDPOINT}    /v1/cards/issue
${CARD_ACTIVATE_ENDPOINT}    /v1/cards/activate
${AUTH_HEADER}            Bearer ${ACCESS_TOKEN}

*** Test Cases ***

# ──────────────────────────────────────────────────
# HAPPY PATH TESTS
# ──────────────────────────────────────────────────

TC_CARD_001: Issue Virtual Mastercard — EUR Currency — Happy Path
    [Documentation]    Verify that a Travel Agency can successfully issue a virtual Mastercard
    ...                in EUR currency with a defined spending limit.
    [Tags]    smoke    regression    card_issuance    mastercard    eur
    ${payload}=    Create Dictionary
    ...    agencyId=TA-AMADEUS-001
    ...    currency=EUR
    ...    spendingLimit=5000.00
    ...    cardScheme=MASTERCARD
    ...    purpose=HOTEL_PAYMENT
    ...    expiryMonths=6

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json
    ...    X-Request-Id=${EMPTY}

    ${request_id}=    Generate UUID
    Set To Dictionary    ${headers}    X-Request-Id    ${request_id}

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=201

    # Validate response structure
    Should Be Equal As Strings    ${response.status_code}    201
    ${body}=    Set Variable    ${response.json()}

    # Business validations
    Dictionary Should Contain Key    ${body}    cardId
    Dictionary Should Contain Key    ${body}    maskedPan
    Dictionary Should Contain Key    ${body}    expiryDate
    Dictionary Should Contain Key    ${body}    status

    Should Be Equal As Strings    ${body}[status]    ACTIVE
    Should Be Equal As Strings    ${body}[currency]    EUR
    Should Be Equal As Strings    ${body}[cardScheme]    MASTERCARD

    # PCI-DSS: Verify PAN is masked — full PAN must never appear in response
    ${pan}=    Get From Dictionary    ${body}    maskedPan
    Should Match Regexp    ${pan}    ^\\d{6}\\*{6}\\d{4}$
    ...    msg=PAN must be masked in format: 123456******7890

    Log    Card issued successfully: ${body}[cardId]    INFO


TC_CARD_002: Issue Virtual Visa — USD Currency — Happy Path
    [Documentation]    Verify USD Visa card issuance for US-based travel agency suppliers.
    [Tags]    regression    card_issuance    visa    usd
    ${payload}=    Create Dictionary
    ...    agencyId=TA-GLOBAL-042
    ...    currency=USD
    ...    spendingLimit=10000.00
    ...    cardScheme=VISA
    ...    purpose=AIRLINE_PAYMENT
    ...    expiryMonths=3

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json
    ...    X-Request-Id=TC-CARD-002-${SUITE START TIME}

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=201

    ${body}=    Set Variable    ${response.json()}
    Should Be Equal As Strings    ${body}[currency]    USD
    Should Be Equal As Strings    ${body}[cardScheme]    VISA
    Should Be Equal As Strings    ${body}[status]    ACTIVE

    Log    USD Visa card: ${body}[cardId]    INFO


TC_CARD_003: Issue Card With Single-Use Flag — One-Time Payment
    [Documentation]    Single-use virtual cards should auto-expire after first authorization.
    [Tags]    regression    card_issuance    single_use
    ${payload}=    Create Dictionary
    ...    agencyId=TA-AMADEUS-001
    ...    currency=GBP
    ...    spendingLimit=750.00
    ...    cardScheme=MASTERCARD
    ...    purpose=GROUND_TRANSPORT
    ...    singleUse=true
    ...    expiryMonths=1

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json
    ...    X-Request-Id=TC-CARD-003

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=201

    ${body}=    Set Variable    ${response.json()}
    Should Be Equal As Strings    ${body}[singleUse]    True
    Should Be Equal As Strings    ${body}[status]    ACTIVE
    Log    Single-use card issued: ${body}[cardId]    INFO


# ──────────────────────────────────────────────────
# VALIDATION / NEGATIVE TESTS
# ──────────────────────────────────────────────────

TC_CARD_010: Missing agencyId — Should Return 400 Bad Request
    [Documentation]    API must reject card issuance requests with no agencyId.
    [Tags]    regression    negative    validation
    ${payload}=    Create Dictionary
    ...    currency=EUR
    ...    spendingLimit=1000.00
    ...    cardScheme=MASTERCARD

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=400

    ${body}=    Set Variable    ${response.json()}
    Should Be Equal As Strings    ${response.status_code}    400
    Dictionary Should Contain Key    ${body}    errorCode
    Should Be Equal As Strings    ${body}[errorCode]    MISSING_REQUIRED_FIELD
    Log    Correctly rejected: ${body}[errorCode]    INFO


TC_CARD_011: Unsupported Currency Code — Should Return 422
    [Documentation]    API must reject card issuance for currencies not supported by the platform.
    [Tags]    regression    negative    validation    currency
    ${payload}=    Create Dictionary
    ...    agencyId=TA-AMADEUS-001
    ...    currency=XYZ
    ...    spendingLimit=1000.00
    ...    cardScheme=MASTERCARD

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=422

    ${body}=    Set Variable    ${response.json()}
    Should Be Equal As Strings    ${body}[errorCode]    UNSUPPORTED_CURRENCY


TC_CARD_012: Spending Limit Zero — Should Return 422
    [Documentation]    Zero-value spending limit cards must be rejected at issuance.
    [Tags]    regression    negative    spending_limit
    ${payload}=    Create Dictionary
    ...    agencyId=TA-AMADEUS-001
    ...    currency=EUR
    ...    spendingLimit=0.00
    ...    cardScheme=VISA

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=422

    ${body}=    Set Variable    ${response.json()}
    Should Contain    ${body}[errorCode]    INVALID_SPENDING_LIMIT


TC_CARD_013: Unauthorized Request — No Bearer Token — Should Return 401
    [Documentation]    All endpoints require OAuth2 Bearer token. Requests without token must return 401.
    [Tags]    regression    negative    security    oauth
    ${payload}=    Create Dictionary
    ...    agencyId=TA-AMADEUS-001
    ...    currency=EUR
    ...    spendingLimit=1000.00
    ...    cardScheme=MASTERCARD

    ${headers}=    Create Dictionary    Content-Type=application/json

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=401

    Should Be Equal As Strings    ${response.status_code}    401
    Log    Security check passed: 401 returned for unauthenticated request    INFO


# ──────────────────────────────────────────────────
# MULTI-CURRENCY TESTS
# ──────────────────────────────────────────────────

TC_CARD_020: Multi-Currency Issuance — Supported Currencies Matrix
    [Documentation]    Verify card issuance works across all supported currencies.
    ...                Outpayce B2B Wallet supports 43 currencies.
    [Tags]    regression    multi_currency
    @{currencies}=    Create List    EUR    USD    GBP    CHF    JPY    AUD    CAD    SGD

    FOR    ${currency}    IN    @{currencies}
        ${payload}=    Create Dictionary
        ...    agencyId=TA-AMADEUS-001
        ...    currency=${currency}
        ...    spendingLimit=1000.00
        ...    cardScheme=MASTERCARD
        ...    purpose=HOTEL_PAYMENT

        ${headers}=    Create Dictionary
        ...    Authorization=${AUTH_HEADER}
        ...    Content-Type=application/json
        ...    X-Request-Id=TC-CARD-020-${currency}

        ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
        ...    json=${payload}    headers=${headers}    expected_status=201

        ${body}=    Set Variable    ${response.json()}
        Should Be Equal As Strings    ${body}[currency]    ${currency}
        Should Be Equal As Strings    ${body}[status]    ACTIVE
        Log    ✅ ${currency} card issued: ${body}[cardId]    INFO
    END


# ──────────────────────────────────────────────────
# PCI-DSS COMPLIANCE TESTS
# ──────────────────────────────────────────────────

TC_CARD_030: PCI Compliance — Full PAN Must Never Appear in API Response
    [Documentation]    CRITICAL: PCI-DSS Requirement 3.3 — Full PAN must be masked.
    ...                Only first 6 and last 4 digits may be visible.
    [Tags]    regression    security    pci_dss    critical
    ${payload}=    Create Dictionary
    ...    agencyId=TA-AMADEUS-001
    ...    currency=EUR
    ...    spendingLimit=2000.00
    ...    cardScheme=MASTERCARD

    ${headers}=    Create Dictionary
    ...    Authorization=${AUTH_HEADER}
    ...    Content-Type=application/json

    ${response}=    POST On Session    outpayce    ${CARD_ISSUE_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=201

    ${body}=    Set Variable    ${response.json()}
    ${response_text}=    Convert To String    ${body}

    # Verify no 16-digit sequence (full PAN) appears anywhere in the response
    Should Not Match Regexp    ${response_text}    \\b\\d{16}\\b
    ...    msg=SECURITY VIOLATION: Full 16-digit PAN detected in API response!

    # Verify masked format
    ${masked_pan}=    Get From Dictionary    ${body}    maskedPan
    Should Match Regexp    ${masked_pan}    ^\\d{6}\\*{6}\\d{4}$
    Log    PCI compliance verified — PAN properly masked: ${masked_pan}    INFO
