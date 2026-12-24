# Nexa: 3D character brief (for the designer)

Nexa is the face of the app **"Nexa AI: Your Personal Assistant"** (iPhone and iPad). It appears on the splash
screen, in onboarding, in the header of every screen, big on the empty chat screen, in voice mode and on the
paywall. Until your model arrives the app uses a stand-in built in code, so every screen is already designed
around Nexa's size and motion.

## The character

- **Who:** a small, friendly, round helper: a soft glowing orb with big kind eyes, rosy cheeks, a little smile,
  two small floating hands (no arms), and a short antenna with a light on top that glows when Nexa thinks.
- **Feel:** cute, calm, trustworthy; a premium toy look (soft clear-coat plastic, gentle subsurface glow), not
  cartoon-flat and not realistic.
- **Colours** (the stand-in uses these named colours from the app's asset catalog; keep the same mood):
  - body: very pale blue / near white (`NexaBody`)
  - antenna light and inner glow: bright friendly blue (`NexaGlow`)
  - eyes and mouth: deep navy (`NexaEye`)
  - cheeks: soft pink (`NexaCheek`)
- **Reference:** run the app in the Simulator to see the stand-in and how it moves (or ask for screenshots).
  The app's style follows a clean, white, blue-accented "personal assistant" look.

## Deliverables

1. **`Nexa.usdz`**: the model (required)
   - Y up, facing +Z (towards the camera), origin at the centre of the body.
   - Any size: the app centres it and scales it to fit. Keep hands and antenna inside a roughly round silhouette.
   - Physically based materials: base colour, roughness, metallic, normal; emissive for the antenna light.
   - At most about 30,000 triangles; textures 1024 × 1024 (2048 at most).
   - **One seamless looping idle animation baked in** (2–4 s: breathing, a blink, a slight hand drift). The app
     plays it on repeat, and adds the moods on top by moving the whole model (float, sway, lean, jump).
   - No lights or cameras in the file; the app has its own studio lighting.
   - Blender: apply all transforms, then File › Export › Universal Scene Description, and pick `.usdz`.
     Check it in Apple's Reality Composer or Quick Look before sending.
2. **Mood animations** (optional now; they can be wired in later with a small code change). The same rig, as
   separate clips:
   `wave` (hello), `thinking` (eyes up, hand on chin, light pulsing), `happy` (little jump),
   `listening` (leaning in, nodding), `talking` (mouth moving, hand gestures).
   Send each as its own file: `Nexa-wave.usdz`, `Nexa-thinking.usdz`, and so on.
3. **App icon**: 1024 × 1024 PNG, Nexa's face on a soft blue gradient, no transparency, nothing important near
   the corners.
4. **Marketing renders** (optional): Nexa in each mood on a transparent background (PNG, 2048 px), for the App
   Store screenshots and the website.

## Putting it in the app (developer)

- Drop `Nexa.usdz` into `Chatbot-ios/Character/`. The folder is synced, so it is bundled automatically.
- `NexaRig` loads it if it is present (centres it, scales it to fit, loops its animation) and only builds the
  stand-in when it is missing. Nothing else changes.
- The icon goes into `Assets.xcassets/AppIcon.appiconset`.
