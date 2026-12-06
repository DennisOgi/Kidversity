import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/calc.dart';
import '../theme.dart';

/// Wraps a page with a floating scientific calculator that the learner can
/// open, drag and close. With [enabled] false nothing is added.
class CalculatorHost extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const CalculatorHost({super.key, required this.child, this.enabled = true});

  @override
  State<CalculatorHost> createState() => _CalculatorHostState();
}

class _CalculatorHostState extends State<CalculatorHost> {
  bool _open = false;
  Offset? _pos;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    final panelW = narrow ? size.width - 24 : 340.0;
    const panelH = 470.0;
    final pos =
        _pos ??
        Offset(
          size.width - panelW - 16,
          (size.height - panelH - 90).clamp(80, 400),
        );
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        if (_open)
          Positioned(
            left: pos.dx.clamp(0, size.width - panelW),
            top: pos.dy.clamp(0, (size.height - 120).clamp(0, double.infinity)),
            width: panelW,
            child: CalculatorPanel(
              onClose: () => setState(() => _open = false),
              onDrag: (d) => setState(() => _pos = pos + d),
            ),
          ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'calculator',
            backgroundColor: _open ? Ace.amber : Ace.navy,
            foregroundColor: _open ? Ace.navy : Colors.white,
            onPressed: () => setState(() => _open = !_open),
            icon: const Icon(Icons.calculate_rounded),
            label: Text(_open ? 'Hide calculator' : 'Calculator'),
          ),
        ),
      ],
    );
  }
}

class CalculatorPanel extends StatefulWidget {
  final VoidCallback onClose;
  final ValueChanged<Offset> onDrag;

  const CalculatorPanel({
    super.key,
    required this.onClose,
    required this.onDrag,
  });

  @override
  State<CalculatorPanel> createState() => _CalculatorPanelState();
}

class _CalculatorPanelState extends State<CalculatorPanel> {
  final _focus = FocusNode();
  String _expr = '';
  String _result = '';
  bool _error = false;
  bool _radians = false;
  bool _shift = false;
  double _ans = 0;
  bool _justEvaluated = false;
  final List<String> _history = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _input(String s) {
    setState(() {
      _error = false;
      // After "=", typing an operator continues from the answer; typing a
      // number starts afresh.
      if (_justEvaluated) {
        _expr = RegExp(r'^[+\-−×÷^!%]').hasMatch(s) ? 'Ans' : '';
        _justEvaluated = false;
      }
      _expr += s;
      _preview();
    });
  }

  void _preview() {
    try {
      _result = _expr.isEmpty
          ? ''
          : Calc.format(Calc.evaluate(_expr, radians: _radians, ans: _ans));
    } catch (_) {
      _result = '';
    }
  }

  void _equals() {
    if (_expr.isEmpty) return;
    setState(() {
      try {
        final v = Calc.evaluate(_expr, radians: _radians, ans: _ans);
        _ans = v;
        _result = Calc.format(v);
        _history.insert(0, '$_expr = $_result');
        if (_history.length > 5) _history.removeLast();
        _error = false;
        _justEvaluated = true;
      } on ArgumentError {
        _result = 'Maths error';
        _error = true;
      } catch (_) {
        _result = 'Syntax error';
        _error = true;
      }
    });
  }

  void _back() => setState(() {
    _justEvaluated = false;
    for (final t in const [
      'asin(', 'acos(', 'atan(', 'sinh(', 'cosh(', 'tanh(', //
      'sin(', 'cos(', 'tan(', 'log(', 'ln(', 'Ans',
    ]) {
      if (_expr.endsWith(t)) {
        _expr = _expr.substring(0, _expr.length - t.length);
        _preview();
        return;
      }
    }
    if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
    _error = false;
    _preview();
  });

