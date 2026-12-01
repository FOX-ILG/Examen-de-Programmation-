import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = AuthProvider();
  await auth.init();
  runApp(ChangeNotifierProvider.value(value: auth, child: const StockShopApp()));
}

class StockShopApp extends StatelessWidget {
  const StockShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    final seed = const Color(0xFF1B6B5A);
    return MaterialApp(
      title: 'StockShop',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: seed), useMaterial3: true),
      darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark), useMaterial3: true),
      themeMode: ThemeMode.system,
      home: Consumer<AuthProvider>(
        builder: (_, auth, __) => auth.isLoggedIn ? const HomeScreen() : const LoginScreen(),
      ),
    );
  }
}
