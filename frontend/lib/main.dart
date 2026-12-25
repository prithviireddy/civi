import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/role_homes.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';
import 'widgets/milestone.dart';

void main() => runApp(const CivicSafeApp());

class CivicSafeApp extends StatelessWidget {
  const CivicSafeApp({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => AuthProvider(ApiService()),
        child: MaterialApp(
          title: 'CivicSafe',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          // Every address opens the same gate, which decides what to show.
          onGenerateInitialRoutes: (_) => [MaterialPageRoute(builder: (_) => const AuthGate())],
          onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const AuthGate()),
        ),
      );
}

/// Shows the sign-in screen or the home for the signed-in person's role.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<AuthProvider>().tryAutoLogin();
      if (mounted) setState(() => _checked = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (!_checked) {
      return const Scaffold(
        backgroundColor: AppColors.board,
        body: Center(child: Milestone(text: 'C', cap: AppColors.paint, width: 88, semanticLabel: 'CivicSafe is opening')),
      );
    }
    return switch (user?.role) {
      null => const AuthScreen(),
      'admin' => const AdminHome(),
      'authority' => const AuthorityHome(),
      _ => const CitizenHome(),
    };
  }
}
