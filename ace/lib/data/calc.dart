import 'dart:math' as math;

/// Scientific calculator engine for the in-app calculator.
///
/// Supports + − × ÷ (also * and /), ^, unary minus, brackets, implicit
/// multiplication (2π, 3(4+1), 2sin(30)), factorial (5!), percent (50%),
/// constants π, e and Ans, E notation (6.02E23) and the functions
/// sin cos tan asin acos atan sinh cosh tanh ln log √ / sqrt abs.
/// Trigonometry uses degrees unless [radians] is true.
class Calc {
  Calc._(this._src, this.radians, this.ans);

  final String _src;
  final bool radians;
  final double ans;
  int _i = 0;

  /// Evaluates [expression]. Throws [FormatException] when it cannot be read
  /// and [ArgumentError] for maths errors (e.g. division by zero).
  static double evaluate(
    String expression, {
    bool radians = false,
    double ans = 0,
  }) {
    final c = Calc._(expression, radians, ans);
    c._skip();
    if (c._i >= c._src.length) throw const FormatException('Empty');
    final v = c._sum();
    c._skip();
    if (c._i < c._src.length) {
      throw FormatException('Unexpected "${c._src[c._i]}"');
    }
    if (v.isNaN || v.isInfinite) throw ArgumentError('Maths error');
    return v;
  }

  /// A result shown on the display: up to 10 significant figures, E
  /// notation for very large or very small numbers.
  static String format(double v) {
    if (v == 0) return '0';
    final a = v.abs();
    if (a >= 1e10 || a < 1e-6) {
      final s = v.toStringAsExponential(9);
      final parts = s.split('e');
      var m = parts[0];
      if (m.contains('.')) {
        m = m.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
      }
      final exp = int.parse(parts[1]);
      return '${m}E$exp';
    }
    var s = v.toStringAsPrecision(10);
    if (s.contains('e')) return format(double.parse(s));
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s == '-0' ? '0' : s;
  }

  static const _functions = [
    'asin', 'acos', 'atan', 'sinh', 'cosh', 'tanh', //
    'sin', 'cos', 'tan', 'sqrt', 'abs', 'ln', 'log',
  ];

  void _skip() {
    while (_i < _src.length && _src[_i].trim().isEmpty) {
      _i++;
    }
  }

  String? get _peek {
    _skip();
    return _i < _src.length ? _src[_i] : null;
  }

  bool _eat(String ch) {
    if (_peek == ch) {
      _i++;
      return true;
    }
    return false;
  }

  double _sum() {
    var v = _product();
    while (true) {
      if (_eat('+')) {
        v += _product();
      } else if (_eat('-') || _eat('−')) {
        v -= _product();
      } else {
        return v;
      }
    }
  }

  double _product() {
    var v = _unary();
    while (true) {
      if (_eat('*') || _eat('×')) {
        v *= _unary();
      } else if (_eat('/') || _eat('÷')) {
        final d = _unary();
        if (d == 0) throw ArgumentError('Division by zero');
        v /= d;
      } else if (_startsPrimary()) {
        // Implicit multiplication: 2π, 3(4), 2sin(30), (1)(2)
        v *= _power();
      } else {
        return v;
      }
    }
  }

  double _unary() {
    if (_eat('-') || _eat('−')) return -_unary();
    if (_eat('+')) return _unary();
    return _power();
  }

  // Right-associative; binds tighter than unary minus on its left
  // (-2^2 = -4) but accepts a signed exponent (2^-1 = 0.5).
  double _power() {
    final base = _postfix();
    if (_eat('^')) {
      final exp = _unary();
      final r = math.pow(base, exp).toDouble();
      if (r.isNaN) throw ArgumentError('Maths error');
      return r;
    }
    return base;
  }

  double _postfix() {
    var v = _primary();
    while (true) {
      if (_eat('!')) {
        v = _factorial(v);
      } else if (_eat('%')) {
        v = v / 100;
      } else {
        return v;
      }
    }
  }

