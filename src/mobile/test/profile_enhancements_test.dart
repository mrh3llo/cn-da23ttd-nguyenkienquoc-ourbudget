import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ourbudget/core/config/api_config.dart';
import 'package:ourbudget/core/network/api_client.dart';
import 'package:ourbudget/design_system/app_theme.dart';
import 'package:ourbudget/features/auth/presentation/auth_controller.dart';
import 'package:ourbudget/features/profile/presentation/profile_page.dart';
import 'package:ourbudget/features/profile/presentation/transaction_notifications_page.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_controller_test.dart' show FakeAuth;

Future<void> openTestApp(
  WidgetTester tester,
  FakeAuth repository,
  ApiClient api,
  Widget body,
) async {
  final auth = AuthController(repository, api);
  repository.signedIn();
  await auth.restore();
  addTearDown(auth.dispose);
  addTearDown(repository.eventsController.close);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
        theme: appTheme,
        home: Scaffold(body: body),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('mốc thời gian tương đối dùng đúng múi giờ và đơn vị', () {
    final timestamp = DateTime.parse('2026-11-30T12:00:00+07:00');
    final utc = DateTime.utc(2026, 11, 30, 5);
    expect(relativeNotificationTime(timestamp, utc), 'Ngay bây giờ');
    expect(
      relativeNotificationTime(timestamp, utc.add(const Duration(minutes: 1))),
      '1 phút trước',
    );
    expect(
      relativeNotificationTime(timestamp, utc.add(const Duration(minutes: 5))),
      '5 phút trước',
    );
    expect(
      relativeNotificationTime(timestamp, utc.add(const Duration(hours: 2))),
      '2 giờ trước',
    );
    expect(
      relativeNotificationTime(timestamp, utc.add(const Duration(days: 3))),
      '3 ngày trước',
    );
  });

  testWidgets(
    'thông báo cập nhật sau 30 giây, tạm dừng và đọc lại bộ nhớ đệm',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = _ProfileApi();
      final repository = FakeAuth();
      var now = DateTime.utc(2026, 11, 30, 5, 0, 40);
      var clockReads = 0;
      await openTestApp(
        tester,
        repository,
        api,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => TransactionNotificationsPage(
                  now: () {
                    clockReads++;
                    return now;
                  },
                ),
              ),
            ),
            child: const Text('Mở thông báo'),
          ),
        ),
      );
      await tester.tap(find.text('Mở thông báo'));
      await tester.pumpAndSettle();
      expect(find.text('Ngay bây giờ'), findsNWidgets(3));
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('1 phút trước'), findsNWidgets(3));
      expect(api.calls, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      final reads = clockReads;
      await tester.pump(const Duration(seconds: 60));
      expect(clockReads, reads);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      api.offline = true;
      await tester.tap(find.text('Mở thông báo'));
      await tester.pumpAndSettle();
      expect(find.text('1 phút trước'), findsNWidgets(3));
      expect(find.text('Tải lại thông báo'), findsOneWidget);
      expect(api.calls, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('đổi mật khẩu dùng một lỗi chung, xác minh và chặn gửi lặp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _PasswordAuth();
    await openTestApp(tester, repository, _ProfileApi(), const ProfilePage());
    expect(find.byTooltip('Chỉnh ảnh đại diện'), findsNothing);
    await tester.tap(find.text('Thông tin tài khoản'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Đổi mật khẩu'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Đổi mật khẩu'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập mật khẩu hiện tại.'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(fields.at(0))
          .decoration!
          .enabledBorder!
          .borderSide
          .color,
      expense,
    );
    await tester.enterText(fields.at(0), 'wrong-password');
    await tester.pump();
    expect(
      tester.widget<TextField>(fields.at(0)).decoration!.enabledBorder,
      isNull,
    );
    await tester.enterText(fields.at(1), 'new-password');
    await tester.enterText(fields.at(2), 'another-password');
    await tester.pump();
    expect(find.text('Hai mật khẩu mới không khớp.'), findsOneWidget);
    await tester.tap(find.byTooltip('Hiện mật khẩu').first);
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(0)).obscureText, isFalse);
    await tester.enterText(fields.at(2), 'new-password');
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu hiện tại không đúng.'), findsOneWidget);
    await tester.enterText(fields.at(0), 'current-password');
    await tester.tap(find.text('Xác nhận'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Đang đổi mật khẩu…'),
          )
          .onPressed,
      isNull,
    );
    expect(repository.calls, 2);
    repository.done.complete();
    await tester.pumpAndSettle();
    expect(find.text('Đã đổi mật khẩu.'), findsOneWidget);
  });

  testWidgets('điều hướng Giới thiệu và mở phản hồi ra trình duyệt', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    MethodCall? launched;
    messenger.setMockMethodCallHandler(channel, (call) async {
      launched = call;
      return false;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openTestApp(tester, FakeAuth(), _ProfileApi(), const ProfilePage());
    await tester.tap(find.text('Giới thiệu ứng dụng'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('Nguyễn Kiến Quốc'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trợ giúp và phản hồi'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Trợ giúp')).onTap,
      isNull,
    );
    await tester.tap(find.text('Phản hồi'));
    await tester.pumpAndSettle();
    expect(launched?.arguments['url'], 'https://forms.gle/wRZVw77P21Q61aWYA');
    expect(launched?.arguments['useWebView'], isFalse);
    expect(find.text('Không mở được biểu mẫu phản hồi.'), findsOneWidget);
  });
}

class _ProfileApi extends ApiClient {
  _ProfileApi() : super(const ApiConfig(baseUrl: 'https://example.invalid'));

  int calls = 0;
  bool offline = false;

  @override
  Future<({List<Map<String, dynamic>> rows, bool hasMore})> listPage(
    String path, {
    Map<String, String> query = const {},
    required int page,
    int size = 20,
  }) async {
    calls++;
    expect(path, 'transactions');
    expect(query['sort'], 'created_at');
    if (offline) {
      throw const ApiException(0, 'network_unavailable', 'Mất kết nối');
    }
    return (
      rows: [
        for (final (id, amount, destination) in [
          ('1', '2000', null),
          ('2', '-1000', null),
          ('3', '500', 'w2'),
        ])
          {
            'id': id,
            'category': 'Kiểm thử',
            'wallet_id': 'w1',
            'destination_wallet_id': destination,
            'amount': amount,
            'occurred_at': '2026-11-01T12:00:00+07:00',
            'created_at': '2026-11-30T12:00:00+07:00',
          },
      ],
      hasMore: false,
    );
  }
}

class _PasswordAuth extends FakeAuth {
  int calls = 0;
  final done = Completer<void>();

  @override
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    calls++;
    if (currentPassword != 'current-password') {
      throw const AuthException(
        'Invalid login credentials',
        code: 'invalid_credentials',
      );
    }
    expect(newPassword, 'new-password');
    await done.future;
  }
}
