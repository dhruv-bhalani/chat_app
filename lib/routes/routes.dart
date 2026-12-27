import 'package:chat_app/screens/auth/loginScreen/view/loginscreen.dart';
import 'package:chat_app/screens/auth/register_screen/view/register_screen.dart';
import 'package:chat_app/screens/call/call_history_screen.dart';
import 'package:chat_app/screens/chat/view/chat.dart';
import 'package:chat_app/screens/chat/view/starred_messages_screen.dart';
import 'package:chat_app/screens/group/view/create_group_screen.dart';
import 'package:chat_app/screens/home/view/home.dart';
import 'package:chat_app/screens/settings/view/settings_screen.dart';
import 'package:chat_app/screens/splash/splashscreen.dart';
import 'package:chat_app/screens/welcome/welcome.dart';

import 'package:get/get.dart';

class Routes {
  static const String splesh = '/';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String home = '/home';
  static const String register = '/register';
  static const String chat = '/chat';
  static const String settings = '/settings';
  static const String createGroup = '/create-group';
  static const String callHistory = '/call-history';
  static const String starredMessages = '/starred-messages';

  static List<GetPage> page = [
    GetPage(
        name: splesh,
        page: () => const Splashscreen(),
        transition: Transition.rightToLeft),
    GetPage(
        name: welcome,
        page: () => const Welcome(),
        transition: Transition.rightToLeft),
    GetPage(
        name: login,
        page: () => const LoginScreen(),
        transition: Transition.rightToLeft),
    GetPage(
        name: register,
        page: () => const RegisterScreen(),
        transition: Transition.rightToLeft),
    GetPage(
        name: home,
        page: () => const Home(),
        transition: Transition.rightToLeft),
    GetPage(
      name: chat,
      page: () => const Chat(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: settings,
      page: () => const SettingsScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: createGroup,
      page: () => const CreateGroupScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: callHistory,
      page: () => const CallHistoryScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: starredMessages,
      page: () => const StarredMessagesScreen(),
      transition: Transition.rightToLeft,
    ),
  ];
}
