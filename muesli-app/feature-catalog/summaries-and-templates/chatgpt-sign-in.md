---
title: "Sign in with ChatGPT"
description: "The account row in Settings signs in to a ChatGPT account and makes it the summary backend."
trigger_phrases:
  - "sign in with chatgpt"
  - "chatgpt account"
  - "chatgpt sign out"
  - "chatgpt oauth"
version: 1.0.0.0
---

# Sign in with ChatGPT

## 1. OVERVIEW

The account row in Settings signs in to a ChatGPT account and makes it the summary backend.

A user meets it in the "Account" row of the "Meeting Summaries" section when ChatGPT is the summary backend.

---

## 2. HOW IT WORKS

The "Sign in with ChatGPT" button calls `signIn`. The manager creates a PKCE verifier and challenge with `generatePKCE` and opens the authorization page in the browser with `buildAuthorizationURL`.

muesli starts a local callback listener for the browser and stops waiting after `callbackTimeoutSeconds`. The authorization URL names `redirectURI` as the return address. muesli checks the returned state and sends the code through `exchangeCodeForTokens`. `CredentialFileMigration` stores the tokens in the Keychain. The browser shows "Signed in to muesli".

`validAccessToken` refreshes a token that has expired or is about to expire. "Sign Out" calls `signOut` and deletes the stored tokens. The Settings account control selects ChatGPT as the summary backend after a successful sign-in. Signing out moves summaries to OpenAI.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/chatgpt-auth-manager.swift` | Shared | line 34: ChatGPTAuthManager runs the sign-in, token refresh and sign-out |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Sign in with ChatGPT" and "Sign Out" controls in the "Account" row |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Starts the sign-in, selects ChatGPT as the backend and handles sign-out |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/chatgpt-auth-tests.swift` | Automated test | Checks PKCE, state, the authorization URL and account ID parsing |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/chatgpt-sign-in.md`
- Origin: upstream

Related references:
- [summary-backend.md](summary-backend.md) - Chooses ChatGPT as the summary service
- [openrouter-connect.md](openrouter-connect.md) - Connects another hosted account