  void _clear() => setState(() {
    _expr = '';
    _result = '';
    _error = false;
    _justEvaluated = false;
  });

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      _equals();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.backspace) {
      _back();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.delete) {
      _clear();
      return KeyEventResult.handled;
    }
    final ch = e.character;
    if (ch == null) return KeyEventResult.ignored;
    const map = {'*': '×', '/': '÷', '-': '−'};
    if (RegExp(r'^[0-9.+\-*/^()!%E]$').hasMatch(ch)) {
      _input(map[ch] ?? ch);
      return KeyEventResult.handled;
    }
    if (ch == '=') {
      _equals();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final fn = <(String, String)>[
      _shift ? ('sin⁻¹', 'asin(') : ('sin', 'sin('),
      _shift ? ('cos⁻¹', 'acos(') : ('cos', 'cos('),
      _shift ? ('tan⁻¹', 'atan(') : ('tan', 'tan('),
      _shift ? ('eˣ', 'e^(') : ('ln', 'ln('),
      _shift ? ('10ˣ', '10^(') : ('log', 'log('),
      ('√', '√('),
      ('x²', '^2'),
      ('xʸ', '^'),
      ('(', '('),
      (')', ')'),
      ('π', 'π'),
      ('x!', '!'),
      ('×10ˣ', 'E'),
      ('Ans', 'Ans'),
    ];
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Material(
        elevation: 12,
        shadowColor: Ace.navy.withValues(alpha: 0.35),
        color: Ace.navy,
        borderRadius: BorderRadius.circular(20),
        child: GestureDetector(
          onTap: _focus.requestFocus,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag handle and title bar.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => widget.onDrag(d.delta),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.move,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.drag_indicator_rounded,
                          color: Color(0xFF9FB0CF),
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Calculator',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        _Toggle(
                          label: _radians ? 'RAD' : 'DEG',
                          onTap: () => setState(() {
                            _radians = !_radians;
                            _preview();
                          }),
                        ),
                        IconButton(
                          tooltip: 'Close calculator',
                          onPressed: widget.onClose,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFF9FB0CF),
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _Display(
                  expr: _expr,
                  result: _result,
                  error: _error,
                  history: _history,
                ),
                const SizedBox(height: 10),
                _Grid(
                  columns: 5,
                  children: [
                    _Key(
                      _shift ? 'SHIFT ●' : 'SHIFT',
                      tone: _shift ? _Tone.accent : _Tone.fn,
                      onTap: () => setState(() => _shift = !_shift),
                    ),
                    for (final (label, text) in fn)
                      _Key(
                        label,
                        tone: _Tone.fn,
                        onTap: () {
                          _input(text);
                          if (_shift) setState(() => _shift = false);
                        },
                      ),
                    for (final d in const ['7', '8', '9'])
                      _Key(d, onTap: () => _input(d)),
                    _Key('⌫', tone: _Tone.op, onTap: _back),
                    _Key('AC', tone: _Tone.danger, onTap: _clear),
                    for (final d in const ['4', '5', '6'])
                      _Key(d, onTap: () => _input(d)),
                    _Key('×', tone: _Tone.op, onTap: () => _input('×')),
                    _Key('÷', tone: _Tone.op, onTap: () => _input('÷')),
                    for (final d in const ['1', '2', '3'])
                      _Key(d, onTap: () => _input(d)),
                    _Key('+', tone: _Tone.op, onTap: () => _input('+')),
                    _Key('−', tone: _Tone.op, onTap: () => _input('−')),
                    _Key('0', onTap: () => _input('0')),
                    _Key('.', onTap: () => _input('.')),
                    _Key('(−)', tone: _Tone.op, onTap: () => _input('−')),
                    _Key('%', tone: _Tone.op, onTap: () => _input('%')),
                    _Key('=', tone: _Tone.accent, onTap: _equals),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Display extends StatelessWidget {
  final String expr;
  final String result;
  final bool error;
  final List<String> history;

  const _Display({
    required this.expr,
    required this.result,
    required this.error,
    required this.history,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF3EA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            height: 16,
            child: Text(
              history.isEmpty ? '' : history.first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Text(
              expr.isEmpty ? '0' : expr,
              style: GoogleFonts.robotoMono(fontSize: 18, color: Ace.ink),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 32,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                result,
                style: GoogleFonts.robotoMono(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: error ? Ace.bad : Ace.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Tone { digit, fn, op, accent, danger }

class _Key extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final _Tone tone;

  const _Key(this.label, {required this.onTap, this.tone = _Tone.digit});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      _Tone.digit => (Colors.white, Ace.ink),
      _Tone.fn => (const Color(0xFF223D68), Colors.white),
      _Tone.op => (const Color(0xFFDCE3F0), Ace.navy),
      _Tone.accent => (Ace.amber, Ace.navy),
      _Tone.danger => (const Color(0xFFF7D9D6), Ace.bad),
    };
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: tone == _Tone.fn ? 13.5 : 17,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final int columns;
  final List<Widget> children;

  const _Grid({required this.columns, required this.children});

  @override
  Widget build(BuildContext context) {
    const gap = 6.0;
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in children) SizedBox(width: w, height: 40, child: c),
          ],
        );
      },
    );
  }
}

class _Toggle extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _Toggle({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Switch between degrees and radians',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Ace.amber),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Ace.amber,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}
