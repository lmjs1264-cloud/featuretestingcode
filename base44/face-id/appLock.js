// appLock.js — put in lib/ in Base44.
// Talks to the Face ID lock built into the glym iPhone app. No npm packages.
// Outside the app (website), everything reports "not available".

const plugin = () => window?.Capacitor?.Plugins?.AppLock;

export function appLockSupported() {
  return !!(window?.Capacitor?.isNativePlatform?.() && plugin());
}

/** { available, enabled, biometry: "faceID" | "touchID" | "opticID" | "none" } */
export async function getAppLockStatus() {
  if (!appLockSupported()) return { available: false, enabled: false, biometry: "none" };
  try {
    return await plugin().getStatus();
  } catch {
    return { available: false, enabled: false, biometry: "none" };
  }
}

/** Asks for Face ID, then turns the lock on/off. Resolves the new state; throws if not verified. */
export async function setAppLockEnabled(enabled) {
  const { enabled: now } = await plugin().setEnabled({ enabled });
  return now;
}

export function biometryLabel(biometry) {
  return { faceID: "Face ID", touchID: "Touch ID", opticID: "Optic ID" }[biometry] || "Passcode";
}
