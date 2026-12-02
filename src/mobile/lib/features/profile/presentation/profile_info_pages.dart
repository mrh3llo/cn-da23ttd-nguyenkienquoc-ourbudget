import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../design_system/app_theme.dart';

class HelpFeedbackPage extends StatelessWidget {
  const HelpFeedbackPage({super.key});

  Future<void> _openFeedback(BuildContext context) async {
    try {
      if (await launchUrl(
        Uri.parse('https://forms.gle/wRZVw77P21Q61aWYA'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // A device may not have an available browser.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được biểu mẫu phản hồi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trợ giúp và phản hồi')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(spacing),
        children: [
          Card(
            child: Column(
              children: [
                const ListTile(
                  enabled: false,
                  leading: Icon(Icons.help_outline),
                  title: Text('Trợ giúp'),
                ),
                const Divider(height: 1, color: outline),
                ListTile(
                  leading: const Icon(Icons.feedback_outlined),
                  title: const Text('Phản hồi'),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => _openFeedback(context),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class AboutApplicationPage extends StatelessWidget {
  const AboutApplicationPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Giới thiệu ứng dụng')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.all(spacing),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/icons/our-budget-wordmark.png',
                        width: 204,
                        height: 48,
                        fit: BoxFit.contain,
                        semanticLabel: 'Our Budget',
                      ),
                      const SizedBox(height: spacing),
                      const Text(
                        'Ứng dụng Quản lý chi tiêu cá nhân (Our Budget) được phát triển bởi sinh viên ngành Công nghệ thông tin với mục đích nâng cao kiến thức chuyên ngành. Đồng thời, học hỏi và nâng cao kiến thức kinh tế. Our Budget được tạo ra nhằm hỗ trợ các bạn sinh viên chủ động quản lý chi tiêu của bản thân, từ đó kiểm soát nguồn tiền vào và ra một cách hợp lý.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: spacing),
                      const Text(
                        'Sinh viên thực hiện: Nguyễn Kiến Quốc\n'
                        'Mã số sinh viên: 110123163\n'
                        'Mã lớp: DA23TTD\n'
                        'Số điện thoại: 0705317150\n'
                        'Email: 110123163@st.tvu.edu.vn',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
