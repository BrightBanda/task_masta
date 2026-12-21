# TaskMasta backend

FastAPI relay between the app and the Kilo AI Gateway. It keeps the API key off
the device and validates model output. It stores no data.

```bash
cp .env.example .env    # then set KILO_API_KEY
uv run uvicorn app.main:app --reload
uv run pytest
```

API docs are at http://127.0.0.1:8000/docs.

The server listens on your machine only. Before exposing it (`--host 0.0.0.0` or
hosting it), set `API_TOKEN` and serve it over https. A token built into the app
is a stopgap; real accounts should come with cloud sync.

Only free models are accepted (`kilo-auto/free` or ids ending in `:free`); the
server will not start with any other. Free models may log what you send.

## Deploy to Render

`../render.yaml` is a Blueprint for a free web service.

1. Commit and push `render.yaml`.
2. In Render: **New > Blueprint**, pick this repository, and enter `KILO_API_KEY`
   when asked.
3. Copy the generated `API_TOKEN` from the service's **Environment** page.
4. Build the app against it, using the URL Render shows for the service:

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=https://<your-service>.onrender.com \
  --dart-define=API_TOKEN=<token>
```

A free service sleeps when idle, so the first AI request after a break is slow.
The token is stored inside the APK: do not share the APK.
