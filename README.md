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

State is managed with Riverpod. Data lives in SQLite (Drift) on the device;
the backend stores nothing and only relays AI requests. When signed in, tasks
and inbox notes also sync to Firebase Storage (see **Cloud sync** below).

## Firebase

The Android app uses Firebase Auth (email + password and Google) and Firebase
Storage. `android/app/google-services.json` is checked in and belongs to the
`com.hautek.easeout` package (Firebase project `taskmasta-95c68`).

In the Firebase console make sure:

1. **Authentication → Sign-in method → Email/Password** and **Google** are
   enabled.
2. **Project settings → Your apps → Android (`com.hautek.easeout`) → Add
   fingerprint** has the SHA-1 of every signing key you use. Get the debug one
   with:

   ```bash
   keytool -list -v -keystore ~/.android/debug.keystore \
     -alias androiddebugkey -storepass android -keypass android
   ```

3. After adding the SHA-1, **re-download `google-services.json`** into
   `android/app/`. It must contain an `oauth_client` entry with
   `"client_type": 3` (the web client id used by Google Sign-In). If it is
   missing, add a Web app to the Firebase project first. Alternatively pass the
   web client id without re-downloading:

   ```bash
   flutter run --dart-define-from-file=env.json \
     --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>
   ```
4. **Storage → Rules** only lets a user read/write their own folder:

```
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /users/{userId}/{allPaths=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

### Cloud sync

Sign in from **Profile**. The app keeps a JSON snapshot per user at
`users/<uid>/taskmasta-sync.json` in Firebase Storage. Sync runs on sign-in,
after local edits (debounced) and from **Profile → Cloud sync → Sync now**.
Both sides keep soft-deleted tombstones; records merge per id using the newest
`updatedAt` (last write wins), so offline changes on two devices converge.
Chat history is local-only.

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

- **Release setup.** Release builds use debug signing and the launcher icon is
  Flutter's default.
- **Web.** The folder exists, but the database is not configured for web.
