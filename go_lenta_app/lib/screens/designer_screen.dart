import '../services/mobile_sync.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/designer.dart';
import '../app_state.dart';
import '../data/scarf.dart';
import '../l10n.dart';
import '../widgets/order_sheet.dart';
import '../widgets/panel.dart';
import '../widgets/ribbon_preview.dart';
import '../widgets/scarf_fabric.dart';
import '../widgets/scarf_showcase.dart';
import '../widgets/theme_lang_buttons.dart';

class DesignerScreen extends StatefulWidget {
  const DesignerScreen({super.key});

  @override
  State<DesignerScreen> createState() => _DesignerScreenState();
}

class _DesignerScreenState extends State<DesignerScreen> {
  static const _sections = ['Дизайны', 'Текст', 'Цвет', 'Шрифт', 'Узоры'];
  static const _initial = RibbonDesign(fillIndex: 20, inkIndex: 2);
  int get _price {
    final store = AppState.instance.store;
    return (_isScarf ? store.scarfPrice : store.flatPrice) + _design.surcharge;
  }

  final _main = TextEditingController(text: _initial.mainText);
  final _scroll = ScrollController();
  final _ribbonKey = GlobalKey();

  RibbonDesign _design = _initial;
  int _section = 0;
  bool _textTouched = false;
  bool _styleTouched = false;
  bool _opening = false;

  bool get _isScarf => _design.kind == RibbonKind.scarf;

  void _changeKind(RibbonKind kind) {
    if (kind == _design.kind) return;
    final scarf = kind == RibbonKind.scarf;
    // Match the STYLE colourway until a palette, trim or preset is chosen.
    _edit(
      _design.copyWith(
        kind: kind,
        fillIndex: _styleTouched ? null : (scarf ? 9 : _initial.fillIndex),
        border: _styleTouched ? null : (scarf ? '' : _initial.border),
      ),
    );
  }

  String _t(String key) => L10n.t(context, key);
  ColorScheme get _colors => Theme.of(context).colorScheme;
  TextTheme get _type => Theme.of(context).textTheme;

