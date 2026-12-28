# Chatbot-ios

A brand-new iPhone/iPad chatbot app, built from scratch in this project. It talks only to the owner's own secure
**Chatbot API** (Google Gemini on the owner's Oracle server). It is not related to any other app of the owner
(for example the Mac app `hsb.kimi.mac`, which uses a different, older API).

## Current state (2026-12-19)

- The app is **Nexa AI** ("Nexa AI: Your Personal Assistant"; home-screen name `Nexa AI`; the assistant calls itself
  "Nexa"). It was called **Lumi** until 2026-12-24 (the owner renamed it). Code names keep the old `Lumi` prefix
  (`LumiRig`, `LumiStage`, `LumiMood`, `LumiAvatar`, `LumiKeychain`, the `lumi://` links and `LUMI_*` debug flags):
  internal only, never shown. Every visible "Nexa" comes from `Localizable.strings` (`lumi.name` = the default name). Since 2026-12-22 the
  owner wants the **look and layout of the ChatGPT iOS app** (not Muse any more): neutral palette (white /
  #212121, black buttons in light mode and white in dark), user messages in grey bubbles on the right, Lumi's
  answers as plain full-width text with action icons, "What can I help with?" with coloured suggestion chips,
  an "Ask anything" composer with a round voice / send button, a sidebar that pushes the screen aside, a blue
  animated voice orb, and ChatGPT-style settings and upgrade screens. Purple is the Premium accent. Lumi (the 3D
  mascot) is everywhere the owner wants it (2026-12-23): splash (waving), the new-chat screen, the "Thinking" row,
  inside the voice orb, the paywall, onboarding, Personalize, the settings footer; as a rendered picture
  (`LumiAvatar`) in the sidebar and the voice-mode title. Never use OpenAI's or ChatGPT's
  name, logo or assets.
- Built: splash, onboarding (5 animated pages, each with its own scene around Lumi), chat (Markdown, word-by-word reveal, copy / read aloud / share / answer
  again, retry on failure, dictation, free-message banner), sidebar (spaces, searchable history grouped by date,
  pin / rename / share / delete), Ideas, Goals (steps, progress, "Ask Lumi for a plan"), voice mode (on-device
  speech recognition + system voices), paywall (StoreKit 2, verified by the server), settings (plan, name,
  voice, appearance, language, haptics, restore, delete data, support links). Builds with 0 errors, 0 warnings.
- Added 2026-12-23 (Muse-style "personal assistant" features, all on the device):
  - **Attachments** ("+" → Camera, Photos, Files): `Services/AttachmentReader.swift` turns them into text (PDFKit,
    text files, Vision text recognition for photos). Only that text is sent, appended to the message and trimmed
    to the API's documented 4,000-character default (`ChatController.messageBudget`); `ChatMessage.promptText`
    keeps what was sent (also used as history), `attachments` the chips shown.
  - **Calendar space** (`Services/CalendarService.swift`, `Views/Calendar/`): EventKit events and reminders,
    "Plan my day with Lumi" (puts a summary in the composer; nothing is sent unless the user sends it),
    new event via the system editor (no permission needed), new reminder, "Add to calendar" / "Remind me" on
    answers that mention a date (`DateFinder`).
  - **Connected apps** (Settings): Calendar, Reminders, Photos, Files, Camera, Microphone & speech, with status
    and Connect / Settings buttons. Permission texts are in the project's build settings.
- **Images (Premium)** (added 2026-12-23): an Images space, "Create an image of …" in chat (`IntentParser`
  `.createImage`), the composer's **image mode** (wand button / "+" sheet / suggestion → "Image" chip with style and
  shape; `ChatController.imageDraft`, style/shape stored on the card's `AssistantAction`), the "+" sheet, gallery and viewer (`ImageStore`, `ImageService`, `Views/Images/`). Free users
  get the paywall. Connected to `ChatbotAPIClient.generateImage` (docs/API.md section 6; client and docs re-copied
  2026-12-23). **Live since 2026-12-23** (deployed and verified by the API session with the owner's OK):
  `ImageService.imageEndpointLive = true`; set it to `false` to stop all image requests. Server settings: 30
  pictures per device per day, 10 image requests per IP per minute (Dashboard → Settings → Images). To test,
  the device needs premium on the server (Sandbox/TestFlight purchase, or the owner grants it). Prompts are trimmed to 1,000 characters in the app (longer ones cost
  strike points); `style` / `aspect` raw values match the server's.
- **Daily allowance** (owner's request, 2026-12-23): free users answered by Apple Intelligence get
  `DailyQuota.dailyLimit` (10) messages a day, counted in the Keychain (survives reinstall); then the paywall
  ("come back tomorrow or go Premium"). Premium is unlimited. The UI must **never say which engine answered**
  (no Apple Intelligence / server wording anywhere in the app); only the Xcode console does.
- **Who answers** (added 2026-12-23, owner's request): **Premium users always get the Chatbot API** (owner, 2026-12-24:
  never Apple Intelligence for Premium). For free users, `Services/AIService.swift` uses **Apple Intelligence** (the
  on-device Foundation Models framework: iOS 26+, supported device, Apple Intelligence on, model downloaded,
  and the internal `useAppleIntelligence` setting on; no switch in the UI) and falls back to the **Chatbot API** when it is not
  available or the on-device model fails. Every decision prints `[Nexa AI] …` to the Xcode console (never the
  message text). On-device answers do not touch the server and update no plan; the daily allowance above
  applies to them instead of the server's free messages.
- **Content safety** (2026-12-28, after an App Review guideline 1.2 rejection): `Services/ContentSafety.swift` is the
  app's own filter. It runs on the device before anything is sent, in `ImageService.generate` (every image path, before
  the Premium check, so free users are filtered too) and `ChatController.send` (chat and voice). Blocked chat requests
  get a local "I can't help with that" turn (`isSafetyBlocked`, left out of the history, never regenerated). 5 blocked
  requests in 24 h pause image creation for 24 h (`SafetyStrikes`, in the Keychain). Every answer and image has
  **Report** (`Views/Report/ReportView.swift`, `AppSheet.report`): a reason goes by email to support (Mail, else
  mailto, else copied), and the content is hidden (`isReported` on the answer; the image is deleted). There is no
  server change: Gemini's own filters are the second layer. After changing the term lists run
  `bash Tools/test-content-safety.sh` (88 blocked / 56 allowed), then regenerate the review PDF:
  `python3 Tools/make-review-pdf.py && swift Tools/html-to-pdf.swift outputs/nexa-ai/04-review/Nexa-AI-Content-Safety.html outputs/nexa-ai/04-review/Nexa-AI-Content-Safety.pdf`.
  The reply, the demo-video script and the Terms text are in `outputs/nexa-ai/04-review/`. Debug: `LUMI_DEMO_REPORT=answer|image`
  (add `LUMI_DEMO_REPORT_SEND=1`). `LUMI_DEMO_TOUR=1` (with `LUMI_DEMO_REPORT_SEND=1 LUMI_PREVIEW_FREE=1 LUMI_AI_CONSENT=1`) plays the
  whole review demo with captions (`App/DemoTour.swift`) while `xcrun simctl io <udid> recordVideo` records it.
- **AI consent** (owner, 2026-12-25; App Review guideline 5.1.2(i)): before anything first goes to the Chatbot API (a chat
  answer or an image), `Services/AIConsent.swift` shows `Views/Privacy/AIConsentView.swift` ("Before we chat": messages go
  over an encrypted connection to the **Google Gemini API**, chats are not stored on our server, no account / tracking,
  Privacy Policy link). "Not now" sends nothing (the message shows Try again). Changed in Settings → Legal → "AI & your
  data". Answers made on the device never ask. This screen is the one place the app names Google Gemini (owner's decision);
  everywhere else the engine stays unnamed. Debug: `SIMCTL_CHILD_LUMI_AI_CONSENT=1|0` sets it,
  `SIMCTL_CHILD_LUMI_AI_CONSENT_ANSWER=agree|decline` presses a button by itself.
  FoundationModels is weak-linked (`OTHER_LDFLAGS -weak_framework FoundationModels`) so the app still launches
  on iOS 17–25; keep every use behind `#available(iOS 26.0, *)`.
- **Actions from the chat** (Muse-style, added 2026-12-23): `Services/IntentParser.swift` recognises, on the
  device and in English, "add … on Friday at 1pm", "remind me to …", "what's on my calendar …", "move my … to
  …", "cancel my …", "add a goal to …". `ChatController.handle` answers with an `AssistantAction` card (Deny /
  Edit / Allow; nothing changes before Allow); `perform` writes with EventKit / `GoalStore`. These never call
  the API (no free message used) and are left out of the history. Everything else still goes to the AI.
  `IntentParser` reads **English only**: in other languages typed commands go to the AI, but the new-chat suggestion
  chips carry their action (`ActionSuggestion.intent()`, used while the chip's text is sent unchanged).
- The 3D mascot is a stand-in built in code (`Character/LumiRig.swift`) until the designer's `Nexa.usdz` (or `Lumi.usdz`) arrives
  (`Docs/Lumi-3D-Character-Brief.md`); dropping the file into `Chatbot-ios/Character/` switches to it.
- **Links** (owner's, 2026-12-24) are all in `Core/Links/AppLinks.swift`: App ID `6849458606`, support email
  `tirazshah@icloud.com`, Privacy Policy and Terms (Google Sites pages). Settings has Support (Contact us: a mail
  with subject and app / iOS version; copies the address when there is no mail app, Rate, Share) and Legal
  (Privacy Policy, Terms of Use); the paywall uses `LegalLinks`.
- **Paywall** (rebuilt 2026-12-24 after the owner's Celebs app, `~/Desktop/Projects/STECHZA/Celebs IOS`): one screen that
  never scrolls, sized by height (`PaywallDensity`: compact / regular / roomy), MVVM (`PaywallViewModel`), plans as
  three columns + a Lifetime row, saved plan info (`PlanInfo` in `PurchaseManager`, shown at once next launch), free
  trial only when `isEligibleForIntroOffer`. Unlike Celebs, premium is never stored or unlocked on the device.
  Motion is kept light on purpose (owner, 2026-12-24: it must never stutter): a still aurora background
  (`AuroraBackground(moves: false)`), one-time entrances, the mascot, the perk orbit and the button's shine only; no
  moving glowing edges, pulses or looping highlights. Under the buy button: Privacy Policy · Terms of Use · Restore
  purchases (`Views Common/LegalLinks.swift`, reusable) .
- **App icon** (2026-12-24, the owner's choice after trying a symbol and a blob): the 3D mascot on a blue → purple →
  pink gradient with a soft glow and sparkles (dark: deep purple-navy; tinted: grey on transparent). Drawn from the real
  model by the debug-only `App/AppIconExporter.swift`: launch with `SIMCTL_CHILD_LUMI_EXPORT_ICON=1`, then copy
  `AppIcon-Light.png` (→ `AppIcon.png`), `AppIcon-Dark.png` and `AppIcon-Tinted.png` from the app's Documents folder (it also writes `Mascot.png`, the transparent mascot used by the store screenshots) into
  `Assets.xcassets/AppIcon.appiconset`. Light and dark have no alpha channel (App Store rule).
- **App Store submission** (checked 2026-12-25): `Chatbot-ios/PrivacyInfo.xcprivacy` is the privacy manifest
  (UserDefaults reason CA92.1, plus the data the API receives; keep it in step with the App Privacy answers in
  `outputs/nexa-ai/02-metadata/apple-metadata.md`, which also holds the App Review notes). `ITSAppUsesNonExemptEncryption`
  is `NO` (only HTTPS and request signing). Any new required-reason API (file dates, disk space, system uptime…) must be
  added to the manifest, or App Store Connect refuses the upload.
- Owner to do: create the 3 subscriptions in App Store Connect; test a purchase with a Sandbox account on a device.
- Nothing is committed yet. Commit only when the owner asks.

## Project facts

| | |
|---|---|
| Bundle id | `sg.chatbot.ios` (App Store Connect Apple ID `6849458606`) |
| Minimum iOS | 17.0 (raised from 16.0 by the owner on 2026-12-19, for `@Observable` and iOS 17 animation APIs): use only iOS 17 APIs, or `#available` checks |
| Devices | iPhone and iPad (`TARGETED_DEVICE_FAMILY = 1,2`) |
| Project format | Xcode 27 JSON project (`Chatbot-ios.xcodeproj/project.xcproj`, not `.pbxproj`) with a **synced folder**: any file put in `Chatbot-ios/` is compiled automatically |
| Swift | Swift 5 language mode, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, approachable concurrency, `MemberImportVisibility` (import every module you use in each file) |
| Strings | **Localize-Swift** (package `https://github.com/ALL-SPMS/Localize-Swift.git`, branch master, module `Localize_Swift`): every visible string is `"key".localized()` with the key in `Chatbot-ios/Localization/en.lproj/Localizable.strings`. English only for now; other languages are added later as `<code>.lproj` files (the picker finds them). No literal user-facing text in code. **13 languages** since 2026-12-25: en, ar, zh-Hans, zh-Hant, fr, de, ja, ko, ms, pt (Brazilian, serves Portugal too), ru, es, tr. Every new key goes into **all 13** `Localizable.strings` files (permission texts: `InfoPlist.strings`); check with `python3 Tools/check-localizations.py Chatbot-ios/Localization`. |
| Building | Xcode 27.3 is in `/Applications`, but `xcode-select -p` points to CommandLineTools, so prefix commands: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Chatbot-ios.xcodeproj -scheme Chatbot-ios -destination 'generic/platform=iOS Simulator' -derivedDataPath <a scratch folder> CODE_SIGNING_ALLOWED=NO build` |
| Running in the Simulator | Build with local signing so the Keychain works: add `CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES` instead of `CODE_SIGNING_ALLOWED=NO`. Unsigned builds cannot use the Keychain: the API client then makes a new device key (a new anonymous device on the server) every launch, and the daily allowance is not saved. |

## How the app is built

- **Navigation** follows the owner's Mashroom Identifier app (`~/Desktop/Projects/Dzine Media/Mashroom Identifier`):
  `Core/Navigation` has `AppFlow` (splash / onboarding / main) + `AppSpace` (chat / ideas / goals, picked in the
  sidebar), `AppRoute` (pushed screens), `AppSheet` (sheets and full-screen covers), `AppAlert`, `DeepLink`, and the
  `@Observable` `AppRouter`, the only thing that navigates. Views call `router.push / present / open`; `RootView`
  renders it. Screens are built in `RouteDestinationView`.
- **Colours:** only from `Assets.xcassets/Colors` (each with light and dark), through `AppColor` / `AppUIColor`
  (generated asset symbols, e.g. `Color(.brandPrimary)`). Never write a colour in code: no hex, no RGB, no
  `.white` / `.black` (`.clear` for transparency is fine). The owner asked for this.
- **iPad layout** (owner, 2026-12-25: use the whole width): `responsiveContentWidth(.reading)` (chat, composer, forms,
  detail pages, paywall, onboarding: up to 980pt) or the default `.wide` (Images, Ideas, Goals, Calendar: up to
  1320pt); iPhone is never capped. Grids use `Responsive.gridColumns(phone:pad:)` (Images gallery 4 across on iPad,
  Ideas / Goals / goal categories 2 across); the Images style cards spread across the width; user bubbles stop at 640pt.
  Sizes scale with the iPad (`Responsive.fontScale` 1.2 → 1.36, `sizeScale` 1.25 → 1.42 from iPad mini to 13-inch);
  every font, frame, spacing and radius must go through `AppFont` / `Responsive.size` / the `AppSpacing` tokens, never a
  bare number, or it stays phone-sized on iPad.
- **Right-to-left (Arabic):** `RootView` applies `.localized(with:)` (layout direction + locale of the app's own language)
  to the app, sheets and covers. Use `chevron.forward` / `arrow.forward`, never `.right`/`.left`. A custom `Layout` must
  never return or use an infinite size (an infinite width became a NaN position in RTL and crashed `CenteredFlowLayout`).
- **Motion and feel:** `AppAnimation` tokens, `.entrance(...)`, `PressableStyle`, `HapticManager` (all respect
  Reduce Motion). Everything should animate. Rows in scroll views get `.scrollFade()` (soft fade/scale/blur at the
  edges); screen and content swaps use `.transition(.blurReplace)`; an answer being revealed uses `.fadingTail`.
  Showpiece screens (onboarding, paywall) use `Views Common/Aurora.swift`: `AuroraBackground` (mesh gradient on iOS 18+,
  glows on 17), `.auroraEdge(shape)` (glowing rainbow edge on the main button / chosen plan) and `RingBurst`.
- **Services** (`App/AppServices.swift`, injected by `RootView` and into every modal): `ConversationStore` and
  `GoalStore` (JSON files in Application Support), `AccountStore` (last plan from the server), `ChatController`
  (sending, history, errors, Lumi's mood), `PurchaseManager`, `SpeechRecognizer`, `SpeechSynthesizer`, `AppSettings`.
- **Debug:** a debug build opens a screen at launch from `LUMI_OPEN`, e.g.
  `SIMCTL_CHILD_LUMI_OPEN=lumi://settings xcrun simctl launch booted sg.chatbot.ios` (`menu`, `ideas`, `goals`,
  `settings`, `premium`, `voice`). `SIMCTL_CHILD_LUMI_DEMO_CHAT=1` inserts and opens a sample conversation (no
  API call, no free message used); `SIMCTL_CHILD_LUMI_VOICE_PREVIEW=1` opens voice mode without the microphone;
  `SIMCTL_CHILD_LUMI_DEMO_ATTACH=1` puts a text file in the composer; `SIMCTL_CHILD_LUMI_DEMO_EVENTS=1` adds three
  events today to the simulator's calendar (after `xcrun simctl privacy booted grant calendar sg.chatbot.ios`).
  `SIMCTL_CHILD_LUMI_DEMO_SAY='Add gym tomorrow at 7am|What's on my calendar today?'` types on-device commands into a
  new chat (others are ignored, so no API call); add `SIMCTL_CHILD_LUMI_DEMO_ALLOW=1` to tap Allow too.
  `SIMCTL_CHILD_LUMI_DEMO_ASK='question'` asks Apple Intelligence in a new chat with the API blocked (never uses a
  free message); `SIMCTL_CHILD_LUMI_QUOTA_USED=10` pretends today's free messages are used;
  `SIMCTL_CHILD_LUMI_DEMO_CELEBRATE=1` with `LUMI_OPEN=lumi://premium` plays the purchase celebration (nothing bought).
  `SIMCTL_CHILD_LUMI_PREVIEW_PREMIUM=1` shows the whole app as Premium with a made-up plan (never saved, server plans
  ignored, image requests make a sample picture on the device; nothing is sent); `SIMCTL_CHILD_LUMI_OPEN_LATEST=1`
  opens the most recent conversation. `SIMCTL_CHILD_LUMI_PREVIEW_FREE=1` is the same for the free plan; `SIMCTL_CHILD_LUMI_DEMO_PLANS=1` shows made-up plans on
  the paywall (buying one just fails); `SIMCTL_CHILD_LUMI_PAYWALL_SIZE=375x647` squeezes the paywall to a small iPhone's
  size. `SIMCTL_CHILD_LUMI_SETTINGS_BOTTOM=1` scrolls Settings to Support and Legal.
  `SIMCTL_CHILD_LUMI_DEMO_EVENTS=tomorrow` (or a number of days) and `SIMCTL_CHILD_LUMI_CALENDAR_DAY=2` put the demo events
  on a later day and open the calendar there; `SIMCTL_CHILD_LUMI_SHOWCASE=chat|image|goals|goal` sets up clean demo content for the App Store screenshots
  (`Tools/make-store-screenshots.swift` frames them; see `outputs/nexa-ai/02-metadata/visual-assets-spec.md`). `SIMCTL_CHILD_LUMI_PRINT_DEVICE=1` prints the install's anonymous device id (for
  `sudo chatbot-api premium dev_… --days 1`); `SIMCTL_CHILD_LUMI_IMAGE_MODE='prompt|style|aspect'` opens the composer's image mode with that text (add
  `SIMCTL_CHILD_LUMI_IMAGE_MODE_SEND=1` to send it); `SIMCTL_CHILD_LUMI_DEMO_IMAGE='prompt|style|aspect'` creates one image
  (a real, paid request when the server says Premium). Real images were verified on 2026-12-24 (simulator device
  given 1 day of premium with the owner's OK).
  Links also: `calendar`, `connected-apps`, `attach`. Onboarding: `SIMCTL_CHILD_LUMI_ONBOARDING_PAGE=0…4` opens a page and
  `SIMCTL_CHILD_LUMI_AUTOPLAY=1` presses through to the end. The onboarding flag is
  `settings.onboarding.completed`: set it with both
  `xcrun simctl spawn booted defaults write sg.chatbot.ios settings.onboarding.completed -bool NO` and
  PlistBuddy on the app container's `Library/Preferences/sg.chatbot.ios.plist` (the cached value wins otherwise).
- **Performance trap:** in anything driven by `TimelineView`, keep time-based values bounded (e.g. a stroke's
  `dashPhase` modulo the dash length). An unbounded `dashPhase` froze the main thread on launch once.

## The API (read `Docs/Chatbot-API.md` before working on networking, plans or purchases)

`Docs/Chatbot-API.md` is the complete reference. It is a copy; the master is
`~/Desktop/Projects/My Projects/Chatbot API/docs/API.md` (re-copy it if the API changes).

### Use the ready-made client; never write the networking by hand

- **Already in place:** `Chatbot-ios/Chatbot/ChatbotSecrets.swift`: this app's obfuscated keys, **key set 2**
  (`kp5x8hjd2tpx` active, `k8y64q36ggfs` and `km8cm82vg3di` spare). It is in `.gitignore`: **never commit it,
  never print it, never edit it.** To make it again (same keys): in the API project run
  `.venv/bin/python tools/keys.py key-set-files --app-name sg.chatbot.ios --set 2` and copy
  `client/generated/sg.chatbot.ios-set2/ChatbotSecrets.swift` here.
- **Copied** on 2026-12-19: `Chatbot-ios/Chatbot/ChatbotAPIClient.swift`, from
  `~/Desktop/Projects/My Projects/Chatbot API/client/swift/ChatbotAPIClient.swift` (re-copy it whenever it changes
  in the API project; never fork it here).
- Main calls (`ChatbotAPIClient.shared`, an actor, all `async throws`): `chat(_:history:) -> ChatbotReply`,
  `plan() -> ChatbotPlan`, `verifyApplePurchase(signedTransaction:) -> ChatbotPlan`, `syncAppleEntitlements()`.
  Errors: `ChatbotError.server(status:code:message:plan:)`, `.badResponseSignature`, `.invalidResponse`; network
  problems come as `URLError`.
- The client already does, by itself: anonymous sign-in with a Secure Enclave key, signing every request, token
  refresh, fixing a wrong phone clock, certificate pinning, checking every response's signature, and moving to a
  spare app key if the owner switches keys. Don't add any of this again.

### Rules of the API the app must follow

- **Free plan: 3 messages in total, ever** per install. The 4th answer is error `free_limit_reached` (HTTP 402):
  show the paywall. Every answer carries `plan` (`premium`, `premium_until`, `free_remaining`): show it in the UI.
  The owner can change limits, models and the prompt in the dashboard at any time: **never hard-code them**; read
  `plan` and react to error codes.
- **Premium products** (exact ids): `sg.chatbot.ios.weekly`, `sg.chatbot.ios.monthly`, `sg.chatbot.ios.yearly`
  (auto-renewing). The server also knows `sg.chatbot.ios.lifetime` (non-consumable), but the owner decided on
  2026-12-24 that the app sells only the three subscriptions. Use StoreKit 2. After a purchase send
  `verification.jwsRepresentation` to `verifyApplePurchase`; call `syncAppleEntitlements()` at launch and from
  "Restore purchases"; also send every `Transaction.updates` item. The server has no App Store Server API key, so
  the app must send renewals.
- **The server stores no conversations.** Chats stay on the device (`ConversationStore`) and recent turns go as
  `history` (at most 20 turns and 24,000 characters; one message at most 4,000 characters).
- **What the API does not do (today):** no streaming (the whole reply comes at once, usually 1–5 s: show a typing
  indicator), no images or files (text only), replies of at most about 1,500 words, and one system prompt set on the
  server (different personas or modes in the app would need a server change, ask the owner first). Replies are
  plain text with Markdown: render it.
- Xcode's local StoreKit testing file produces receipts the server refuses (not signed by Apple). Test purchases
  with a Sandbox Apple Account on a device, or TestFlight.
- A bug that sends bad signatures can get the developer's IP banned after 2 attempts. Unban in the dashboard
  (Blocked IPs) or: `ssh -i ~/.ssh/oracle_shorts ubuntu@92.6.239.236 sudo chatbot-api unban <ip>`.
- Dashboard (owner's 2-step login): `https://chatbot-admin.92-6-239-236.sslip.io`: this app's devices, plans,
  purchases, messages per day; give premium or give back free messages to a test device; switch keys.

## Rules

- Never put the Gemini key or any server secret in the app. Never log tokens, signatures or keys.
- Never disable certificate pinning or response-signature checks.
- Premium is decided by the server (`plan`), never by the app alone. `AccountStore.isPremium` also ends at the server's own
  `premium_until` (so an expired subscription stops counting while offline); the next plan from the server wins.
- Server changes belong in the API project (`~/Desktop/Projects/My Projects/Chatbot API`, deployed with
  `bash deploy/deploy.sh`), not here. Don't change the live server from this project unless the owner asks.
- Don't commit or push unless the owner asks.
