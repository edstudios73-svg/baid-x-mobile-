import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/baid_ui.dart';
import '../account/presentation/account_sheets.dart';
import '../tabs/data/tabs_data.dart' show conversationsProvider;

/// Report and block (website js/features.js: member-more, report-member, block-member, blocked-list).
/// Both stores require these for apps where members chat and publish profiles. The database
/// (`supabase/phase31_report_block.sql` on the website repo) files reports for Mission Control and
/// stops messages both ways once either person blocks the other.

/// The ids of people the signed-in member blocked, so Discover and Chats can hide them.
final blockedIdsProvider = FutureProvider<Set<String>>((ref) async {
  final user = ref.watch(authStateProvider).asData?.value;
  final client = SupabaseConfig.client;
  if (user == null || client == null) return <String>{};
  return {for (final b in await _myBlocks()) '${b['id']}'};
});

Future<List<Map<String, dynamic>>> _myBlocks() async {
  final client = SupabaseConfig.client;
  if (client == null) return const [];
  final r = await client.rpc('my_blocks');
  return [
    for (final b in (r is List ? r : const []))
      if (b is Map) Map<String, dynamic>.from(b),
  ];
}

/// The database explains what it refused (staff can't be blocked, too many reports) in plain words.
String _safetyError(Object e) =>
    e is PostgrestException && e.code == 'P0001' ? e.message : friendlyError(e);

const reportCategories = <(String, String)>[
  ('scam', 'Scam or asking for money outside BAID X'),
  ('harassment', 'Harassment or threats'),
  ('fake_profile', 'Fake profile or pretending to be someone'),
  ('inappropriate', 'Offensive photos or words'),
  ('spam', 'Spam'),
  ('other', 'Something else'),
];

/// Report and Block, side by side, under a member's Message button.
class SafetyButtons extends StatelessWidget {
  const SafetyButtons({required this.userId, required this.name, super.key});
  final String userId;
  final String name;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: PillButton(
          label: 'Report',
          light: false,
          height: 40,
          onPressed: () =>
              openReportMember(context, userId: userId, name: name),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: PillButton(
          label: 'Block',
          light: false,
          height: 40,
          onPressed: () => openBlockMember(context, userId: userId, name: name),
        ),
      ),
    ],
  );
}

/// The chat header's More menu.
void openMemberMore(
  BuildContext context, {
  required String userId,
  required String name,
}) => showGlassSheet(
  context,
  title: name.isEmpty ? 'Member' : name,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SheetRow(
        title: 'Report',
        text: 'Tell BAID X about a scam, harassment or a fake profile.',
        onTap: () {
          Navigator.of(context).pop();
          openReportMember(context, userId: userId, name: name);
        },
      ),
      const SizedBox(height: 8),
      _SheetRow(
        title: 'Block',
        text: "They can't message you and you won't see them.",
        onTap: () {
          Navigator.of(context).pop();
          openBlockMember(context, userId: userId, name: name);
        },
      ),
    ],
  ),
);

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.title,
    required this.text,
    required this.onTap,
    this.trailing,
  });
  final String title;
  final String text;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Glass(
    padding: EdgeInsets.zero,
    radius: 18,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  );
}

void openReportMember(
  BuildContext context, {
  required String userId,
  required String name,
}) => showGlassSheet(
  context,
  title: 'Report ${name.isEmpty ? 'member' : name}',
  child: _ReportForm(userId: userId),
);

