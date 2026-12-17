# MAKSAAB Product Specification v1.0

## Product
MAKSAAB (مكسب) is an Iraq-first Arabic rewards platform. Slogan: "وقتك له قيمة".

## Brand
- Obsidian: #080D16
- Midnight navy: #101B2D
- Navy card: #17243A
- Emerald: #10B981
- Deep emerald: #047857
- Mint: #6EE7B7
- Gold accent: #F4C76B
- Typography: Tajawal for UI, Reem Kufi for display headings.
- Layout: RTL; Arabic-first.

## Commercial assumptions
- Initial market: Iraq only.
- Display currency: USD and its IQD equivalent.
- FX rate must be admin-managed, timestamped and auditable; never hardcode a live rate.
- Minimum withdrawal request: 10,000 IQD equivalent.
- Target split: 30% user / 70% platform from net distributable revenue only. This is a configurable business target, not a guaranteed reward rate.
- No task may be listed with a cash reward until the provider permits cash incentives in Iraq and confirms the expected publisher payout.

## MVP user features
1. Phone authentication.
2. Profile and account status.
3. Home dashboard with available, pending and lifetime earnings.
4. Task catalog with provider, eligibility, reward, instructions and status.
5. Task completion status driven by verified server callbacks.
6. Wallet ledger and withdrawal requests.
7. Supported payout methods only after written commercial approval.
8. Referral program only after fraud controls and funded referral budget exist.
9. Help and notifications.

## Admin features
- User lookup, block/unblock with audit trail.
- Task/provider configuration and Iraq eligibility controls.
- Provider callback logs and reconciliation.
- Wallet ledger review.
- Withdrawal review and status transitions.
- FX rate management with effective timestamp.
- Financial reports: gross provider revenue, reversals, fees, user share, platform share, payable liabilities.
- Admin actions require role-based access and audit records.

## Financial invariants
- Store money as integer micro-USD or integer IQD minor units; never floating point.
- Ledger is append-only and references are unique/idempotent.
- Pending rewards are liabilities but are not withdrawable.
- A provider callback must pass signature verification, provider mapping, event uniqueness, amount bounds and country eligibility.
- Reversals create compensating ledger entries; never edit historic ledger rows.
- Withdrawal requests reserve available funds atomically.
- Reconcile provider revenue before distributing rewards.
- Clearly distinguish demo data from real payable balances.

## Advertising and offers policy
- Do not use AdMob or another network for direct cash rewards unless its written policy expressly permits the exact incentive and payout model.
- Google AdMob rewarded-ad incentives must not be represented as cash payouts; only compliant in-app rewards may be used.
- Prefer offerwalls/survey providers with explicit cash-reward permission and Iraq coverage.
- No incentivized ad clicks, installs or actions outside provider terms.
- Maintain provider-specific postback signature verification and fraud controls.

## Release gates
- Auth and account recovery tested.
- All task callbacks verified and idempotent.
- Ledger concurrency and duplicate-event tests pass.
- Withdrawal reservation and rejection/refund tests pass.
- Provider Iraq availability and cash incentive terms documented.
- Payout provider contract and production credentials approved.
- Privacy policy, terms, support process and local legal review completed.
- No secrets or production keys committed.
- Build, static analysis and device tests pass.
