---
title: "MUE-098 -- Custom LLM endpoint"
description: "This scenario checks Custom LLM endpoint for MUE-098: the Custom LLM rows appear in Meeting Summaries and the API Format choice swaps the endpoint and key placeholders"
version: 1.0.0.0
---

# MUE-098 -- Custom LLM endpoint

---

## 1. OVERVIEW

This scenario checks the rows that **Custom LLM** adds to **Meeting Summaries** and how **API Format** changes the placeholders of **Endpoint** and **API Key**. It also adds one header row and removes it again. Sending notes to a server is not tested here, because that needs a server the user runs, which the blocker names.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- **Custom LLM** holds no endpoint, no model and no key, so its fields show their placeholders.
- The service named in the **Summary backend** pop-up is written down for Undo.

- Feature ID: MUE-098
- Feature Name: Custom LLM endpoint
- Scenario Objective: The **Custom LLM** rows appear, a header row can be added and removed and **Anthropic Messages** swaps both placeholders.
- Exact Prompt: `I want to point meeting notes at my own OpenAI-compatible server and see the fields I must fill.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **Meetings** at the top of the Settings window.
3. Click the **Summary backend** pop-up and choose **Custom LLM**.
4. Read the rows from **API Format** down to **Model**.
5. Click **HTTPS setup** and read the note under it.
6. Click **Add Header**.
7. Click the trash button beside the new fields, whose help reads **Remove header**.
8. Click the **API Format** pop-up and choose **Anthropic Messages**.

### Expected Signals

- Step 3: **API Format** appears in the first row under **Summary backend** and shows `OpenAI-compatible`.
- Step 4: **Endpoint** is empty with the placeholder `http://localhost:8080/v1` and **API Key** is empty with the placeholder `Optional for local servers`. The rows **API Key Command**, **Headers** and **Model** are there too.
- Step 5: the note asks for HTTPS with a certificate trusted by the Mac and names a reverse proxy such as Caddy.
- Step 6: two empty fields appear with the placeholders `Header name` and `Value`.
- Step 7: the two fields are gone.
- Step 8: **Endpoint** now shows the placeholder `https://api.anthropic.com` and **API Key** shows `Required for Anthropic API`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the six Custom LLM rows appear, a header row can be added and removed and **Anthropic Messages** swaps both placeholders
- FAIL when a Custom LLM row is missing, **Add Header** adds no field or the placeholders keep the OpenAI values after choosing **Anthropic Messages**

### Failure Triage

1. Check that **Endpoint** and **API Key** are empty, because a saved value hides its placeholder.
2. Choose another service in **Summary backend** and back to **Custom LLM**, then read the rows again.
3. Open **HTTPS setup** again and check whether the note mentions a trusted certificate.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a Custom LLM endpoint or key is already saved, so the empty placeholders do not show.
- Undo: remove any header row you added with its trash button, choose **OpenAI-compatible** in the **API Format** pop-up and choose the noted service in the **Summary backend** pop-up.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/custom-llm-endpoint.md`](../../feature-catalog/summaries-and-templates/custom-llm-endpoint.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-098
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/custom-llm-endpoint.md`
