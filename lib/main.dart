import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kurumi/src/core/routes/go_router.dart';
import 'package:kurumi/src/core/utils/utils.functions.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:kurumi/src/provider/notification.provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  await LiquidGlass.precache();
  runApp(Phoenix(child: const ProviderScope(child: MyApp())));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routerConfig = ref.watch(router);
    List<DeviceOrientation> orientationList = [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ];
    if (isTablet) {
      orientationList.addAll([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    SystemChrome.setPreferredOrientations(orientationList);

    return MaterialApp.router(
      routerConfig: routerConfig,
      debugShowCheckedModeBanner: false,
      darkTheme: ThemeData.dark(useMaterial3: true),
      theme: ThemeData(
        // primaryTextTheme: GoogleFonts.poppinsTextTheme(),
        useMaterial3: true,
        // textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      themeMode: ThemeMode.dark,
    );
  }
}
