"""
card_mock_server.py
===================
Local Flask mock server simulating the Outpayce Orion virtual card issuing platform.
Allows QA tests to run without connecting to a real environment.

Start with: python card_mock_server.py
Server runs on: http://localhost:8080

Orion Train | Outpayce by Amadeus
"""

from flask import Flask, request, jsonify
import uuid
import re
from datetime import datetime, timedelta
from functools import wraps

app = Flask(__name__)

# ─────────────────────────────────────────────────────────────
# In-memory data store (simulates the card database)
# ─────────────────────────────────────────────────────────────
cards_db = {}
authorizations_db = {}
transactions_db = {}

SUPPORTED_CURRENCIES = {
    "EUR", "USD", "GBP", "CHF", "JPY", "AUD", "CAD", "SGD",
    "HKD", "NOK", "SEK", "DKK", "NZD", "ZAR", "BRL", "MXN",
    "AED", "SAR", "QAR", "KWD", "BHD", "OMR", "JOD", "INR",
    "THB", "MYR", "IDR", "PHP", "KRW", "TWD", "TRY", "PLN",
    "CZK", "HUF", "RON", "BGN", "ILS", "EGP", "MAD", "CNY",
    "VND", "HRK", "ISK",
}

# ─────────────────────────────────────────────────────────────
# Auth Middleware
# ─────────────────────────────────────────────────────────────

def require_auth(f):
    """Validates Bearer token is present."""
    @wraps(f)
    def decorated(*args, **kwargs):
        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return jsonify({
                "errorCode": "UNAUTHORIZED",
                "message": "Missing or invalid Authorization header"
            }), 401
        return f(*args, **kwargs)
    return decorated

# ─────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────

def mask_pan(full_pan: str) -> str:
    """Masks a PAN per PCI-DSS: XXXXXX******XXXX"""
    return f"{full_pan[:6]}{'*' * 6}{full_pan[-4:]}"

def generate_fake_pan(scheme: str) -> str:
    """Generates a fake PAN for testing (not a real card number)."""
    prefix = "5100" if scheme == "MASTERCARD" else "4111"
    middle = "".join([str(uuid.uuid4().int % 10) for _ in range(8)])
    return prefix + middle + "0000"

def generate_expiry(months: int) -> str:
    expiry = datetime.now() + timedelta(days=30 * months)
    return expiry.strftime("%m/%y")

# ─────────────────────────────────────────────────────────────
# Card Issuance Endpoints
# ─────────────────────────────────────────────────────────────

@app.route("/v1/cards/issue", methods=["POST"])
@require_auth
def issue_card():
    """POST /v1/cards/issue — Issue a new virtual card."""
    body = request.json or {}

    # Validation
    if not body.get("agencyId"):
        return jsonify({
            "errorCode": "MISSING_REQUIRED_FIELD",
            "message": "agencyId is required",
            "field": "agencyId"
        }), 400

    currency = body.get("currency", "EUR")
    if currency not in SUPPORTED_CURRENCIES:
        return jsonify({
            "errorCode": "UNSUPPORTED_CURRENCY",
            "message": f"Currency '{currency}' is not supported",
            "supportedCurrencies": list(SUPPORTED_CURRENCIES)[:10]
        }), 422

    spending_limit = body.get("spendingLimit", 0)
    if not spending_limit or float(spending_limit) <= 0:
        return jsonify({
            "errorCode": "INVALID_SPENDING_LIMIT",
            "message": "spendingLimit must be greater than 0"
        }), 422

    # Generate card
    card_id = f"CRD-{uuid.uuid4().hex[:12].upper()}"
    scheme = body.get("cardScheme", "MASTERCARD")
    full_pan = generate_fake_pan(scheme)
    expiry_months = int(body.get("expiryMonths", 6))

    card = {
        "cardId": card_id,
        "agencyId": body["agencyId"],
        "currency": currency,
        "spendingLimit": float(spending_limit),
        "availableBalance": float(spending_limit),
        "cardScheme": scheme,
        "maskedPan": mask_pan(full_pan),
        "expiryDate": generate_expiry(expiry_months),
        "status": "ACTIVE",
        "singleUse": body.get("singleUse", False),
        "purpose": body.get("purpose", "GENERAL"),
        "createdAt": datetime.utcnow().isoformat() + "Z",
        "metadata": body.get("metadata", {}),
    }

    cards_db[card_id] = card
    print(f"[ORION-MOCK] Card issued: {card_id} | {currency} {spending_limit} | {scheme}")

    return jsonify(card), 201


