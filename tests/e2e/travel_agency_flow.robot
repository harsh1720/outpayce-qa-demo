*** Settings ***
Documentation     End-to-End Travel Agency Payment Flow
...               Simulates the complete journey of a Travel Agency booking a hotel
...               and paying the supplier using an Outpayce virtual card.
...
...               Flow: Agency Login → Issue Card → Make Hotel Booking → Pay Supplier
...               → Verify Transaction → Cancel Card
...
...               Orion Train | Outpayce by Amadeus

Library           RequestsLibrary
Library           Collections
Library           String
Library           DateTime
Library           ../../resources/keywords/CardKeywords.py
Library           ../../resources/keywords/AuthKeywords.py

Resource          ../../resources/variables/env_variables.robot

Suite Setup       Create Session    outpayce    ${BASE_URL}    verify=false
Suite Teardown    Delete All Sessions

*** Variables ***
${CARDS_ENDPOINT}      /v1/cards
${AUTH_ENDPOINT}       /v1/authorizations
${TXN_ENDPOINT}        /v1/transactions
${AGENCY_ID}           TA-AMADEUS-E2E-001

*** Test Cases ***

TC_E2E_001: Complete Travel Agency Hotel Booking Payment Flow
    [Documentation]    FULL END-TO-END: A travel agency books a hotel stay for a corporate
    ...                traveler and pays the hotel using an Outpayce virtual Mastercard.
    ...
    ...                This is the PRIMARY business scenario for the Orion platform.
    [Tags]    e2e    smoke    regression    critical

    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json
    ...    X-Correlation-Id=E2E-HOTEL-FLOW-001

    Log    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━    INFO
    Log    🏨 START: Travel Agency Hotel Payment E2E    INFO
    Log    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━    INFO

    # ── STEP 1: Issue a virtual card for this specific hotel booking ──
    Log    📋 Step 1: Issuing virtual card for hotel booking...    INFO
    ${hotel_booking}=    Create Dictionary
    ...    hotelId=HOTEL-PARIS-EIFFEL-001
    ...    checkIn=2025-09-15
    ...    checkOut=2025-09-18
    ...    rooms=2
    ...    ratePerNight=180.00
    ...    totalAmount=1080.00    # 180 x 3 nights x 2 rooms
    ...    currency=EUR

    ${issue_payload}=    Create Dictionary
    ...    agencyId=${AGENCY_ID}
    ...    currency=EUR
    ...    spendingLimit=1080.00    # Exact amount for this booking
    ...    cardScheme=MASTERCARD
    ...    purpose=HOTEL_PAYMENT
    ...    singleUse=false
    ...    metadata=${hotel_booking}

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201

    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId
    ${masked_pan}=    Get From Dictionary    ${issue_resp.json()}    maskedPan

    Should Be Equal As Strings    ${issue_resp.json()}[status]    ACTIVE
    Log    ✅ Card issued: ${card_id} | PAN: ${masked_pan}    INFO

    # ── STEP 2: Simulate hotel pre-authorization ──
    Log    🔐 Step 2: Hotel sends pre-authorization request...    INFO
    ${preauth_payload}=    Create Dictionary
    ...    cardId=${card_id}
    ...    amount=1080.00
    ...    currency=EUR
    ...    merchantId=HOTEL-PARIS-EIFFEL-001
    ...    merchantCategory=LODGING
    ...    merchantCountry=FR
    ...    merchantName=Hotel Eiffel Grand Paris
    ...    authorizationType=PREAUTH

    ${preauth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${preauth_payload}    headers=${headers}    expected_status=200

    ${auth_code}=    Get From Dictionary    ${preauth_resp.json()}    authorizationCode
    Should Be Equal As Strings    ${preauth_resp.json()}[decision]    APPROVED
    Log    ✅ Pre-auth approved: ${auth_code}    INFO

    # ── STEP 3: Hotel guest checks out — finalize (capture) ──
    Log    🏁 Step 3: Guest checkout — capturing final amount...    INFO
    ${capture_payload}=    Create Dictionary
    ...    authorizationCode=${auth_code}
    ...    finalAmount=1080.00    # Matches pre-auth exactly
    ...    currency=EUR

    ${capture_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}/${auth_code}/capture
    ...    json=${capture_payload}    headers=${headers}    expected_status=200

    ${txn_id}=    Get From Dictionary    ${capture_resp.json()}    transactionId
    Should Be Equal As Strings    ${capture_resp.json()}[status]    CAPTURED
    Log    ✅ Payment captured: Transaction ID ${txn_id}    INFO

    # ── STEP 4: Verify transaction appears in ledger ──
    Log    📊 Step 4: Verifying transaction in ledger...    INFO
    ${txn_resp}=    GET On Session    outpayce    ${TXN_ENDPOINT}/${txn_id}
    ...    headers=${headers}    expected_status=200

    ${txn}=    Set Variable    ${txn_resp.json()}
    Should Be Equal As Strings    ${txn}[transactionId]    ${txn_id}
    Should Be Equal As Strings    ${txn}[status]    SETTLED
    Should Be Equal As Strings    ${txn}[amount]    1080.00
    Should Be Equal As Strings    ${txn}[currency]    EUR
    Should Be Equal As Strings    ${txn}[cardId]    ${card_id}
    Log    ✅ Transaction verified in ledger    INFO

    # ── STEP 5: Cancel the card (booking complete, card no longer needed) ──
    Log    🗑️ Step 5: Cancelling card after booking completion...    INFO
    ${cancel_payload}=    Create Dictionary
    ...    status=CANCELLED
    ...    reason=BOOKING_COMPLETED

    ${cancel_resp}=    PATCH On Session    outpayce    ${CARDS_ENDPOINT}/${card_id}/status
    ...    json=${cancel_payload}    headers=${headers}    expected_status=200

    Should Be Equal As Strings    ${cancel_resp.json()}[status]    CANCELLED
    Log    ✅ Card cancelled — booking flow complete    INFO

    Log    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━    INFO
    Log    🎉 E2E COMPLETE: Hotel booking paid via virtual card    INFO
    Log    Card: ${card_id} | Auth: ${auth_code} | Txn: ${txn_id}    INFO
    Log    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━    INFO


TC_E2E_002: Airline Ticket Payment — Multi-Leg Booking
    [Documentation]    Travel agency pays an airline for a multi-leg flight booking.
    ...                Tests merchant category: AIRLINES
    [Tags]    e2e    regression    airline
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    # Issue card for airline payment
    ${issue_payload}=    Create Dictionary
    ...    agencyId=${AGENCY_ID}
    ...    currency=USD
    ...    spendingLimit=3500.00
    ...    cardScheme=VISA
    ...    purpose=AIRLINE_PAYMENT

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId
    Log    ✅ USD Visa issued for airline payment: ${card_id}    INFO

    # Pre-auth by airline
    ${auth_payload}=    Create Dictionary
    ...    cardId=${card_id}
    ...    amount=3200.00
    ...    currency=USD
    ...    merchantId=AIRLINE-AF-001
    ...    merchantCategory=AIRLINES
    ...    merchantCountry=FR
    ...    merchantName=Air France

    ${auth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200

    Should Be Equal As Strings    ${auth_resp.json()}[decision]    APPROVED
    Log    ✅ Airline payment authorized: ${auth_resp.json()}[authorizationCode]    INFO


TC_E2E_003: Partial Capture — Hotel Charges Less Than Pre-Authorized Amount
    [Documentation]    When the final hotel bill is less than the pre-authorized amount,
    ...                the card balance should be restored for the difference.
    [Tags]    e2e    regression    partial_capture
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}
    ...    Content-Type=application/json

    ${issue_payload}=    Create Dictionary
    ...    agencyId=${AGENCY_ID}
    ...    currency=EUR
    ...    spendingLimit=2000.00
    ...    cardScheme=MASTERCARD

    ${issue_resp}=    POST On Session    outpayce    ${CARDS_ENDPOINT}/issue
    ...    json=${issue_payload}    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue_resp.json()}    cardId

    # Pre-auth for 1000.00
    ${auth_payload}=    Create Dictionary
    ...    cardId=${card_id}    amount=1000.00    currency=EUR
    ...    merchantId=HOTEL-BERLIN-001    merchantCategory=LODGING

    ${auth_resp}=    POST On Session    outpayce    ${AUTH_ENDPOINT}
    ...    json=${auth_payload}    headers=${headers}    expected_status=200
    ${auth_code}=    Get From Dictionary    ${auth_resp.json()}    authorizationCode

    # Capture only 750.00 (guest checked out early)
    ${capture_payload}=    Create Dictionary
    ...    authorizationCode=${auth_code}
    ...    finalAmount=750.00
    ...    currency=EUR

    ${capture_resp}=    POST On Session    outpayce
    ...    ${AUTH_ENDPOINT}/${auth_code}/capture
    ...    json=${capture_payload}    headers=${headers}    expected_status=200

    Should Be Equal As Strings    ${capture_resp.json()}[status]    CAPTURED
    Should Be Equal As Strings    ${capture_resp.json()}[capturedAmount]    750.00
    Should Be Equal As Strings    ${capture_resp.json()}[releasedAmount]    250.00
    Log    ✅ Partial capture: 750.00 charged, 250.00 released back to card    INFO
