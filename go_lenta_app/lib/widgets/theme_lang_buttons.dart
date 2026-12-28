import 'package:flutter/material.dart';
import '../app_state.dart';
import '../l10n.dart';

class ThemeLangButtons extends StatelessWidget {
  const ThemeLangButtons({super.key, this.color});
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final state = AppState.of(context);
    final colors = Theme.of(context).colorScheme;
    final fg = color ?? colors.onSurface;
    final outline = BoxDecoration(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(32),
      border: Border.all(color: colors.outlineVariant),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          padding: EdgeInsets.zero,
          tooltip: L10n.t(
            context,
            state.isDark ? 'Светлая тема' : 'Тёмная тема',
          ),
          icon: Ink(
            width: 38,
            height: 38,
            decoration: outline,
            child: Icon(
              state.isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
              size: 19,
              color: fg,
            ),
          ),
          onPressed: state.toggleDark,
        ),
        PopupMenuButton<AppLanguage>(
          initialValue: state.language,
          tooltip: L10n.t(context, 'Язык'),
          position: PopupMenuPosition.under,
          onSelected: state.setLanguage,
          itemBuilder: (_) => const [
            PopupMenuItem(value: AppLanguage.kk, child: Text('Қазақша')),
            PopupMenuItem(value: AppLanguage.ru, child: Text('Русский')),
          ],
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 5, 16, 5),
            child: Ink(
              decoration: outline,
              height: 38,
              padding: const EdgeInsets.only(left: 12, right: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.language == AppLanguage.kk ? 'ҚАЗ' : 'РУС',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: fg),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
