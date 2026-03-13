*** Settings ***
Documentation     Card Authorization Request Test Suite
...               Tests the authorization flow when a Travel Agency uses an issued card
...               to pay a supplier (hotel, airline, ground transport).
...
...               Orion Train | Outpayce by Amadeus

Library           RequestsLibrary
Library           Collections
Library           String
Library           ../../resources/keywords/CardKeywords.py
Library           ../../resources/keywords/AuthKeywords.py

Resource          ../../resources/variables/env_variables.robot

Suite Setup       Run Keywords
...               Create Session    outpayce    ${BASE_URL}    verify=false
...               AND    Issue Test Card And Store Card ID
Suite Teardown    Delete All Sessions

*** Variables ***
${AUTH_ENDPOINT}      /v1/authorizations
${CARD_ID}            ${EMPTY}    # Set during Suite Setup

*** Keywords ***
Issue Test Card And Store Card ID
    [Documentation]    Issues a card before authorization tests run.
    ${payload}=    Create Dictionary
    ...    agencyId=TA-TEST-AUTH-001
    ...    currency=EUR
    ...    spendingLimit=10000.00
    ...    cardScheme=MASTERCARD
    ...    purpose=HOTEL_PAYMENT

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json
    ...    X-Request-Id=SUITE-SETUP-AUTH

    ${response}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${payload}    headers=${headers}    expected_status=201

    ${body}=    Set Variable    ${response.json()}
    Set Suite Variable    ${CARD_ID}    ${body}[cardId]
    Log    Test card for authorization suite: ${CARD_ID}    INFO

*** Test Cases ***

# ──────────────────────────────────────────────────
# AUTHORIZATION HAPPY PATH
# ──────────────────────────────────────────────────

TC_AUTH_001: Authorize Payment — Within Spending Limit — Should Approve
    [Documentation]    Authorization request within the card spending limit must be approved.
    [Tags]    smoke    regression    authorization
    ${payload}=    Create Dictionary
    ...    cardId=${CARD_ID}
    ...    amount=450.00
    ...    currency=EUR
    ...    merchantId=HOTEL-PARIS-001
    ...    merchantCategory=LODGING
    ...    merchantCountry=FR

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json
    ...    X-Request-Id=TC-AUTH-001

    ${response}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${payload}    headers=${headers}    expected_status=200

    ${body}=    Set Variable    ${response.json()}
    Should Be Equal As Strings    ${body}[decision]    APPROVED
    Dictionary Should Contain Key    ${body}    authorizationCode
    Should Not Be Empty    ${body}[authorizationCode]
    Log    Authorization approved: ${body}[authorizationCode]    INFO


