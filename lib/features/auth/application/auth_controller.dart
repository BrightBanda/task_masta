import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/firebase.dart';

class AuthState {
  const AuthState({this.user, this.busy = false, this.error});

  final User? user;
  final bool busy;
  final String? error;

  bool get signedIn => user != null;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final auth = ref.watch(firebaseAuthProvider);
    if (auth == null) return const AuthState();
    final subscription = auth.authStateChanges().listen((user) {
      state = AuthState(user: user);
    });
    ref.onDispose(subscription.cancel);
    return AuthState(user: auth.currentUser);
  }

  Future<bool> signIn(String email, String password) => _run(
    (auth) => auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  Future<bool> signUp(String email, String password) => _run(
    (auth) => auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  /// Opens the Google account picker and signs into Firebase with its token.
  Future<bool> signInWithGoogle() async {
    final auth = ref.read(firebaseAuthProvider);
    if (auth == null) {
      state = const AuthState(
        error: 'Firebase is not available on this device.',
      );
      return false;
    }
    state = AuthState(user: state.user, busy: true);
    try {
      await ensureGoogleSignInInitialized();
      final google = GoogleSignIn.instance;
      if (!google.supportsAuthenticate()) {
        state = AuthState(
          user: state.user,
          error: 'Google sign-in is not supported on this platform.',
        );
        return false;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        state = AuthState(
          user: state.user,
          error:
              'Google sign-in did not return an ID token. Check the Google '
              'sign-in configuration in Firebase.',
        );
        return false;
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result = await auth.signInWithCredential(credential);
      state = AuthState(user: result.user);
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        state = AuthState(user: state.user);
        return false;
      }
      state = AuthState(user: state.user, error: _googleMessage(e));
      return false;
    } on FirebaseAuthException catch (e) {
      state = AuthState(user: state.user, error: _message(e));
      return false;
    } catch (e) {
      state = AuthState(user: state.user, error: '$e');
      return false;
    }
  }

  Future<void> signOut() async {
    final auth = ref.read(firebaseAuthProvider);
    try {
      await ensureGoogleSignInInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Google may not be available; signing out of Firebase is enough.
    }
    try {
      await auth?.signOut();
    } catch (_) {
      // Signing out locally is enough.
    }
    state = const AuthState();
  }

  Future<bool> _run(
    Future<UserCredential> Function(FirebaseAuth auth) action,
  ) async {
    final auth = ref.read(firebaseAuthProvider);
    if (auth == null) {
      state = const AuthState(
        error: 'Firebase is not available on this device.',
      );
      return false;
    }
    state = AuthState(user: state.user, busy: true);
    try {
      final credential = await action(auth);
      state = AuthState(user: credential.user);
      return true;
    } on FirebaseAuthException catch (e) {
      state = AuthState(user: state.user, error: _message(e));
      return false;
    } catch (e) {
      state = AuthState(user: state.user, error: '$e');
      return false;
    }
  }

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'weak-password':
        return 'Use at least 6 characters for the password.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'operation-not-allowed':
        return 'Email sign-in is not enabled in Firebase.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with that email using another '
            'sign-in method.';
      default:
        return e.message ?? 'Something went wrong. Try again.';
    }
  }

  String _googleMessage(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google sign-in is not set up for this build. Add the app '
            'SHA-1 in Firebase and re-download google-services.json.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Could not open the Google sign-in dialog.';
      default:
        return e.description ?? 'Google sign-in failed. Try again.';
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
