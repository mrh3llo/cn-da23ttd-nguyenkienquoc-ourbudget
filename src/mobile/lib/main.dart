import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/launch_splash.dart';
import 'app/ourbudget_app.dart';
import 'design_system/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _Startup());
}

class _Startup extends StatefulWidget {
  const _Startup();

  @override
  State<_Startup> createState() => _StartupState();
}

class _StartupState extends State<_Startup> {
  late Future<AuthController?> _ready;

  @override
  void initState() {
    super.initState();
    _ready = _initialize();
  }

  Future<AuthController?> _initialize() async {
    await _initializeSupabase();
    if (const bool.fromEnvironment('DEMO_MODE')) return null;
    final auth = AuthController.supabase();
    await auth.restore();
    return auth;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AuthController?>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        return OurBudgetApp(authController: snapshot.data);
      }
      return MaterialApp(
        title: 'OurBudget',
        theme: appTheme,
        debugShowCheckedModeBanner: false,
        home: snapshot.hasError
            ? Scaffold(
                backgroundColor: primarySoft,
                body: Center(
                  child: FilledButton(
                    onPressed: () => setState(() {
                      _ready = _initialize();
                    }),
                    child: const Text('Không thể mở ứng dụng. Thử lại'),
                  ),
                ),
              )
            : const LaunchSplash(),
      );
    },
  );
}

Future<void> _initializeSupabase() async {
  await Supabase.initialize(
    url: const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://ohztwpsabwfhovrcvxnq.supabase.co',
    ),
    publishableKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: String.fromEnvironment(
        'SUPABASE_ANON_KEY',
        defaultValue: 'sb_publishable_N2yyWbxreoGiyOei17GKvw_GXXzN0Ai',
      ),
    ),
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      detectSessionInUri: true,
      localStorage: SupabaseSecureLocalStorage(),
    ),
  );
}
