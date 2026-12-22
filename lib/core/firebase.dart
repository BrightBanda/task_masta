import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Optional web OAuth client id, for when `google-services.json` has no
/// web client entry: `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`.
const _googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
);

bool _googleSignInInitialized = false;

/// Starts Firebase using `android/app/google-services.json`.
///
/// Returns false when Firebase is unavailable (tests, unsupported platforms,
/// or a missing config file) so the app keeps working offline.
Future<bool> initFirebase() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    try {
      await ensureGoogleSignInInitialized();
    } catch (_) {
      // Google sign-in stays retryable from the auth sheet.
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Initializes Google Sign-In once. On Android the web client id comes from
/// `google-services.json` unless [GOOGLE_SERVER_CLIENT_ID] overrides it.
Future<void> ensureGoogleSignInInitialized() async {
  if (_googleSignInInitialized) return;
  _googleSignInInitialized = true;
  await GoogleSignIn.instance.initialize(
    serverClientId: _googleServerClientId.isEmpty
        ? null
        : _googleServerClientId,
  );
}

final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  try {
    return FirebaseAuth.instance;
  } catch (_) {
    return null;
  }
});

final firebaseStorageProvider = Provider<FirebaseStorage?>((ref) {
  try {
    return FirebaseStorage.instance;
  } catch (_) {
    return null;
  }
});
