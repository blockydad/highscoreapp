import 'package:material_ui/material_ui.dart';

import 'store.dart';
import 'theme.dart';
import 'ui/library_screen.dart';
import 'ui/splash_screen.dart';

class App extends StatelessWidget {
  const App({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => MaterialApp(
        title: 'Game Journal',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: store.themeMode,
        home: SplashScreen(next: (_) => LibraryScreen(store: store)),
      ),
    );
  }
}
