import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'app_state.dart';
import 'screens/accessories_screen.dart';
import 'screens/catalog_screen.dart';
import 'screens/contacts_screen.dart';
import 'screens/designer_screen.dart';
import 'services/mobile_sync.dart';
import 'theme.dart';
import 'widgets/floating_navigation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Manrope',
    ], await rootBundle.loadString('assets/fonts/manrope-OFL.txt'));
  });
  await AppState.instance.load();
  await MobileSync.instance.start();
  runApp(const GoLentaApp());
}

class GoLentaApp extends StatelessWidget {
  const GoLentaApp({super.key});
  @override
  Widget build(BuildContext context) => AppStateScope(
    notifier: AppState.instance,
    child: Builder(
      builder: (context) {
        final state = AppState.of(context);
        return MaterialApp(
          title: 'GO LENTA',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          home: const RootShell(),
        );
      },
    ),
  );
}

class RootShell extends StatefulWidget {
  const RootShell({super.key, this.initialIndex = 0});
  final int initialIndex;
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late int _index = widget.initialIndex;
  late final Set<int> _visited = {_index};
  void _open(int next) {
    if (next == 1 && _index != next) {
      MobileSync.instance.track(AppEvent.designer);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _index = next;
      _visited.add(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      CatalogScreen(onOpenDesigner: () => _open(1)),
      const DesignerScreen(),
      const AccessoriesScreen(),
      const ContactsScreen(),
    ];
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _open(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: IndexedStack(
          index: _index,
          children: [
            for (int i = 0; i < pages.length; i++)
              TickerMode(
                enabled: i == _index,
                child: _visited.contains(i)
                    ? pages[i]
                    : const SizedBox.shrink(),
              ),
          ],
        ),
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : FloatingNavigation(
                selectedIndex: _index,
                onDestinationSelected: _open,
              ),
      ),
    );
  }
}
