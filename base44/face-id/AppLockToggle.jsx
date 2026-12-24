// AppLockToggle.jsx — put in components/ in Base44.
// A Settings row: "Face ID lock". Only shows inside the glym iPhone app.

import React, { useEffect, useState } from "react";
import { appLockSupported, getAppLockStatus, setAppLockEnabled, biometryLabel } from "../lib/appLock";

export default function AppLockToggle({ className = "" }) {
  const [status, setStatus] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (appLockSupported()) getAppLockStatus().then(setStatus);
  }, []);

  if (!appLockSupported() || !status) return null;

  const label = biometryLabel(status.biometry);

  const toggle = async () => {
    setBusy(true);
    setError("");
    try {
      const enabled = await setAppLockEnabled(!status.enabled);
      setStatus({ ...status, enabled });
    } catch (e) {
      setError(e?.message || "Not verified. The setting wasn't changed.");
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className={className}>
      <div className="flex items-center justify-between gap-4">
        <div className="min-w-0">
          <div className="font-medium">{label} lock</div>
          <div className="text-sm text-gray-500 dark:text-gray-400">
            {status.available
              ? `Require ${label} to open glym.`
              : "Set a passcode on your iPhone to use this."}
          </div>
        </div>
        <button
          type="button"
          role="switch"
          aria-checked={status.enabled}
          aria-label={`${label} lock`}
          disabled={busy || !status.available}
          onClick={toggle}
          className={`relative inline-flex h-8 w-14 shrink-0 items-center rounded-full transition-colors disabled:opacity-50 ${
            status.enabled ? "bg-[#2fa58b]" : "bg-gray-600"
          }`}
        >
          <span
            className={`inline-block h-6 w-6 rounded-full bg-white shadow transition-transform ${
              status.enabled ? "translate-x-7" : "translate-x-1"
            }`}
          />
        </button>
      </div>
      {error && <p className="mt-2 text-sm text-red-500">{error}</p>}
    </div>
  );
}
