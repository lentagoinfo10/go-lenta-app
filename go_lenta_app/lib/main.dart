import 'dart:async';
import 'services/push.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'widgets/studio_widgets.dart';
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
  try {
    final info = await PackageInfo.fromPlatform();
    actualBuild = int.tryParse(info.buildNumber) ?? actualBuild;
  } catch (_) {
    // Some platforms do not expose build metadata. Keep the bundled value.
    debugPrint('Using bundled GO LENTA build number');
  }
  await AppState.instance.load();
  unawaited(StorePush.start());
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
          title: state.store.studio.brand,
          builder: (_, child) => StudioGate(child: child!),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light, brand: state.store.studio.accent),
          darkTheme: buildTheme(
            Brightness.dark,
            brand: state.store.studio.accent,
          ),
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
  final seen = <String>{};
  bool _checkingNotice = false;
  @override
  void initState() {
    super.initState();
    StorePush.item.addListener(_route);
  }

  void _route() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    StorePush.item.removeListener(_route);
    super.dispose();
  }

  void _open(int next) {
    if (!AppState.instance.store.studio.nav.contains(next)) return;
    MobileSync.instance.activity(tab: next);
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
    final remote = AppState.of(context).store.studio;
    if (!remote.nav.contains(_index)) {
      _index = 0;
      _visited.add(0);
      MobileSync.instance.activity(tab: 0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (StorePush.item.value.isNotEmpty &&
          AppState.instance.store.revision > 0) {
        final id = StorePush.item.value;
        StorePush.item.value = '';
        follow(context, {'item': id});
      } else if (!_checkingNotice) {
        _checkingNotice = true;
        try {
          await checkNotice(context, remote, seen);
        } finally {
          _checkingNotice = false;
        }
      }
    });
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
