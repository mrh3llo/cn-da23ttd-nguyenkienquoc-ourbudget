import 'package:material_ui/material_ui.dart';

import '../design_system/app_theme.dart';

class LaunchSplash extends StatelessWidget {
  const LaunchSplash({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: primarySoft,
    body: Center(
      child: Image.asset(
        'android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png',
        width: 288,
        height: 288,
        fit: BoxFit.contain,
        semanticLabel: 'Đang mở OurBudget',
      ),
    ),
  );
}
