import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/baid_ui.dart';
import '../../../shared/widgets/member_ui.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../account_type/domain/account_type.dart';
import '../../auth/domain/auth_repository.dart';
import '../data/profile_data.dart' show myPlanProvider;
import '../domain/account_setup.dart';
import '../../safety/member_safety.dart' show openBlockedPeople;
import 'account_sheets.dart';

/// The member account screen from the website (`#profileMember`, `.acc2`):
/// cover and avatar, name with seal, the verified card or the checklist card,
/// the role menu, account rows, info rows and sign out.
class MemberProfileView extends ConsumerWidget {
  const MemberProfileView({required this.me, super.key});
  final AccountProfile me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = me.type!;
    final p = me.row;
    final cl = checklistState(type, p);
    final (photoCol, _, _) = photoOf(type);
    final photo = p[photoCol] as String?;
    final cover = p['cover_url'] as String?;
    final verified = me.isVerified;
    final tier = verified ? (me.badgeTier ?? 'verified') : null;
    final phone = me.phone;
    final shownPhone = phone.isEmpty ? '' : (RegExp(r'^\d').hasMatch(phone) ? '+$phone' : phone);

    void step(String title) {
      final i = checklists[type]!.indexWhere((c) => c.title == title);
      context.push(i < 0 ? AppRoutes.checklist : '${AppRoutes.checklist}/step/$i');
    }

    // The menu comes in short groups so each account type finds things quickly (same groups as the website).
    void go(String r) => context.push(r);
    final edit = ('Edit profile', 'Your name, photo and details.', () => go(AppRoutes.checklist));
    final portfolio = ('Portfolio', 'Photos of work you have finished.', () => go(AppRoutes.portfolio));
    final certs = ('Certifications', 'Trade certificates and licences.', () => go(AppRoutes.certs));
    final idVerify = ('Verification documents', 'Verify your identity.', () => step('Ghana Card'));
    final wallet = ('Wallet', 'Balance, earnings and withdrawals.', () => go(AppRoutes.wallet));
    final billing = ('Plans & billing', 'Your plan, payments and receipts.', () => go(AppRoutes.billing));
    final orgs = ('Organizations', 'Teams, people, roles and access.', () => go(AppRoutes.orgs));
    final materials = ('Materials', 'Building materials from suppliers.', () => go(AppRoutes.materials));
    final equipment = ('Equipment', 'Rent or buy machines and tools.', () => go(AppRoutes.equipment));
    final orders = ('My orders', 'Track what you have ordered.', () => go(AppRoutes.orders));
    final groups = <(String, List<(String, String, VoidCallback)>)>[
      ...switch (type) {
        AccountType.worker => [
            ('Your profile', [edit, portfolio, certs, ('Career growth', 'Experience, level and certifications.', () => go(AppRoutes.growth)), idVerify]),
            ('Money', [wallet, billing]),
            ('Marketplace', [materials, equipment]),
            ('Teams', [orgs]),
          ],
        AccountType.company => [
            ('Your profile', [('Edit company profile', 'Company name, logo and details.', () => go(AppRoutes.checklist)), ('Verification documents', 'Verify your company.', () => step('Registration documents'))]),
            ('Work', [('Job posts', 'Post jobs and manage applicants.', () => context.go(AppRoutes.myJobs)), ('Team & join code', 'Link a project manager to your company.', () => go(AppRoutes.teamLink)), orgs]),
            ('Money', [('Wallet', 'Add money, earnings and withdrawals.', () => go(AppRoutes.wallet)), ('Payments', 'Worker payments and records.', () => go(AppRoutes.payments)), billing]),
            ('Marketplace', [materials, equipment, orders]),
          ],
        AccountType.projectManager => [
            ('Your profile', [edit, ('Past projects', 'Projects you have delivered.', () => go(AppRoutes.portfolio)), ('Certifications', 'Project management certificates.', () => go(AppRoutes.certs)), idVerify]),
            ('Work', [('Link a company', 'Join a company with its code.', () => go(AppRoutes.teamLink)), orgs]),
            ('Money', [wallet, billing]),
            ('Marketplace', [materials, equipment]),
          ],
        AccountType.business => [
            ('Your profile', [('Edit business profile', 'Business name, logo and details.', () => go(AppRoutes.checklist)), ('Portfolio', 'Your products and past supply.', () => go(AppRoutes.portfolio)), ('Verification documents', 'Verify your business.', () => step('Registration documents'))]),
            ('Sales', [('Catalog', 'Your products and equipment for sale or rent.', () => context.go(AppRoutes.listings)), ('Orders', 'Orders from buyers, paid through escrow.', () => go(AppRoutes.orders))]),
            ('Money', [wallet, billing]),
            ('Teams', [orgs]),
          ],
        AccountType.employer => [
            ('Your profile', [edit, ('Verification documents', 'Verify your identity.', () => go(AppRoutes.checklist))]),
            ('Hiring', [('Post a job', 'Hire a professional for your home.', () => go(AppRoutes.postJob)), ('Job posts', 'Your jobs and who applied.', () => context.go(AppRoutes.myJobs))]),
            ('Money', [('Wallet', 'Add money and pay for work.', () => go(AppRoutes.wallet)), billing]),
            ('Marketplace', [materials, equipment, orders]),
            ('Teams', [orgs]),
          ],
      },
    ];

