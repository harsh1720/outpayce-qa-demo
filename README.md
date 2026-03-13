# 🧪 Outpayce Virtual Card Issuing Platform — QA Automation Suite

> **Interview Demo Project** — QA Engineer | Orion Train | Outpayce by Amadeus  
> Demonstrates: RobotFramework · Python · API Testing · SAFe/Agile · CI/CD · Microservices Testing

---

## 📌 Project Overview

This repository simulates the **QA Automation framework** for the **Orion Train** — the team inside Outpayce (Amadeus) responsible for building a cloud-native virtual card issuing platform used by Travel Agencies globally.

The platform issues virtual Mastercard/Visa cards to Travel Agencies who use them to pay their hotel, airline, and ground transport suppliers.

---

## 🏗️ Architecture Under Test

```
Travel Agency (Client)
        │
        ▼
┌──────────────────┐
│  Card Issuance   │  ◄── POST /v1/cards/issue
│  Microservice    │
└──────┬───────────┘
       │
       ▼
┌──────────────────┐     ┌──────────────────┐
│  Authorization   │────►│  Ledger Service  │
│  Service         │     │  (Balance Mgmt)  │
└──────────────────┘     └──────────────────┘
       │
       ▼
┌──────────────────┐
│  Card Network    │  (Mastercard / Visa)
│  Simulator       │
└──────────────────┘
```

---

## 📁 Repository Structure

```
outpayce-qa-demo/
├── tests/
│   ├── api/                    # API-level test suites (RobotFramework)
│   │   ├── card_issuance.robot
│   │   ├── authorization.robot
│   │   └── card_lifecycle.robot
│   ├── regression/             # Non-regression test repository
│   │   └── regression_suite.robot
│   └── e2e/                    # End-to-end travel agency flows
│       └── travel_agency_flow.robot
├── resources/
│   ├── keywords/               # Custom keyword libraries
│   │   ├── CardKeywords.py
│   │   └── AuthKeywords.py
│   ├── variables/
│   │   └── env_variables.robot
│   └── mock_server/
│       └── card_mock_server.py
├── reports/                    # Test execution reports (HTML)
├── dashboard/                  # Live QA Dashboard (HTML/JS)
│   └── index.html
├── docs/
│   ├── TEST_PLAN.md
│   └── PTR_PROCESS.md
├── .github/
│   └── workflows/
│       └── qa_pipeline.yml     # CI/CD pipeline
├── requirements.txt
└── README.md
```

---

## 🚀 Quick Start

### Prerequisites
```bash
pip install -r requirements.txt
```

### Run API Tests
```bash
robot --outputdir reports tests/api/
```

### Run Full Regression Suite
```bash
robot --outputdir reports tests/regression/
```

### Run End-to-End Flow
```bash
robot --outputdir reports tests/e2e/
```

### Start Mock Server (for local testing)
```bash
python resources/mock_server/card_mock_server.py
```

---

## 🧪 Test Coverage Matrix

| Feature | Manual | Automated | Status |
|---|---|---|---|
| Card Issuance (happy path) | ✅ | ✅ | Passing |
| Card Issuance (validation errors) | ✅ | ✅ | Passing |
| Authorization request | ✅ | ✅ | Passing |
| Card lifecycle (activate/suspend/cancel) | ✅ | ✅ | Passing |
| Multi-currency issuance | ✅ | ✅ | Passing |
| Spending limit enforcement | ✅ | ⚙️ | In Progress |
| Kafka event validation | ✅ | ⚙️ | In Progress |
| PCI-DSS data masking | ✅ | ✅ | Passing |

---

## 🔁 SAFe / Agile Context

This project follows **SAFe (Scaled Agile Framework)** practices:
- Tests are tracked in **Iterations** (2-week sprints)
- Non-regression suite updated per **Change Request (CR)** plan
- Defects tracked as **PTRs (Problem Tracking Records)**
- Quality gate: **Go/No-Go** decision issued before each release campaign

---

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| Test Framework | RobotFramework 6.x |
| Language | Python 3.11 |
| API Testing | RequestsLibrary + Postman |
| Mock Server | Flask (local simulation) |
| Log Analysis | Splunk/Kibana compatible output |
| CI/CD | GitHub Actions (simulates Jenkins) |
| Containerization | Docker |
| API Protocol | REST/JSON over HTTPS + OAuth2 |

---

## 📋 Test Plan Summary

See [`docs/TEST_PLAN.md`](docs/TEST_PLAN.md) for full test plan.

**Scope:** Functional, API, Regression, and Non-functional (performance baseline) testing of the virtual card issuing microservices.

**Strategy:** Shift-Left — QA involved from specification review. Black Box + White Box + Mocking.

---

## 🐛 PTR (Defect) Process

See [`docs/PTR_PROCESS.md`](docs/PTR_PROCESS.md) for the defect lifecycle.

---

## 📊 Live Dashboard

Open `dashboard/index.html` in your browser to see the **live QA metrics dashboard**.

---

*Built to demonstrate QA automation capabilities for the Outpayce Orion Train — Amadeus, Sophia Antipolis.*
