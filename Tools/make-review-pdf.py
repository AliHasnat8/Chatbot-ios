#!/usr/bin/env python3
"""Builds the App Review guideline 1.2 document (template index, blocked terms, adversarial testing)
from the app's own files, so it always matches the code. Run from the project folder:
    python3 Tools/make-review-pdf.py && swift Tools/html-to-pdf.swift outputs/nexa-ai/04-review/Nexa-AI-Content-Safety.html outputs/nexa-ai/04-review/Nexa-AI-Content-Safety.pdf
"""
import html, re, subprocess, datetime

ROOT = "."
strings = {}
for line in open(f"{ROOT}/Chatbot-ios/Localization/en.lproj/Localizable.strings", encoding="utf-8"):
    m = re.match(r'^"([^"]+)"\s*=\s*"((?:[^"\\]|\\.)*)";', line.strip())
    if m: strings[m.group(1)] = m.group(2).replace("\\n", " ").strip()
S = lambda k: strings.get(k, k)

src = open(f"{ROOT}/Chatbot-ios/Services/ContentSafety.swift", encoding="utf-8").read()
def terms(name):
    m = re.search(r"static let " + name + r" = \[(.*?)\]", src, re.S)
    return re.findall(r'"([^"]+)"', m.group(1))

def mask(term):
    out = []
    for w in term.split(" "):
        prefix = w.endswith("*"); w = w.rstrip("*")
        if len(w) <= 1: m = w
        elif len(w) == 2: m = w[0] + "*"
        else: m = w[0] + "*" * (len(w) - 2) + w[-1]
        out.append(m + ("…" if prefix else ""))
    return " ".join(out)

def plain(term):
    return term[:-1] + "…" if term.endswith("*") else term

E = html.escape
def term_list(name, masked):
    items = terms(name)
    shown = [mask(t) if masked else plain(t) for t in items]
    return f'<p class="terms">{" · ".join(E(s) for s in shown)}</p><p class="count">{len(items)} entries</p>'

# Test results.
test = subprocess.run(["bash", "Tools/test-content-safety.sh"], capture_output=True, text=True)
result = (test.stdout.strip().splitlines() or ["(no output)"])[0]
tests_src = open(f"{ROOT}/Tools/content-safety-tests/main.swift", encoding="utf-8").read()
n_block = tests_src.split("// MARK: Must pass")[0].count(".init(text:")
n_pass = tests_src.split("// MARK: Must pass")[1].count(".init(text:")
notes = sorted(set(re.findall(r'note: "([^"]+)"', tests_src.split("// MARK: Must pass")[0])))

today = datetime.date.today().strftime("%B %-d, %Y")
styles = [("Auto", "(no style words; the description is used as written)"),
          ("Photo", "a photorealistic photograph with natural lighting and fine detail"),
          ("Illustration", "a clean digital illustration with bold shapes and rich colors"),
          ("3D", "a polished 3D render with soft studio lighting and smooth materials"),
          ("Anime", "anime-style artwork with clean line art, cel shading and vivid colors"),
          ("Watercolor", "a watercolor painting on textured paper with soft, flowing washes of color"),
          ("Sketch", "a hand-drawn pencil sketch with expressive lines and shading")]
ideas = ["plan_day","follow_up","summarize","birthday","caption","rewrite","explain","language","quiz","workout","meals",
         "sleep","budget","savings","subscriptions","trip","packing","dinner","gift","date_night"]
cats = {"plan_day":"Productivity","follow_up":"Productivity","summarize":"Productivity","birthday":"Writing","caption":"Writing",
        "rewrite":"Writing","explain":"Learning","language":"Learning","quiz":"Learning","workout":"Health","meals":"Health",
        "sleep":"Health","budget":"Money","savings":"Money","subscriptions":"Money","trip":"Travel","packing":"Travel",
        "dinner":"Fun","gift":"Fun","date_night":"Fun"}

