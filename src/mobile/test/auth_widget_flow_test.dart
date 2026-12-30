import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/app/ourbudget_app.dart';
import 'package:ourbudget/app/launch_splash.dart';
import 'package:ourbudget/core/config/api_config.dart';
import 'package:ourbudget/core/network/api_client.dart';
import 'package:ourbudget/design_system/app_theme.dart';
import 'package:ourbudget/features/auth/presentation/auth_controller.dart';
import 'package:ourbudget/features/auth/presentation/auth_page.dart';
import 'package:ourbudget/features/finance/presentation/finance_directory_page.dart';
import 'package:ourbudget/features/home/presentation/home_page.dart';
import 'package:provider/provider.dart';
import 'package:ourbudget/features/auth/data/auth_repository.dart'
    show AuthEvent;

import 'auth_controller_test.dart' show FakeAuth;

class _DelayedRestore extends AuthController {
  _DelayedRestore(FakeAuth gateway) : super(gateway, _EmptyWalletApi());

  final ready = Completer<void>();

  @override
  Future<void> restore() async {
    await ready.future;
    await super.restore();
  }
}

class _EmptyWalletApi extends ApiClient {
  _EmptyWalletApi()
    : super(const ApiConfig(baseUrl: 'https://example.invalid'));

  @override
  Future<List<Map<String, dynamic>>> list(
    String path, {
    Map<String, String> query = const {},
  }) async => [];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
  }) async => path == 'wallets'
      ? {'count': 0, 'version': 'empty', 'items': []}
      : {
          'has_transactions': false,
          'income': '0',
          'expense': '0',
          'categories': [],
          'weeks': [],
        };
}

class _DirectoryApi extends ApiClient {
  _DirectoryApi() : super(const ApiConfig(baseUrl: 'https://example.invalid'));

  final created = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final rows = switch (path) {
      'wallets' => [
        {
          'id': '1',
          'name': 'Ví sinh hoạt hằng ngày có tên dài',
          'category_name': 'Ví tiền mặt',
          'current_balance': '9000000000',
          'is_active': true,
          'priority': 0,
        },
        {
          'id': '2',
          'name': 'Ví cũ',
          'category_name': 'Ví tiền mặt',
          'current_balance': '0',
          'is_active': false,
          'priority': 0,
        },
      ],
      'categories' => await list(path, query: query),
      _ => <Map<String, dynamic>>[],
    };
    return {
      'count': rows.length,
      'version': '$rows',
      if (query['sync'] == 'snapshot') 'items': rows,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> list(
    String path, {
    Map<String, String> query = const {},
  }) async => path == 'categories'
      ? [
          {
            'id': '100',
            'name': query['type'] == 'income' ? 'Lương' : 'Ăn uống',
            'is_system': true,
          },
          for (final row in created)
            if (row['type'] == query['type']) row,
        ]
      : [];

  @override
  Future<Map<String, dynamic>> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    String? explicitToken,
    Map<String, String>? headers,
  }) async {
    expect(method, 'POST');
    expect(path, 'categories');
    created.add({...body!, 'id': '${created.length + 1}'});
    return {'id': '${created.length}'};
  }
}