TC_AUTH_002: Authorize Payment — Exact Spending Limit Amount — Should Approve
    [Documentation]    Authorization for exact spending limit amount must succeed (boundary test).
    [Tags]    regression    authorization    boundary
    # First issue a card with a precise limit
    ${payload}=    Create Dictionary
    ...    agencyId=TA-TEST-AUTH-001
    ...    currency=EUR
    ...    spendingLimit=500.00
    ...    cardScheme=MASTERCARD

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${issue_resp}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${payload}    headers=${headers}    expected_status=201
    ${card_id_boundary}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # Now authorize exactly 500.00
    ${auth_payload}=    Create Dictionary
    ...    cardId=${card_id_boundary}
    ...    amount=500.00
    ...    currency=EUR
    ...    merchantId=HOTEL-ROME-001
    ...    merchantCategory=LODGING

    ${auth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    ${body}=    Set Variable    ${auth_resp.json()}
    Should Be Equal As Strings    ${body}[decision]    APPROVED
    Log    Boundary test passed — exact limit authorized: ${body}[authorizationCode]    INFO


# ──────────────────────────────────────────────────
# AUTHORIZATION DECLINE SCENARIOS
# ──────────────────────────────────────────────────

TC_AUTH_010: Authorization Exceeds Spending Limit — Should Decline
    [Documentation]    Authorization above card spending limit must be declined.
    ...                This is a critical business rule — protects Travel Agencies from overspend.
    [Tags]    regression    authorization    decline    critical
    # Issue a card with a low limit for this test
    ${issue_payload}=    Create Dictionary
    ...    agencyId=TA-TEST-AUTH-001
    ...    currency=EUR
    ...    spendingLimit=100.00
    ...    cardScheme=VISA

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${issue_resp}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${limited_card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # Attempt to authorize 200.00 on a 100.00 limit card
    ${auth_payload}=    Create Dictionary
    ...    cardId=${limited_card_id}
    ...    amount=200.00
    ...    currency=EUR
    ...    merchantId=AIRLINE-001
    ...    merchantCategory=AIRLINES

    ${auth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    ${body}=    Set Variable    ${auth_resp.json()}
    Should Be Equal As Strings    ${body}[decision]    DECLINED
    Should Be Equal As Strings    ${body}[declineReason]    INSUFFICIENT_FUNDS
    Log    Correctly declined: ${body}[declineReason]    INFO


TC_AUTH_011: Authorization On Suspended Card — Should Decline
    [Documentation]    Suspended cards must not process payments. Tests card lifecycle enforcement.
    [Tags]    regression    authorization    card_lifecycle    decline
    # Issue and then suspend a card
    ${issue_payload}=    Create Dictionary
    ...    agencyId=TA-TEST-AUTH-001
    ...    currency=EUR
    ...    spendingLimit=5000.00
    ...    cardScheme=MASTERCARD

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${issue_resp}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${suspend_card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # Suspend the card
    ${suspend_payload}=    Create Dictionary    status=SUSPENDED    reason=FRAUD_PREVENTION
    ${suspend_resp}=    PATCH On Session    outpayce    /v1/cards/${suspend_card_id}/status
    ...    json=${suspend_payload}    headers=${headers}    expected_status=200

    Should Be Equal As Strings    ${suspend_resp.json()}[status]    SUSPENDED

    # Attempt authorization on suspended card
    ${auth_payload}=    Create Dictionary
    ...    cardId=${suspend_card_id}
    ...    amount=100.00
    ...    currency=EUR
    ...    merchantId=HOTEL-LONDON-001

    ${auth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    ${body}=    Set Variable    ${auth_resp.json()}
    Should Be Equal As Strings    ${body}[decision]    DECLINED
    Should Be Equal As Strings    ${body}[declineReason]    CARD_SUSPENDED
    Log    Suspended card correctly blocked: ${body}[declineReason]    INFO


TC_AUTH_012: Currency Mismatch — Authorization Currency Differs From Card Currency
    [Documentation]    Authorization in a different currency to the card's base currency
    ...                should be declined (no FX authorization on fixed-currency cards).
    [Tags]    regression    authorization    currency    decline
    ${auth_payload}=    Create Dictionary
    ...    cardId=${CARD_ID}
    ...    amount=100.00
    ...    currency=JPY
    ...    merchantId=HOTEL-TOKYO-001
    ...    merchantCategory=LODGING

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${auth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    ${body}=    Set Variable    ${auth_resp.json()}
    Should Be Equal As Strings    ${body}[decision]    DECLINED
    Should Be Equal As Strings    ${body}[declineReason]    CURRENCY_MISMATCH
    Log    Currency mismatch handled correctly    INFO


# ──────────────────────────────────────────────────
# IDEMPOTENCY TESTS
# ──────────────────────────────────────────────────

TC_AUTH_020: Duplicate Authorization Request — Idempotency Check
    [Documentation]    Sending the same authorization request twice (same X-Request-Id)
    ...                must return the same result without double-charging.
    [Tags]    regression    authorization    idempotency
    ${auth_payload}=    Create Dictionary
    ...    cardId=${CARD_ID}
    ...    amount=75.50
    ...    currency=EUR
    ...    merchantId=HOTEL-AMSTERDAM-001

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json
    ...    X-Request-Id=IDEMPOTENCY-TEST-001    # Same ID for both calls

    # First call
    ${resp_1}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    # Second call — identical
    ${resp_2}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    # Must return same authorization code
    Should Be Equal As Strings
    ...    ${resp_1.json()}[authorizationCode]
    ...    ${resp_2.json()}[authorizationCode]
    Log    Idempotency confirmed — same auth code returned: ${resp_1.json()}[authorizationCode]    INFO
