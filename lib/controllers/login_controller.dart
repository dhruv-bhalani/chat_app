import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/routes/routes.dart';
import 'package:chat_app/services/euth_service.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:get/get.dart';


class LoginController extends GetxController {
  RxBool isPasswordVisible = false.obs;

  void changePasswordVisibility() {
    isPasswordVisible.value = !isPasswordVisible.value;
  }

  Future<void> loginNewUser(
      {required String email, required String password}) async {
    var msg = await AuthService.authServices.loginUser(
      email: email,
      password: password,
    );
    if (msg == "Success") {
      Get.offNamed(Routes.home);

      Get.snackbar("Success", msg);
    } else {
      Get.snackbar("Error", msg);
    }
  }

  Future<void> _handleSocialLogin(String msg) async {
    if (msg == 'Success') {
      final user = AuthService.authServices.currentUser;
      if (user != null) {
        String token = "";
        try {
          token = await FirebaseMessaging.instance.getToken() ?? "";
        } catch (_) {}
        await FireStoreService.service.addUser(
          user: UserModel(
            uid: user.uid,
            name: user.displayName ?? "",
            email: user.email ?? "",
            phone: user.phoneNumber ?? "",
            password: "",
            image: user.photoURL ?? "",
            token: token,
          ),
        );
      }
      Get.offNamed(Routes.home);
      Get.snackbar("Success", msg);
    } else {
      Get.snackbar("Error", msg);
    }
  }

  Future<void> googleLogin() async {
    String msg = await AuthService.authServices.loginWithGoogle();
    await _handleSocialLogin(msg);
  }

  Future<void> facebookLogin() async {
    String msg = await AuthService.authServices.loginWithFacebook();
    await _handleSocialLogin(msg);
  }

  Future<void> githubLogin() async {
    String msg = await AuthService.authServices.loginWithGitHub();
    await _handleSocialLogin(msg);
  }

  void anonymousLogin() async {
    User? msg = await AuthService.authServices.anonymousLogin();
    if (msg != null) {
      Get.offNamed(Routes.home);
      Get.snackbar(
        "login success",
        msg.email ?? "",
      );
    } else {
      Get.snackbar(
        "Error",
        msg?.email ?? "",
      );
    }
  }
}
