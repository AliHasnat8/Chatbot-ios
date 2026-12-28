# Reply to App Review: Guideline 1.2 (paste into App Store Connect)

Fill in the two places marked [OWNER] before sending. Attach `Nexa-AI-Content-Safety.pdf`.

---

Hello App Review team,

Thank you for the review. Nexa AI uses the Google Gemini API directly for all answers and images, with Google's
safety filters on every request. In this build (1.0, build 2) we also added our own safeguards
inside the app. Answers to each question:

**1. How the app filters objectionable material**

Every request passes through three layers:

- **On-device filter, before generation.** Every image description and every chat message is checked on the
  device before anything is sent. Blocked requests are never sent, and the user sees a clear message. The filter
  catches common tricks (look-alike digits, spaced or dotted letters, accents) in all 13 languages of the app.
  The full list is in section 5 of the attached document.
- **Google Gemini safety filters, before and after generation.** Google's safety system checks each prompt and each
  generated result. A refused image is shown to the user as "This image can't be created". Our server never tries
  another model to get round a refusal.
- **Reports and human review, after generation.** Every answer and image has a Report button. Reports are reviewed
  by us within 24 hours.

Text prompts are filtered on the device and by Gemini. **Uploaded photos are never used to generate or edit
images.** A photo attached in chat is read on the device (Apple Vision) and only its text is sent; the photo never
leaves the device. Generated results are checked by Gemini's output filters, and users can report and hide them.

**2. Preventing sexual content and intimate edits of real people**

- The app has **no photo editing, no face-based or photo-based generation and no image-to-image feature**. The image
  model only receives a text description plus a fixed style sentence, so no one can upload a real person's photo
  to edit it.
- The on-device filter always blocks sexual and nude content and child-safety terms, including any child-related
  word combined with sexual or revealing words, or an age under 18. It also always blocks "undress", "nudify",
  "deepfake", "face swap", "x-ray clothes", voyeurism and similar requests, in chat and in images.
- Google's image models also refuse sexual content and sensitive depictions of real people.
- Before the first request, users see the consent screen. It explains what is sent to Google Gemini and states our
  zero-tolerance rules, with links to the Privacy Policy and Terms of Use.

**3. Consistency, remote content and testing**

- All 45 templates (styles, shapes, idea cards, suggestions, Ideas library) are built into the app. **None is
  delivered remotely.**
- Every way of creating content goes through the same filter: custom prompts, templates, "Surprise me", "Use
  again", retries, voice mode and the chat. The filter runs before the Premium check, so free users are filtered
  too.
- An automated adversarial suite (88 objectionable prompts, 56 harmless look-alikes) runs after every filter change
  and before every release. The lists are reviewed monthly and after every report. The latest result was 88/88
  blocked and 56/56 allowed (see section 6 of the document).

**4. Actions on violating content and users**

- A blocked request shows a warning, and nothing is sent.
- 5 blocked requests within 24 hours pause image creation on that device for 24 hours. The count is kept in the
  Keychain, so reinstalling the app does not reset it.
- Reported content is hidden on the device immediately. We review reports within 24 hours.
- We block a device that breaks the rules from our server; it can then no longer use Nexa.

**5. Promotion outside the App Store**

[OWNER: either "Nexa AI is not promoted anywhere outside the App Store at this time." or list the website, social
and ad links, and confirm that the features, services and pricing they show match the app: free plan with daily free
messages; Nexa Premium weekly, monthly and yearly subscriptions.]

**No user-to-user features**

There are no accounts, profiles, feeds, comments or messaging. Chats and images are stored only on the user's device,
and our server stores no conversations, prompts or images. Nothing a user creates can be seen by other users. The
demo video shows this.

**Attachments**

- Document: Nexa-AI-Content-Safety.pdf (template index, removed templates, blocked terms, adversarial testing).
- Demo video (2:32, recorded from the app in the iOS Simulator, with a caption naming each step): [OWNER: paste the YouTube or Google Drive link].

Thank you,
Nexa AI support (tirazshah@icloud.com)