@app.route("/v1/cards/<card_id>", methods=["GET"])
@require_auth
def get_card(card_id):
    """GET /v1/cards/{cardId} — Retrieve card details."""
    card = cards_db.get(card_id)
    if not card:
        return jsonify({
            "errorCode": "CARD_NOT_FOUND",
            "message": f"Card {card_id} not found"
        }), 404
    return jsonify(card), 200


@app.route("/v1/cards/<card_id>/status", methods=["PATCH"])
@require_auth
def update_card_status(card_id):
    """PATCH /v1/cards/{cardId}/status — Update card status."""
    card = cards_db.get(card_id)
    if not card:
        return jsonify({"errorCode": "CARD_NOT_FOUND"}), 404

    body = request.json or {}
    new_status = body.get("status")

    # State machine validation
    current_status = card["status"]
    valid_transitions = {
        "ACTIVE": ["SUSPENDED", "CANCELLED"],
        "SUSPENDED": ["ACTIVE", "CANCELLED"],
        "CANCELLED": [],   # Terminal state — no transitions allowed
        "USED": [],        # Terminal state
    }

    if new_status not in valid_transitions.get(current_status, []):
        return jsonify({
            "errorCode": "INVALID_STATE_TRANSITION",
            "message": f"Cannot transition from {current_status} to {new_status}",
            "currentStatus": current_status,
            "requestedStatus": new_status,
        }), 422

    card["status"] = new_status
    card["statusUpdatedAt"] = datetime.utcnow().isoformat() + "Z"
    card["statusReason"] = body.get("reason", "")
    print(f"[ORION-MOCK] Card {card_id}: {current_status} → {new_status}")

    return jsonify(card), 200


# ─────────────────────────────────────────────────────────────
# Authorization Endpoints
# ─────────────────────────────────────────────────────────────

@app.route("/v1/authorizations", methods=["POST"])
@require_auth
def authorize():
    """POST /v1/authorizations — Process an authorization request."""
    body = request.json or {}
    request_id = request.headers.get("X-Request-Id", str(uuid.uuid4()))

    # Idempotency: return cached result for same X-Request-Id
    if request_id in authorizations_db:
        cached = authorizations_db[request_id]
        print(f"[ORION-MOCK] Idempotent auth returned for {request_id}")
        return jsonify(cached), 200

    card_id = body.get("cardId")
    card = cards_db.get(card_id)

    if not card:
        return jsonify({
            "decision": "DECLINED",
            "declineReason": "CARD_NOT_FOUND",
        }), 200

    # Status checks
    if card["status"] == "SUSPENDED":
        return jsonify({"decision": "DECLINED", "declineReason": "CARD_SUSPENDED"}), 200
    if card["status"] == "CANCELLED":
        return jsonify({"decision": "DECLINED", "declineReason": "CARD_CANCELLED"}), 200
    if card["status"] == "USED":
        return jsonify({"decision": "DECLINED", "declineReason": "CARD_SINGLE_USE_EXHAUSTED"}), 200

    # Currency check
    if body.get("currency") != card["currency"]:
        return jsonify({"decision": "DECLINED", "declineReason": "CURRENCY_MISMATCH"}), 200

    # Spending limit check
    amount = float(body.get("amount", 0))
    if amount > card["availableBalance"]:
        return jsonify({
            "decision": "DECLINED",
            "declineReason": "INSUFFICIENT_FUNDS",
            "requestedAmount": amount,
            "availableBalance": card["availableBalance"],
        }), 200

    # Approve
    auth_code = f"AUTH-{uuid.uuid4().hex[:8].upper()}"
    auth_record = {
        "decision": "APPROVED",
        "authorizationCode": auth_code,
        "cardId": card_id,
        "amount": amount,
        "currency": card["currency"],
        "merchantId": body.get("merchantId"),
        "merchantCategory": body.get("merchantCategory"),
        "timestamp": datetime.utcnow().isoformat() + "Z",
        "status": "AUTHORIZED",
    }

    authorizations_db[request_id] = auth_record
    authorizations_db[auth_code] = auth_record

    # Reserve funds
    card["availableBalance"] -= amount

    # Handle single-use cards
    if card.get("singleUse"):
        card["status"] = "USED"

    print(f"[ORION-MOCK] Auth APPROVED: {auth_code} | {amount} {card['currency']} | Card: {card_id}")
    return jsonify(auth_record), 200


