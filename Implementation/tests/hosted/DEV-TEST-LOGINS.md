# DEV test logins (synthetic, DEV only)

Phone numbers in the NANP **555-01xx range reserved for fiction** (the phone equivalent of `.invalid`, rule 59),
configured on the DEV project as Supabase `sms_test_otp` pairs. **No SMS is ever sent**: the code below is accepted for
that number only, until `sms_test_otp_valid_until` (2027-02-02T02:28:54+00:00). These are DEV test values,
not credentials for anything real; never configure them on a beta or production project (the beta spec forbids test
OTPs).

| Number | Code | Use |
|---|---|---|
| `+15555550100` | `123456` | **reserved for tests** — `account_provisioning.sh` deletes and recreates this account on every run |
| `+15555550101` | `654321` | free for manual testing |
| `+15555550102` | `111111` | free for manual testing |

Sign in on the app's account step with **phone**, enter the number, then the code. The first sign-in creates the
account; it then goes through the normal onboarding (jurisdiction, date of birth, profile, photo, location).
