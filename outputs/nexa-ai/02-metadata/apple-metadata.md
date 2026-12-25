# Nexa AI: Apple App Store metadata (English, US)

Copy each field into App Store Connect → App Information / the 1.0 version page. Every field below is checked against
Apple's limits.

## App Name (30)
```
Nexa AI: Chatbot & Assistant
```
28/30 characters. "Nexa AI: Your Personal Assistant" is 32 characters, over Apple's limit, so it cannot be used.
Alternative: `Nexa AI: Personal Assistant` (27).

## Subtitle (30)
```
Ask, Write, Plan & Make Images
```
30/30 characters. Alternatives: `Chat, Images, Voice & Calendar` (30), `Personal Chat, Images & Voice` (29).

## Keywords (100)
```
chat,personal,generator,art,photo,voice,writer,essay,email,calendar,planner,reminder,pdf,bot,goal
```
97/100 characters. No spaces after commas; no word repeats the name or subtitle (Apple combines them, e.g.
"image" from the subtitle + "generator" here = "image generator"). No competitor names or trademarks (Apple rejects them).

## Promotional Text (170) (can be changed any time without a new version)
```
Meet Nexa, your friendly AI assistant. Ask anything, write faster, plan your day, talk hands-free and turn your words into images. No account needed.
```
149/170 characters.

## Description (4000)
```
Meet Nexa, the friendly AI assistant that helps you think, write, plan and create, right from your iPhone.

Ask a question, draft an email, plan your week or turn an idea into a picture. Nexa answers in clear, well-formatted replies, reads them aloud if you like, and keeps your chats on your device. No account, no sign-up.

ASK ANYTHING
• Get clear answers, explanations and step-by-step help
• Summaries, comparisons, lists and tables that are easy to read
• Copy, share, read aloud or ask again with one tap

WRITE BETTER, FASTER
• Emails, messages, posts, captions and essays
• Rewrite, shorten, fix grammar or change the tone
• Birthday wishes, polite follow-ups and more from the Ideas library

CREATE IMAGES (PREMIUM)
• Describe a picture and Nexa creates it in seconds
• Styles: Photo, Illustration, 3D, Anime, Watercolor and Sketch
• Square, portrait or landscape; save to Photos or share
• Create right inside the chat or in your own Images gallery

TALK HANDS-FREE
• Voice mode: speak naturally and Nexa answers out loud
• Dictate messages instead of typing
• Choose the voice and speed you like

PLAN YOUR DAY
• "What's on my calendar today?" See your day at a glance
• "Add lunch with Sam on Friday at 1 pm": Nexa prepares the event, you approve it
• Move or cancel events and set reminders just by asking
• "Plan my day" turns your schedule into a simple plan

REACH YOUR GOALS
• Set a goal, break it into steps and tick them off
• Ask Nexa for a step-by-step plan to get there

READ YOUR PHOTOS AND FILES
• Attach photos, PDFs and text files, or scan with the camera
• Nexa reads the text and answers questions about it
• Only the text you send leaves your iPhone

PRIVATE BY DESIGN
• No account needed
• Your chats stay on your device
• Nothing changes in your calendar until you tap Allow

MADE TO FEEL GOOD
• A cute 3D companion, smooth animations and a clean, modern design
• Light and dark mode
• Works on iPhone and iPad

NEXA PREMIUM
Try Nexa free, with free messages included. Upgrade to Premium for unlimited messages, image creation and unlimited voice conversations. Choose a weekly, monthly or yearly plan.

Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period. Payment is charged to your Apple Account at confirmation of purchase. Manage or cancel any time in your Apple Account settings. If a free trial is offered, any unused part of it ends when you buy a subscription.

Privacy Policy: https://sites.google.com/view/sg-privacypolicy/home
Terms of Use: https://sites.google.com/view/sg-terms/home

Questions or ideas? Write to us from Settings > Contact us. We'd love to hear from you.
```
2670/4000 characters.

## What's New (1.0)
```
Welcome to Nexa AI! Chat with your personal assistant, plan your day from your calendar, talk hands-free in voice mode and create images with Premium.
```

## In-app purchases (App Store Connect → Subscriptions; shown on the product page)
| Product ID | Display name (30) | Description (45) |
|---|---|---|
| `sg.chatbot.ios.weekly` | Nexa Premium Weekly (19) | Unlimited chat, images and voice (32) |
| `sg.chatbot.ios.monthly` | Nexa Premium Monthly (20) | Unlimited chat, images and voice (32) |
| `sg.chatbot.ios.yearly` | Nexa Premium Yearly (19) | Best value: everything, all year (32) |

Subscription group name: `Nexa Premium`.

## Categories
- Primary: **Productivity**. Secondary: **Utilities**.

## Notes
- Every claim matches the app as built: free messages, Premium unlocks unlimited messages, images and voice; calendar
  changes need Allow; chats stay on the device; English only for now.
- Add more languages later (the app already supports them): each locale gets its own 30 + 30 + 100 characters of
  keywords, the cheapest way to rank in more countries.

## App Review notes (App Store Connect → App Review Information → Notes)

```
Nexa AI needs no account or sign-in.

- Chat: type or speak any question. Free users get a few free messages; after that the app shows the
  Premium screen. On devices with Apple Intelligence, free answers come from the on-device model.
- Premium (weekly / monthly / yearly auto-renewing subscriptions) unlocks unlimited messages, image
  creation and unlimited voice. Purchases work with a Sandbox account. "Restore purchases" is on the
  Premium screen and in Settings.
- Images (Premium): tap the wand in the message bar, or open "Images" from the side menu.
- Calendar and reminders: say "Add lunch with Sam tomorrow at 1pm". Nothing changes until you tap Allow.
- Attachments: "+" → Camera / Photos / Files. Only the text read from them is sent.
- Before the first message or image is sent, the app asks for consent: it explains that messages go over an
  encrypted connection to the Google Gemini API, are not stored on our server, and links the Privacy Policy.
  It can be changed in Settings → Legal → AI & your data. Chats are stored only on the device.
- Languages: English, Arabic, Chinese (Simplified and Traditional), French, German, Japanese, Korean, Malay,
  Portuguese, Russian, Spanish, Turkish (Settings → Language, or the device language).

Support: tirazshah@icloud.com
```

## App Privacy (App Store Connect → App Privacy). Keep in step with `Chatbot-ios/PrivacyInfo.xcprivacy`

- Tracking: **No**. Third-party advertising or analytics: **none**.
- Data collected (all **not linked** to the user's identity, **not used for tracking**, purpose **App Functionality**):

  | Type | What it is |
  |---|---|
  | Identifiers → Device ID | the anonymous install id the server gives each install (no name, email or Apple ID) |
  | Purchases → Purchase History | the App Store transaction, checked by the server to unlock Premium |
  | User Content → Other User Content | message, attachment text and image-prompt text sent to be answered (not stored on the server) |
  | Usage Data → Product Interaction | message and image counts per day (free limits, daily caps) |
- Not collected: name, email, contacts, location, photos or files themselves (only the text read from them), audio
  (speech is turned into text on the device), calendar data (stays on the device), browsing, health, crash logs.
