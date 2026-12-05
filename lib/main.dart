import 'package:material_ui/material_ui.dart';

import 'state/app_controller.dart';
import 'ui/shell/adaptive_shell.dart';
import 'ui/theme/chenjian_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await AppController.initialize();
  runApp(ChenJianApp(controller: controller));
}

class ChenJianApp extends StatelessWidget {
  const ChenJianApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'ChenJian',
          debugShowCheckedModeBanner: false,
          themeMode: controller.themeMode,
          theme: ChenJianTheme.light(),
          darkTheme: ChenJianTheme.dark(),
          home: AdaptiveShell(controller: controller),
        );
      },
    );
  }
}
