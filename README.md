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

```bash
# 1. backend
cd backend && uv run uvicorn app.main:app --reload

# 2. app, in another terminal
flutter run -d linux
```

On an Android phone connected over USB, forward the port first so that the
default address (`http://127.0.0.1:8000`) reaches your computer:

```bash
adb reverse tcp:8000 tcp:8000
flutter run
```

Other options: `--dart-define=API_BASE_URL=...` and `--dart-define=API_TOKEN=...`.

## Develop

```bash
dart run build_runner build   # after changing a database table
flutter analyze && flutter test
```

## Not done yet

- **Cloud sync.** Records already have UUIDs (chat excepted), `updatedAt` and
  soft deletes (`deletedAt`) to support it.
- **Release setup.** Application id is still `com.example.task_masta`, release
  builds use debug signing, and the launcher icon is Flutter's default. A release
  also needs a hosted https backend.
- **Web.** The folder exists, but the database is not configured for web.
