# glym. — App Store submission steps

Do these in order. Keep your iPhone, the Mac, App Store Connect (appstoreconnect.apple.com) and Base44 open.

## Before you start (5 min)
1. **Demo account for Apple:** on glymdot.com, create an email/password account Apple can use (no Premium). Add 5–10 made-up people (no real contacts). Write down the email and password.
2. **Support page:** if glymdot.com has no contact page, ask Base44: "Add a simple /support page with my contact email and a short FAQ", then Publish.
3. **Update the Mac copy** — Terminal (⌘ + Space, type Terminal, Enter), paste, Enter:
   ```
   cd ~/Downloads/glym-app && git checkout -- ios-app/package-lock.json && git stash && git pull && git stash pop && cd ios-app && npm install && npx cap sync ios
   ```
   Wait for "Sync finished".
4. **Always open the project from Terminal:**
   ```
   cd ~/Downloads/glym-app/ios-app && npx cap open ios
   ```

## Part 1 — Subscription review screenshot (10 min)
5. On your iPhone, sign in with an account WITHOUT Premium, open the Premium screen, take a screenshot (side button + volume up), AirDrop it to the Mac.
6. App Store Connect → Apps → glym. → Subscriptions → glym Premium.
7. Click Premium Monthly → Review Information → Screenshot → Choose File → pick it → Save.
8. Repeat step 7 for Premium Annual and Founding Member.

## Part 2 — App Store screenshots (20–30 min)
9. In Xcode, click the device name at the top (says iPhone) → choose **iPhone 17 Pro Max** under iOS Simulators → click ▶.
10. In the virtual iPhone, sign in with the demo account.
11. On each screen (Home, a person's page, Daily Brief, Add person, Premium) press **⌘ + S** — saves to the Desktop.
12. App Store Connect → glym. → iOS App 1.0 → App Previews and Screenshots → drag them into **iPhone 6.9"**.

## Part 3 — Listing text (15 min)
13. On iOS App 1.0, paste:

**Promotional Text**
```
Never let an important relationship go quiet. glym reminds you who to check in with, preps you before calls, and keeps every conversation in one place.
```

**Description**
```
glym. helps you stay close to the people who matter, at work and in life.

Add the people you care about, choose how often you want to check in, and glym does the remembering for you. See who's overdue, log a quick note after each conversation, and walk into every meeting prepared.

KEY FEATURES
• Daily Brief – who to reach out to today and why
• Follow-up actions – never drop a promised next step
• Pre-meeting Brief – a quick refresher 30 minutes before a scheduled call
• Going Dark alerts – a nudge when someone hasn't heard from you in 90+ days
• Interest News Alerts – timely conversation starters based on what people care about
• Key dates – birthdays, anniversaries and milestones
• Weekly Win – a simple goal to keep your relationships moving
• G, your assistant – ask questions, add people and plan check-ins
• Import from your iPhone contacts, or save people from glym to your phone

GLYM PREMIUM
Free includes up to 30 people. Premium unlocks unlimited people, Pre-meeting Briefs, Going Dark alerts, Interest News Alerts, the audio brief and your AI Year in Review. Try it free for 14 days.

Premium is an auto-renewing subscription, billed monthly or yearly through your Apple ID. It renews unless cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in your Apple ID settings.

Terms: https://glymdot.com/terms
Privacy: https://glymdot.com/privacy
```

**Keywords**
```
personal crm,relationships,networking,contacts,follow up,reminders,check in,birthdays,meeting prep
```

**Support URL:** `https://glymdot.com/support` (or `https://glymdot.com` if it has your contact info)
**Copyright:** `2026 Luke Matthew Schutt`

14. Click **Save** (top right).
15. Left sidebar → **App Information**: Subtitle `Stay close to who matters`; check Category, Content Rights and Age Rating are filled → Save.
16. Left sidebar → **Pricing and Availability**: Price **Free**; Availability all countries (untick EU countries if the EU trader step under Business isn't done) → Save.

## Part 4 — Upload the app (15 min + 15–30 min waiting)
17. Xcode → device name at the top → **Any iOS Device (arm64)**.
18. Menu bar at the very top of the screen → **Product → Archive**. Wait until the Organizer window opens.
19. Select the new archive → **Distribute App** → **App Store Connect** → **Distribute** (keep defaults).
20. Wait for "Uploaded". Apple emails you in 15–30 min when the build is processed.

## Part 5 — Version page (10 min)
21. iOS App 1.0 → **Build** → **+** → pick the uploaded build.
22. **In-App Purchases and Subscriptions** → **+** → tick all 3 plans.
23. **App Review Information** → tick **Sign-in required** → demo email + password → your name, phone, email → **Notes**:
```
glym is a relationship check-in app. Demo account above (free plan).
• Sign in: email/password, or Sign in with Apple.
• Premium: Settings → Premium. Subscriptions use Apple In-App Purchase (sandbox).
• Contacts: Add person → Import from phone contacts opens the iOS contact picker; only people the user picks are imported. "Save to iPhone Contacts" on a person's page adds them to the phone only when tapped.
• AI features ask for consent before any data is sent to AI services.
• Account deletion: Settings → Delete account.
```
24. **Version Release** → **Manually release this version** → **Save**.

## Part 6 — Submit
25. **Add for Review** (top right) → **Submit to App Review**.

Apple usually replies in 1–3 days by email. If they ask for changes, paste their message to Claude.

## If something goes wrong
- Xcode red error → screenshot the whole Xcode window.
- Build doesn't appear in App Store Connect after an hour → check email from Apple about the upload.
- Something on screen doesn't match these steps → screenshot it.
