# MAKSAAB Product Specification v1.1

## Product
MAKSAAB (مكسب) is an Iraq-first Arabic rewards platform. Slogan: "وقتك له قيمة".

## Brand and accessibility
- Primary identity: Azure blue with gold reward accents.
- Suggested palette: azure #168BFF, deep azure #0756A8, pale blue #EAF4FF, reward gold #F5C451.
- Typography: Reem Kufi for headings and Tajawal for body/UI text.
- Complete right-to-left layout for Arabic.
- Support both light and dark themes, with a user-selectable/system theme preference.
- Accept Arabic-Indic and Western digits in phone, amount and destination inputs; normalize to Western digits before validation/API calls.

## Commercial assumptions
- Initial market: Iraq only.
- Display currency: USD with IQD equivalent.
- FX rate must be admin-managed, timestamped and auditable; never hardcode a live rate.
- Minimum withdrawal: 10,000 IQD equivalent, calculated from the current server-managed FX rate.
- Target user share: 25% of net distributable revenue only. This is a configurable business rule, not a guaranteed reward rate or 25% of gross provider revenue.
- No task may be listed with a cash reward until the provider permits cash incentives in Iraq and confirms the expected publisher payout.

## User experience

### 1. Sign-in
- Authenticate using an Iraqi mobile number and SMS one-time verification code.
- Support +964 and local Iraqi number formats, with Arabic or Western digits.
- Normalize and validate numbers on the server; apply OTP expiry, retry limits and rate limiting.
- Never treat a client-side phone check as authentication.

### 2. Home
- Show available, pending and lifetime earnings separately.
- Feature a balance card with an eight-pointed star motif as the distinctive visual element.
- Show progress toward the minimum withdrawal threshold.
- Show the latest wallet ledger movements.
- The client must refresh the balance from the authenticated server response; never optimistically credit rewards.

### 3. Tasks
- Rewarded-ad task displays the daily limit and remaining count.
- After an ad completes, wait for verified server confirmation before showing any new balance.
- Do not credit a reward merely because the ad SDK reports completion.
- App installs and surveys remain visibly marked "قريباً" until an approved provider is configured and tested for Iraq.
- Do not offer cash incentives through AdMob unless the exact model is expressly permitted by current written policy.

### 4. Withdrawals
- Display these requested methods: Asiacell, Zain, Zain Cash, Asia Hawala and Google Play.
- Each method must remain unavailable/disabled until its real payout route, eligibility, commercial terms and operational process are configured and tested.
- Validate amount, minimum threshold, method-specific destination format and account ownership where supported.
- Show a confirmation summary before submission.
- Submit to the server; reserve the balance atomically and show request status/history (pending, approved, paid, rejected).
- A rejected request must create a compensating ledger entry and restore the reserved balance.
- Do not claim that a payout has been sent until the operator confirms it.

### 5. Account
- Explain the user's 25% share as a share of net distributable revenue, after provider reversals, fees and other agreed deductions; it is not 25% of gross revenue and is not guaranteed.
- Show the rules, eligibility and withdrawal conditions in plain Arabic.
- Provide secure sign-out.

## Security and financial integrity
- Store access/refresh tokens using platform-backed encrypted secure storage; never plain preferences.
- Refresh tokens automatically with rotation/revocation handling; clear the session on unrecoverable refresh failure.
- Server is the sole authority for balances, rewards, ledger entries, withdrawal reservations and payout statuses.
- Use append-only, idempotent ledger entries; duplicate provider callbacks must not double-credit.
- Verify provider signatures, event uniqueness, amount bounds and Iraq eligibility.
- Store money as integer micro-USD or integer IQD minor units; never floating point.
- Pending rewards are not withdrawable.
- Reconcile provider revenue before distributing rewards.
- Clearly distinguish demo data from real payable balances.

## Admin features
- User lookup, block/unblock with audit trail.
- Task/provider configuration and Iraq eligibility controls.
- Provider callback logs and reconciliation.
- Wallet ledger review.
- Withdrawal review and status transitions.
- FX rate management with effective timestamp.
- Financial reports: gross provider revenue, reversals, fees, user share, platform share and payable liabilities.
- Admin actions require role-based access and audit records.

## Release gates
- SMS authentication, OTP expiry, retry limits and recovery tested.
- Secure token storage and refresh rotation tested on real Android devices.
- Both themes and RTL verified on multiple screen sizes.
- Eight-pointed star balance card, progress indicator and ledger verified.
- Reward completion is credited only after server confirmation.
- Every payout method remains disabled until its route and eligibility are proven.
- Ledger concurrency, duplicate-event, withdrawal reservation and refund tests pass.
- Provider Iraq availability and cash incentive terms documented.
- Privacy policy, terms, support process and local legal review completed.
- No secrets or production keys committed.
- Build, static analysis and real-device tests pass.
