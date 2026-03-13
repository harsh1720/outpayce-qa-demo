# PTR Process — Problem Tracking Records

**Team:** Orion Train | Outpayce by Amadeus  
**Standard:** ISTQB Defect Management · SAFe

---

## What is a PTR?

A **Problem Tracking Record (PTR)** is Amadeus's internal term for a defect/bug report. PTRs are the formal mechanism for communicating quality issues from QA to Development.

---

## PTR Lifecycle

```
  [FOUND by QA]
       │
       ▼
  ┌─────────┐     Duplicate/Not    ┌───────────┐
  │  OPEN   │────── a Bug ────────►│  CLOSED   │
  └────┬────┘                      └───────────┘
       │ Assigned to Dev
       ▼
  ┌─────────┐
  │  IN     │  Developer investigates and fixes
  │ PROGRESS│
  └────┬────┘
       │ Fix ready for QA verification
       ▼
  ┌─────────┐     Verified    ┌────────────┐
  │  FIXED  │────────────────►│  VERIFIED  │──► CLOSED
  └────┬────┘                 └────────────┘
       │ Not fixed / regression
       ▼
  ┌─────────┐
  │REOPENED │──── Back to IN PROGRESS
  └─────────┘
```

---

## PTR Template

```
PTR ID:         PTR-ORION-XXXX
Title:          [Short, descriptive title]
Severity:       Critical | High | Medium | Low
Priority:       P1 | P2 | P3 | P4
Reporter:       [QA Engineer name]
Date Found:     YYYY-MM-DD
Build/Version:  orion-api-v1.x.x
Environment:    dev | staging

DESCRIPTION
-----------
[Clear description of the defect]

STEPS TO REPRODUCE
------------------
1. 
2. 
3. 

EXPECTED RESULT
---------------
[What should happen]

ACTUAL RESULT
-------------
[What actually happened]

EVIDENCE
--------
- Request payload: [paste JSON]
- Response received: [paste JSON]
- Correlation ID: [X-Correlation-Id header value]
- Splunk query: [index=orion correlation_id="..."]
- Screenshot/Log: [attach or link]

IMPACT
------
[Business impact and affected test cases]
```

---

## Severity vs Priority Matrix

|  | P1 (Immediate) | P2 (This Sprint) | P3 (Next Sprint) | P4 (Backlog) |
|---|---|---|---|---|
| **Critical** | ✅ Fix in 24h | — | — | — |
| **High** | ✅ Fix in 48h | ✅ | — | — |
| **Medium** | — | ✅ | ✅ | — |
| **Low** | — | — | ✅ | ✅ |

---

## QA Responsibilities in PTR Process

1. **Document** — Complete PTR template with all required evidence
2. **Assign** — Route to the correct developer / squad
3. **Provide context** — Share Splunk correlation ID for log tracing
4. **Verify fix** — Re-run failed test case(s) after fix is deployed
5. **Close or reopen** — Based on verification result
6. **Track** — Report open PTR count in Iteration Review

---

*Outpayce R&D — Orion Train — QA Chapter*
