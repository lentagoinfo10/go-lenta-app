import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/catalog.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../services/whatsapp.dart';
import '../widgets/panel.dart';
import '../widgets/theme_lang_buttons.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  Future<void> _contact(BuildContext context, {required bool chat}) async {
    final phone = AppState.of(context).store.phone;
    final ok = chat
        ? await openWhatsApp(
            L10n.t(context, 'Здравствуйте! У меня вопрос по заказу.'),
          )
        : await callManager();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(phone),
          action: SnackBarAction(
            label: L10n.t(context, 'Скопировать'),
            onPressed: () => Clipboard.setData(ClipboardData(text: phone)),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = AppState.of(context).store;
    String t(String key) => L10n.t(context, key);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Контакты')),
        actions: const [ThemeLangButtons()],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              children: [
                AppPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        store.phone,
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 12),
                      for (final entry in [
                        (Icons.schedule_outlined, store.hours),
                        (Icons.place_outlined, store.address),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                entry.$1,
                                size: 19,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  t(entry.$2),
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 19,
                              ),
                              onPressed: () => _contact(context, chat: true),
                              label: const Text('WhatsApp'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton(
                            onPressed: () => _contact(context, chat: false),
                            child: Icon(
                              Icons.phone_outlined,
                              semanticLabel: t('Позвонить'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  t('Как проходит заказ'),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                for (final step in steps.entries.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text(
                            '0${step.$1 + 1}',
                            style: theme.textTheme.titleLarge!.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(step.$2.key),
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                t(step.$2.value),
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Text(t('Частые вопросы'), style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                for (final item in faq) ...[
                  const Divider(),
                  ExpansionTile(
                    minTileHeight: 60,
                    tilePadding: EdgeInsets.zero,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(
                      t(item.$1),
                      style: theme.textTheme.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    expandedAlignment: Alignment.centerLeft,
                    childrenPadding: const EdgeInsets.only(bottom: 16),
                    children: [
                      Text(
                        t(item.$2),
                        style: TextStyle(
                          height: 1.6,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(),
                const SizedBox(height: 24),
                Text(t('К любому заказу'), style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final bonus in commonBonuses)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(t(bonus))),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                Text('GO LENTA   © 2026', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