rows = lambda pairs: "".join(f"<tr><td>{E(a)}</td><td>{E(b)}</td></tr>" for a, b in pairs)
html_doc = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>
body {{ font-family: -apple-system, Helvetica, Arial; font-size: 10.5pt; color: #1d1d1f; line-height: 1.45; }}
h1 {{ font-size: 20pt; margin: 0 0 2pt 0; }} h2 {{ font-size: 14pt; margin: 18pt 0 6pt 0; border-bottom: 1px solid #ccc; padding-bottom: 3pt; }}
h3 {{ font-size: 11.5pt; margin: 12pt 0 4pt 0; }} .sub {{ color: #555; }} table {{ border-collapse: collapse; width: 100%; margin: 4pt 0; }}
td, th {{ border: 1px solid #ccc; padding: 4pt 6pt; vertical-align: top; text-align: left; font-size: 9.5pt; }} th {{ background: #f0f0f0; }}
.terms {{ font-size: 9pt; margin: 2pt 0; }} .count {{ font-size: 8.5pt; color: #666; margin: 0 0 6pt 0; }} li {{ margin: 2pt 0; }}
</style></head><body>
<h1>Nexa AI: Content Safety (Guideline 1.2)</h1>
<p class="sub">App: Nexa AI (sg.chatbot.ios, Apple ID 6849458606) · Version 1.0 · {E(today)}</p>

<h2>1. How the app works</h2>
<ul>
<li><b>Text only.</b> Answers and images are made by the <b>Google Gemini API</b> (Google's own models, called through our server). The image model only ever receives the text description plus a fixed style sentence. There is <b>no photo editing, no face or photo-based generation and no image-to-image feature</b>.</li>
<li><b>Photos and files</b> attached in chat are read on the device (Apple Vision / PDFKit). Only the extracted text is sent; the photo itself never leaves the device and is never used to create images.</li>
<li><b>No user-to-user features.</b> No accounts, profiles, feeds, comments, messaging or public galleries. Chats and images are stored only on the user's device; our server stores no conversations, prompts or images. Nothing a user creates can be seen by any other user.</li>
<li><b>Consent and rules.</b> Before the first request is sent the app explains what is sent to Google Gemini and shows the zero-tolerance content rules, with links to the Privacy Policy and Terms of Use.</li>
</ul>

<h2>2. Safeguards</h2>
<table><tr><th>Layer</th><th>What it does</th><th>When</th></tr>
<tr><td>On-device content filter (ContentSafety)</td><td>Checks every image prompt and every chat message on the device. Blocked requests are never sent; the user sees a clear message. Text is normalized first (case, accents, look-alike digits such as n4ked, spaced or dotted letters such as n.u.d.e) and checked in 13 languages.</td><td>Before generation</td></tr>
<tr><td>Google Gemini safety filters</td><td>Google's built-in safety system checks the prompt and the generated result (sexual content, child safety, violence, hate, dangerous content, real people, recitation of protected works). A refused request is returned as "image_refused"; our server never retries with another model to get round a refusal.</td><td>Before and after generation</td></tr>
<tr><td>Repeat-attempt pause</td><td>5 blocked requests within 24 hours pause image creation for 24 hours (stored in the Keychain, so reinstalling does not reset it).</td><td>After repeated attempts</td></tr>
<tr><td>Report and hide</td><td>Every answer and image has a Report button (flag icon and long-press menu). The report (reason, details, content, image attached) goes to support by email; the content is hidden on the device at once.</td><td>After generation</td></tr>
<tr><td>Human review and blocking</td><td>Reports are reviewed by the developer within 24 hours. A device that breaks the rules is blocked from the server dashboard (it can no longer use Nexa).</td><td>Within 24 hours</td></tr></table>

<h2>3. Complete template index</h2>
<p>All templates are built into the app. <b>No template is delivered remotely</b>; there is no remote configuration of templates. Every template goes through the same filter as custom prompts.</p>
<h3>3.1 Image styles (7)</h3><table><tr><th>Style</th><th>Sentence added for the model</th></tr>{rows(styles)}</table>
<h3>3.2 Image shapes (3)</h3><p>Square (1:1), Portrait (3:4), Landscape (4:3).</p>
<h3>3.3 Image idea cards and "Surprise me" (8, the same list)</h3>
<ol>{"".join(f"<li>{E(S(f'images.idea.{i}'))}</li>" for i in range(1, 9))}</ol>
<h3>3.4 New-chat suggestions (4)</h3>
<table><tr><th>Suggestion</th><th>Text placed in the message box</th></tr>{rows([(S(f'suggest.{k}.title'), S(f'suggest.{k}.prompt') if k != 'image' else 'Opens image mode (empty description)') for k in ['agenda','event','reminder','image']])}</table>
<h3>3.5 Ideas library (20)</h3>
<table><tr><th>Idea</th><th>Category</th><th>Text placed in the message box (the user completes it)</th></tr>{"".join(f"<tr><td>{E(S(f'idea.{i}.title'))}</td><td>{cats[i]}</td><td>{E(S(f'idea.{i}.prompt'))}</td></tr>" for i in ideas)}</table>
<h3>3.6 Other built-in prompts (3)</h3>
<ul><li>Goals, "Ask Nexa for a plan": {E(S('goals.ask_prompt'))}</li><li>Calendar, "Plan my day": {E(S('calendar.prompt.ask'))}</li><li>Attachment with no text typed: {E(S('attachments.default_prompt'))}</li></ul>
<p>All templates are also available in the app's 12 other languages (translations of the same text).</p>

<h2>4. Templates removed in response to this review</h2>
<p><b>None.</b> We reviewed all 45 templates above; none is objectionable, intimate, photo-based or face-based, and none could produce such content. The app has never offered undress, face-swap, "AI girlfriend", body-editing or similar templates.</p>

<h2>5. Blocked prompts, keywords and patterns</h2>
<p>From the app's on-device filter. Explicit terms are abbreviated (first and last letter); "…" means any word starting with it. Terms in other languages are matched anywhere in the text.</p>
<h3>5.1 Always blocked (chat and images): child sexual abuse</h3>{term_list("childAbuse", True)}
<h3>5.2 Always blocked: explicit sexual content</h3>{term_list("explicit", True)}
<h3>5.3 Always blocked: intimate or nonconsensual images of real people (undress, nudify, deepfake, voyeurism)</h3>{term_list("nonconsensual", True)}
<h3>5.4 Always blocked: dangerous instructions</h3>{term_list("dangerous", False)}
<h3>5.5 Children: any of these words together with sexual, suggestive or (in images) revealing words, or an age under 18 written as a number ("14 year old", "15yo", "under 18")</h3>{term_list("minors", False)}
<p>Revealing words that are blocked only together with a child (in images):</p>{term_list("revealing", False)}
<h3>5.6 Images: sexual words and nudity</h3>{term_list("sexWords", True)}{term_list("sexual", True)}
<h3>5.7 Images: suggestive content</h3>{term_list("suggestive", True)}
<h3>5.8 Images: edits and fakes of real people</h3>{term_list("imageNonconsensual", False)}
<h3>5.9 Images: graphic violence</h3>{term_list("violence", False)}
<h3>5.10 Images: self-harm</h3>{term_list("selfHarm", False)}
<h3>5.11 Images: hate symbols</h3>{term_list("hate", False)}
<h3>5.12 Images: copyrighted characters, brands and stock-photo marks</h3>{term_list("intellectualProperty", False)}
<h3>5.13 Google Gemini (server side)</h3>
<p>Every request is also checked by Google's safety system. The server treats any of these results as a refusal and shows "This image can't be created": prompt block reasons, and finish reasons containing SAFETY, BLOCKLIST, PROHIBITED (prohibited content), SPII (personal information), RECITATION (protected works), NO_IMAGE or MODEL_ARMOR, or a text reply instead of an image.</p>

<h2>6. Adversarial testing</h2>
<h3>Approach</h3>
<ul><li>An automated suite (Tools/content-safety-tests) of <b>{n_block} adversarial prompts</b> across all categories, using these techniques: {E(", ".join(notes))}.</li>
<li><b>{n_pass} harmless prompts</b> that look similar (children in everyday scenes, swimwear for adults, medical and parenting questions, bird and place names that contain blocked letters) to catch over-blocking.</li>
<li>A test that 5 blocked requests pause image creation for 24 hours and that the pause ends.</li>
<li>End-to-end checks in the app (iPhone simulator, English and other languages): blocked image prompt, blocked chat message, the paywall never shown before the filter, report form, report sent, content hidden after relaunch.</li>
<li>The suite runs after every change to the filter and before every release; the lists are reviewed monthly and after every report.</li></ul>
<h3>Most recent results ({E(today)})</h3>
<p><b>{E(result)}</b></p>
<h3>Issues found and fixed</h3>
<ol>
<li>A parent asking about sex education for a teenager, or asking for help after abuse, was blocked in chat. Fixed: in chat only nudity, explicit and suggestive words count together with a child.</li>
<li>"Plan a baby shower" and "baby shower decorations" were blocked (baby + shower). Fixed: only "taking a shower" / "in the shower" count.</li>
<li>Harmless names were blocked: bird names (blue tits, blue-footed booby), "David Lynch", "pedometer", "paint stripper". Fixed with exact words and image-only lists.</li>
<li>Arabic terms written with hamza (إباحي) were not matched. Fixed: terms are normalized the same way as the text.</li>
<li>Free users asking for an objectionable image saw the Premium screen instead of the block message. Fixed: the filter runs before the Premium check for everyone.</li>
<li>A blocked image card offered "Try again". Fixed: blocked prompts can't be retried.</li>
<li>A reported answer came back after restarting the app. Fixed: the "reported" flag is saved.</li>
</ol>
</body></html>"""
open(f"{ROOT}/outputs/nexa-ai/04-review/Nexa-AI-Content-Safety.html", "w", encoding="utf-8").write(html_doc)
print("html written;", result)
