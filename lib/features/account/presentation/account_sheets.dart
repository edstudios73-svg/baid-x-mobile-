import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, UserAttributes;

import '../../../core/config/supabase_config.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/baid_ui.dart';
import '../../account_type/domain/account_type.dart';
import '../data/account_actions.dart';

/// Bottom sheets behind the website's account rows (js/features.js FX):
/// add email, change phone and change password.

Future<void> showGlassSheet(BuildContext context, {required String title, required Widget child}) {
  return showModalBottomSheet<void>(
    context: context,
    // above the tab bar: the shell's own navigator sits under it
    useRootNavigator: true,
    isScrollControlled: true,
    // the glass panel below draws its own handle and edge; the theme's would double them
    showDragHandle: false,
    elevation: 0,
    shape: const RoundedRectangleBorder(),
    backgroundColor: Colors.transparent,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0E0E0E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Color(0x1FFFFFFF))),
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -.3)),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

String friendlyError(Object e) => switch (e) {
      AppException(:final message) => message,
      AuthException(:final message) => message,
      // database and network errors get the same plain wording as the rest of the app
      _ => ErrorHandler.toAppException(e).message,
    };

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

/// The "current email / waiting for confirmation" line (`emailStatus`).
class EmailStatus extends StatelessWidget {
  const EmailStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final (cur, pending) = SupabaseConfig.client != null ? AccountActions().emailState() : ('', '');
    final rows = <Widget>[
      if (cur.isNotEmpty) _line('Current email', cur, ok: true),
      if (pending.isNotEmpty) _line('Waiting for confirmation', pending),
      if (cur.isEmpty && pending.isEmpty) _line('No email yet', 'You sign in with your phone number.'),
    ];
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows));
  }

  Widget _line(String k, String v, {bool ok = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: TextStyle(fontSize: 11.5, color: AppColors.muted, letterSpacing: .3)),
            Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ])),
          if (ok) const Pill('Confirmed', tone: PillTone.ok),
        ]),
      );
}

/// Email field + "Send confirmation link"; used by the sheet and the Email step.
class AddEmailForm extends StatefulWidget {
  const AddEmailForm({this.onSent, this.type, super.key});
  final VoidCallback? onSent;
  final AccountType? type; // when known, the email is also saved on the profile

  @override
  State<AddEmailForm> createState() => _AddEmailFormState();
}

class _AddEmailFormState extends State<AddEmailForm> {
  final _c = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AccountActions().addEmail(_c.text, type: widget.type);
      if (!mounted) return;
      toast(context, 'Check your inbox and open the link to confirm.');
      widget.onSent?.call();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(controller: _c, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Email address', hintText: 'you@example.com', helperText: 'We send a link to confirm it.')),
      const SizedBox(height: 16),
      PillButton(label: 'Send confirmation link', loading: _busy, onPressed: _busy ? null : _send),
    ]);
  }
}

void openAddEmail(BuildContext context, {AccountType? type}) => showGlassSheet(context, title: 'Email', child: Builder(builder: (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const EmailStatus(), AddEmailForm(type: type, onSent: () => Navigator.of(c).pop())])));

void openChangePhone(BuildContext context) => showGlassSheet(context, title: 'Change phone', child: const _ChangePhone());

class _ChangePhone extends StatefulWidget {
  const _ChangePhone();
  @override
  State<_ChangePhone> createState() => _ChangePhoneState();
}

class _ChangePhoneState extends State<_ChangePhone> {
  final _c = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final phone = _c.text.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\+?\d{9,15}$').hasMatch(phone)) return toast(context, 'Enter the number with its country code.');
    setState(() => _busy = true);
    try {
      await SupabaseConfig.client!.auth.updateUser(UserAttributes(phone: phone));
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(context, 'We texted you a code.');
    } catch (_) {
      // same wording as the website: Supabase phone change needs its own SMS hook
      if (mounted) toast(context, "Phone changes need SMS, which isn't switched on yet.");
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: _c, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'New mobile number', hintText: '+233201234567', helperText: 'Include the country code. We text a code to confirm.')),
        const SizedBox(height: 16),
        PillButton(label: 'Send code', loading: _busy, onPressed: _busy ? null : _send),
      ]);
}

