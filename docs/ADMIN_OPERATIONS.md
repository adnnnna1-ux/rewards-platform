# MAKSAAB Admin Operations

These endpoints are server-to-server operations. Never put `ADMIN_API_KEY` in the Android app, a public website, screenshots, or source control.

## Required server configuration

- Set `ADMIN_API_KEY` to a randomly generated secret with at least 32 characters.
- Keep the value in the hosting provider's secret manager.
- If it is missing or shorter than 32 characters, all admin requests are denied.
- Apply `server/schema.sql` to the PostgreSQL database before starting the updated server.

## Read current currency settings

```bash
curl -H "x-admin-key: $ADMIN_API_KEY" \
  "$API_URL/admin/settings"
```

## Update USD to IQD exchange rate

The value is IQD for one USD. Accepted range: 500–10,000 IQD. The minimum withdrawal remains 10,000 IQD.

```bash
curl -X POST -H "content-type: application/json" \
  -H "x-admin-key: $ADMIN_API_KEY" \
  -d '{"usdToIqd":1300}' \
  "$API_URL/admin/settings/exchange-rate"
```

Use the rate approved by the business operator; 1,300 is only the initial development value, not a live market quote.

## Review withdrawal requests

- `GET /admin/withdrawals?status=pending`
- `POST /admin/withdrawals/{id}/approve`
- `POST /admin/withdrawals/{id}/paid`
- `POST /admin/withdrawals/{id}/reject` with optional JSON body `{"note":"reason"}`

A rejection returns the reserved amount to the user's wallet in the same database transaction. Mark a request paid only after the transfer has actually been completed and reconciled.

## Manage users

- `POST /admin/users/{id}/block`
- `POST /admin/users/{id}/unblock`

## Enable withdrawal methods

By default, all five withdrawal methods are disabled on both the server and app. Only add a method to `ENABLED_WITHDRAW_METHODS` (comma-separated: `asiacell,zain,zaincash,asiahawala,googleplay`) after its real payout agreement, process, reconciliation, and device-level tests are complete.

## Important operational restrictions

- No payment provider is integrated by these endpoints. Approval and marking paid are manual admin actions, not automatic transfers.
- Do not advertise any withdrawal method as instantly available until a provider agreement, payout process, reconciliation, and device-level tests are complete.
- The app does not grant cash for AdMob rewarded ads. Cash tasks must remain unavailable until an offer provider explicitly approves Iraq and cash incentives.
- The displayed 25% (`USER_SHARE_PERCENT=25` default) is a target share of distributable net revenue, not a guaranteed earning rate or a share of gross advertiser spend.
