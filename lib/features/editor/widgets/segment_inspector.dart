import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../core/models/figure.dart';
import '../../../core/models/segment.dart';
import '../controllers/editor_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/color_picker_sheet.dart';

/// Right-drawer properties panel for the selected segment.
class SegmentInspector extends StatefulWidget {
  final EditorController controller;

  const SegmentInspector({super.key, required this.controller});

  @override
  State<SegmentInspector> createState() => _SegmentInspectorState();
}

class _Accordion extends StatefulWidget {
  final String title;
  final Widget child;

  const _Accordion({
    required this.title,
    required this.child,
  });

  @override
  State<_Accordion> createState() => _AccordionState();
}

class _AccordionState extends State<_Accordion> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: palette.backgroundSelected,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  Icon(
                    _open ? LucideIcons.chevron_up : LucideIcons.chevron_down,
                    size: 16,
                    color: palette.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}

class _SegmentInspectorState extends State<SegmentInspector> {
  late final TextEditingController _widthController;
  late final TextEditingController _layerController;
  late final TextEditingController _lengthController;
  late final TextEditingController _angleController;
  late final TextEditingController _scaleAllController;
  final FocusNode _lengthFocus = FocusNode();
  final FocusNode _angleFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final seg = widget.controller.figure.getSegment(widget.controller.selectedSegmentId ?? '');
    _widthController = TextEditingController(text: '${seg?.width.round() ?? 3}');
    _layerController = TextEditingController(text: '${seg?.layer ?? 0}');
    _lengthController =
        TextEditingController(text: _fmtLen(_segLen(widget.controller.figure, seg)));
    _angleController =
        TextEditingController(text: _fmtAng(_segAng(widget.controller.figure, seg)));
    _scaleAllController = TextEditingController(text: '100');
  }

  @override
  void didUpdateWidget(covariant SegmentInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    final seg = widget.controller.figure.getSegment(widget.controller.selectedSegmentId ?? '');
    if (seg != null) {
      _widthController.text = '${seg.width.round()}';
      _layerController.text = '${seg.layer}';
      if (!_lengthFocus.hasFocus) {
        _lengthController.text = _fmtLen(_segLen(widget.controller.figure, seg));
      }
      if (!_angleFocus.hasFocus) {
        _angleController.text = _fmtAng(_segAng(widget.controller.figure, seg));
      }
    }
  }

  @override
  void dispose() {
    _widthController.dispose();
    _layerController.dispose();
    _lengthController.dispose();
    _angleController.dispose();
    _scaleAllController.dispose();
    _lengthFocus.dispose();
    _angleFocus.dispose();
    super.dispose();
  }

  void _applyScaleAll() {
    final n = double.tryParse(_scaleAllController.text);
    if (n == null) return;
    widget.controller.scaleAll(n);
  }

  double _segLen(Figure fig, Segment? seg) {
    if (seg == null ||
        seg.point1Index >= fig.points.length ||
        seg.point2Index >= fig.points.length) {
      return 0;
    }
    final p1 = fig.points[seg.point1Index];
    final p2 = fig.points[seg.point2Index];
    final dx = p2.x - p1.x;
    final dy = p2.y - p1.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  double _segAng(Figure fig, Segment? seg) {
    if (seg == null ||
        seg.point1Index >= fig.points.length ||
        seg.point2Index >= fig.points.length) {
      return 0;
    }
    final p1 = fig.points[seg.point1Index];
    final p2 = fig.points[seg.point2Index];
    return math.atan2(p2.y - p1.y, p2.x - p1.x) * 180 / math.pi;
  }

  String _fmtLen(double v) => v.toStringAsFixed(1);
  String _fmtAng(double v) => v.toStringAsFixed(1);

  void _setSegmentLength(Segment seg, double newLen) {
    final figure = widget.controller.figure;
    if (seg.point1Index >= figure.points.length ||
        seg.point2Index >= figure.points.length) {
      return;
    }
    final p1 = figure.points[seg.point1Index];
    final p2 = figure.points[seg.point2Index];
    final dx = p2.x - p1.x;
    final dy = p2.y - p1.y;
    final cur = math.sqrt(dx * dx + dy * dy);
    if (cur < 1e-4) return;
    final k = newLen / cur;
    final newX = p1.x + dx * k;
    final newY = p1.y + dy * k;
    final ox = newX - p2.x;
    final oy = newY - p2.y;
    final children = figure.childPoints(seg.point2Index).toList();
    p2.x = newX;
    p2.y = newY;
    for (final i in children) {
      figure.points[i].x += ox;
      figure.points[i].y += oy;
    }
    widget.controller.recordPointsAtCurrentFrame([seg.point2Index, ...children]);
    setState(() {});
    widget.controller.forceUpdate();
    widget.controller.pushHistory();
  }

  void _setSegmentAngle(Segment seg, double angleDeg) {
    final figure = widget.controller.figure;
    if (seg.point1Index >= figure.points.length ||
        seg.point2Index >= figure.points.length) {
      return;
    }
    final p1 = figure.points[seg.point1Index];
    final p2 = figure.points[seg.point2Index];
    final dx = p2.x - p1.x;
    final dy = p2.y - p1.y;
    final cur = math.sqrt(dx * dx + dy * dy);
    if (cur < 1e-4) return;
    final rad = angleDeg * math.pi / 180;
    final newX = p1.x + math.cos(rad) * cur;
    final newY = p1.y + math.sin(rad) * cur;
    final ox = newX - p2.x;
    final oy = newY - p2.y;
    final children = figure.childPoints(seg.point2Index).toList();
    p2.x = newX;
    p2.y = newY;
    for (final i in children) {
      figure.points[i].x += ox;
      figure.points[i].y += oy;
    }
    widget.controller.recordPointsAtCurrentFrame([seg.point2Index, ...children]);
    setState(() {});
    widget.controller.forceUpdate();
    widget.controller.pushHistory();
  }

  void _change(Segment seg, String field, Object? value) {
    final c = widget.controller;
    final style = c.figure.styleFor(seg, c.currentTime, enabled: c.isAnimateMode);
    switch (field) {
      case 'width':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.width, next);
        seg.width = next;
        break;
      case 'layer':
        final next = (value as num).toInt();
        c.recordSegmentValue(seg, field, style.layer, next);
        seg.layer = next;
        break;
      case 'curvature':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.curvature, next);
        seg.curvature = next;
        break;
      default:
        _setField(seg, field, value);
        return;
    }
    setState(() {});
    widget.controller.forceUpdate();
    widget.controller.pushHistory();
  }

  void _setField(Segment seg, String field, Object? value) {
    final c = widget.controller;
    final style = c.figure.styleFor(seg, c.currentTime, enabled: c.isAnimateMode);
    switch (field) {
      case 'type':
        seg.type = value as String;
        break;
      case 'color':
        final next = value as String;
        c.recordSegmentValue(seg, field, style.color, next);
        seg.color = next;
        break;
      case 'fillColor':
        final next = value as String?;
        c.recordSegmentValue(seg, field, style.fillColor, next);
        seg.fillColor = next;
        break;
      case 'lineCap':
        final next = value as String;
        c.recordSegmentValue(seg, field, style.lineCap, next);
        seg.lineCap = next;
        break;
      case 'curved':
        final next = value as bool;
        c.recordSegmentValue(seg, field, style.curved, next);
        seg.curved = next;
        break;
      case 'hidden':
        final next = value as bool;
        c.recordSegmentValue(seg, field, style.hidden, next);
        seg.hidden = next;
        break;
      case 'filled':
        final next = value as bool;
        c.recordSegmentValue(seg, field, style.filled, next);
        seg.filled = next;
        break;
      case 'imageOffsetX':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.imageOffsetX, next);
        seg.imageOffsetX = next;
        break;
      case 'imageOffsetY':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.imageOffsetY, next);
        seg.imageOffsetY = next;
        break;
      case 'imageRotate':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.imageRotate, next);
        seg.imageRotate = next;
        break;
      case 'isCollision':
        final next = value as bool;
        c.recordSegmentValue(seg, field, style.isCollision, next);
        seg.isCollision = next;
        break;
      case 'strokeColor':
        final next = value as String?;
        c.recordSegmentValue(seg, field, style.strokeColor, next);
        seg.strokeColor = next;
        break;
      case 'strokeWidth':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.strokeWidth, next);
        seg.strokeWidth = next;
        break;
      case 'shadowEnabled':
        final next = value as bool;
        c.recordSegmentValue(seg, field, style.shadowEnabled, next);
        seg.shadowEnabled = next;
        break;
      case 'shadowColor':
        final next = value as String;
        c.recordSegmentValue(seg, field, style.shadowColor, next);
        seg.shadowColor = next;
        break;
      case 'shadowBlur':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.shadowBlur, next);
        seg.shadowBlur = next;
        break;
      case 'shadowOffsetX':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.shadowOffsetX, next);
        seg.shadowOffsetX = next;
        break;
      case 'shadowOffsetY':
        final next = (value as num).toDouble();
        c.recordSegmentValue(seg, field, style.shadowOffsetY, next);
        seg.shadowOffsetY = next;
        break;
    }
    setState(() {});
    c.forceUpdate();
    c.pushHistory();
  }

  Future<void> _pickImage(Segment seg) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes == null) return;
      final ext = _extFor(result.files.first.extension);
      widget.controller.addSegmentImage(
          seg.id, 'data:image/$ext;base64,${base64Encode(bytes)}');
      setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memilih gambar')),
        );
      }
    }
  }

  String _extFor(String? ext) {
    switch ((ext ?? '').toLowerCase().replaceAll('.', '')) {
      case 'png':
        return 'png';
      case 'jpg':
      case 'jpeg':
        return 'jpeg';
      case 'gif':
        return 'gif';
      case 'webp':
        return 'webp';
      default:
        return 'png';
    }
  }

  int _rootOfSegment(Figure fig, Segment seg) {
    if (seg.point1Index < 0 || seg.point1Index >= fig.points.length) return -1;
    if (seg.point2Index < 0 || seg.point2Index >= fig.points.length) return -1;
    return fig.segmentFigureKey(seg);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    final c = widget.controller;
    final figure = c.figure;
    final segId = c.selectedSegmentId;
    if (segId == null) {
      return _empty('Tap segment di canvas untuk melihat properti');
    }
    final seg = figure.getSegment(segId);
    if (seg == null) {
      return _empty('Segment tidak ditemukan');
    }
    final isAnimating = c.isAnimateMode;
    final style = figure.styleFor(seg, c.currentTime, enabled: isAnimating);

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            text,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        );

    Widget typePicker(List<String> types) => Row(          children: types
              .map((t) => Expanded(
                    child: InkWell(
                      onTap: isAnimating
                          ? null
                          : () => _change(seg, 'type', t),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: seg.type == t
                              ? const Color(0x4D3B82F6)
                              : palette.background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          t,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: seg.type == t
                                ? const Color(0xFF60A5FA)
                                : palette.textSecondary,
                            fontWeight:
                                seg.type == t ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  ))
              .toList(),
        );

    Widget numField(
      String value,
      ValueChanged<double> onChange, {
      String suffix = '',
    }) {
      return TextField(
        controller: TextEditingController(text: value),
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        style: TextStyle(color: palette.text, fontSize: 14),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: palette.background,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: palette.border),
          ),
          suffixText: suffix.isEmpty ? null : suffix,
          suffixStyle: TextStyle(color: palette.textSecondary, fontSize: 11),
        ),
        onChanged: (v) {
          final n = double.tryParse(v);
          if (n != null) onChange(n);
        },
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Text(
                  '${seg.type} Segment',
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (!isAnimating)
                IconButton(
                  icon: Icon(
                    style.hidden ? LucideIcons.eye_off : LucideIcons.eye,
                    size: 16,
                    color: style.hidden ? const Color(0xFFFB923C) : palette.textSecondary,
                  ),
                  onPressed: () => _change(seg, 'hidden', !style.hidden),
                  visualDensity: VisualDensity.compact,
                ),
              Tooltip(
                message: 'Hapus',
                child: IconButton(
                icon: const Icon(LucideIcons.delete, size: 16, color: Color(0xFFF87171)),
                onPressed: () {
                  if (c.isAnimationProject) {
                    // Animation: a delete only hides the object from this
                    // frame onward. Earlier frames keep it, exactly like the
                    // visibility tool, and the object can be re-created later.
                    final root = _rootOfSegment(figure, seg);
                    if (root >= 0) c.hideFigureAtCurrentFrame(root);
                  } else if (isAnimating) {
                    // Preset: keep its own per-frame hide path.
                    final root = _rootOfSegment(figure, seg);
                    if (root >= 0) {
                      figure.setFigureVisibility(root, c.currentTime, false,
                          authoredTimes: c.authoredFrameTimes());
                    }
                    c.forceUpdate();
                    c.pushHistory();
                  } else {
                    figure.removeSegment(seg.id);
                    c.forceUpdate();
                    c.pushHistory();
                  }
                  c.setSelectedSegment(null);
                  c.setSelectedPoint(null);
                },
                visualDensity: VisualDensity.compact,
              )),
            ],
          ),
          const SizedBox(height: 4),

          _Accordion(
            title: 'Segment Type',
            child: typePicker(['line', 'circle', 'image', 'none']),
          ),

          if (!isAnimating)
            _Accordion(
              title: 'Collision',
              child: Row(
                children: [
                  Expanded(
                    child: Text('Part ikut collision',
                        style: TextStyle(
                            color: palette.textSecondary, fontSize: 13)),
                  ),
                  Switch(
                    value: style.isCollision,
                    onChanged: (v) => _change(seg, 'isCollision', v),
                    activeTrackColor: const Color(0xFF22C55E),
                  ),
                ],
              ),
            ),

          _Accordion(
            title: 'Transform',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label('Panjang (Length)'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _lengthController,
                        focusNode: _lengthFocus,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true, signed: true),
                        style: TextStyle(color: palette.text, fontSize: 14),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: palette.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: palette.border),
                          ),
                          suffixText: 'px',
                          suffixStyle: TextStyle(
                              color: palette.textSecondary, fontSize: 11),
                        ),
                        onSubmitted: (v) {
                          final n = double.tryParse(v);
                          if (n != null) _setSegmentLength(seg, n);
                          _lengthFocus.unfocus();
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                              final n = double.tryParse(
                                  _lengthController.text);
                              if (n != null) _setSegmentLength(seg, n);
                              _lengthFocus.unfocus();
                            },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0x4D3B82F6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(LucideIcons.check,
                            size: 14, color: Color(0xFF60A5FA)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                label('Sudut (Angle)'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _angleController,
                        focusNode: _angleFocus,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true, signed: true),
                        style: TextStyle(color: palette.text, fontSize: 14),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: palette.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: palette.border),
                          ),
                          suffixText: 'Â°',
                          suffixStyle: TextStyle(
                              color: palette.textSecondary, fontSize: 11),
                        ),
                        onSubmitted: (v) {
                          final n = double.tryParse(v);
                          if (n != null) _setSegmentAngle(seg, n);
                          _angleFocus.unfocus();
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                              final n =
                                  double.tryParse(_angleController.text);
                              if (n != null) _setSegmentAngle(seg, n);
                              _angleFocus.unfocus();
                            },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0x4D3B82F6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(LucideIcons.check,
                            size: 14, color: Color(0xFF60A5FA)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (seg.isNone) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x263B82F6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.eye_off,
                            size: 14, color: Color(0xFF60A5FA)),
                        const SizedBox(width: 8),
                        Text('Invisible Connector',
                            style: TextStyle(
                                color: palette.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Type "none" links two points without drawing a line or '
                      'using an asset. It affects structure, parenting and '
                      'animation, but is never rendered.',
                      style: TextStyle(
                          color: palette.textSecondary, fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (seg.type != 'none')
            _Accordion(
            title: 'Appearance',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label('Color'),
                ColorField(
                  palette: palette,
                  selected: parseHexColor(style.color),
                  onChanged: (c2) => _change(seg, 'color', colorToHex(c2)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text('Curved',
                          style: TextStyle(
                              color: palette.textSecondary, fontSize: 13)),
                    ),
                    Switch(
                      value: style.curved,
                      onChanged: (v) => _change(seg, 'curved', v),
                      activeTrackColor: const Color(0xFF3B82F6),
                    ),
                  ],
                ),
                if (style.curved) ...[
                  const SizedBox(height: 8),
                  label('Curvature'),
                  TextField(
                    controller: TextEditingController(
                      text: style.curvature.toStringAsFixed(2),
                    ),
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: palette.text, fontSize: 14),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: palette.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: palette.border),
                      ),
                    ),
                    onChanged: (v) {
                      final n = double.tryParse(v);
                      if (n != null) _change(seg, 'curvature', n);
                    },
                  ),
                ],
                if (seg.type == 'line') ...[
                  const SizedBox(height: 12),
                  label('Line Width'),
                  TextField(
                    controller: _widthController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: palette.text, fontSize: 14),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: palette.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: palette.border),
                      ),
                    ),
                    onChanged: (v) {
                      final n = double.tryParse(v);
                      if (n != null && n > 0) _change(seg, 'width', n);
                    },
                  ),
                  const SizedBox(height: 12),
                  label('Line Cap'),
                  typePicker(['round', 'square', 'butt']),
                ],
                if (seg.type == 'circle') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Filled',
                            style: TextStyle(
                                color: palette.textSecondary, fontSize: 13)),
                      ),
                      Switch(
                        value: style.filled,
                        onChanged: (v) => _change(seg, 'filled', v),
                        activeTrackColor: const Color(0xFF3B82F6),
                      ),
                    ],
                  ),
                  if (seg.filled != false) ...[
                    const SizedBox(height: 12),
                    label('Fill Color'),
                    ColorField(
                      palette: palette,
                      selected: parseHexColor(style.fillColor),
                      onChanged: (c2) =>
                          _change(seg, 'fillColor', colorToHex(c2)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  label('Line Width'),
                  TextField(
                    controller: _widthController,
                    keyboardType: TextInputType.number,
                    style: TextStyle(color: palette.text, fontSize: 14),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: palette.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: palette.border),
                      ),
                    ),
                    onChanged: (v) {
                      final n = double.tryParse(v);
                      if (n != null && n > 0) _change(seg, 'width', n);
                    },
                  ),
                ],
              ],
            ),
          ),

          if (seg.type != 'none')
            _Accordion(
              title: 'Stroke & Drop Shadow',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Outline Stroke',
                            style: TextStyle(
                                color: palette.textSecondary, fontSize: 13)),
                      ),
                      Switch(
                        value: style.strokeWidth > 0,
                        onChanged: (v) {
                          _change(seg, 'strokeWidth', v ? 2.0 : 0.0);
                          if (v && style.strokeColor == null) {
                            _change(seg, 'strokeColor', style.color);
                          }
                        },
                        activeTrackColor: const Color(0xFF3B82F6),
                      ),
                    ],
                  ),
                  if (style.strokeWidth > 0) ...[
                    const SizedBox(height: 8),
                    label('Stroke Color'),
                    ColorField(
                      palette: palette,
                      selected: parseHexColor(style.strokeColor) ??
                          parseHexColor(style.color),
                      onChanged: (c2) =>
                          _change(seg, 'strokeColor', colorToHex(c2)),
                    ),
                    const SizedBox(height: 12),
                    label('Stroke Width'),
                    numField(style.strokeWidth.toStringAsFixed(1), (v) {
                      if (v >= 0) _change(seg, 'strokeWidth', v);
                    }, suffix: 'px'),
                  ],
                  const SizedBox(height: 12),
                  Divider(color: palette.border, height: 1),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Drop Shadow',
                            style: TextStyle(
                                color: palette.textSecondary, fontSize: 13)),
                      ),
                      Switch(
                        value: style.shadowEnabled,
                        onChanged: (v) =>
                            _change(seg, 'shadowEnabled', v),
                        activeTrackColor: const Color(0xFF3B82F6),
                      ),
                    ],
                  ),
                  if (style.shadowEnabled) ...[
                    const SizedBox(height: 8),
                    label('Shadow Color'),
                    ColorField(
                      palette: palette,
                      selected: parseHexColor(style.shadowColor),
                      onChanged: (c2) =>
                          _change(seg, 'shadowColor', colorToHex(c2)),
                    ),
                    const SizedBox(height: 12),
                    label('Blur'),
                    numField(style.shadowBlur.toStringAsFixed(1), (v) {
                      if (v >= 0) _change(seg, 'shadowBlur', v);
                    }, suffix: 'px'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              label('Offset X'),
                              numField(
                                style.shadowOffsetX.toStringAsFixed(1),
                                (v) => _change(seg, 'shadowOffsetX', v),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              label('Offset Y'),
                              numField(
                                style.shadowOffsetY.toStringAsFixed(1),
                                (v) => _change(seg, 'shadowOffsetY', v),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

          if (seg.type == 'image') _imageSection(seg, palette, isAnimating),

          _Accordion(
            title: 'Layer',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label('Group'),
                DropdownButtonFormField<String>(
                  value: figure.groupOf(seg.id),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: palette.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: palette.border),
                    ),
                  ),
                  style: TextStyle(color: palette.text, fontSize: 13),
                  dropdownColor: palette.backgroundElement,
                  items: figure.orderedGroups().map((g) {
                    return DropdownMenuItem(
                      value: g.id,
                      child: Text(g.name,
                          style: TextStyle(color: palette.text, fontSize: 13)),
                    );
                  }).toList(),
                  onChanged: isAnimating
                      ? null
                      : (v) {
                          if (v != null) {
                            c.moveSegmentToGroup(seg.id, v);
                            setState(() {});
                          }
                        },
                ),
                const SizedBox(height: 12),
                label('Z-Index (Layer)'),
                TextField(
                  controller: _layerController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: palette.text, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: palette.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: palette.border),
                    ),
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    if (n != null) _change(seg, 'layer', n);
                  },
                ),
              ],
            ),
          ),

          _Accordion(
            title: 'Transform Whole',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label('Scale All (%)'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('scale-all-field'),
                        controller: _scaleAllController,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: palette.text, fontSize: 14),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: palette.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: palette.border),
                          ),
                          suffixText: '%',
                          suffixStyle: TextStyle(
                              color: palette.textSecondary, fontSize: 11),
                        ),
                        onSubmitted: (v) => _applyScaleAll(),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: _applyScaleAll,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0x4D3B82F6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(LucideIcons.check,
                            size: 14, color: Color(0xFF60A5FA)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (figure.cycleFills.isNotEmpty)
            _Accordion(
              title: 'Cycle Fill',
              child: Column(
                children: figure.cycleFills.entries.map((e) {
                  final key = e.key;
                  final entry = e.value;
                  final pts = key
                      .split(',')
                      .map((p) => int.tryParse(p) ?? -1)
                      .toList();
                  if (!pts.contains(seg.point1Index) ||
                      !pts.contains(seg.point2Index)) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Cycle (${pts.join(', ')})',
                                  style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold)),
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.arrow_up,
                                  size: 10, color: Color(0xFF60646C)),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                for (final ss in figure.segments) {
                                  if (pts.contains(ss.point1Index) &&
                                      pts.contains(ss.point2Index)) {
                                    final old = c.figure.frameInt(
                                        'seg:${ss.id}:layer',
                                        c.currentTime,
                                        ss.layer);
                                    c.recordSegmentValue(
                                        ss, 'layer', old, old + 1);
                                    ss.layer = old + 1;
                                  }
                                }
                                setState(() {});
                                c.forceUpdate();
                                c.pushHistory();
                              },
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.arrow_down,
                                  size: 10, color: Color(0xFF60646C)),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                for (final ss in figure.segments) {
                                  if (pts.contains(ss.point1Index) &&
                                      pts.contains(ss.point2Index)) {
                                    final old = c.figure.frameInt(
                                        'seg:${ss.id}:layer',
                                        c.currentTime,
                                        ss.layer);
                                    final next = old > 0 ? old - 1 : 0;
                                    c.recordSegmentValue(ss, 'layer', old, next);
                                    ss.layer = next;
                                  }
                                }
                                setState(() {});
                                c.forceUpdate();
                                c.pushHistory();
                              },
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                  c.figure.frameBool('cycle:$key:filled',
                                          c.currentTime, entry.filled)
                                      ? 'Filled'
                                      : 'Empty',
                                  style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 13)),
                            ),
                            Switch(
                              value: c.figure.frameBool('cycle:$key:filled',
                                  c.currentTime, entry.filled),
                              onChanged: (v) {
                                final old = c.figure.frameBool(
                                    'cycle:$key:filled',
                                    c.currentTime,
                                    entry.filled);
                                c.recordCycleValue(key, 'filled', old, v);
                                entry.filled = v;
                                setState(() {});
                                c.forceUpdate();
                                c.pushHistory();
                              },
                              activeTrackColor: const Color(0xFF3B82F6),
                            ),
                          ],
                        ),
                        if (c.figure.frameBool('cycle:$key:filled',
                            c.currentTime, entry.filled)) ...[
                          const SizedBox(height: 8),
                          ColorField(
                            palette: palette,
                            selected: parseHexColor(c.figure.frameNullableString(
                                'cycle:$key:fillColor',
                                c.currentTime,
                                entry.fillColor)),
                            onChanged: (c2) {
                              final next = colorToHex(c2);
                              final old = c.figure.frameNullableString(
                                  'cycle:$key:fillColor',
                                  c.currentTime,
                                  entry.fillColor);
                              c.recordCycleValue(key, 'fillColor', old, next);
                              entry.fillColor = next;
                              setState(() {});
                              c.forceUpdate();
                              c.pushHistory();
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

          _Accordion(
            title: 'Points',
            child: Column(
              children: [
                _pointRow('Point 1', figure.points, seg.point1Index, palette),
                _pointRow('Point 2', figure.points, seg.point2Index, palette),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _imageSection(Segment seg, AppPalette palette, bool isAnimating) {
    final c = widget.controller;
    final style = c.figure.styleFor(seg, c.currentTime, enabled: c.isAnimateMode);
    Widget autoDimField(
      String axis,
      dynamic value,
      ValueChanged<dynamic> onChange,
    ) {
      final isAuto = value == 'auto';
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: TextEditingController(
                  text: isAuto ? '' : value.toString()),
              enabled: !isAuto,
              keyboardType: TextInputType.number,
              style: TextStyle(color: palette.text, fontSize: 14),
              decoration: InputDecoration(
                hintText: isAuto ? 'auto' : '',
                hintStyle: TextStyle(color: palette.textSecondary),
                isDense: true,
                filled: true,
                fillColor: palette.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: palette.border),
                ),
              ),
              onChanged: (v) {
                final n = double.tryParse(v);
                onChange(n ?? 1);
              },
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => onChange(isAuto ? 100 : 'auto'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isAuto ? const Color(0x4D3B82F6) : palette.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isAuto ? const Color(0xFF3B82F6) : palette.border,
                ),
              ),
              child: Text(
                'Auto',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isAuto ? const Color(0xFF60A5FA) : palette.textSecondary,
                ),
              ),
            ),
          ),
        ],
      );
    }

    Widget numericField(
      String label,
      double value,
      ValueChanged<double> onChange,
      String suffix,
    ) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label,
              style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: TextEditingController(text: value.toString()),
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: palette.text, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: palette.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: palette.border),
                    ),
                  ),
                  onChanged: (v) {
                    final n = double.tryParse(v);
                    if (n != null) onChange(n);
                  },
                ),
              ),
              const SizedBox(width: 6),
              Text(suffix,
                  style: TextStyle(color: palette.textSecondary, fontSize: 13)),
            ],
          ),
        ],
      );
    }

    void setImageDim(String axis, dynamic v) {
      final oldW = style.imageWidth;
      final oldH = style.imageHeight;
      var newW = oldW;
      var newH = oldH;
      if (axis == 'imageWidth') {
        newW = v;
      } else {
        newH = v;
      }
      if (newW == 'auto' && newH == 'auto') newW = 100;
      widget.controller.recordSegmentValue(seg, 'imageWidth', oldW, newW);
      widget.controller.recordSegmentValue(seg, 'imageHeight', oldH, newH);
      seg.imageWidth = newW;
      seg.imageHeight = newH;
      setState(() {});
      c.forceUpdate();
      c.pushHistory();
    }

    return _Accordion(
      title: 'Image',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sprite (${seg.imageDataList.length})',
              style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          const SizedBox(height: 6),
          if (seg.imageDataList.isEmpty) ...[
            InkWell(
              onTap: isAnimating ? null : () => _pickImage(seg),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: palette.border,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.image, size: 16, color: palette.textSecondary),
                    const SizedBox(width: 8),
                    Text('Pilih Gambar',
                        style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ] else ...[
            _spriteStrip(seg, palette, isAnimating),
            const SizedBox(height: 8),
            Row(
              children: [
                if (!isAnimating) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickImage(seg),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10),
                        decoration: BoxDecoration(
                          color: palette.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(LucideIcons.image_plus,
                                size: 14, color: palette.textSecondary),
                            const SizedBox(width: 6),
                            Text('Tambah Gambar',
                                style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  Expanded(
                    child: Text(
                      'Aktif frame ${_activeImageIndex(seg) + 1} dari '
                      '${seg.imageDataList.length}',
                      style: TextStyle(
                          color: palette.textSecondary, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text('Width',
              style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          const SizedBox(height: 4),
          autoDimField('imageWidth', style.imageWidth, (v) => setImageDim('imageWidth', v)),
          const SizedBox(height: 12),
          Text('Height',
              style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          const SizedBox(height: 4),
          autoDimField('imageHeight', style.imageHeight, (v) => setImageDim('imageHeight', v)),
          const SizedBox(height: 12),
          numericField('Offset X', style.imageOffsetX, (v) {
            c.recordSegmentValue(seg, 'imageOffsetX', style.imageOffsetX, v);
            seg.imageOffsetX = v;
            setState(() {});
            c.forceUpdate();
            c.pushHistory();
          }, 'X'),
          const SizedBox(height: 8),
          numericField('Offset Y', style.imageOffsetY, (v) {
            c.recordSegmentValue(seg, 'imageOffsetY', style.imageOffsetY, v);
            seg.imageOffsetY = v;
            setState(() {});
            c.forceUpdate();
            c.pushHistory();
          }, 'Y'),
          const SizedBox(height: 8),
          numericField('Rotate', style.imageRotate, (v) {
            c.recordSegmentValue(seg, 'imageRotate', style.imageRotate, v);
            seg.imageRotate = v;
            setState(() {});
            c.forceUpdate();
            c.pushHistory();
          }, 'Â°'),
        ],
      ),
    );
  }

  /// Horizontal strip of sprite thumbnails. Tapping an image selects it: in
  /// figure mode it becomes [Segment.activeImageIndex]; in preset/animate mode
  /// it is recorded as a per-frame keyframe via [EditorController.selectSegmentImage].
  Widget _spriteStrip(Segment seg, AppPalette palette, bool isAnimating) {
    final c = widget.controller;
    final activeIdx = _activeImageIndex(seg);
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: seg.imageDataList.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final isActive = i == activeIdx;
          return GestureDetector(
            onTap: () {
              c.selectSegmentImage(seg.id, i);
              setState(() {});
            },
            child: Stack(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isActive
                          ? const Color(0xFF3B82F6)
                          : palette.border,
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  child: seg.imageDataList[i].isEmpty
                      ? const Icon(LucideIcons.image_off)
                      : Image.memory(
                          _decodeImageData(seg.imageDataList[i]),
                          fit: BoxFit.contain,
                        ),
                ),
                Positioned(
                  left: 2,
                  top: 2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 9),
                    ),
                  ),
                ),
                if (isActive)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Icon(LucideIcons.circle_check,
                        size: 14, color: const Color(0xFF3B82F6)),
                  ),
                if (!isAnimating)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: GestureDetector(
                      onTap: () {
                        c.removeSegmentImage(seg.id, i);
                        setState(() {});
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Color(0xCCEF4444),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.x,
                            size: 10, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Active sprite index for the segment: in animate/preset mode the per-frame
  /// keyframe value (falling back to the segment's active index); otherwise the
  /// segment's active index directly.
  int _activeImageIndex(Segment seg) {
    if (widget.controller.isAnimateMode) {
      return widget.controller.figure
              .getSegmentImageIndex(seg.id, widget.controller.currentTime) ??
          seg.activeImageIndex;
    }
    return seg.activeImageIndex;
  }

  Uint8List _decodeImageData(String dataUri) {
    final comma = dataUri.indexOf(',');
    final b64 = comma >= 0 ? dataUri.substring(comma + 1) : dataUri;
    try {
      return base64Decode(b64);
    } catch (_) {
      return Uint8List(0);
    }
  }

  Widget _pointRow(String label, List<Point2> points, int index, AppPalette palette) {
    final pt = index >= 0 && index < points.length ? points[index] : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          ),
          Text(
            pt == null ? 'â€”' : '(${pt.x.round()}, ${pt.y.round()})',
            style: TextStyle(color: palette.text, fontSize: 12, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    final palette = Theme.of(context).appColors;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: palette.textSecondary, fontSize: 14),
      ),
    );
  }
}
