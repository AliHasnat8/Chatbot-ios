# What to do now (Apple rejection, guideline 1.2)

Everything is in this folder: `outputs/nexa-ai/04-review/`

## 1. Fix your Terms page (5 minutes)
1. Open Google Sites and edit the page https://sites.google.com/view/sg-terms/home
2. Delete the old text and paste everything from `terms-of-use.md`, from "**Nexa AI Terms of Use**" to the end.
3. Click **Publish**.

## 2. Add Gemini to your Privacy Policy (2 minutes)
Edit https://sites.google.com/view/sg-privacypolicy/home and add this paragraph, then click **Publish**:

> **Nexa AI and artificial intelligence.** Nexa AI has no account. Chats, goals and images are stored only on your
> device. When you send a message or describe an image, the text (with recent chat turns and any text read from your
> attachments) is sent over an encrypted connection to the Google Gemini API to create the answer. It is not stored on
> our server. Our server keeps only an anonymous device id, your plan and daily message counts. Photos you attach are
> read on your device and are never uploaded. Google's handling of this data is described at
> https://ai.google.dev/gemini-api/terms

## 3. Upload the new build (10 minutes)
1. Open `Chatbot-ios.xcodeproj` in Xcode.
2. Click the **Chatbot-ios** target, open **Signing & Capabilities**, and choose your **Team**.
3. At the top, choose **Any iOS Device (arm64)** as the destination.
4. Choose **Product → Archive**.
5. When the Organizer window opens, choose **Distribute App → App Store Connect → Upload**, then **Next** until it
   finishes. This is version **1.0 (2)**.
6. Wait about 10 to 30 minutes until build 2 shows in App Store Connect → TestFlight.

## 4. Upload the video (5 minutes)
1. The file is `Nexa-AI-Demo.mp4`.
2. **YouTube:** open youtube.com and choose **Create → Upload video**. Set visibility to **Unlisted**, then click
   **Publish** and copy the link.
   **Or Google Drive:** upload the file, choose **Share → General access → Anyone with the link → Copy link**.
3. Check the link in a private browser window. It must play without logging in.

## 5. Reply to Apple in App Store Connect (10 minutes)
1. Go to App Store Connect → **Apps → Nexa AI**.
2. Open version **1.0**. In the **Build** section, remove the old build and add **build 2**. Click **Save**.
3. In **App Review Information → Notes**, paste the "App Review notes" from `../02-metadata/apple-metadata.md`.
4. Open the rejection message (**App Review** in the left menu, or the message link in Apple's email) and click
   **Reply**.
5. Open `reply-to-app-review.md`. Copy the text between the two `---` lines, paste it, and fill in the two
   **[OWNER]** places:
   - **Promotion:** if you don't advertise the app anywhere, write "Nexa AI is not promoted anywhere outside the
     App Store at this time."
   - **Video:** paste your video link.
6. Attach `Nexa-AI-Content-Safety.pdf` (use the paperclip or "Attach file").
7. Click **Send**.
8. Go back to the version page and click **Resubmit to App Review** (or **Add for Review**, then **Submit**).

## Good to know
- **The video is from the iPhone Simulator.** Apple asked for a recording from a physical device, so they may ask
  for one. If they do, record your iPhone following `demo-video-script.md` (about 5 minutes; set up the Mail app
  first so reports send a real email). Then reply with that link instead.
- **Reports come to tirazshah@icloud.com.** Answer or act on each one within 24 hours. To block a device, open the
  dashboard's Devices page and click **Block**.
