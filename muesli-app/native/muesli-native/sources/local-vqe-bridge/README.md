---
title: "LocalVQE Bridge: Dynamic C Bindings for LocalVQE"
description: "C bridge that loads the LocalVQE dynamic library at runtime and exposes create, reset, process and metadata calls to Swift."
trigger_phrases:
  - "local vqe bridge"
  - "localvqe c wrapper"
  - "dynamic library symbol loading"
version: 1.0.0.0
---

# LocalVQE Bridge: Dynamic C Bindings for LocalVQE

---

## 1. OVERVIEW

`local-vqe-bridge/` owns the C boundary between the native app and the LocalVQE dynamic library. The bridge opens the library at runtime with `dlopen` and resolves each entry point by name with `dlsym` through `require_symbol`. The SwiftPM target `LocalVQEBridge` points at this folder and publishes `include/` as its public headers path.

`MuesliLocalVQEContext` holds the library handle, the LocalVQE context handle, the resolved function pointers and a fixed error buffer. Every public call other than `muesli_localvqe_create` receives a pointer to that context.

---

## 2. DIRECTORY TREE

```text
local-vqe-bridge/
+-- include/
|   `-- LocalVQEBridge.h    # Public declarations of the bridge API
+-- LocalVQEBridge.c        # Loader and bridge function bodies
`-- README.md
```

---

## 3. KEY FILES

| File | Responsibility |
|---|---|
| `LocalVQEBridge.c` | Loads the library, resolves symbols, builds the options and implements the bridge functions. |
| `include/LocalVQEBridge.h` | Declares the opaque `MuesliLocalVQEContext` type and the public bridge functions inside an `extern "C"` block. |

---

## 4. BOUNDARIES AND FLOW

`muesli_localvqe_create` takes the library path from its `library_path` argument. A null or empty value falls back to the literal `"liblocalvqe.dylib"`. The call uses `RTLD_NOW | RTLD_LOCAL` and fails with a message in the caller's error buffer when the library or any symbol is missing.

The create path resolves `localvqe_options_new`, `localvqe_options_free`, `localvqe_options_set_model_path`, `localvqe_options_set_backend`, `localvqe_options_set_threads`, `localvqe_new_with_options`, `localvqe_free`, `localvqe_reset`, `localvqe_process_frame_f32`, `localvqe_sample_rate`, `localvqe_hop_length` and `localvqe_last_error`. After a successful model path call it sets the backend to `"CPU"` and applies `threads` only when the value is above zero.

```text
┌────────────────────────────┐
│ Caller                     │
└─────────────┬──────────────┘
              ▼
┌────────────────────────────┐
│ muesli_localvqe_create     │
└─────────────┬──────────────┘
              ▼
┌────────────────────────────┐
│ dlopen library path        │
└─────────────┬──────────────┘
              ▼
┌────────────────────────────┐
│ require_symbol per export  │
└─────────────┬──────────────┘
              ▼
┌────────────────────────────┐
│ options new, set model     │
│ path, set CPU backend,     │
│ set threads                │
└─────────────┬──────────────┘
              ▼
┌────────────────────────────┐
│ localvqe_new_with_options  │
└─────────────┬──────────────┘
              ▼
┌────────────────────────────┐
│ MuesliLocalVQEContext      │
└────────────────────────────┘
```

`muesli_localvqe_process_frame_f32` compares `hop_samples` with `muesli_localvqe_hop_length` and returns `-101` on a mismatch. Null frame pointers return `-102` and an unusable context returns `-100`. A library result of zero clears the stored error buffer.

---

## 5. ENTRYPOINTS

| Entrypoint | Type | Purpose |
|---|---|---|
| `muesli_localvqe_create` | Function | Loads the library, resolves symbols, configures options and returns a new context. |
| `muesli_localvqe_destroy` | Function | Frees the LocalVQE context, closes the library and frees the bridge context. |
| `muesli_localvqe_reset` | Function | Calls the library reset and clears the stored error. |
| `muesli_localvqe_process_frame_f32` | Function | Checks the frame size and pointers, then forwards the mic, reference and output buffers. |
| `muesli_localvqe_sample_rate` | Function | Returns the library sample rate, or 0 when the context is unusable. |
| `muesli_localvqe_hop_length` | Function | Returns the library hop length, or 0 when the context is unusable. |
| `muesli_localvqe_last_error` | Function | Returns the stored error, the library error or an empty string. |

---

## 6. RELATED

- [native/muesli-native README](../../README.md)
- [ARCHITECTURE.md](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
