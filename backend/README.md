# TaskMasta backend

FastAPI relay between the app and the AI providers: Groq first, then Gemini,
then Cloudflare Workers AI as the last resort.
It keeps the API keys off
the device and validates model output. It stores no data.

```bash
cp .env.example .env    # then set GROQ_API_KEYS and GEMINI_API_KEY
uv run uvicorn app.main:app --reload
uv run pytest
```

API docs are at http://127.0.0.1:8000/docs.

The server listens on your machine only. Before exposing it (`--host 0.0.0.0` or
hosting it), set `API_TOKEN` and serve it over https. A token built into the app
is a stopgap; real accounts should come with cloud sync.

`GROQ_API_KEYS` takes a comma-separated list. A rate-limited or rejected key is
skipped for that request, then Gemini is tried, and Cloudflare last. Large prompts sent to `/background` use Cloudflare only. Only the models listed in
`app/core/config.py` are accepted. Whether use is free depends on the plan of the
account behind each key. Providers may log what you send.

## Push notifications

- `POST /api/v1/notifications/register` stores a device Firebase Installation ID
  (FID) in memory; `/unregister` removes it.
- `POST /api/v1/notifications/test` sends a test notification through the FCM
  HTTP v1 API to all registered devices (or a specific `fid`).
- Set `FIREBASE_SERVICE_ACCOUNT_JSON` to the one-line JSON of a Firebase service
  account key (Firebase console → Project settings → Service accounts →
  Generate new private key). Without it `/test` returns a clear 502 message.
- FIDs live in memory, so restarts forget them; the app re-registers on launch
  and when push notifications are enabled.

## Deploy to Render

`../render.yaml` is a Blueprint for a free web service.

1. Commit and push `render.yaml`.
2. In Render: **New > Blueprint**, pick this repository, and enter `GROQ_API_KEYS`,
   `GEMINI_API_KEY`, `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` and
   `FIREBASE_SERVICE_ACCOUNT_JSON` when asked (on an existing service, add them
   under **Environment**).
3. Copy the generated `API_TOKEN` from the service's **Environment** page.
4. Build the app against it, using the URL Render shows for the service:

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=https://<your-service>.onrender.com \
  --dart-define=API_TOKEN=<token>
```

A free service sleeps when idle, so the first AI request after a break is slow.
The token is stored inside the APK: do not share the APK.