void main() {
  testWidgets('quản lý ví tách ba hàng trên màn hình hẹp', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final gateway = FakeAuth()..signedIn();
    final auth = AuthController(gateway, _DirectoryApi());
    await auth.restore();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(300, 680);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: FinanceDirectoryPage(wallets: true)),
      ),
    );
    await tester.pumpAndSettle();
    final name = find.textContaining('Tên ví:').first;
    final type = find.text('Loại ví: Ví tiền mặt').first;
    final balance = find.textContaining('Số tiền:').first;
    expect(tester.getTopLeft(type).dy, greaterThan(tester.getTopLeft(name).dy));
    expect(
      tester.getTopLeft(balance).dy,
      greaterThan(tester.getTopLeft(type).dy),
    );
    expect(find.text('Đã ngừng dùng'), findsOneWidget);
    expect(find.text('Độ ưu tiên: 1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi độ ưu tiên'));
    await tester.pumpAndSettle();
    expect(find.text('1 · Mặc định'), findsOneWidget);
    expect(find.text('Vị trí 2'), findsNothing);
    await tester.tap(find.text('1 · Mặc định'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert).last);
    await tester.pumpAndSettle();
    expect(find.text('Kích hoạt lại'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
    await gateway.close();
  });

  testWidgets('biểu tượng thông báo có trên cả bốn tab', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final gateway = FakeAuth()..signedIn();
    final auth = AuthController(gateway, _EmptyWalletApi());
    await auth.restore();
    await tester.pumpWidget(OurBudgetApp(authController: auth));
    await tester.pumpAndSettle();
    for (final tab in [0, 1, 2, 3]) {
      await tester.tap(find.byKey(ValueKey('tab-$tab')));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Thông báo'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await gateway.close();
  });

  testWidgets(
    'xác nhận đăng ký và hiện mật khẩu độc lập trên các màn hình xác thực',
    (tester) async {
      final gateway = FakeAuth();
      final auth = _DelayedRestore(gateway);
      auth.ready.complete();
      await tester.pumpWidget(OurBudgetApp(authController: auth));
      await tester.pumpAndSettle();
      final passwords = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.suffixIcon is IconButton,
      );
      bool hidden(int index) =>
          tester.widget<TextField>(passwords.at(index)).obscureText;
      await tester.tap(find.byTooltip('Hiện mật khẩu'));
      await tester.pump();
      expect(hidden(0), isFalse);

      await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập lại mật khẩu'), findsOneWidget);
      expect([hidden(0), hidden(1)], [true, true]);
      await tester.tap(find.byTooltip('Hiện mật khẩu').last);
      await tester.pump();
      expect([hidden(0), hidden(1)], [true, false]);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Người kiểm thử');
      await tester.enterText(fields.at(1), 'test@example.com');
      await tester.enterText(passwords.at(0), 'password-test');
      await tester.enterText(passwords.at(1), 'different-test');
      final submit = find.widgetWithText(FilledButton, 'Tạo tài khoản');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Hai mật khẩu không khớp.'), findsOneWidget);
      expect(gateway.registerCalls, 0);
      await tester.enterText(passwords.at(1), 'password-test');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(gateway.registerCalls, 1);

      gateway.eventsController.add(AuthEvent.passwordRecovery);
      await tester.pumpAndSettle();
      expect(find.text('Mật khẩu mới'), findsOneWidget);
      expect(hidden(0), isTrue);
      await tester.tap(find.byTooltip('Hiện mật khẩu'));
      await tester.pump();
      expect(hidden(0), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      await gateway.close();
    },
  );

  for (final signedIn in [false, true]) {
    final destination = signedIn ? HomePage : AuthPage;
    testWidgets('logo tĩnh khi khôi phục phiên trước khi mở $destination', (
      tester,
    ) async {
      final gateway = FakeAuth();
      if (signedIn) gateway.signedIn();
      final auth = _DelayedRestore(gateway);
      await tester.pumpWidget(OurBudgetApp(authController: auth));
      final splash = find.byType(LaunchSplash);
      final logo = find.descendant(of: splash, matching: find.byType(Image));
      final surface = find.descendant(
        of: splash,
        matching: find.byType(Scaffold),
      );
      expect(tester.widget<Scaffold>(surface).backgroundColor, primarySoft);
      expect(find.byType(destination), findsNothing);
      final center = tester.getCenter(logo);
      expect(center, tester.getCenter(surface));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getCenter(logo), center);
      auth.ready.complete();
      await tester.pumpAndSettle();
      expect(splash, findsNothing);
      expect(find.byType(destination), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await gateway.close();
    });
  }
  testWidgets('loads existing categories and adds separately to each type', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final gateway = FakeAuth();
    final api = _DirectoryApi();
    final auth = AuthController(gateway, api);
    gateway.signedIn();
    await auth.restore();
    await tester.pumpWidget(OurBudgetApp(authController: auth));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Danh mục'));
    await tester.pumpAndSettle();

    for (final (tab, original, button, name) in [
      ('Chi tiêu', 'Ăn uống', 'Thêm danh mục chi', 'Mua sách'),
      ('Thu nhập', 'Lương', 'Thêm danh mục thu', 'Tiền thưởng'),
    ]) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text(original), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), name);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);
    }
    expect(api.created, [
      {'id': '1', 'name': 'Mua sách', 'type': 'expense'},
      {'id': '2', 'name': 'Tiền thưởng', 'type': 'income'},
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('invalid form input is blocked before authentication', (
    tester,
  ) async {
    final gateway = FakeAuth();
    final auth = AuthController(
      gateway,
      ApiClient(const ApiConfig(baseUrl: 'https://example.invalid')),
    );
    await auth.restore();
    await tester.pumpWidget(OurBudgetApp(authController: auth));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();

    expect(find.text('Nhập email hợp lệ.'), findsOneWidget);
    expect(gateway.loginCalls, 0);
    expect(auth.state, SessionState.signedOut);
    await tester.pumpWidget(const SizedBox.shrink());
    await gateway.close();
  });

  testWidgets('signed-out routes are protected and logout returns to login', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(left: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    final gateway = FakeAuth();
    final auth = AuthController(gateway, _EmptyWalletApi());
    await auth.restore();
    await tester.pumpWidget(OurBudgetApp(authController: auth));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(AuthPage), findsOneWidget);

    gateway.signedIn();
    await tester.pumpAndSettle();
    expect(auth.state, SessionState.signedIn);
    expect(find.byType(AuthPage), findsNothing);

    final add = find.byTooltip('Ghi giao dịch');
    expect(add, findsOneWidget);
    expect(find.text('Thêm giao dịch'), findsNothing);
    final addCenter = tester.getCenter(add);
    expect(
      addCenter.dx,
      tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
    );
    final messenger = ScaffoldMessenger.of(tester.element(add));
    messenger.showSnackBar(const SnackBar(content: Text('Kiểm tra vị trí')));
    await tester.pumpAndSettle();
    expect(tester.getCenter(add), addCenter);
    messenger.removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Chưa có nguồn tiền.'), findsOneWidget);
    expect(find.text('Thêm nguồn tiền'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    for (final tab in [1, 2, 0, 3]) {
      final target = find.byKey(ValueKey('tab-$tab'));
      await tester.tap(target);
      await tester.pump();
      expect(tester.getCenter(add), addCenter);
      final destination = find
          .ancestor(
            of: target,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected != null,
            ),
          )
          .first;
      expect(tester.widget<Semantics>(destination).properties.selected, isTrue);
      if (tab == 2 || tab == 3) {
        final report = find.text('Báo cáo thống kê');
        await tester.ensureVisible(report);
        await tester.tap(report);
        await tester.pumpAndSettle();
        expect(find.text('Kỳ này chưa có khoản thu hoặc chi.'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Semantics>(destination).properties.selected,
          isTrue,
        );
      }
    }
    expect(find.text('Test User'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    expect(find.text('Đã xác minh'), findsOneWidget);
    await tester.tap(find.text('Thông tin tài khoản'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Họ tên'),
      'Tên đã sửa',
    );
    await tester.ensureVisible(find.text('Lưu hồ sơ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('Thông tin tài khoản'), findsOneWidget);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    expect(find.text('Tên đã sửa'), findsOneWidget);
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng xuất'));
    await tester.pump();
    expect(auth.state, SessionState.signedOut);
    expect(find.byType(AuthPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
