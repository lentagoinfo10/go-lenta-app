import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/catalog.dart';
import '../data/studio.dart';
import '../l10n.dart';
import '../services/design_pdf.dart';
import '../services/mobile_sync.dart';
import '../services/push.dart';
import '../services/whatsapp.dart';
import 'panel.dart';
import 'ribbon_preview.dart';

/// Каталог открывает выбор количества, конструктор добавляет макет и контакты.
Future<void> showOrderSheet(
  BuildContext context, {
  required String orderTitle,
  required String itemId,
  int? price,
  int initialQty = 15,
  String? design,
  RibbonDesign? pdfDesign,
  Uint8List? pdfRibbon,
  bool productOrder = false,
  String? category,
  int? oldPrice,
  List<String> includes = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 600),
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => OrderSheet(
      itemId: itemId,
      orderTitle: orderTitle,
      price: price,
      initialQty: initialQty,
      design: design,
      pdfDesign: pdfDesign,
      pdfRibbon: pdfRibbon,
      productOrder: productOrder,
      category: category,
      oldPrice: oldPrice,
      includes: includes,
    ),
  );
}

class OrderSheet extends StatefulWidget {
  const OrderSheet({
    super.key,
    required this.orderTitle,
    required this.itemId,
    required this.initialQty,
    this.price,
    this.design,
    this.pdfDesign,
    this.pdfRibbon,
    this.productOrder = false,
    this.category,
    this.oldPrice,
    this.includes = const [],
  });

  final String orderTitle;
  final String itemId;
  final int initialQty;
  final int? price;
  final String? design;
  final RibbonDesign? pdfDesign;
  final Uint8List? pdfRibbon;
  final bool productOrder;
  final String? category;
  final int? oldPrice;
  final List<String> includes;

  @override
  State<OrderSheet> createState() => _OrderSheetState();
}

enum _Action { chat, save, share }

