import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/launch_splash.dart';
import 'app/ourbudget_app.dart';
import 'design_system/app_theme.dart';
import 'features/auth/data/auth_repository.dart';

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
  late Future<void> _ready = _initialize();

  Future<void> _initialize() async {
    await Future.wait([
      _initializeSupabase(),
      Future<void>.delayed(const Duration(milliseconds: 850)),
    ], eagerError: true);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        return const OurBudgetApp();
      }
      return MaterialApp(
        title: 'OurBudget',
        theme: appTheme,
        debugShowCheckedModeBanner: false,
        home: snapshot.hasError
            ? Scaffold(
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
