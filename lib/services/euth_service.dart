import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  AuthService._();

  static AuthService authServices = AuthService._();

  GoogleSignIn signIn = GoogleSignIn();
  FirebaseAuth auths = FirebaseAuth.instance;

  Future<String> registerUser({
    required String email,
    required String password,
  }) async {
    String msg;
    try {
      await auths.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      msg = "Success";
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'operation-not-allowed':
          msg = 'try another way to login';
        case 'Week-password':
          msg = "Password is too weak 🔐";
        case 'email-already-in-use':
          msg = "email already exits...";
        default:
          msg = e.code;
      }
    }
    return msg;
  }

  Future<String> loginUser({
    required String email,
    required String password,
  }) async {
    String msg;
    try {
      await auths.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      msg = "Success";
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'invalid-credential':
          msg = "email or password is invalid";
        case 'operation-not-allowed':
          msg = 'try another way to login';
        default:
          msg = e.code;
      }
    }
    return msg;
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
    } catch (e) {
      return "Google sign-in failed: $e";
    }
  }

  Future<String> loginWithFacebook() async {
    try {
      final FacebookAuthProvider facebookProvider = FacebookAuthProvider()
        ..addScope('email');
      await auths.signInWithProvider(facebookProvider);
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } on PlatformException catch (e) {
      return e.message ?? "Facebook sign-in failed (${e.code})";
    } catch (e) {
      return "Facebook sign-in failed: $e";
    }
  }

  Future<String> loginWithGitHub() async {
    try {
      final GithubAuthProvider githubProvider = GithubAuthProvider()
        ..addScope('read:user')
        ..addScope('user:email');
      await auths.signInWithProvider(githubProvider);
      return "Success";
    } on FirebaseAuthException catch (e) {
      return _firebaseAuthErrorMessage(e);
    } on PlatformException catch (e) {
      return e.message ?? "GitHub sign-in failed (${e.code})";
    } catch (e) {
      return "GitHub sign-in failed: $e";
    }
  }

  String _firebaseAuthErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'account-exists-with-different-credential':
        return 'Account already exists with a different sign-in method';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Console';
      case 'web-context-canceled':
      case 'canceled':
        return 'Sign-in cancelled';
      default:
        return e.message ?? e.code;
    }
  }

  Future<User?> anonymousLogin() async {
    UserCredential userCredential = await auths.signInAnonymously();
    return userCredential.user;
  }

  // todo: LogOut Method

  Future<void> logOut() async {
    await auths.signOut();
    await signIn.signOut();
  }

  User? get currentUser => auths.currentUser;
}