    Future<void> web(String page) => launchUrl(Uri.parse('${AppConfig.webBase}/$page'), mode: LaunchMode.externalApplication);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: Colors.black,
          backgroundColor: Colors.white,
          onRefresh: () async => ref.invalidate(accountProfileProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            children: [
              MemberAppBar(name: me.displayName, photo: photo),
              const SizedBox(height: 12),
              _Header(name: me.displayName.isEmpty ? 'Your account' : me.displayName, photo: photo, cover: cover, phone: shownPhone, tier: tier, role: '${type.label} account', status: verified ? (VerifiedBadge.labels[tier] ?? 'Verified') : statusLabel(p['verification_status']), statusColor: verified ? VerifiedBadge.colorOf(tier) : null),
              const SizedBox(height: 10),
              if (verified) _VerifiedCard(tier: tier!, role: type.label) else _ChecklistCard(done: cl.done, total: cl.total),
              const SizedBox(height: 10),
              for (final g in groups) ...[_Label(g.$1), _Rows(g.$2)],
              const _Label('Sign-in and security'),
              _Rows([
                ('Add email', 'Add your own email address. None is set for you.', () => openAddEmail(context, type: type)),
                ('Change phone', 'Update the mobile number linked to this account.', () => openChangePhone(context)),
                ('Switch account', 'Use another account on this device.', () async {
                  await ref.read(authRepositoryProvider).signOut();
                  if (context.mounted) context.go(AppRoutes.signIn);
                }),
                ('Change password', 'Set a new password for sign-in.', () => openChangePassword(context)),
                ('Blocked people', "People you blocked can't message you.", () => openBlockedPeople(context)),
                ('Delete account', 'Permanently remove your account and everything in it.', () => openDeleteAccount(context)),
              ]),
              const _Label('Help and information'),
              _Rows([
                ('User guide', 'How to use BAID X, step by step, for every role.', () => web('docs.html')),
                ('Terms of service', 'Read our service terms.', () => web('terms.html')),
                ('Privacy policy', 'Read how we handle your information.', () => web('privacy.html')),
                ('Contact us', 'info@baidencreatives.org · +233 20 607 1106', () => web('contact.html')),
                ('About BAID X', 'An organization under Baiden Creatives.', () => web('about.html')),
              ]),
              const SizedBox(height: 10),
              _LogOut(onTap: () async {
                await ref.read(authRepositoryProvider).signOut();
                if (context.mounted) context.go(AppRoutes.discover);
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.photo, required this.cover, required this.phone, required this.tier, required this.role, required this.status, this.statusColor});
  final String name, phone, role, status;
  final String? photo, cover, tier;
  final Color? statusColor;

  @override
  Widget build(BuildContext context) {
    return Glass(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // cover with the avatar overlapping its bottom edge
          SizedBox(
            height: 150,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                bottom: 40,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  child: cover != null && cover!.isNotEmpty
                      ? Image.network(cover!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const _CoverArt())
                      : const _CoverArt(),
                ),
              ),
              Positioned(
                left: 18,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(24)),
                  child: InitialsAvatar(name: name, photoUrl: photo, size: 78, radius: 21),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.4))),
                if (tier != null) ...[const SizedBox(width: 6), VerifiedBadge(tier, size: 19)],
                // your paid plan's mark, as others see it on your card
                Consumer(builder: (_, ref, _) {
                  final plan = ref.watch(myPlanProvider).asData?.value;
                  return plan == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(left: 6), child: PlanMark('${plan[0].toUpperCase()}${plan.substring(1)}'));
                }),
              ]),
              if (phone.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(phone, style: TextStyle(fontSize: 13, color: AppColors.muted))),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                Pill(role),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: (statusColor ?? Colors.white).withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: (statusColor ?? Colors.white).withValues(alpha: statusColor == null ? .14 : .4)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (statusColor != null) ...[Icon(Icons.verified, size: 13, color: statusColor), const SizedBox(width: 4)],
                    Text(status, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: statusColor ?? AppColors.textLight)),
                  ]),
                ),
              ]),
            ]),
          ),
        ],
      ),
    );
  }
}

