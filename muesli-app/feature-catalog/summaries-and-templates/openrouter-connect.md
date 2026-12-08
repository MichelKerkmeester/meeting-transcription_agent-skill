---
title: "Connect OpenRouter"
description: "The OpenRouter account row signs in through the browser or stores a manual API key for meeting summaries."
trigger_phrases:
  - "connect openrouter"
  - "openrouter account"
  - "openrouter api key"
  - "disconnect openrouter"
version: 1.0.0.0
---

# Connect OpenRouter

## 1. OVERVIEW

The OpenRouter account row signs in through the browser or stores a manual API key for meeting summaries.

A user meets it in the "Account" row of the "Meeting Summaries" section when OpenRouter is the summary backend.

---

## 2. HOW IT WORKS

"Connect OpenRouter" calls `signIn`. The manager starts a loopback server on an available port with a random callback path from `generateCallbackPath` and opens the authorization page in the browser. `callbackTimeoutSeconds` sets the wait for the callback.

The callback returns the authorization code through `parseCallbackRequest`. muesli shows "OpenRouter connected to muesli" and sends the code to `exchangeAuthorizationCode`, which returns an `OpenRouterCredential`. `OpenRouterCredentialStore` saves the key through `CredentialFileMigration`, which writes it to the Keychain.

"Enter API key manually" stores a typed key with `storeManualAPIKey`. `resolvedAPIKey` reads the `OPENROUTER_API_KEY` environment variable first, then the saved credential, then the key saved in the app config. "Manage key" opens the key page at OpenRouter. "Disconnect" removes only the local copy.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/open-router-auth-manager.swift` | Shared | line 110: OpenRouterAuthManager runs the sign-in, key exchange and credential storage |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Connect OpenRouter" and "Enter API key manually" controls in the "Account" row |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Starts the sign-in, stores the manual key and handles disconnect |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/open-router-auth-tests.swift` | Automated test | Checks PKCE, the callback path, the authorization URL and the callback parser |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/openrouter-connect.md`
- Origin: upstream

Related references:
- [chatgpt-sign-in.md](chatgpt-sign-in.md) - Connects a ChatGPT account instead
- [summary-backend.md](summary-backend.md) - Chooses OpenRouter as the summary service
