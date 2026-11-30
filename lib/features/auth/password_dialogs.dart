// Passwords without email.
//
// Kidversity has no email provider, so there are no reset emails. Instead:
//   * school admins, teachers and platform admins set a temporary password
//     for the people they look after (showResetPassword);
//   * anyone signed in can change their own password (showChangePassword);
//   * the sign-in page explains who to ask (showForgotPasswordHelp).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/supabase_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/error_boundary.dart';

/// Asks to confirm, sets a temporary password for [userId], and shows it once.
Future<void> showResetPassword(
  BuildContext context, {
  required String userId,
  required String name,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Reset $name\'s password?'),
      content: const SizedBox(
        width: 420,
        child: Text(
          'Kidversity makes a temporary password for you to give them in person. '
          'Their old password stops working and they are signed out on every device.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Reset password'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final result = await SupabaseService.instance.resetUserPassword(userId);
  if (!context.mounted) return;
  if (result.isFailure) {
    context.showErrorSnackbar(result.error!);
    return;
  }
  final r = result.data!;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text('New password for ${r.name}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      r.password,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy password',
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r.password));
                      ScaffoldMessenger.of(c).showSnackBar(
                        const SnackBar(content: Text('Password copied')),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              [
                if (r.email != null)
                  'They sign in with ${r.email} and this password.',
                'Then they choose their own under the account menu → Change password.',
                'This is the only time it is shown.',
              ].join(' '),
              style: const TextStyle(color: AppColors.inkSoft, height: 1.45),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

/// Lets the signed-in person choose a new password.
Future<void> showChangePassword(BuildContext context) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (_) => const _ChangePasswordDialog(),
  );
  if (changed == true && context.mounted) {
    context.showSuccessSnackbar('Password changed.');
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final p = _password.text;
    if (p.length < 8) {
      setState(() => _error = 'Use at least 8 characters.');
      return;
    }
    if (p != _confirm.text) {
      setState(() => _error = 'The two passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await SupabaseService.instance.changePassword(p);
    if (!mounted) return;
    if (result.isFailure) {
      setState(() {
        _busy = false;
        _error = result.error;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final toggle = IconButton(
      tooltip: _hidden ? 'Show password' : 'Hide password',
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: () => setState(() => _hidden = !_hidden),
    );
    return AlertDialog(
      title: const Text('Change password'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _password,
              obscureText: _hidden,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'New password',
                suffixIcon: toggle,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: _hidden,
              decoration: const InputDecoration(labelText: 'Type it again'),
              onSubmitted: (_) => _save(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Change password'),
        ),
      ],
    );
  }
}

/// Explains who can reset a forgotten password.
Future<void> showForgotPasswordHelp(BuildContext context) => showDialog<void>(
  context: context,
  builder: (c) => AlertDialog(
    title: const Text('Forgot your password?'),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HelpLine(
            icon: Icons.backpack_rounded,
            who: 'Students',
            what:
                'Ask your teacher or your school\'s Kidversity admin. They can give you a new password straight away.',
          ),
          _HelpLine(
            icon: Icons.co_present_rounded,
            who: 'Teachers',
            what: 'Ask your school\'s Kidversity admin.',
          ),
          _HelpLine(
            icon: Icons.family_restroom_rounded,
            who: 'Parents and school admins',
            what:
                'Contact the Kidversity team, who can set a new password for you.',
          ),
          SizedBox(height: 4),
          Text(
            'You will get a temporary password. After signing in, choose your own under the account menu → Change password.',
            style: TextStyle(color: AppColors.inkSoft, height: 1.45),
          ),
        ],
      ),
    ),
    actions: [
      FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
    ],
  ),
);

class _HelpLine extends StatelessWidget {
  final IconData icon;
  final String who;
  final String what;

  const _HelpLine({required this.icon, required this.who, required this.what});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$who. ',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: what),
              ],
            ),
            style: const TextStyle(height: 1.45, color: AppColors.ink),
          ),
        ),
      ],
    ),
  );
}
