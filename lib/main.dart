import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'config/constants/app_constants.dart';
import '/config/routes/routes.dart';
import 'utils/services/auth_service.dart';
import 'utils/services/startup.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await AuthService.load();
  // Logged in: load data and open the app. Otherwise start at the login screen.
  if (AuthService.isLoggedIn) {
    try {
      await Startup.loadAppData();
    } catch (_) {
      // Expired login (AuthService clears it on 401) or no internet. The app
      // still opens; an expired login lands on the login screen below.
    }
  }
  runApp(MyApp(startRoute: AuthService.isLoggedIn ? RouteConstants.manageProducts : RouteConstants.login));
}

class MyApp extends StatelessWidget {
  final String startRoute;
  const MyApp({super.key, required this.startRoute});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: AuthService.navigatorKey,
      debugShowCheckedModeBanner: false,
      initialRoute: startRoute,
      routes: getRoutes(),
      theme: ThemeData(
        primarySwatch: Colors.blue,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ButtonStyle(
            textStyle: WidgetStateProperty.all<TextStyle>(
              TextStyle(color: Colors.white),
            ),
            backgroundColor: WidgetStateProperty.all<Color>(Colors.blue),
            foregroundColor: WidgetStateProperty.all<Color>(Colors.white),
          ),
        ),
      ),
    );
  }
}
