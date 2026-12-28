import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../app_state.dart';
import '../data/catalog.dart';
import '../l10n.dart';
import '../services/design_pdf.dart';
import '../services/mobile_sync.dart';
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
  String? _pdfStatus;
  bool _chatFailed = false;

  @override
  void dispose() {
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
      price: widget.price ?? 0,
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

  Future<void> _submit() async {
    if (_busy != null) return;
    if (!widget.productOrder) {
      final invalid = _formKey.currentState!.validateGranularly();
      if (invalid.isNotEmpty) {
        await Scrollable.ensureVisible(invalid.first.context, alignment: 0.2);
        return;
      }
    }
    final title = L10n.t(context, widget.orderTitle);
    final kk = L10n.isKk(context);
    final message = widget.productOrder
        ? productOrderMessage(
            title: title,
            kk: kk,
            category: widget.category == null
                ? null
                : L10n.t(context, widget.category!),
            price: widget.price,
            oldPrice: widget.oldPrice,
            includes: [
              for (final item in widget.includes) L10n.t(context, item),
            ],
            quantity: _qty,
          )
        : orderMessage(
            product: title,
            kk: kk,
            price: widget.price,
            quantity: _qty,
            name: _name.text.trim(),
            city: _city.text.trim(),
            phone: _phone.text.trim(),
            comment: _comment.text.trim(),
            design: widget.design,
          );
    setState(() {
      _busy = _Action.chat;
      _chatFailed = false;
    });
    final opened = await openWhatsApp(message);
    if (opened) {
      MobileSync.instance.track(
        AppEvent.whatsapp,
        itemId: widget.itemId,
        quantity: _qty,
        amount: (widget.price ?? 0) * _qty,
      );
    }
    if (!mounted) return;
    if (opened) {
      final messenger = ScaffoldMessenger.of(context);
      final text = L10n.t(context, 'Заявка открыта в WhatsApp');
      Navigator.of(context).pop();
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
    final price = widget.price;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Form(
            key: _formKey,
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
                    onChanged: (value) => setState(() => _qty = value),
                  ),
                ),
                if (!widget.productOrder) ...[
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
                          tenge(price * _qty),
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
                FilledButton.icon(
                  onPressed: _busy == null ? _submit : null,
                  icon: _busy == _Action.chat
                      ? const _Progress()
                      : const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  label: Text(L10n.t(context, 'Открыть WhatsApp')),
                ),
                const SizedBox(height: 8),
                Text(
                  L10n.t(
                    context,
                    'Отправьте готовую заявку в чате с менеджером.',
                  ),
                  style: caption,
                ),
                if (!widget.productOrder) ...[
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
                onPressed: () => onChanged(value + 1),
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
