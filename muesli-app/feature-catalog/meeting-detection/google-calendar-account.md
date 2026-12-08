---
title: "Google Calendar account"
description: "The Google Calendar account layer signs in with OAuth and keeps access and refresh tokens in the credential vault."
trigger_phrases:
  - "google calendar account"
  - "connect google calendar"
  - "google calendar sign in"
  - "google oauth calendar"
version: 1.0.0.0
---

# Google Calendar account

## 1. OVERVIEW

The Google Calendar account layer signs in with OAuth and keeps access and refresh tokens in the credential vault.

No view or command in the app calls `signIn`, so a person cannot connect a Google account from the interface.

---

## 2. HOW IT WORKS

`load` on `GoogleCalendarCredentials` reads `google-oauth.json` from the app bundle first, then a development copy in the user config folder. The file supplies `client_id`, `client_secret` and `verified`. Without that file `isAvailable` is false and `signIn` throws the error "Google Calendar credentials not configured".

`signIn` makes a PKCE verifier and challenge, starts a loopback listener on the port in `redirectURI`, opens the Google authorization page and waits for the redirect for `callbackTimeoutSeconds`. The request asks for `scopes`, the read-only calendar events scope. The manager compares the returned state with the expected value and answers the browser with "Sign-in failed" on a mismatch. A valid code leads to the token exchange and to a page that reads "Google Calendar connected".

Tokens go to `CredentialFileMigration` under `access_token`, `refresh_token` and `expires_at`, and the older `google-calendar-auth.json` file is migrated into the vault. `validAccessToken` returns the stored token while it is still valid and refreshes an expired one. Without a readable `expires_at` it returns the stored token as it is. `signOut` deletes the stored tokens. `isVerified` reports the `verified` flag of the credentials.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/google-calendar-auth-manager.swift` | Shared | line 35: GoogleCalendarAuthManager runs the sign-in, the refresh and the token storage |
| `native/muesli-native/sources/muesli-native-app/google-calendar-credentials.swift` | Shared | line 6: GoogleCalendarCredentials loads the client values from the bundled file |
| `native/muesli-native/sources/muesli-native-app/google-calendar-client.swift` | Shared | line 92: GoogleCalendarClient reads calendar events with the access token |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/credential-migration-tests.swift` | Automated test | Checks that the stored Google tokens migrate into the vault and that sign out removes them |
| `native/muesli-native/tests/muesli-tests/google-calendar-tests.swift` | Automated test | Checks the event parsing and the merge with the macOS calendar events |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/google-calendar-account.md`
- Origin: upstream

Related references:
- [calendar-access.md](calendar-access.md) - Grants macOS calendar access, which the app's calendar list uses
- [calendar-monitor.md](calendar-monitor.md) - Builds the calendar event list the meeting features read
