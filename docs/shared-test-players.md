# Shared multiplayer test players

Twenty fixed email/password accounts are provisioned once, with UIDs
`promptd-shared-01` through `promptd-shared-20`. Their credentials are kept in
server-only Firestore documents, not Git, app assets, or local configuration.
No token-signing IAM grant is required. Existing personal accounts and the
previous unused token-based pool are unchanged.

The normal development account must be in `promptdTestPool/access`. The existing
37-account allowlist remains in use; new sign-ups are not automatically added.

`managePromptdSharedPlayers` reserves 4–8 available accounts atomically, continuing
from a persistent round-robin cursor. Busy accounts are skipped. Repeated requests
reuse the same reservation, and resume preserves the original player order even
when the allocation wraps around player 20. The switcher signs in normally with
email/password. It renews the reservation every minute. Finish testing releases
it; abandoned reservations expire after 30 minutes.

This is a cooperative shared test pool, not private accounts per teammate.
Decks/photos remain with an account. Fixed credentials are not rotated, and no
existing Firebase sessions or custom claims are changed. A new reservation
requires a fresh login: old ID tokens and refreshes retain their original
`auth_time` and fail the Firestore/gameplay reservation checks.

Shared test photo uploads use `managePromptdSharedMedia`, which checks the current
reservation and account-owned paths on the server. It checks again after upload
and removes the new object if the reservation ended. Normal users retain their
existing upload flow. Storage rules still deny stale sessions; no rule was
weakened to bypass the missing cross-service permission.

## Administrator tools

- `tool/provision-shared-test-players.cjs`: one-time creation using an existing
  administrator Firebase CLI login selected by `SOCIALDECK_ADMIN_EMAIL`.
  Does not overwrite existing accounts or credentials.
- `tool/test-shared-pool-live.cjs`: explicit live smoke test, using a private
  roster specified by `SOCIALDECK_TEST_ACCOUNTS_FILE`; reserves 8+8+4 accounts,
  tests sign-in/uploads/reassignment, cleans up and releases the reservations.
- The older `provision-test-pool.cjs` and custom-token module are retained but
  are not used by the default switcher.

Verified: 145 backend tests, 326 Flutter tests (one optional live-AI test skipped),
41 Firestore/Storage rule tests, and a successful Android debug build. The online
smoke test passed 8+8+4 allocation, pool exhaustion, email/password sign-in, deck
saving, server-checked photo upload/download, release/reassignment, stale-session
denial and gameplay callable access. All 20 accounts were released afterward.
