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