@app.route("/v1/authorizations/<auth_code>/capture", methods=["POST"])
@require_auth
def capture(auth_code):
    """POST /v1/authorizations/{authCode}/capture — Capture/finalize an authorization."""
    auth = authorizations_db.get(auth_code)
    if not auth:
        return jsonify({"errorCode": "AUTHORIZATION_NOT_FOUND"}), 404

    body = request.json or {}
    final_amount = float(body.get("finalAmount", auth["amount"]))
    pre_auth_amount = auth["amount"]

    released_amount = max(0, pre_auth_amount - final_amount)

    # Restore released funds to card
    if released_amount > 0:
        card = cards_db.get(auth["cardId"])
        if card:
            card["availableBalance"] += released_amount

    txn_id = f"TXN-{uuid.uuid4().hex[:10].upper()}"
    transaction = {
        "transactionId": txn_id,
        "authorizationCode": auth_code,
        "cardId": auth["cardId"],
        "amount": final_amount,
        "capturedAmount": final_amount,
        "releasedAmount": released_amount,
        "currency": auth["currency"],
        "status": "SETTLED",
        "merchantId": auth.get("merchantId"),
        "capturedAt": datetime.utcnow().isoformat() + "Z",
    }

    transactions_db[txn_id] = transaction
    auth["status"] = "CAPTURED"

    print(f"[ORION-MOCK] Captured: {txn_id} | {final_amount} | Released: {released_amount}")
    return jsonify(transaction), 200


# ─────────────────────────────────────────────────────────────
# Transaction Endpoints
# ─────────────────────────────────────────────────────────────

@app.route("/v1/transactions/<txn_id>", methods=["GET"])
@require_auth
def get_transaction(txn_id):
    """GET /v1/transactions/{txnId} — Retrieve transaction details."""
    txn = transactions_db.get(txn_id)
    if not txn:
        return jsonify({"errorCode": "TRANSACTION_NOT_FOUND"}), 404
    return jsonify(txn), 200


# ─────────────────────────────────────────────────────────────
# Health Check
# ─────────────────────────────────────────────────────────────

@app.route("/health", methods=["GET"])
def health():
    return jsonify({
        "status": "UP",
        "service": "Outpayce Orion Mock Server",
        "version": "1.0.0",
        "cards_in_memory": len(cards_db),
        "authorizations_in_memory": len(authorizations_db),
        "timestamp": datetime.utcnow().isoformat() + "Z",
    }), 200


if __name__ == "__main__":
    print("=" * 60)
    print("  🏦 Outpayce Orion Virtual Card Mock Server")
    print("  Orion Train | QA Automation Demo")
    print("=" * 60)
    print("  Base URL: http://localhost:8080")
    print("  Health:   http://localhost:8080/health")
    print("  Issue:    POST /v1/cards/issue")
    print("  Auth:     POST /v1/authorizations")
    print("=" * 60)
    app.run(host="0.0.0.0", port=8080, debug=True)
