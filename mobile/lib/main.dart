import 'package:material_ui/material_ui.dart';

import 'core/di/service_locator.dart';
import 'presentation/controllers/vaquita_controller.dart';
import 'presentation/screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = AppDependencies.sqlite();
  final controller = VaquitaController(deps)..initialize();
  runApp(VaquitaProApp(controller: controller));
}

class VaquitaProApp extends StatelessWidget {
  const VaquitaProApp({super.key, required this.controller});

  final VaquitaController controller;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0F766E);
    return MaterialApp(
      title: 'VaquitaPro',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      home: HomeScreen(controller: controller),
    );
  }
}