class _OrderSheetState extends State<OrderSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _comment = TextEditingController();
  late int _qty = widget.initialQty;
  _Action? _busy;
  late final _orderId = MobileSync.instance.newId();
  String _code = '', _school = '', _grade = '', _color = '', _size = '';
  bool _consent = false;
  String? _failure;
  bool _sent = false, _filled = false;
  @override
  void initState() {
    super.initState();
    MobileSync.instance.journey('open');
  }

  void _formStarted() {
    if (_filled) return;
    _filled = true;
    MobileSync.instance.journey('fill');
  }

  final _initialRevision = AppState.instance.store.revision;
  Studio get _remote => AppState.instance.store.studio;
  bool get _crm => _remote.app['crm'] == true;
  int get _shipping => _remote.app['shipping'] ?? 0;
  int get _price {
    final extra = widget.pdfDesign?.surcharge ?? 0;
    return AppState.instance.store.studio.unit(
          widget.itemId,
          _qty,
          (widget.price ?? 0) - extra,
          _code,
        ) +
        extra;
  }

  int get _amount => _price * _qty + _shipping;
  Map get _opt => AppState.instance.store.studio.options(widget.itemId);
  bool get _canSubmit =>
      _busy == null &&
      !_sent &&
      (!_crm || _consent) &&
      _remote.app['paused'] != true &&
      _remote.app['maintenance'] != true &&
      (_opt['stock'] == null || _qty <= _opt['stock']) &&
      _initialRevision == AppState.instance.store.revision;
  String get _gift =>
      (_remote.app['giftAt'] ?? 0) > 0 && _qty >= _remote.app['giftAt']
      ? _remote.text(_remote.app, 'gift')
      : '';
  String get _additional => [
    if (_color.isNotEmpty) _color,
    if (_size.isNotEmpty) _size,
    if (_gift.isNotEmpty) _gift,
  ].join('\n');
  String get _delivery =>
      '${_remote.kk ? "Жеткізу" : "Доставка"} · ${tenge(_shipping)}';

  String? _pdfStatus;
  bool _chatFailed = false;

  @override
  void dispose() {
    if (!_sent && _busy != _Action.chat) {
      MobileSync.instance.journey('abandon');
    }
    _name.dispose();
    _city.dispose();
    _phone.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(BuildContext button, _Action action) async {
    if (_busy != null) return;
    final language = L10n.language(context);
    final info = DesignPdfInfo(
      design: widget.pdfDesign!,
      ribbon: widget.pdfRibbon,
      customerName: _name.text.trim(),
      city: _city.text.trim(),
      phone: _phone.text.trim(),
      comment: _comment.text.trim(),
      quantity: _qty,
      price: _price,
      shipping: _shipping,
      translate: (key) => L10n.forLanguage(language, key),
    );
    final box = button.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() {
      _busy = action;
      _pdfStatus = null;
    });
    String? status;
    try {
      if (action == _Action.share) {
        await shareDesignPdf(info, origin: origin);
      } else {
        final file = await buildDesignPdf(info);
        status =
            '${info.translate('Макет сохранён:')} ${file.uri.pathSegments.last}';
      }
    } catch (_) {
      status = info.translate(
        action == _Action.share
            ? 'Не удалось открыть меню отправки.'
            : 'Не удалось сохранить макет.',
      );
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _pdfStatus = status;
    });
  }

  Future<void> _rememberCity(String city) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('order.city', city);
      if (StorePush.enabled.value) await StorePush.sync();
    } catch (_) {
      // Failure to cache a notification preference cannot undo a confirmed order.
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    if (!widget.productOrder || _crm) {
      final invalid = _formKey.currentState!.validateGranularly();
      if (invalid.isNotEmpty) {
        await Scrollable.ensureVisible(invalid.first.context, alignment: 0.2);
        return;
      }
    }
    final title = L10n.t(context, widget.orderTitle);
    final kk = L10n.isKk(context);
    final qty = _qty, amount = _amount;
    final item = widget.itemId;
    final city = _city.text.trim();
    final message = widget.productOrder
        ? productOrderMessage(
            title: title,
            kk: kk,
            category: widget.category == null
                ? null
                : L10n.t(context, widget.category!),
            price: _price,
            oldPrice: widget.oldPrice,
            includes: [
              for (final item in widget.includes) L10n.t(context, item),
            ],
            quantity: qty,
            shipping: _shipping,
          )
        : orderMessage(
            product: title,
            kk: kk,
            price: _price,
            quantity: qty,
            shipping: _shipping,
            name: _name.text.trim(),
            city: city,
            phone: _phone.text.trim(),
            comment: _comment.text.trim(),
            design: widget.design,
          );
    setState(() {
      _busy = _Action.chat;
      _chatFailed = false;
      _failure = null;
    });
    if (_crm) {
      try {
        await MobileSync.instance.order({
          'id': _orderId,
          'item': item,
          'qty': qty,
          'amount': amount,
          'code': _code,
          'revision': _initialRevision,
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'city': city,
          'school': _school,
          'grade': _grade,
          'note': _comment.text.trim(),
          'design': [
            widget.design ?? '',
            _additional,
            if (_shipping > 0) _delivery,
          ].join('\n'),
          'selections': widget.pdfDesign?.custom.keys.toList() ?? [],
          if (widget.pdfRibbon != null && widget.pdfRibbon!.length < 1040000)
            'preview': base64Encode(widget.pdfRibbon!),
        });
      } catch (_) {
        if (mounted) {
          setState(() {
            _busy = null;
            _failure = kk
                ? 'Тапсырыс расталмады. Байланыс пен бағаны тексеріңіз.'
                : 'Заказ не подтверждён. Проверьте связь и цену.';
          });
        } else {
          MobileSync.instance.journey('abandon');
        }
        return;
      }
      _sent = true;
      MobileSync.instance.journey('sent');
      unawaited(_rememberCity(city));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${kk ? "Тапсырыс қабылданды" : "Заказ принят"} #${_orderId.substring(0, 8)}',
          ),
        ),
      );
      if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
      return;
    }
    final opened = await openWhatsApp(
      [message, if (_additional.isNotEmpty) _additional].join('\n'),
    );
    if (opened) {
      _sent = true;
      MobileSync.instance.track(
        AppEvent.whatsapp,
        itemId: item,
        quantity: qty,
        amount: amount,
      );
    } else if (!mounted) {
      MobileSync.instance.journey('abandon');
    }
    if (!mounted) return;
    if (opened) {
      final messenger = ScaffoldMessenger.of(context);
      final text = L10n.t(context, 'Заявка открыта в WhatsApp');
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } else {
      setState(() {
        _busy = null;
        _chatFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final caption = text.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final category = widget.category;
    final price = widget.price == null ? null : _price;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Form(
            key: _formKey,
            onChanged: _formStarted,
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (category != null) ...[
                              Text(L10n.t(context, category), style: caption),
                              const SizedBox(height: 8),
                            ],
                            Text(
                              L10n.t(context, widget.orderTitle),
                              style: text.headlineSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const CloseButton(),
                  ],
                ),
                if (widget.pdfRibbon != null) ...[
                  const SizedBox(height: 16),
                  AspectRatio(
                    aspectRatio: widget.pdfDesign?.previewSize.aspectRatio ?? 9,
                    child: Image.memory(
                      widget.pdfRibbon!,
                      fit: BoxFit.contain,
                      semanticLabel: L10n.t(context, 'Макет ленты'),
                    ),
                  ),
                ],
                if (widget.design?.isNotEmpty == true)
                  ExpansionTile(
                    title: Text(
                      L10n.t(context, 'Параметры дизайна'),
                      style: text.titleSmall,
                    ),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    expandedAlignment: Alignment.centerLeft,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    children: [Text(widget.design!, style: text.bodyMedium)],
                  ),
                const SizedBox(height: 16),
                AppPanel(
                  radius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: _QuantityRow(
                    value: _qty,
                    price: price,
                    onChanged: (value) {
                      _formStarted();
                      setState(() => _qty = value);
                    },
                  ),
                ),
                if (_remote.rows('rules').any((r) => r['code'] != ''))
                  TextFormField(
                    decoration: const InputDecoration(labelText: 'Промокод'),
                    maxLength: 50,
                    onChanged: (v) => setState(() => _code = v),
                  ),
                for (final k in ['colors', 'sizes'])
                  if ((_opt[k] ?? '') != '')
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: k == 'colors'
                            ? (_remote.kk ? 'Түс' : 'Цвет')
                            : (_remote.kk ? 'Өлшем' : 'Размер'),
                      ),
                      items: [
                        for (final option
                            in (_opt[k] as String)
                                .split(',')
                                .map((s) => s.trim())
                                .where((s) => s.isNotEmpty)
                                .toSet())
                          DropdownMenuItem(value: option, child: Text(option)),
                      ],
                      onChanged: (v) => setState(() {
                        if (k == 'colors') {
                          _color = v ?? '';
                        } else {
                          _size = v ?? '';
                        }
                      }),
                    ),
                if (_additional.isNotEmpty) Text(_additional),
                if (_shipping > 0) Text(_delivery),
                if (_crm) ...[
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: _remote.kk ? 'Мектеп' : 'Школа',
                    ),
                    maxLength: 150,
                    onChanged: (v) => _school = v,
                  ),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: _remote.kk ? 'Сынып' : 'Класс',
                    ),
                    maxLength: 40,
                    onChanged: (v) => _grade = v,
                  ),
                ],
                if (!widget.productOrder || _crm) ...[
                  const SizedBox(height: 24),
                  Text(L10n.t(context, 'Контакты'), style: text.titleMedium),
                  const SizedBox(height: 16),
                  ..._contactFields(),
                ],
                if (widget.pdfDesign != null && widget.pdfRibbon != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (!kIsWeb)
                        _pdfButton(
                          _Action.save,
                          Icons.download_outlined,
                          'Сохранить PDF',
                        ),
                      _pdfButton(
                        _Action.share,
                        Icons.ios_share_rounded,
                        'Поделиться PDF',
                      ),
                    ],
                  ),
                  if (_pdfStatus != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(_pdfStatus!, style: caption),
                    ),
                ],
                const SizedBox(height: 24),
                if (price != null) ...[
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    children: [
                      Text(L10n.t(context, 'Итого'), style: text.titleMedium),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          tenge(_amount),
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (_chatFailed) ...[
                  SelectableText(
                    '${L10n.t(context, 'Не открылся WhatsApp. Напишите на')} ${AppState.of(context).store.phone}',
                    style: text.bodyMedium?.copyWith(color: colors.error),
                  ),
                  const SizedBox(height: 8),
                ],
                if (_crm)
                  CheckboxListTile(
                    value: _consent,
                    onChanged: (v) => setState(() => _consent = v ?? false),
                    title: Text(
                      _remote.kk
                          ? 'Тапсырысты өңдеу үшін деректерімді дүкенге жіберуге келісемін'
                          : 'Согласен отправить данные магазину для обработки заказа',
                    ),
                  ),
                if (_failure != null)
                  Text(_failure!, style: TextStyle(color: colors.error)),
                if (_remote.app['paused'] == true)
                  Text(
                    _remote.kk
                        ? 'Тапсырыс қабылдау тоқтатылды'
                        : 'Приём заказов приостановлен',
                  ),
                if (_opt['stock'] != null && _qty > _opt['stock'])
                  Text(
                    _remote.kk
                        ? 'Қоймада жеткіліксіз'
                        : 'Недостаточно на складе',
                  ),
                if (_initialRevision != AppState.of(context).store.revision)
                  Text(
                    _remote.kk
                        ? 'Каталог жаңарды. Қайта ашыңыз.'
                        : 'Каталог обновлён. Откройте заново.',
                  ),
                FilledButton.icon(
                  onPressed: _canSubmit ? _submit : null,
                  icon: _busy == _Action.chat
                      ? const _Progress()
                      : const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  label: Text(
                    _remote.text(_remote.app, 'button').isNotEmpty
                        ? _remote.text(_remote.app, 'button')
                        : _crm
                        ? (_remote.kk ? 'Тапсырыс беру' : 'Оформить заказ')
                        : L10n.t(context, 'Открыть WhatsApp'),
                  ),
                ),
                const SizedBox(height: 8),
                if (!_crm)
                  Text(
                    L10n.t(
                      context,
                      'Отправьте готовую заявку в чате с менеджером.',
                    ),
                    style: caption,
                  ),
                if (!widget.productOrder || _crm) ...[
                  const SizedBox(height: 8),
                  Text(
                    L10n.t(
                      context,
                      'Отправляя заявку, вы соглашаетесь на обработку персональных данных.',
                    ),
                    style: caption,
                  ),
                ],
                if (AppConfig.buildStamp.isNotEmpty)
                  Text(
                    '${L10n.t(context, 'Сборка')} ${AppConfig.buildStamp}',
                    style: caption,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pdfButton(_Action action, IconData icon, String label) {
    return Builder(
      builder: (button) => TextButton.icon(
        onPressed: _busy == null ? () => _exportPdf(button, action) : null,
        icon: _busy == action ? const _Progress() : Icon(icon, size: 18),
        label: Text(L10n.t(context, label)),
      ),
    );
  }

  List<Widget> _contactFields() => [
    TextFormField(
      controller: _name,
      autofillHints: const [AutofillHints.name],
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      maxLength: 80,
      decoration: InputDecoration(
        labelText: L10n.t(context, 'Ваше имя'),
        counterText: '',
      ),
      validator: (value) => (value ?? '').trim().length < 2
          ? L10n.t(context, 'Укажите имя')
          : null,
    ),
    const SizedBox(height: 16),
    TextFormField(
      controller: _city,
      autofillHints: const [AutofillHints.addressCity],
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      maxLength: 60,
      decoration: InputDecoration(
        labelText: L10n.t(context, 'Ваш город'),
        counterText: '',
      ),
      validator: (value) => (value ?? '').trim().length < 2
          ? L10n.t(context, 'Укажите город')
          : null,
    ),
    const SizedBox(height: 16),
    TextFormField(
      controller: _phone,
      autofillHints: const [AutofillHints.telephoneNumber],
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.next,
      inputFormatters: [PhoneInputFormatter()],
      decoration: InputDecoration(
        labelText: L10n.t(context, 'Номер WhatsApp'),
        hintText: '+7 700 123 45 67',
        errorMaxLines: 2,
      ),
      validator: (value) =>
          (value ?? '').replaceAll(RegExp(r'\D'), '').length == 11
          ? null
          : L10n.t(context, 'Введите 10 цифр после +7'),
    ),
    const SizedBox(height: 16),
    TextFormField(
      controller: _comment,
      minLines: 1,
      maxLines: 3,
      maxLength: 300,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: L10n.t(context, 'Комментарий'),
        hintText: L10n.t(context, 'Школа, класс, пожелания'),
        counterText: '',
      ),
    ),
  ];
}

/// +7 и 8 — префиксы. У местного номера первая 7 остаётся частью кода.
class PhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      if (text == '+' && oldValue.text.isEmpty) return newValue;
      return TextEditingValue.empty;
    }
    final international = text.trimLeft().startsWith('+');
    if (international && !digits.startsWith('7')) return oldValue;
    final hasPrefix =
        international ||
        digits.startsWith('8') ||
        (digits.length == 11 && digits.startsWith('7'));
    var local = hasPrefix ? digits.substring(1) : digits;
    // При вводе 7701… без плюса код страны однозначен только после 11-й цифры.
    if (local.length == 11 && local.startsWith('77')) {
      local = local.substring(1);
    }
    if (local.length > 10) return oldValue;

    final caret = newValue.selection.isValid
        ? newValue.selection.extentOffset
        : text.length;
    final right = text.substring(caret).replaceAll(RegExp(r'\D'), '').length;
    final output = StringBuffer('+7');
    var offset = output.length;
    for (var i = 0; i < local.length; i++) {
      if (i == 0 || i == 3 || i == 6 || i == 8) output.write(' ');
      output.write(local[i]);
      if (i < local.length - right) offset = output.length;
    }
    return TextEditingValue(
      text: output.toString(),
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

class _QuantityRow extends StatelessWidget {
  const _QuantityRow({
    required this.value,
    required this.price,
    required this.onChanged,
  });

  final int value;
  final int? price;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              L10n.t(context, 'Количество'),
              style: theme.textTheme.titleMedium,
            ),
            if (price != null)
              Text(
                '${tenge(price!)} × $value',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: L10n.t(context, 'Уменьшить количество'),
                icon: const Icon(Icons.remove_rounded, size: 20),
                color: colors.primary,
                onPressed: value > 1 ? () => onChanged(value - 1) : null,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 40),
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: L10n.t(context, 'Увеличить количество'),
                icon: const Icon(Icons.add_rounded, size: 20),
                color: colors.primary,
                onPressed: value < 9999 ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 16,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
