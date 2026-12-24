# Nexa AI: ASO launch checklist

## Must fix before submitting
- [ ] **Bundle ID**: the Xcode project currently says `sg.chatbot.ioss` (extra "s"). App Store Connect app 6849458606,
      the subscriptions and the server's purchase check all use `sg.chatbot.ios`. Set it back before archiving.
- [ ] App Store Connect → create the subscription group "Nexa Premium" with `sg.chatbot.ios.weekly`, `.monthly`,
      `.yearly` (names and descriptions in `apple-metadata.md`), prices, and the free trial on Yearly if wanted.
- [ ] Rename the App Store Connect app to `Nexa AI: Chatbot & Assistant` (App Information → Name).

## Paste the metadata (App Store Connect)
- [ ] App Information: Name, Subtitle, Primary category Productivity, Secondary Utilities, Privacy Policy URL
      `https://sites.google.com/view/sg-privacypolicy/home`.
- [ ] Version 1.0: Promotional Text, Description, Keywords, Support URL (a page with the support email), Marketing URL
      (optional), What's New.
- [ ] Upload the 10 screenshots (6.9" iPhone + 13" iPad) from `visual-assets-spec.md`.
- [ ] Age rating questionnaire (AI chat with user-generated content: answer honestly; usually 12+ or higher).
- [ ] App Privacy: no data collected for tracking; messages are sent to the service only to answer (not stored),
      device identifier for the free-message count; purchases.
- [ ] Review notes: how Premium works, that calendar changes need Allow, and a Sandbox path to test the paywall.

## After launch (week 1–4)
- [ ] Watch impressions → product page views → downloads in App Analytics; conversion below ~3% means the first
      3 screenshots need work.
- [ ] Product Page Optimization: test screenshot 1 ("Your personal AI assistant" vs. "Ask anything, instantly").
- [ ] Ask for ratings at a happy moment (after a good answer or a created image), at most 3 times a year
      (`SKStoreReviewController` / `requestReview`).
- [ ] Update the Promotional Text for seasons and new features (no review needed).
- [ ] Add localized metadata for the biggest markets you target (each adds 30 + 30 + 100 keyword characters).
