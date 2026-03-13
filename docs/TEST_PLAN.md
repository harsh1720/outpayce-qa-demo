# Test Plan — Outpayce Orion Virtual Card Issuing Platform

**Document Type:** Test Plan (TP)  
**Version:** 1.0  
**Author:** QA Engineer — Orion Train  
**Team:** Outpayce R&D, Sophia Antipolis  
**Date:** 2025-06  
**Methodology:** ISTQB · SAFe · Shift-Left

---

## 1. Scope

This test plan covers the functional, API, regression, and security testing of the **Orion platform** — Outpayce's cloud-native virtual card issuing microservices.

### 1.1 In Scope
- Virtual card issuance API (`POST /v1/cards/issue`)
- Card lifecycle management (activate, suspend, resume, cancel)
- Authorization processing (`POST /v1/authorizations`)
- Payment capture / partial capture
- Multi-currency support (43 currencies)
- PCI-DSS compliance (PAN masking, data exposure)
- OAuth2 authentication / authorization
- Idempotency handling
- Card state machine transitions

### 1.2 Out of Scope (This Iteration)
- Card network integration (Mastercard/Visa live network)
- Kafka event stream validation (planned for Sprint 4)
- UI testing (no front-end component in Orion Train)
- Performance / load testing (planned for PI-2)

---

## 2. Test Strategy

### 2.1 Approach: Shift-Left + T-Shape

QA is involved **from specification review**, not just at the end of development. Key principles:

| Principle | Implementation |
|---|---|
| **Shift-Left** | QA participates in refinement sessions; test cases written before dev starts |
| **Mocking** | Flask mock server enables testing without real environment dependencies |
| **BDD** | Test scenarios written in plain English (Given/When/Then via RobotFramework) |
| **Black Box** | Functional API testing from the consumer perspective |
| **White Box** | Code path coverage analysis with dev team |

### 2.2 Test Levels

```
         ┌────────────────────────────┐
         │     E2E Tests (10%)        │  Full Travel Agency flows
         ├────────────────────────────┤
         │   Integration Tests (30%)  │  API + service interactions
         ├────────────────────────────┤
         │    Unit / API Tests (60%)  │  Individual endpoint contracts
         └────────────────────────────┘
```

---

## 3. Test Types

### 3.1 Functional Testing
- Happy path flows
- Boundary value analysis (spending limits, currency amounts)
- Equivalence partitioning (card schemes, currencies, merchant categories)

### 3.2 Negative / Error Testing
- Missing required fields
- Unsupported currencies
- Invalid state transitions
- Unauthorized access (401 scenarios)

### 3.3 Security / PCI-DSS Testing
- PAN masking verification in all API responses
- Full PAN detection scan
- OAuth2 token enforcement
- Scope validation

### 3.4 Regression Testing
- Full non-regression suite run on every Change Request (CR)
- Automated via GitHub Actions (simulates Jenkins CI/CD)
- Go/No-Go decision issued after regression completion

---

## 4. Entry / Exit Criteria

### 4.1 Entry Criteria
- API specification reviewed and accepted by QA
- Test environment (mock or dev) accessible
- Access token configured for test client

### 4.2 Exit Criteria (Go Criteria)
- 100% of smoke tests passing
- ≥ 95% of regression tests passing
- 0 open Critical or High severity PTRs
- PCI-DSS security tests: 100% passing
- Test report reviewed by PO and QA Lead

---

## 5. Defect Management (PTR Process)

See [PTR_PROCESS.md](PTR_PROCESS.md) for the full defect lifecycle.

**Severity definitions:**

| Severity | Definition | Example |
|---|---|---|
| **Critical** | Platform unusable / PCI violation | Full PAN in response |
| **High** | Major feature broken | Card issuance returns 500 |
| **Medium** | Feature partially broken | Single-use flag not enforced |
| **Low** | Minor issue / cosmetic | Wrong field name in error message |

---

## 6. SAFe / Agile Integration

| SAFe Event | QA Contribution |
|---|---|
| **PI Planning** | Define test objectives per Feature |
| **Iteration Review** | Demo automated test execution results |
| **System Demo** | E2E test run as live demo |
| **Inspect & Adapt** | Report test metrics, identify automation gaps |
| **Iteration Retrospective** | Share quality feedback |

---

## 7. Tools

| Tool | Purpose |
|---|---|
| RobotFramework 6.x | Test automation framework |
| Python 3.11 | Custom keyword libraries |
| Flask | Local mock server |
| GitHub Actions | CI/CD (mirrors Jenkins) |
| Postman | Manual API exploration |
| Splunk/Kibana | Log analysis & correlation |
| ALM Octane | Test management (Amadeus standard) |

---

*Outpayce R&D — Sophia Antipolis · Orion Train*
