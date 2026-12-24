# Nexa AI: visual assets

## App icon
- Done: `Chatbot-ios/Assets.xcassets/AppIcon.appiconset` (3D Nexa mascot on the blue → purple → pink gradient,
  1024 × 1024, no transparency; dark and tinted versions included).
- A/B test idea (Product Page Optimization): mascot icon (current) vs. a close-up "peeking" mascot. Icons can be
  tested once the app is live, with alternate icons built into the app.

## Screenshots (iPhone 6.9": 1320 × 2868; iPad 13": 2064 × 2752)

**Done (iPhone 6.9"):** `outputs/nexa-ai/03-screenshots/iphone-6.9/1-hero.png … 8-goal.png`, upload in that order.
**Done (iPad 13"):** `outputs/nexa-ai/03-screenshots/ipad-13/1-hero.png … 8-goal.png` (2064 × 2752), same order and
headlines, captured on an iPad Pro 13" simulator; made with the same tool and `--ipad`.
Style: a vivid brand gradient per slide (one dark), colour clouds, sparkles and film grain; a glass tag pill; a big
white headline with the key words in warm gold; the real screen in a tilted titanium iPhone; the key card popping out
of the screen (or the mascot / the created picture), plus floating pills.
Made by `swift Tools/make-store-screenshots.swift <raw folder> outputs/nexa-ai/03-screenshots/iphone-6.9` from
Simulator captures (`LUMI_SHOWCASE=chat|image|goal`, `LUMI_PREVIEW_PREMIUM=1`, status bar 9:41) plus `mascot.png`
(written by `LUMI_EXPORT_ICON=1` as `Mascot.png`) and `cafe.img` (a created picture) in the raw folder. Headlines in use:
1 "Meet Nexa, your AI assistant" · 2 "Ask anything. Get clear answers." · 3 "Turn your words into images" ·
4 "Your own image studio" · 5 "Just talk. Nexa listens." (dark) · 6 "Your day, planned in a tap" ·
7 "Just ask. Nexa adds it." · 8 "Turn goals into simple steps".
The first 3 show in search results, so they must sell the app on their own. Purple gradient background, one short
headline on top (≤ 5 words, large), the real screen below in a phone frame. Same style on every image.

| # | Headline | Screen to capture | Why |
|---|---|---|---|
| 1 | Your personal AI assistant | New chat: Nexa mascot + "What can I help with?" + suggestions | Brand + what it is |
| 2 | Ask anything, get clear answers | A chat with a formatted answer (list / table) | Core value |
| 3 | Create images from your words | Chat image mode + a finished picture | Most visual feature |
| 4 | Talk hands-free | Voice mode (blue orb with Nexa) | Differentiator |
| 5 | Your day, planned in one tap | Calendar space + "Plan my day" | Muse-style planning |
| 6 | Just ask to add events | Chat card "Add lunch with Sam…" with Allow | Unique: acts on your calendar |
| 7 | Turn goals into steps | Goal detail with steps and progress | Retention feature |
| 8 | Reads your photos and PDFs | Chat with an attached PDF and the answer | Practical use |
| 9 | Private: no account needed | Settings / privacy page | Trust |
| 10 | Unlock Nexa Premium | Paywall (Weekly / Monthly / Yearly) | Sets price expectations |

How to capture with the debug options (Simulator, iPhone 18 Pro Max for 6.9"):
- 1: plain launch. 2: `SIMCTL_CHILD_LUMI_DEMO_CHAT=1`. 3: `SIMCTL_CHILD_LUMI_IMAGE_MODE='…|watercolor|portrait'`
  with `LUMI_IMAGE_MODE_SEND=1` on a Premium device. 4: `SIMCTL_CHILD_LUMI_VOICE_PREVIEW=1 LUMI_OPEN=lumi://voice`.
  5: `LUMI_OPEN=lumi://calendar` after `LUMI_DEMO_EVENTS=1`. 6: `LUMI_DEMO_SAY='Add lunch with Sam on Friday at 1pm'`.
  10: `LUMI_OPEN=lumi://premium` with real products (or `LUMI_DEMO_PLANS=1` for layout only; never upload made-up
  prices).
- Use light mode for all; set the status bar with `xcrun simctl status_bar booted override --time 9:41 --batteryLevel 100`.

## App Preview video (optional, 15–30 s, recommended)
Open on the mascot waving (2 s) → type a question, answer appears (5 s) → image mode creates a picture (6 s) → voice
orb answering (5 s) → "Add lunch…" + Allow (5 s) → end card "Nexa AI" (2 s). No sound needed; add captions.
