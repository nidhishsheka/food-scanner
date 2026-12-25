# AI explanations

Version `ai-prompt-0.1`. Optional, off by default. Decisions 005 and 015.

## What it does

On the result screen, "In plain words" can:

- **Explain in plain words**: under 100 words on what the grade means and the two or three things that matter most.
- **Ask about this product**: short answers to the user's questions, with the conversation so far.

Everything else in the app works the same with AI off.

## What the model sees

Only the **facts sheet** built by `lib/ai/facts_sheet.dart`, as JSON:

| Field | From |
|---|---|
| product, brand, basis (per 100 g / 100 ml) | the observation |
| grade status, grade, score out of 100, points, category, algorithm | `GradeResult` |
| data confidence, missing values, notes | `GradeResult` |
| grade breakdown (component, value, points, for/against, counted) | `GradeResult.breakdown`, components with points only |
| what to watch / what's good / worth knowing (title, detail, reference) | `buildInsights` |
| nutrition values | normalised facts, **without values that failed validation** |
| serving size | the label |
| allergens, may contain, additives (name, INS, function), sugar ingredients | `analyzeIngredients` |
| ingredients text | the label, cut at 800 characters |

Never sent: scan history, photos, other products, settings, anything about the user.

## Instructions to the model

`lib/ai/prompts.dart`. In short: use only the facts; no new numbers, nutrients, ingredients or health effects; never change or argue with the grade; say when the facts don't answer; no medical advice, and point to the pack and a doctor for allergies and conditions; plain short English, no markdown. Temperature 0.2, at most 400 tokens.

## Checking the answer

`lib/ai/grounding.dart` extracts every number in the answer and looks for it in the facts sheet, allowing rounding (0.88 → 0.9, 479.6 → 480, within 1%). Small counting numbers (1–3) are allowed. Numbers that don't match are shown under the answer: "Not in this product's data: 12. Don't rely on these numbers." The check is deterministic and runs on every answer. It can't catch a wrong statement without a number, so answers are always labelled as written by the named model.

## Services

Any service with the OpenAI-compatible `POST /chat/completions` API. Presets (address only; the user types the model name, since model lists change often):

| Service | Address | Key |
|---|---|---|
| Ollama (on your computer) | `http://localhost:11434/v1` | No |
| OpenAI | `https://api.openai.com/v1` | Yes |
| Google Gemini | `https://generativelanguage.googleapis.com/v1beta/openai` | Yes |
| Groq | `https://api.groq.com/openai/v1` | Yes |
| OpenRouter | `https://openrouter.ai/api/v1` | Yes |
| Other | any | Optional |

Settings, including the key, are stored with `flutter_secure_storage`.

### Using Ollama from a phone

`localhost` on a phone is the phone. Start Ollama on your computer with `OLLAMA_HOST=0.0.0.0 ollama serve`, then enter `http://<computer's Wi-Fi address>:11434/v1`.

- iOS: allowed (the app permits HTTP on the local network only).
- Android blocks plain HTTP: build with `dart run scripts/configure_platforms.dart --allow-http-on-android`, or put Ollama behind HTTPS.
- Web preview: browsers block cross-site calls unless the service allows them. For Ollama set `OLLAMA_ORIGINS=*`; most hosted services allow browser calls only with extra setup.

## Errors

Shown in the section, never hidden: key not accepted (401/403), not found (404, usually a wrong address or model name), usage limit (429), other HTTP errors, timeouts (60 s), unreachable host (with the phone/localhost hint), unreadable responses.
