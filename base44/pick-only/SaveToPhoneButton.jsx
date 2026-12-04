// SaveToPhoneButton.jsx — put in components/ in Base44.
// "Save to iPhone Contacts" for a person in glym. Only shows inside the app.
//
//   <SaveToPhoneButton contact={{ firstName, lastName, company, phone, email }} />

import React, { useState } from "react";
import { contactsMode, contactsPermissionState, saveToPhoneContacts } from "../lib/deviceContacts";

export default function SaveToPhoneButton({ contact, className = "" }) {
  const [state, setState] = useState("idle"); // idle | saving | saved
  const [error, setError] = useState("");
  const [explainer, setExplainer] = useState(false);

  if (contactsMode() !== "native") return null;

  const save = async () => {
    setState("saving");
    setError("");
    try {
      await saveToPhoneContacts(contact);
      setState("saved");
    } catch (e) {
      setState("idle");
      setError(e?.message || String(e));
    }
  };

  const start = async () => {
    if ((await contactsPermissionState()) === "prompt") {
      setExplainer(true);
      return;
    }
    save();
  };

  return (
    <div className={className}>
      <button
        type="button"
        onClick={start}
        disabled={state !== "idle"}
        className="w-full rounded-lg border border-gray-300 dark:border-gray-600 px-4 py-2.5 font-medium disabled:opacity-60"
      >
        {state === "saving" ? "Saving…" : state === "saved" ? "Saved to iPhone Contacts ✓" : "Save to iPhone Contacts"}
      </button>
      {error && <p className="mt-2 text-sm text-red-600">{error}</p>}

      {explainer && (
        <div className="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/50"
             role="dialog" aria-modal="true" aria-labelledby="save-explainer-title">
          <div className="w-full sm:max-w-md rounded-t-2xl sm:rounded-2xl bg-white dark:bg-gray-900 text-gray-900 dark:text-gray-100 p-6"
               style={{ paddingBottom: "calc(1.5rem + env(safe-area-inset-bottom))" }}>
            <h2 id="save-explainer-title" className="text-lg font-semibold mb-3">Save to your contacts</h2>
            <p className="text-sm text-gray-600 dark:text-gray-300 mb-5">
              glym needs access to your contacts to add this person to your phone. We recommend
              choosing <strong>Allow Full Access</strong> on the next screen. glym never edits or deletes your
              existing contacts.
            </p>
            <button type="button" onClick={() => { setExplainer(false); save(); }}
                    className="w-full rounded-lg bg-blue-600 text-white py-3 font-medium">
              Continue
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