  bool _startsPrimary() {
    final p = _peek;
    if (p == null) return false;
    if (RegExp(r'[0-9.(πe√]').hasMatch(p)) return true;
    final rest = _src.substring(_i);
    if (rest.startsWith('Ans')) return true;
    return _functions.any(rest.startsWith);
  }

  double _primary() {
    final p = _peek;
    if (p == null) throw const FormatException('Expression ends too soon');
    if (_eat('(')) {
      final v = _sum();
      // A missing closing bracket at the very end is forgiven: "sin(30".
      if (!_eat(')') && _peek != null) {
        throw const FormatException('Missing )');
      }
      return v;
    }
    if (_eat('π')) return math.pi;
    if (_eat('√')) return _sqrt(_postfixArg());
    final rest = _src.substring(_i);
    if (rest.startsWith('Ans')) {
      _i += 3;
      return ans;
    }
    for (final f in _functions) {
      if (rest.startsWith(f)) {
        _i += f.length;
        return _apply(f, _postfixArg());
      }
    }
    if (_eat('e')) return math.e;
    return _number();
  }

  // The argument of a function: a bracketed expression or a single
  // (possibly signed) power, e.g. sin 30, √9, ln(e^2).
  double _postfixArg() {
    if (_eat('-') || _eat('−')) return -_postfixArg();
    return _power();
  }

  double _number() {
    _skip();
    final m = RegExp(
      r'(\d+\.?\d*|\.\d+)(E[+\-−]?\d+)?',
    ).matchAsPrefix(_src, _i);
    if (m == null) throw FormatException('Unexpected "${_src[_i]}"');
    _i = m.end;
    return double.parse(m.group(0)!.replaceAll('E', 'e').replaceAll('−', '-'));
  }

  double _toRad(double x) => radians ? x : x * math.pi / 180;
  double _fromRad(double x) => radians ? x : x * 180 / math.pi;

  double _apply(String f, double x) {
    switch (f) {
      case 'sin':
        return _clean(math.sin(_toRad(x)));
      case 'cos':
        return _clean(math.cos(_toRad(x)));
      case 'tan':
        final c = _clean(math.cos(_toRad(x)));
        if (c == 0) throw ArgumentError('Maths error');
        return _clean(math.tan(_toRad(x)));
      case 'asin':
        if (x < -1 || x > 1) throw ArgumentError('Maths error');
        return _fromRad(math.asin(x));
      case 'acos':
        if (x < -1 || x > 1) throw ArgumentError('Maths error');
        return _fromRad(math.acos(x));
      case 'atan':
        return _fromRad(math.atan(x));
      case 'sinh':
        return (math.exp(x) - math.exp(-x)) / 2;
      case 'cosh':
        return (math.exp(x) + math.exp(-x)) / 2;
      case 'tanh':
        final a = math.exp(x), b = math.exp(-x);
        return (a - b) / (a + b);
      case 'sqrt':
        return _sqrt(x);
      case 'abs':
        return x.abs();
      case 'ln':
        if (x <= 0) throw ArgumentError('Maths error');
        return math.log(x);
      case 'log':
        if (x <= 0) throw ArgumentError('Maths error');
        return math.log(x) / math.ln10;
    }
    throw FormatException('Unknown function $f');
  }

  // Exact zeros for sin 180, cos 90 and friends.
  static double _clean(double v) => v.abs() < 1e-12 ? 0 : v;

  static double _sqrt(double x) {
    if (x < 0) throw ArgumentError('Maths error');
    return math.sqrt(x);
  }

  static double _factorial(double x) {
    if (x < 0 || x != x.roundToDouble() || x > 170) {
      throw ArgumentError('Maths error');
    }
    var r = 1.0;
    for (var k = 2; k <= x; k++) {
      r *= k;
    }
    return r;
  }
}
