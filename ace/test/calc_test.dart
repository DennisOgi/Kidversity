import 'dart:math' as math;

import 'package:ace_app/data/calc.dart';
import 'package:flutter_test/flutter_test.dart';

double ev(String s, {bool radians = false, double ans = 0}) =>
    Calc.evaluate(s, radians: radians, ans: ans);

void main() {
  group('arithmetic', () {
    test('precedence and brackets', () {
      expect(ev('2+3×4'), 14);
      expect(ev('(2+3)*4'), 20);
      expect(ev('10÷4'), 2.5);
      expect(ev('10 - 2 - 3'), 5);
      expect(ev('2^3^2'), 512);
      expect(ev('-2^2'), -4);
      expect(ev('2^-1'), 0.5);
      expect(ev('−3+5'), 2);
    });

    test('implicit multiplication', () {
      expect(ev('2π'), closeTo(2 * math.pi, 1e-12));
      expect(ev('3(4+1)'), 15);
      expect(ev('(1+1)(2+2)'), 8);
      expect(ev('2sin(30)'), closeTo(1, 1e-12));
    });

    test('postfix, constants and E notation', () {
      expect(ev('5!'), 120);
      expect(ev('50%'), 0.5);
      expect(ev('e'), closeTo(math.e, 1e-12));
      expect(ev('6.02E23'), 6.02e23);
      expect(ev('1.6E-19×2'), closeTo(3.2e-19, 1e-30));
      expect(ev('Ans×2', ans: 21), 42);
      expect(ev('.5+.25'), 0.75);
    });

    test('a missing closing bracket at the end is forgiven', () {
      expect(ev('sin(30'), closeTo(0.5, 1e-12));
      expect(ev('2*(3+(1'), 8);
    });
  });

  group('functions', () {
    test('trigonometry in degrees and radians', () {
      expect(ev('sin(30)'), closeTo(0.5, 1e-12));
      expect(ev('cos(90)'), 0);
      expect(ev('sin 180'), 0);
      expect(ev('asin(1)'), closeTo(90, 1e-9));
      expect(ev('sin(π/2)', radians: true), closeTo(1, 1e-12));
      expect(ev('atan(1)', radians: true), closeTo(math.pi / 4, 1e-12));
    });

    test('logs and roots', () {
      expect(ev('ln(e^2)'), closeTo(2, 1e-12));
      expect(ev('log(1000)'), closeTo(3, 1e-12));
      expect(ev('√9+sqrt(16)'), 7);
      expect(ev('abs(-4.5)'), 4.5);
    });
  });

  group('errors', () {
    test('unreadable input', () {
      expect(() => ev(''), throwsFormatException);
      expect(() => ev('2+'), throwsFormatException);
      expect(() => ev('2)'), throwsFormatException);
      expect(() => ev('foo'), throwsFormatException);
    });

    test('maths errors', () {
      expect(() => ev('1/0'), throwsArgumentError);
      expect(() => ev('√(-1)'), throwsArgumentError);
      expect(() => ev('ln(0)'), throwsArgumentError);
      expect(() => ev('tan(90)'), throwsArgumentError);
      expect(() => ev('asin(2)'), throwsArgumentError);
      expect(() => ev('2.5!'), throwsArgumentError);
    });
  });

  test('format', () {
    expect(Calc.format(14), '14');
    expect(Calc.format(0.1 + 0.2), '0.3');
    expect(Calc.format(1 / 3), '0.3333333333');
    expect(Calc.format(6.02e23), '6.02E23');
    expect(Calc.format(-1.6e-19), '-1.6E-19');
    expect(Calc.format(123456.789), '123456.789');
    expect(Calc.format(-0.0), '0');
  });
}
