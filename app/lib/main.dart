import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/api_service.dart';
import 'theme.dart';

void main() {
  runApp(const ReksApp());
  ApiService.instance.wake();
}

class ReksApp extends StatelessWidget {
  const ReksApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ReksAI',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeScreen(),
      );
}