  @override
  void dispose() {
    _main.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _edit(RibbonDesign design) {
    setState(() => _design = design);
    MobileSync.instance.activity(
      color: design.fill.name,
      font: design.font.name,
    );
  }

  RibbonDesign _preset(DesignPreset preset) => _design.copyWith(
    custom: const {},
    ornLeft: preset.left,
    ornRight: preset.right,
    fontIndex: preset.fontIndex,
    fillIndex: preset.fillIndex,
    inkIndex: preset.inkIndex,
    border: preset.border,
    flourish: preset.flourish,
    mainText: _textTouched ? _design.mainText : preset.text,
  );

  bool _matches(DesignPreset preset) =>
      _design.ornLeft == preset.left &&
      _design.ornRight == preset.right &&
      _design.fontIndex == preset.fontIndex &&
      _design.fillIndex == preset.fillIndex &&
      _design.inkIndex == preset.inkIndex &&
      _design.border == preset.border &&
      _design.flourish == preset.flourish;

  void _setText(String value) {
    _textTouched = true;
    _edit(_design.copyWith(mainText: value));
  }

  Future<Uint8List?> _image(GlobalKey key) async {
    final boundary = key.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return null;
    ui.Image? image;
    try {
      image = await boundary.toImage(pixelRatio: 5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
    }
  }

  Future<Uint8List?> _capture(RibbonDesign design, bool pinned) async {
    // In landscape the strip may be scrolled out of the viewport and stale.
    if (pinned) {
      await WidgetsBinding.instance.endOfFrame;
      final live = await _image(_ribbonKey);
      if (live != null || !mounted) return live;
    }
    if (!mounted) return null;
    final key = GlobalKey();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        top: 0,
        left: 0,
        width: design.previewSize.width,
        height: design.previewSize.height,
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.01,
            child: RepaintBoundary(
              key: key,
              child: RibbonPreview(design: design),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    try {
      await WidgetsBinding.instance.endOfFrame;
      // SVGs resolve asynchronously even when the assets are cached.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await WidgetsBinding.instance.endOfFrame;
      return await _image(key);
    } finally {
      entry.remove();
      entry.dispose();
    }
  }

  Future<void> _openOrder(bool pinned) async {
    if (_opening) return;
    FocusScope.of(context).unfocus();
    final design = _design.visible;
    setState(() => _opening = true);
    try {
      final ribbon = await _capture(design, pinned);
      if (!mounted) return;
      await showOrderSheet(
        context,
        itemId: 'design-${design.kind.name}',
        orderTitle: _t('${design.kind.label} — свой дизайн'),
        price: _price,
        initialQty: 15,
        design: [
          design.summaryFor(_t),
          ...design.custom.values.map((r) => r['name']),
        ].join('\n'),
        pdfDesign: design,
        pdfRibbon: ribbon,
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _zoom() {
    FocusScope.of(context).unfocus();
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Theme.of(dialogContext).scaffoldBackgroundColor,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (_, size) {
                    final portrait = size.maxHeight > size.maxWidth;
                    final artwork = RibbonPreview(design: _design);
                    final viewer = InteractiveViewer(
                      maxScale: _isScarf ? 7 : 5,
                      child: Center(
                        child: RotatedBox(
                          quarterTurns: portrait ? 1 : 0,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: _isScarf
                                ? CustomPaint(
                                    painter: const ScarfShadow(),
                                    child: artwork,
                                  )
                                : artwork,
                          ),
                        ),
                      ),
                    );
                    return _isScarf
                        ? DecoratedBox(
                            decoration: ScarfShowcase.surface(_design),
                            child: viewer,
                          )
                        : viewer;
                  },
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: _isScarf
                    ? const Padding(
                        padding: EdgeInsets.all(8),
                        child: Material(
                          color: Color(0xAB14151A),
                          shape: CircleBorder(),
                          child: CloseButton(color: Colors.white),
                        ),
                      )
                    : const CloseButton(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _sections.length,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: LayoutBuilder(
                builder: (context, size) {
                  final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                  final previewSpace = _isScarf
                      ? math.min(size.maxWidth * .5, 270.0)
                      : 0.0;
                  final pin =
                      size.maxHeight >= 480 + previewSpace + 100 * (scale - 1);
                  final pinFooter = size.maxHeight >= 260 && scale < 2;
                  final preview = _preview();
                  return AbsorbPointer(
                    absorbing: _opening,
                    child: Column(
                      children: [
                        Expanded(
                          child: CustomScrollView(
                            controller: _scroll,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            slivers: [
                              SliverToBoxAdapter(child: pin ? null : preview),
                              PinnedHeaderSliver(
                                child: Material(
                                  color: Theme.of(
                                    context,
                                  ).scaffoldBackgroundColor,
                                  child: Column(
                                    children: [if (pin) preview, _tabs()],
                                  ),
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    24,
                                  ),
                                  child: switch (_section) {
                                    0 => _presets(),
                                    1 => _inscriptions(),
                                    2 => AppPanel(child: _palette()),
                                    3 => _fonts(),
                                    _ => AppPanel(child: _ornaments()),
                                  },
                                ),
                              ),
                              if (!pinFooter)
                                SliverToBoxAdapter(child: _footer(pin)),
                            ],
                          ),
                        ),
                        if (pinFooter) _footer(pin),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final fill = _design.fill;
    final label = '№${fill.number} ${_t(fill.name)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 16),
          child: Row(
            children: [
              Expanded(
                child: Text(_t('Свой дизайн'), style: _type.headlineSmall),
              ),
              const ThemeLangButtons(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: AppPanel(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Column(
              children: [
                SegmentedButton<RibbonKind>(
                  expandedInsets: EdgeInsets.zero,
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    textStyle: _type.labelLarge?.copyWith(fontSize: 13),
                    foregroundColor: _colors.onSurfaceVariant,
                    selectedForegroundColor: _colors.onPrimaryContainer,
                    selectedBackgroundColor: _colors.primaryContainer,
                    side: BorderSide(color: _colors.outlineVariant),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  segments: [
                    for (final kind in RibbonKind.values)
                      ButtonSegment(
                        value: kind,
                        label: Text(
                          _t(kind.label),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                  selected: {_design.kind},
                  onSelectionChanged: (selection) =>
                      _changeKind(selection.single),
                ),
                const SizedBox(height: 12),
                Semantics(
                  button: true,
                  label:
                      '${_t("Увеличить ленту")}. $label. ${_design.mainText}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _zoom,
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          if (_isScarf)
                            ScarfShowcase(design: _design, overview: _artwork())
                          else
                            _artwork(),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _isScarf
                                      ? '$label  ·  $scarfSize\n${_t(scarfPrint)}'
                                      : '$label  ·  900 × 100 ${_t("мм")}',
                                  style: _type.bodySmall?.copyWith(
                                    color: _colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: _t('Увеличить ленту'),
                                onPressed: _zoom,
                                icon: Icon(
                                  Icons.open_in_full_rounded,
                                  size: 18,
                                  color: _colors.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Only the true-size unfolded artwork is captured for the order and PDF.
  Widget _artwork() => AspectRatio(
    aspectRatio: _design.previewSize.aspectRatio,
    child: FittedBox(
      child: RepaintBoundary(
        key: _ribbonKey,
        child: RibbonPreview(design: _design, width: _design.previewSize.width),
      ),
    ),
  );

  Widget _tabs() {
    return TabBar(
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelPadding: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      labelStyle: _type.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      labelColor: Colors.white,
      unselectedLabelColor: _colors.onSurfaceVariant,
      indicatorSize: TabBarIndicatorSize.tab,
      indicatorPadding: const EdgeInsets.symmetric(vertical: 5),
      indicator: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color:
            Theme.of(
              context,
            ).filledButtonTheme.style?.backgroundColor?.resolve({}) ??
            _colors.primary,
      ),
      dividerHeight: 0,
      splashBorderRadius: BorderRadius.circular(24),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
      tabs: [for (final title in _sections) Tab(text: _t(title))],
      onTap: (index) {
        FocusScope.of(context).unfocus();
        setState(() => _section = index);
        if (_scroll.hasClients) _scroll.jumpTo(0);
      },
    );
  }

  Widget _footer(bool pinned) {
    final compact =
        MediaQuery.textScalerOf(context).scale(16) > 20 ||
        MediaQuery.sizeOf(context).width < 340;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Row(
          children: [
            if (!compact) ...[
              Flexible(
                flex: 2,
                fit: FlexFit.tight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_price ₸',
                      style: _type.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _t('за выпускника'),
                      style: _type.bodySmall?.copyWith(
                        color: _colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 3,
              child: FilledButton(
                onPressed: _opening ? null : () => _openOrder(pinned),
                child: _opening
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        compact
                            ? '${_t("Заказать")} · $_price ₸'
                            : _t('Заказать'),
                        textAlign: TextAlign.center,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading(String key) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      _t(key),
      style: _type.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
  );

  Widget _selectionRow({
    required bool selected,
    required String label,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppPanel(
          padding: EdgeInsets.zero,
          radius: 16,
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: selected
                  ? BorderSide(color: _colors.primary, width: 1.5)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: child),
                      const SizedBox(width: 12),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        color: selected ? _colors.primary : _colors.outline,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _presets() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, row) in AppState.of(
          context,
        ).store.studio.rows('design').indexed)
          CheckboxListTile(
            value: _design.custom.containsKey(i),
            title: Text(row['name']),
            subtitle: Text("${row['kind']} · +${row['extra']} ₸"),
            onChanged: (v) {
              final next = Map<int, Map>.of(_design.custom)
                ..removeWhere((k, r) => r['kind'] == row['kind']);
              if (v == true) next[i] = row;
              if (v == true && row['kind'] == 'Шаблон') {
                _main.text = row['value'];
              }
              _edit(_design.copyWith(custom: next, mainText: _main.text));
            },
          ),
        _heading('Готовые дизайны'),
        for (final preset in designPresets) _presetRow(preset),
      ],
    );
  }

  Widget _presetRow(DesignPreset preset) {
    final design = _preset(preset);
    final selected = _matches(preset);
    return _selectionRow(
      selected: selected,
      label:
          '${_t("Дизайны")} ${preset.number}, ${_t(design.fill.name)}, ${design.mainText}',
      onTap: () {
        _styleTouched = true;
        if (_main.text != design.mainText) _main.text = design.mainText;
        _edit(design);
      },
      child: Row(
        children: [
          Text(
            preset.number.toString().padLeft(2, '0'),
            style: _type.labelMedium?.copyWith(
              color: selected ? _colors.primary : _colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: RibbonPreview(design: design, miniature: true)),
        ],
      ),
    );
  }

  Widget _inscriptions() {
    final left = ornamentByKey(_design.ornLeft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _field(
          label: _isScarf ? 'Надпись слева' : 'Главная надпись',
          controller: _main,
          onChanged: _setText,
          suffix: PopupMenuButton<String>(
            tooltip: _t('Готовые надписи'),
            icon: const Icon(Icons.expand_more_rounded),
            initialValue: _main.text,
            itemBuilder: (_) => [
              for (final text in mainTextPresets)
                PopupMenuItem(value: text, child: Text(text)),
            ],
            onSelected: (text) {
              _main.text = text;
              _setText(text);
            },
          ),
        ),
        if (_design.usesFontFallback)
          _hint('Для некоторых букв используется запасной шрифт.'),
        _field(
          label: _isScarf ? 'Имя справа' : 'Имя выпускника',
          initial: _design.name,
          onChanged: (value) => _edit(_design.copyWith(name: value)),
        ),
        _field(
          label: _isScarf ? 'Школа справа' : 'Школа',
          initial: _design.school,
          onChanged: (value) => _edit(_design.copyWith(school: value)),
          last: left.isEmpty,
        ),
        if (!left.isEmpty)
          _field(
            label: 'Класс',
            initial: _design.klass,
            onChanged: (value) => _edit(_design.copyWith(klass: value)),
            last: !left.hasNameSlot,
          ),
        if (left.hasNameSlot)
          _field(
            label: 'Надпись на ленточке узора',
            initial: _design.klass2,
            onChanged: (value) => _edit(_design.copyWith(klass2: value)),
            last: true,
          ),
      ],
    );
  }

  Widget _field({
    required String label,
    required ValueChanged<String> onChanged,
    String? initial,
    TextEditingController? controller,
    Widget? suffix,
    bool last = false,
  }) {
    return Padding(
      key: ValueKey(label),
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        initialValue: initial,
        onChanged: onChanged,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        textCapitalization: TextCapitalization.sentences,
        scrollPadding: const EdgeInsets.fromLTRB(16, 80, 16, 24),
        decoration: InputDecoration(
          labelText: _t(label),
          suffixIcon: suffix,
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
      ),
    );
  }

  Widget _hint(String key) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      _t(key),
      style: _type.bodySmall?.copyWith(color: _colors.onSurfaceVariant),
    ),
  );

  Widget _fonts() {
    final sample = _design.mainText.trim().isEmpty
        ? mainTextPresets.first
        : _design.mainText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(_isScarf ? 'Шрифт надписей' : 'Шрифт главной надписи'),
        if (_design.usesFontFallback)
          _hint('Для некоторых букв используется запасной шрифт.'),
        for (final (index, font) in ribbonFonts.indexed)
          _selectionRow(
            selected: index == _design.fontIndex,
            label: font.name,
            onTap: () => _edit(_design.copyWith(fontIndex: index)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sample,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: _design
                      .copyWith(fontIndex: index)
                      .lettering
                      .copyWith(
                        fontSize: 25,
                        height: 1.35,
                        color: _colors.onSurface,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  font.name,
                  style: _type.bodySmall?.copyWith(
                    color: _colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _palette() {
    final a = _design.ink.color.computeLuminance() + 0.05;
    final b = _design.fill.color.computeLuminance() + 0.05;
    final contrast = math.max(a, b) / math.min(a, b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Цвет надписи'),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (index, ink) in inkColors.indexed)
              _swatch(
                color: ink.color,
                label: _t(ink.name),
                selected: _design.inkIndex == index,
                onTap: () => _edit(_design.copyWith(inkIndex: index)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (contrast < 2.3)
          _hint('Цвета сливаются. Попробуйте другой цвет надписи.'),
        _heading('Цвет ленты'),
        Wrap(
          spacing: 4,
          runSpacing: 6,
          children: [
            for (final (index, fill) in ribbonColors.indexed)
              _swatch(
                color: fill.color,
                label: '№${fill.number} ${_t(fill.name)}',
                number: fill.number,
                selected: _design.fillIndex == index,
                onTap: () {
                  _styleTouched = true;
                  _edit(_design.copyWith(fillIndex: index));
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _swatch({
    required Color color,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    int? number,
  }) {
    final foreground = color.computeLuminance() > 0.18
        ? Colors.black
        : Colors.white;
    return Semantics(
      selected: selected,
      label: label,
      button: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? _colors.primary : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: Border.all(
                        color: _colors.onSurface.withValues(alpha: 0.15),
                      ),
                    ),
                    child: selected
                        ? Icon(Icons.check_rounded, color: foreground, size: 22)
                        : number == null
                        ? null
                        : Text(
                            '$number',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                if (number == null) ...[
                  const SizedBox(width: 4),
                  Text(label, style: _type.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ornaments() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ornamentOptions(
          'Узор слева',
          leftOrnaments,
          _design.ornLeft,
          (key) => _edit(_design.copyWith(ornLeft: key)),
        ),
        _ornamentOptions(
          'Узор справа',
          rightOrnaments,
          _design.ornRight,
          (key) => _edit(_design.copyWith(ornRight: key)),
        ),
        _heading('Внешний узор'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final f in flourishes)
              _choice(
                f.label,
                f.key == _design.flourish,
                () => _edit(_design.copyWith(flourish: f.key)),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _heading('Кайма'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final b in borderStyles)
              _choice(b.label, b.key == _design.border, () {
                _styleTouched = true;
                _edit(_design.copyWith(border: b.key));
              }),
          ],
        ),
      ],
    );
  }

  Widget _ornamentOptions(
    String label,
    List<Ornament> choices,
    String selectedKey,
    ValueChanged<String> select,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _t(label),
                style: _type.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _t(ornamentByKey(selectedKey).label),
                textAlign: TextAlign.end,
                style: _type.bodySmall?.copyWith(
                  color: _colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final ornament in choices)
              Semantics(
                button: true,
                selected: ornament.key == selectedKey,
                child: Tooltip(
                  message: _t(ornament.label),
                  child: InkWell(
                    onTap: () => select(ornament.key),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ornament.key == selectedKey
                            ? _colors.primaryContainer
                            : _colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          width: 1.5,
                          color: ornament.key == selectedKey
                              ? _colors.primary
                              : _colors.outlineVariant,
                        ),
                      ),
                      child: ornament.isEmpty
                          ? Icon(
                              Icons.block_rounded,
                              size: 22,
                              color: _colors.onSurfaceVariant,
                            )
                          : SvgPicture.asset(
                              'assets/orn/orn-${ornament.key}.svg',
                              width: 40,
                              height: 40,
                              fit: BoxFit.contain,
                              colorFilter: ColorFilter.mode(
                                ornament.key == selectedKey
                                    ? _colors.primary
                                    : _colors.onSurface,
                                BlendMode.srcIn,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(_t(label)),
    selected: selected,
    showCheckmark: false,
    selectedColor: _colors.primary,
    backgroundColor: Colors.transparent,
    labelStyle: _type.labelLarge?.copyWith(
      color: selected ? _colors.onPrimary : _colors.onSurface,
    ),
    side: BorderSide(
      color: selected ? _colors.primary : _colors.outlineVariant,
    ),
    onSelected: (_) => onTap(),
  );
}
