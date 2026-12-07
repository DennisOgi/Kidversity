import 'package:flutter/material.dart';

import '../data/options.dart';
import '../theme.dart';
import 'math_text.dart';

/// One multiple-choice option: a lettered circle and the option text.
/// Used in practice lessons and in teacher-set tasks.
class ChoiceTile extends StatelessWidget {
  final Choice choice;
  final bool selected;
  final VoidCallback? onTap;
  final Color color;

  const ChoiceTile({
    super.key,
    required this.choice,
    required this.selected,
    required this.onTap,
    this.color = Ace.maths,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? color.withValues(alpha: 0.08) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? color : Ace.line,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Semantics(
            selected: selected,
            button: true,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? color : Ace.paper,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      choice.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : Ace.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: MathText(
                      choice.text,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
