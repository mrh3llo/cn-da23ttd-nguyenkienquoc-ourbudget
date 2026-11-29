import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/api_config.dart';
import '../core/network/api_client.dart';
import '../design_system/app_theme.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/auth_page.dart';
import '../features/budgets/presentation/budgets_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/transactions/data/transaction_repository.dart';
import '../features/transactions/presentation/history_page.dart';
import '../features/transactions/presentation/ledger_view_model.dart';
import '../widgets/main_navigation_shell.dart';
import 'demo_app.dart';
import 'launch_splash.dart';

class OurBudgetApp extends StatelessWidget {
  const OurBudgetApp({
    super.key,
    this.demo = false,
    this.createRepository = FakeTransactionRepository.new,
    this.authController,
  });
  final bool demo;
  final TransactionRepository Function() createRepository;
  final AuthController? authController;

  @override
  Widget build(BuildContext context) {
    if (demo || const bool.fromEnvironment('DEMO_MODE')) {
      return DemoOurBudgetApp(createRepository: createRepository);
    }
    return ChangeNotifierProvider(
      create: (_) {
        final api = ApiClient(const ApiConfig());
        return (authController ??
              AuthController(
                AuthRepository(api, Supabase.instance.client),
                api,
              ))
          ..restore();
      },
      child: const _AuthenticatedApp(),
    );
  }
}

class _AuthenticatedApp extends StatelessWidget {
  const _AuthenticatedApp();
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return MaterialApp(
      key: ValueKey(auth.generation),
      title: 'OurBudget',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: switch (auth.state) {
        SessionState.restoring => const LaunchSplash(),
        SessionState.signedOut => const AuthPage(),
        SessionState.unavailable => Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    auth.error ??
                        'Chưa kiểm tra được phiên. Hãy thử lại khi có mạng.',
                  ),
                  FilledButton(
                    onPressed: auth.restore,
                    child: const Text('Thử lại'),
                  ),
                  TextButton(
                    onPressed: () => auth.logout(),
                    child: const Text('Đăng xuất trên thiết bị'),
                  ),
                ],
              ),
            ),
          ),
        ),
        SessionState.signedIn => ChangeNotifierProvider(
          create: (_) =>
              LedgerViewModel(HttpTransactionRepository(auth.api))..load(),
          child: Builder(
            builder: (context) => MainNavigationShell(
              key: ValueKey(auth.user!['id']),
              transactionsEnabled: true,
              profileActions: ProfilePage.headerActions,
              home: (openHistory, openBudget) =>
                  HomePage(openHistory: openHistory, openBudget: openBudget),
              pages: const [
                HistoryPage(),
                BudgetsPage(showReports: true),
                ProfilePage(),
              ],
            ),
          ),
        ),
      },
    );
  }
}