class _ReportForm extends ConsumerStatefulWidget {
  const _ReportForm({required this.userId});
  final String userId;
  @override
  ConsumerState<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<_ReportForm> {
  final _notes = TextEditingController();
  String _cat = 'scam';
  bool _block = true, _busy = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final client = SupabaseConfig.client;
    if (_busy || client == null) return;
    setState(() => _busy = true);
    try {
      await client.rpc(
        'report_member',
        params: {
          'p_target': widget.userId,
          'p_category': _cat,
          'p_notes': _notes.text.trim(),
          'p_message': null,
        },
      );
      if (_block) {
        await client.rpc('block_user', params: {'p_user': widget.userId});
      }
      ref.invalidate(blockedIdsProvider);
      ref.invalidate(conversationsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(
        context,
        _block
            ? 'Report sent and person blocked. Thank you.'
            : 'Report sent. Thank you.',
      );
      return;
    } catch (e) {
      if (mounted) toast(context, _safetyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<String>(
        initialValue: _cat,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'What happened?'),
        items: [
          for (final (v, l) in reportCategories)
            DropdownMenuItem(
              value: v,
              child: Text(l, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => _cat = v ?? 'other'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _notes,
        maxLines: 3,
        maxLength: 1000,
        decoration: const InputDecoration(
          labelText: 'Details (optional)',
          hintText: 'What they said or did. BAID X keeps this private.',
        ),
      ),
      CheckboxListTile(
        value: _block,
        onChanged: (v) => setState(() => _block = v ?? false),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text(
          'Also block this person',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      const SizedBox(height: 8),
      PillButton(
        label: 'Send report',
        loading: _busy,
        onPressed: _busy ? null : _send,
      ),
      const SizedBox(height: 10),
      Text(
        'BAID X reviews every report within 24 hours. In danger? Call 112.',
        style: TextStyle(fontSize: 12, color: AppColors.muted),
      ),
    ],
  );
}

void openBlockMember(
  BuildContext context, {
  required String userId,
  required String name,
  VoidCallback? onBlocked,
}) => showGlassSheet(
  context,
  title: 'Block ${name.isEmpty ? 'member' : name}?',
  child: _BlockConfirm(userId: userId, onBlocked: onBlocked),
);

class _BlockConfirm extends ConsumerStatefulWidget {
  const _BlockConfirm({required this.userId, this.onBlocked});
  final String userId;
  final VoidCallback? onBlocked;
  @override
  ConsumerState<_BlockConfirm> createState() => _BlockConfirmState();
}

class _BlockConfirmState extends ConsumerState<_BlockConfirm> {
  bool _busy = false;

  Future<void> _block() async {
    final client = SupabaseConfig.client;
    if (_busy || client == null) return;
    setState(() => _busy = true);
    try {
      await client.rpc('block_user', params: {'p_user': widget.userId});
      ref.invalidate(blockedIdsProvider);
      ref.invalidate(conversationsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(context, "Blocked. They can't message you.");
      widget.onBlocked?.call();
      return;
    } catch (e) {
      if (mounted) toast(context, _safetyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        "They won't be able to message you, and you won't see them in Discover or your chats. They aren't told. You can unblock them in Profile → Blocked people.",
        style: TextStyle(fontSize: 14, height: 1.4),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 48,
        child: OutlinedButton(
          onPressed: _busy ? null : _block,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.red,
            backgroundColor: AppColors.red.withValues(alpha: 0.14),
            side: BorderSide(color: AppColors.red.withValues(alpha: 0.45)),
            shape: const StadiumBorder(),
          ),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  'Block',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
        ),
      ),
    ],
  );
}

void openBlockedPeople(BuildContext context) => showGlassSheet(
  context,
  title: 'Blocked people',
  child: const _BlockedList(),
);

class _BlockedList extends ConsumerStatefulWidget {
  const _BlockedList();
  @override
  ConsumerState<_BlockedList> createState() => _BlockedListState();
}

class _BlockedListState extends ConsumerState<_BlockedList> {
  late Future<List<Map<String, dynamic>>> _list = _myBlocks();

  Future<void> _unblock(String id) async {
    final client = SupabaseConfig.client;
    if (client == null) return;
    try {
      await client.rpc('unblock_user', params: {'p_user': id});
      ref.invalidate(blockedIdsProvider);
      ref.invalidate(conversationsProvider);
      if (!mounted) return;
      toast(context, 'Unblocked');
      setState(() => _list = _myBlocks());
    } catch (e) {
      if (mounted) toast(context, _safetyError(e));
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _list,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            );
          }
          if (snap.hasError) {
            return Text(
              "Couldn't load your blocked list. Try again.",
              style: TextStyle(color: AppColors.muted),
            );
          }
          final l = snap.data ?? const [];
          if (l.isEmpty) {
            return Text(
              "You haven't blocked anyone.",
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final b in l) ...[
                _SheetRow(
                  title: '${b['name'] ?? 'Member'}',
                  text: 'Blocked ${_date(b['at'])}',
                  onTap: null,
                  trailing: PillButton(
                    label: 'Unblock',
                    light: false,
                    expand: false,
                    height: 34,
                    onPressed: () => _unblock('${b['id']}'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      );

  static String _date(Object? v) {
    final d = DateTime.tryParse('$v')?.toLocal();
    return d == null ? '' : '${d.day}/${d.month}/${d.year}';
  }
}
