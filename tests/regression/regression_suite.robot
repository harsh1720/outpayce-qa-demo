*** Settings ***
Documentation     Non-Regression Test Suite — Orion Train
...               This suite is executed on every Change Request (CR) plan.
...               Maintains the non-regression test repository per ISTQB principles.
...
...               Run before every release to get Go/No-Go decision.
...               Orion Train | Outpayce by Amadeus

Resource          ../api/card_issuance.robot
Resource          ../api/authorization.robot
Resource          ../api/card_lifecycle.robot
Resource          ../e2e/travel_agency_flow.robot

*** Settings ***
Library           RequestsLibrary
Resource          ../../resources/variables/env_variables.robot

Suite Setup       Create Session    outpayce    ${BASE_URL}    verify=false
Suite Teardown    Delete All Sessions

*** Test Cases ***

NR_001: Verify Card Issuance Service is Available
    [Tags]    smoke    regression    health
    ${headers}=    Create Dictionary    Authorization=Bearer ${ACCESS_TOKEN}
    ${response}=    GET On Session    outpayce    /health    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${response.json()}[status]    UP
    Log    ✅ Service health check passed    INFO

NR_002: Core Happy Path — EUR Mastercard Issuance
    [Tags]    regression    core
    ${payload}=    Create Dictionary
    ...    agencyId=NR-TEST-001    currency=EUR
    ...    spendingLimit=1000.00    cardScheme=MASTERCARD
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}    Content-Type=application/json
    ${response}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${payload}    headers=${headers}    expected_status=201
    Should Be Equal As Strings    ${response.json()}[status]    ACTIVE
    Log    ✅ Core issuance path: OK    INFO

NR_003: PCI — PAN Masking Not Regressed
    [Tags]    regression    pci_dss    critical
    ${payload}=    Create Dictionary
    ...    agencyId=NR-TEST-001    currency=EUR
    ...    spendingLimit=500.00    cardScheme=VISA
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}    Content-Type=application/json
    ${response}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${payload}    headers=${headers}    expected_status=201
    ${pan}=    Get From Dictionary    ${response.json()}    maskedPan
    Should Match Regexp    ${pan}    ^\\d{6}\\*{6}\\d{4}$
    Log    ✅ PCI PAN masking: Not regressed    INFO

NR_004: Auth Service — Approve and Decline Paths Intact
    [Tags]    regression    authorization    core
    ${headers}=    Create Dictionary
    ...    Authorization=Bearer ${ACCESS_TOKEN}    Content-Type=application/json
    # Issue card
    ${issue}=    POST On Session    outpayce    /v1/cards/issue
    ...    json=${{ {"agencyId":"NR-001","currency":"EUR","spendingLimit":100.0,"cardScheme":"MASTERCARD"} }}
    ...    headers=${headers}    expected_status=201
    ${card_id}=    Get From Dictionary    ${issue.json()}    cardId
    # Approve within limit
    ${auth_ok}=    POST On Session    outpayce    /v1/authorizations
    ...    json=${{ {"cardId":"${card_id}","amount":50.0,"currency":"EUR","merchantId":"M1","merchantCategory":"LODGING"} }}
    ...    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${auth_ok.json()}[decision]    APPROVED
    # Decline over limit
    ${auth_ko}=    POST On Session    outpayce    /v1/authorizations
    ...    json=${{ {"cardId":"${card_id}","amount":200.0,"currency":"EUR","merchantId":"M1","merchantCategory":"LODGING"} }}
    ...    headers=${headers}    expected_status=200
    Should Be Equal As Strings    ${auth_ko.json()}[decision]    DECLINED
    Log    ✅ Authorization approve/decline: Not regressed    INFO