void openDeleteAccount(BuildContext context) => showGlassSheet(context, title: 'Delete account', child: const _DeleteAccount());

class _DeleteAccount extends ConsumerStatefulWidget {
  const _DeleteAccount();
  @override
  ConsumerState<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends ConsumerState<_DeleteAccount> {
  final _pw = TextEditingController(), _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _pw.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy) return;
    if (_confirm.text.trim().toUpperCase() != 'DELETE') return toast(context, 'Type DELETE to confirm.');
    setState(() => _busy = true);
    try {
      final router = GoRouter.of(context);
      final messenger = ScaffoldMessenger.maybeOf(context);
      await ref.read(authRepositoryProvider).deleteAccount(password: _pw.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      router.go(AppRoutes.discover);
      messenger?.showSnackBar(const SnackBar(content: Text('Your account has been deleted.')));
      return;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text("This permanently deletes your account: your profile, photos, documents, chats, job posts and projects you own. It can't be undone.", style: TextStyle(fontSize: 14.5, height: 1.4)),
        const SizedBox(height: 8),
        Text('Withdraw any money in your wallet and finish open orders or held payments first. Payment records are kept, as the law requires.', style: TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.muted)),
        const SizedBox(height: 14),
        TextField(controller: _pw, obscureText: true, autofillHints: const [AutofillHints.password], textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'Your password', helperText: 'Leave empty if you never set a password.')),
        const SizedBox(height: 12),
        TextField(key: const Key('deleteConfirm'), controller: _confirm, autocorrect: false, textCapitalization: TextCapitalization.characters, textInputAction: TextInputAction.done, onSubmitted: (_) => _delete(), decoration: const InputDecoration(labelText: 'Type DELETE to confirm', hintText: 'DELETE')),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: _busy ? null : _delete,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, backgroundColor: AppColors.red.withValues(alpha: 0.14), side: BorderSide(color: AppColors.red.withValues(alpha: 0.45)), shape: const StadiumBorder()),
            child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Delete my account', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      ]);
}

void openChangePassword(BuildContext context) => showGlassSheet(context, title: 'Change password', child: const _ChangePassword());

class _ChangePassword extends ConsumerStatefulWidget {
  const _ChangePassword();
  @override
  ConsumerState<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<_ChangePassword> {
  final _cur = TextEditingController(), _a = TextEditingController(), _b = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _cur.dispose();
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_cur.text.isEmpty) return toast(context, 'Enter your current password.');
    final weak = Validators.strongPassword(_a.text);
    if (weak != null) return toast(context, weak);
    if (_a.text != _b.text) return toast(context, "The two passwords don't match.");
    if (_a.text == _cur.text) return toast(context, 'Choose a password different from your current one.');
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(current: _cur.text, next: _a.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(context, 'Password updated');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: _cur, obscureText: true, autofillHints: const [AutofillHints.password], textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'Current password')),
        const SizedBox(height: 12),
        TextField(controller: _a, obscureText: true, autofillHints: const [AutofillHints.newPassword], textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'New password', helperText: '8+ characters with a small letter, a capital letter, a number and a symbol.', helperMaxLines: 2)),
        const SizedBox(height: 12),
        TextField(controller: _b, obscureText: true, autofillHints: const [AutofillHints.newPassword], textInputAction: TextInputAction.done, onSubmitted: (_) => _save(), decoration: const InputDecoration(labelText: 'Confirm new password')),
        const SizedBox(height: 16),
        PillButton(label: 'Update password', loading: _busy, onPressed: _busy ? null : _save),
        TextButton(
          onPressed: _busy
              ? null
              : () async {
                  // a forgotten password is reset with an SMS code from the signed-out screen
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  await ref.read(authRepositoryProvider).signOut();
                  router.go(AppRoutes.forgotPassword);
                },
          child: const Text('Forgot your current password?'),
        ),
      ]);
}
