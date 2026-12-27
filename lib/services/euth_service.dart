import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  AuthService._();

  static AuthService authServices = AuthService._();

  final GoogleSignIn signIn = GoogleSignIn();
  final FirebaseAuth auths = FirebaseAuth.instance;

  Future<String> registerUser({
    required String email,
    required String password,
  }) async {
    try {
      await auths.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } catch (_) {
      return "Registration failed. Please try again.";
    }
  }

  Future<String> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      await auths.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } catch (_) {
      return "Login failed. Please try again.";
    }
  }

  Future<String> sendPasswordResetEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return "Please enter your email address.";
    try {
      await auths.sendPasswordResetEmail(email: trimmed);
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } catch (_) {
      return "Could not send password reset email. Please try again.";
    }
  }

  /// Changes the signed-in email/password user's password after re-authenticating.
  /// Never logs or persists any password.
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = auths.currentUser;
    if (user == null) return "No signed-in user.";
    final email = user.email?.trim() ?? '';
    final isEmailUser =
        user.providerData.any((p) => p.providerId == 'password');
    if (!isEmailUser || email.isEmpty) {
      return "Password change is only available for email/password accounts.";
    }
    if (currentPassword.isEmpty) {
      return "Please enter your current password.";
    }
    if (newPassword.length < 6) {
      return "New password must be at least 6 characters.";
    }
    if (currentPassword == newPassword) {
      return "New password must be different from current password.";
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      return "Success";
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return "Current password is incorrect.";
      }
      return _firebaseAuthErrorMessage(e);
    } catch (_) {
      return "Could not change password. Please try again.";
    }
  }

  Future<String> sendEmailVerification() async {
    final user = auths.currentUser;
    if (user == null) return "No signed-in user.";
    if (user.emailVerified) return "Email is already verified.";
    try {
      await user.sendEmailVerification();
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } catch (_) {
      return "Could not send verification email.";
    }
  }

  /// Deletes the currently signed-in Firebase Auth account.
  /// Returns `'Success'` or a human-readable error message.
  Future<String> deleteCurrentAccount() async {
    final user = auths.currentUser;
    if (user == null) return "No signed-in user.";
    try {
      await user.delete();
      await signIn.signOut();
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } catch (_) {
      return "Could not delete account. Please try again.";
    }
  }

  Future<String> loginWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await signIn.signIn();
      if (googleUser == null) {
        return "Google sign-in cancelled";
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      if (googleAuth.idToken == null && googleAuth.accessToken == null) {
        return "Google sign-in failed: missing auth tokens";
      }

      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
        accessToken: googleAuth.accessToken,
      );
      await auths.signInWithCredential(credential);
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } on PlatformException catch (e) {
      return e.message ?? "Google sign-in failed (${e.code})";
    } catch (_) {
      return "Google sign-in failed. Please try again.";
    }
  }

  String _firebaseAuthErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email or password is invalid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      case 'requires-recent-login':
        return 'Please log out and sign in again before continuing.';
      case 'account-exists-with-different-credential':
        return 'Account already exists with a different sign-in method.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Console.';
      case 'web-context-canceled':
      case 'canceled':
        return 'Sign-in cancelled.';
      default:
        return e.message ?? e.code;
    }
  }

  Future<User?> anonymousLogin() async {
    try {
      final UserCredential userCredential = await auths.signInAnonymously();
      return userCredential.user;
    } catch (_) {
      return null;
    }
  }

  Future<void> logOut() async {
    await auths.signOut();
    try {
      await signIn.signOut();
    } catch (_) {}
  }

  User? get currentUser => auths.currentUser;
}