class _CoverArt extends StatelessWidget {
  const _CoverArt();
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C1C1C), Color(0xFF0A0A0A)]),
        ),
        child: const SizedBox.expand(),
      );
}

class _VerifiedCard extends StatelessWidget {
  const _VerifiedCard({required this.tier, required this.role});
  final String tier, role;

  static const _subs = {
    'verified': 'Reviewed by the BAID X team',
    'identity': 'Ghana Card checked against the owner',
    'professional': 'Trade skills and work history checked',
    'advanced': 'Identity, skills and references checked',
  };

  @override
  Widget build(BuildContext context) {
    final c = VerifiedBadge.colorOf(tier);
    return SurfaceCard(
      borderColor: c.withValues(alpha: .35),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
          child: Icon(Icons.verified, color: c, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${VerifiedBadge.labels[tier] ?? 'Verified'} ${role.toLowerCase()}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text('${_subs[tier] ?? _subs['verified']}. The badge shows on your profile and cards.', style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.35)),
          ]),
        ),
      ]),
    );
  }
}

class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard({required this.done, required this.total});
  final int done, total;

  @override
  Widget build(BuildContext context) {
    return DashedCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
      onTap: () => context.push(AppRoutes.checklist),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2A2A2A)),
          child: const Icon(Icons.check_circle_outline_rounded, size: 20, color: Color(0xFFD6D6D6)),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Verification checklist', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
            SizedBox(height: 2),
            Text('Complete required checks before your profile can be approved.', style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.35)),
          ]),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(99)),
          child: Text('$done/$total', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFFFFFFF), fontFeatures: [FontFeature.tabularFigures()])),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
      ]),
    );
  }
}

class _LogOut extends StatelessWidget {
  const _LogOut({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: onTap,
      child: const Row(children: [
        Icon(Icons.logout_rounded, size: 20, color: AppColors.red),
        SizedBox(width: 12),
        Text('Log out', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: AppColors.red)),
      ]),
    );
  }
}

/// A small heading above a menu group (`.acc-label`).
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(text.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: AppColors.muted)),
      );
}

/// A grouped list of `.acc-row` buttons.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<(String, String, VoidCallback)> rows;

  @override
  Widget build(BuildContext context) {
    return Glass(
      padding: EdgeInsets.zero,
      radius: 20,
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.lineGlass, indent: 16, endIndent: 16),
          InkWell(
            onTap: rows[i].$3,
            borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 20 : 0), bottom: Radius.circular(i == rows.length - 1 ? 20 : 0)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(rows[i].$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(rows[i].$2, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}
