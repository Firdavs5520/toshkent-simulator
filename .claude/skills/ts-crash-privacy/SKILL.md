---
name: ts-crash-privacy
description: Keep crash reports and any telemetry privacy-safe and lawful for an offline game - what scripts/crash_report.gd may send to Sentry, scrubbing user paths and names, consent and opt-out, EU region, retention, store data-safety forms, children, and a short privacy policy text in Uzbek and Russian. Use when touching crash reporting, analytics, the settings toggle, or filling store privacy forms.
---

# Crash reports and privacy

Project facts: `scripts/crash_report.gd` sends errors to Sentry (EU, de.sentry.io) without an SDK;
sends error text, game version, OS and GPU name, last log lines; scrubs user paths; toggle in
Settings > Interface ("Xato hisobotlarini yuborish"); max 5 per run.

## Rules
1. **Minimum data**: error message, stack (file:line), game version, OS name/version, GPU name,
   RAM size, settings preset, time. Never: Windows user name, full paths, PC name, IP-derived
   location in the event body, save contents, player name, phone numbers typed in game.
2. **Scrub** before sending: replace `C:\Users\<name>\` and `/home/<name>/` with `~`, remove
   anything that looks like an email or phone number, cut log lines to the last 100.
3. **Consent**: first start shows one clear screen: "Xato yuz bersa, uni tuzatishimiz uchun
   anonim hisobot yuborilsinmi? [Ha] [Yo'q]" (Russian version too). Default on or off is a
   choice; for EU-style rules opt-in is safer. The settings toggle must stop sending immediately.
4. Sentry project: turn on "Data Scrubber" and "Prevent storing IP addresses"; retention 30-90 days.
5. No third-party analytics SDKs (offline game). If added later, separate consent.
6. Children: if the game is marketed to under-13s, COPPA-style rules apply; another reason to rate
   12+ and not target kids.

## Store forms
- Google Play Data safety: "Crash logs" and "Diagnostics" collected, not shared, not for ads,
  encrypted in transit, user can opt out. Must match the code exactly.
- Apple privacy label: "Diagnostics - Crash Data, not linked to user, no tracking".
- Steam: privacy policy link if any data leaves the PC.

## Privacy policy (short, plain)
What is sent, when, why (fixing crashes), where (Sentry, EU), how long, how to turn off, contact
email of the developer (owner decides which). Publish on a simple web page and link it in settings.

## Sources
- Sentry docs: data scrubbing, IP storage settings, EU data region
- GDPR Art. 5 (data minimisation), Art. 7 (consent)
- Google Play Data safety and Apple App Privacy details documentation
