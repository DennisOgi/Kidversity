import 'package:ace_app/data/options.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('plainMath turns maths into plain text', () {
    expect(
      plainMath(r'Given $f(x)=6x-3$, find $f^{-1}(x)$ and $f^{-1}(6)$.'),
      'Given f(x)=6x-3, find f^-1(x) and f^-1(6).',
    );
    expect(plainMath(r'$\frac{dy}{dx} = 3x^2$'), '(dy)/(dx) = 3x^2');
    expect(plainMath(r'$(25 \pm 1)\,\text{mm}$'), '(25 ± 1) mm');
    expect(plainMath('No maths here.'), 'No maths here.');
  });
}
