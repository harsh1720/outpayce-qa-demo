*** Settings ***
Documentation     Card Lifecycle Management Test Suite
...               Tests: Activate → Use → Suspend → Resume → Cancel → Expire
...               All state transitions for a virtual card issued by the Orion platform.
...
...               Orion Train | Outpayce by Amadeus

Library           RequestsLibrary
Library           Collections
Library           ../../resources/keywords/CardKeywords.py

Resource          ../../resources/variables/env_variables.robot

Suite Setup       Create Session    outpayce    ${BASE_URL}    verify=false
Suite Teardown    Delete All Sessions

*** Variables ***
${CARDS_ENDPOINT}    /v1/cards

*** Test Cases ***

TC_LIFE_001: Full Card Lifecycle — Issue → Activate → Suspend → Resume → Cancel
    [Documentation]    Validates the complete state machine of a virtual card.
    ...                This is a critical regression test to run on every CR.
    [Tags]    smoke    regression    card_lifecycle    critical

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    # Step 1: Issue card
    ${issue_payload}=    Create Dictionary
    ...    agencyId=TA-LIFECYCLE-001
    ...    currency=EUR
    ...    spendingLimit=3000.00
    ...    cardScheme=MASTERCARD

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId
    Should Be Equal As Strings    ${issue_resp.json()}[status]    ACTIVE
    Log    Step 1 ✅ Card issued: ${card_id} | Status: ACTIVE    INFO

    # Step 2: Suspend card
    ${suspend_payload}=    Create Dictionary    status=SUSPENDED    reason=REQUESTED_BY_AGENCY
    ${suspend_resp}=    PATCH On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}/status
    ...    json=${suspend_payload}    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${suspend_resp.json()}[status]    SUSPENDED
    Log    Step 2 ✅ Card suspended    INFO

    # Step 3: Resume card
    ${resume_payload}=    Create Dictionary    status=ACTIVE    reason=SUSPENSION_LIFTED
    ${resume_resp}=    PATCH On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}/status
    ...    json=${resume_payload}    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${resume_resp.json()}[status]    ACTIVE
    Log    Step 3 ✅ Card resumed    INFO

    # Step 4: Cancel card
    ${cancel_payload}=    Create Dictionary    status=CANCELLED    reason=TRIP_COMPLETED
    ${cancel_resp}=    PATCH On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}/status
    ...    json=${cancel_payload}    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${cancel_resp.json()}[status]    CANCELLED
    Log    Step 4 ✅ Card cancelled    INFO

    # Step 5: Verify cancelled card is not usable
    ${auth_payload}=    Create Dictionary
    ...    cardId=${card_id}    amount=50.00    currency=EUR    merchantId=HOTEL-001
    ${auth_resp}=    POST On Session    outpayce    /v1/authorizations
    ...    json=${auth_payload}    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${auth_resp.json()}[decision]    DECLINED
    Should Be Equal As Strings    ${auth_resp.json()}[declineReason]    CARD_CANCELLED
    Log    Step 5 ✅ Cancelled card correctly declined    INFO


TC_LIFE_002: Invalid State Transition — Cancelled Card Cannot Be Resumed
    [Documentation]    Once a card is CANCELLED, it cannot transition back to ACTIVE.
    ...                This is an irreversible state.
    [Tags]    regression    card_lifecycle    negative
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    # Issue and immediately cancel
    ${issue_payload}=    Create Dictionary
    ...    agencyId=TA-LIFECYCLE-001
    ...    currency=USD
    ...    spendingLimit=1000.00
    ...    cardScheme=VISA

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # Cancel it
    ${cancel_payload}=    Create Dictionary    status=CANCELLED    reason=TEST
    POST On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}/status
    ...    json=${cancel_payload}    headers=${headers}    expected_status=200

    # Try to resume — must fail
    ${resume_payload}=    Create Dictionary    status=ACTIVE    reason=ATTEMPTED_REACTIVATION
    ${resume_resp}=    PATCH On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}/status
    ...    json=${resume_payload}    headers=${headers}    expected_status=422

    Should Be Equal As Strings    ${resume_resp.json()}[errorCode]    INVALID_STATE_TRANSITION
    Log    Invalid state transition correctly rejected    INFO


TC_LIFE_003: GET Card Details — Verify Card Info After Issuance
    [Documentation]    Verify the GET endpoint returns correct card metadata after issuance.
    [Tags]    regression    card_lifecycle    read
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${issue_payload}=    Create Dictionary
    ...    agencyId=TA-LIFECYCLE-001
    ...    currency=CHF
    ...    spendingLimit=2500.00
    ...    cardScheme=MASTERCARD
    ...    purpose=HOTEL_PAYMENT

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # GET card details
    ${get_resp}=    GET On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}
    ...    headers=${headers}    expected_status=200

    ${body}=    Set Variable    ${get_resp.json()}
    Should Be Equal As Strings    ${body}[cardId]    ${card_id}
    Should Be Equal As Strings    ${body}[currency]    CHF
    Should Be Equal As Strings    ${body}[status]    ACTIVE
    Should Be Equal As Strings    ${body}[agencyId]    TA-LIFECYCLE-001
    Dictionary Should Contain Key    ${body}    createdAt
    Dictionary Should Contain Key    ${body}    expiryDate
    Log    Card details verified: ${body}    INFO


TC_LIFE_004: Single-Use Card Auto-Cancels After First Authorization
    [Documentation]    Single-use virtual cards must automatically transition to USED/CANCELLED
    ...                after the first successful authorization, preventing re-use.
    [Tags]    regression    card_lifecycle    single_use    critical
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${issue_payload}=    Create Dictionary
    ...    agencyId=TA-LIFECYCLE-001
    ...    currency=EUR
    ...    spendingLimit=500.00
    ...    cardScheme=MASTERCARD
    ...    singleUse=true

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # First authorization — must succeed
    ${auth_payload}=    Create Dictionary
    ...    cardId=${card_id}    amount=250.00    currency=EUR    merchantId=HOTEL-001
    ${auth_resp}=    POST On Session    outpayce    /v1/authorizations
    ...    json=${auth_payload}    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${auth_resp.json()}[decision]    APPROVED

    # Check card status — must now be USED
    ${get_resp}=    GET On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}
    ...    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${get_resp.json()}[status]    USED

    # Second authorization on same card — must be declined
    ${auth_resp_2}=    POST On Session    outpayce    /v1/authorizations
    ...    json=${auth_payload}    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${auth_resp_2.json()}[decision]    DECLINED
    Should Be Equal As Strings    ${auth_resp_2.json()}[declineReason]    CARD_SINGLE_USE_EXHAUSTED
    Log    Single-use card lifecycle verified    INFO
