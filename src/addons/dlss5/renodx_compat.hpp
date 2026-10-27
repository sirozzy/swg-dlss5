// Compatibility shims for building this add-on against the PUBLIC RenoDX
// `main` checkout.
//
// The v8.5.0-rc10 add-on snapshot was written against a RenoDX revision whose
// utils carry five helpers that public `main` (checked 2026-10-25) does not:
//   renodx::utils::directx::NativeIdentity / SameNativeObject
//   renodx::utils::vtable::TransactionMutex / BeginTransaction /
//   transaction_contended
// Their contract follows from how the add-on uses them.  Based on the shim
// in maximedgoulet/FoveatedDLSS5 (MIT), with NativeIdentity fixed to unwrap
// ReShade's proxies first: a ReShade proxy answers IID_IUnknown with itself
// (reshade source/d3d12/d3d12_device.cpp, check_and_upgrade_interface), so
// without the unwrap the proxy face and the native face of one device would
// get different identities - which the add-on relies on never happening
// (gpu_timers.hpp: "a change of face is not a change of device").
// If your RenoDX checkout already has them, define DLSS5_NO_RENODX_COMPAT.
#pragma once

#ifndef DLSS5_NO_RENODX_COMPAT

#include <atomic>
#include <cstdint>
#include <mutex>

#include <unknwn.h>
#include <detours.h>

#include "../../utils/directx.hpp"

namespace renodx::utils::directx {

// The canonical COM identity of the object behind a pointer: ReShade's proxy
// is unwrapped to the object it wraps (IID_UnwrappedObject), then the COM
// identity (IID_IUnknown) of that object is taken.  Two pointers name the same
// native object exactly when their identities are equal.  The references the
// queries add are released at once: the identity is a comparison key, never
// dereferenced.
inline IUnknown* NativeIdentity(IUnknown* object) {
  if (object == nullptr) return nullptr;
  IUnknown* native = object;
  NativeFromReShadeProxy(&native);
  IUnknown* identity = nullptr;
  if (FAILED(native->QueryInterface(__uuidof(IUnknown),
                                    reinterpret_cast<void**>(&identity)))
      || identity == nullptr) {
    return native;
  }
  identity->Release();
  return identity;
}

inline bool SameNativeObject(IUnknown* a, IUnknown* b) {
  if (a == nullptr || b == nullptr) return a == b;
  return NativeIdentity(a) == NativeIdentity(b);
}

}  // namespace renodx::utils::directx

namespace renodx::utils::vtable {

// Serializes this module's Detours transactions (Detours allows one pending
// transaction per module; callers hold this around Begin..Commit/Abort).
inline std::mutex& TransactionMutex() {
  static std::mutex mutex;
  return mutex;
}

// Times a transaction could not begin because another one was pending.
// Telemetry (detour_contended) and test gates read it.
inline std::atomic_uint64_t transaction_contended{0};

// DetourTransactionBegin with the contention counted.  False means no
// transaction is open; callers then skip the install and retry on their
// existing backoff.
inline bool BeginTransaction() {
  const LONG result = DetourTransactionBegin();
  if (result == NO_ERROR) return true;
  if (result == ERROR_INVALID_OPERATION) {
    transaction_contended.fetch_add(1, std::memory_order_relaxed);
  }
  return false;
}

}  // namespace renodx::utils::vtable

#endif  // DLSS5_NO_RENODX_COMPAT
