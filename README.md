# TaskMasta

A minimal, local-first organiser: Tasks, Inbox, Calendar and a floating AI
assistant. The AI only proposes changes; nothing is saved until you approve it.

## Layout

```
lib/
  app/            app, theme, home shell
  core/           database, date helpers, shared widgets
  features/
    tasks/        data · domain · application · presentation
    inbox/        data · application · presentation
    calendar/     presentation (reads tasks)
    assistant/    data · domain · application · presentation
backend/          FastAPI service (see backend/README.md)
```

State is managed with Riverpod. Data lives in SQLite (Drift) on the device; the
backend stores nothing and only relays AI requests.

## Run

The app talks to the hosted backend at `https://taskmasta-api.onrender.com`.
It needs the service's `API_TOKEN` (Render dashboard, **Environment** page):

```bash
cp env.example.json env.json      # then paste the token into env.json
flutter run --dart-define-from-file=env.json
flutter build apk --release --dart-define-from-file=env.json
```

`env.json` is ignored by git. The token is stored inside the APK, so do not
share the APK.

To use a backend on your own computer instead:

```bash
cd backend && uv run uvicorn app.main:app --reload
# in another terminal (the adb line is only for a phone on USB)
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

## Develop

```bash
dart run build_runner build   # after changing a database table
flutter analyze && flutter test
```

## Not done yet

- **Cloud sync.** Records already have UUIDs (chat excepted), `updatedAt` and
  soft deletes (`deletedAt`) to support it.
- **Release setup.** Application id is still `com.example.task_masta`, release
  builds use debug signing, and the launcher icon is Flutter's default.
- **Web.** The folder exists, but the database is not configured for web.
