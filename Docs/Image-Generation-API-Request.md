# Request for the Chatbot API: image generation (Premium)

> **Status (2026-12-23): done and live.** `POST /v1/images` is deployed on the live server, the client has
> `ChatbotAPIClient.generateImage` (docs/API.md section 6), and the app calls it (`ImageService.imageEndpointLive =
> true`). This file is kept as the original request.

The Lumi app (`sg.chatbot.ios`) now has a complete image feature: an **Images** screen, "Create an image of…"
in chat, a gallery, sharing and saving. It is **Premium only**. The app is waiting on the server: the Chatbot
API has no image endpoint, and the app must call it through the ready-made `ChatbotAPIClient` (no hand-written
networking). This file is what the API project needs to add. Server changes belong in the API project
(`~/Desktop/Projects/My Projects/Chatbot API`), not in the app.

## Endpoint

`POST /v1/images`: signed like `/v1/chat` (token + device key), JSON in and out.

Request:

```json
{ "prompt": "A cozy cabin in snowy mountains at sunset", "style": "auto", "aspect": "square" }
```

| Field | Values |
|---|---|
| `prompt` | 1 to 1,000 characters |
| `style` | `auto`, `photo`, `illustration`, `threeD`, `anime`, `watercolor`, `sketch` (the server turns it into prompt wording) |
| `aspect` | `square` (1:1), `portrait` (3:4), `landscape` (4:3) |

Answer `200`:

```json
{ "image": "<base64 of a JPEG or PNG, at most about 1.5 MB>", "mime_type": "image/jpeg", "model": "…", "plan": { … } }
```

Like every answer, it must be signed by the server key, and the response signature covers the body.

## Rules for the server

- **Premium only.** A free plan gets `402 premium_required`, with `plan`, in the same error format as the
  other errors.
- A per-device daily cap for premium (the owner picks it in the dashboard, e.g. 30 a day):
  `429 image_daily_limit_reached`.
- Model: one of Google's image models through the same Gemini key (the owner's choice in the dashboard,
  like the chat models). Safety refusals → `422 image_refused` with a short readable `message`.
- Busy or failed → `503 image_unavailable` (the app shows "try again").
- The rate-limit, strike and signature rules of section 11 of `docs/API.md` apply as usual. The body limit for
  the request stays small; only the answer is large.
- Add the endpoint, its errors and the limits to `docs/API.md`, then re-copy that file to
  `Chatbot-ios/Docs/Chatbot-API.md`.

## Client

Add to `client/swift/ChatbotAPIClient.swift`:

```swift
public struct ChatbotImage: Sendable { public let data: Data; public let mimeType: String; public let plan: ChatbotPlan }
public func generateImage(prompt: String, style: String, aspect: String) async throws -> ChatbotImage
```

Then re-copy the client into `Chatbot-ios/Chatbot/`.

## Connecting the app (one place)

In `Chatbot-ios/Services/ImageService.swift`, replace the body of `requestImage(_:style:aspect:)` with the call
shown in its comment:

```swift
let image = try await ChatbotAPIClient.shared.generateImage(prompt: prompt, style: style.rawValue, aspect: aspect.rawValue)
account.apply(image.plan)
return image.data
```

Map the new error codes in `ImageService` (`premium_required` → paywall, `image_daily_limit_reached`,
`image_refused`, `image_unavailable` → readable messages). Until then the app answers every request with
"Image creation is almost ready" and prints `[Lumi AI] 🖼️ Image creation is not available on the Chatbot API yet`.
