import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/components/compact_components.dart';
import '../../core/design_system/theme/smart_money_theme.dart';
import '../../core/finance/welcome_messages.dart';
import '../providers.dart';

/// Fixed application chrome shared by all primary tabs.
/// Enforces exact 7-position bottom navigation:
///   1. Home | 2. Transactions | 3. Accounts | 4. Central FAB | 5. Wealth | 6. Analysis | 7. Settings
class SmartMoneyShell extends ConsumerWidget {
  const SmartMoneyShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _titles = [
    'Smart Money',
    'Transactions',
    'Accounts',
    'Wealth',
    'Analysis',
    'Settings',
  ];

  void _onTapTab(WidgetRef ref, int branchIndex) {
    if (branchIndex == 0 && navigationShell.currentIndex != 0) {
      ref.read(homeWelcomeIndexProvider.notifier).rotate();
    }
    navigationShell.goBranch(
      branchIndex,
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
  }

  void _showFabMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _GlobalAddSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = SmartMoneyTokens.of(context);
    final idx = navigationShell.currentIndex;
    final notifications = ref.watch(derivedNotificationsProvider);
    final scope = ref.watch(appScopeProvider);
    final snap = ref.watch(financialSnapshotProvider).value;
    final isHome = idx == 0;
    final scrollProgress = isHome ? ref.watch(homeScrollProgressProvider) : 0.0;
    final welcomeIdx = ref.watch(homeWelcomeIndexProvider);
    final profile = ref.watch(userProfileProvider);
    final welcomeText = isHome
        ? _formatWelcome(welcomeIdx, profile.fullName)
        : null;

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _FixedGradientAppBar(
          title: _titles[idx],
          showLogo: isHome,
          centered: isHome,
          collapseProgress: scrollProgress,
          collapsedSubtitle: welcomeText,
          actions: [
            if (idx == 1 || idx == 2 || idx == 4)
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _showScopeSheet(
                  context,
                  ref,
                  snap?.people ?? const [],
                  snap?.households ?? const [],
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 0.7,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_outline,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 3),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 82),
                        child: Text(
                          scope.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => context.push('/notifications'),
              icon: Badge(
                isLabelVisible: notifications.isNotEmpty,
                label: Text(
                  '${notifications.length}',
                  style: const TextStyle(fontSize: 9),
                ),
                backgroundColor: tokens.warning,
                textColor: Colors.black,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  size: 21,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: navigationShell,
        bottomNavigationBar: _FixedSevenSlotBottomBar(
          currentBranchIndex: idx,
          onSelectBranch: (b) => _onTapTab(ref, b),
          onFabPressed: () => _showFabMenu(context),
        ),
      ),
    );
  }

  static String _formatWelcome(int index, String fullName) =>
      WelcomeMessages.formatAt(index, fullName);

  void _showScopeSheet(
    BuildContext context,
    WidgetRef ref,
    List<dynamic> people,
    List<dynamic> households,
  ) {
    final current = ref.read(appScopeProvider);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Viewing Scope',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ListTile(
                dense: true,
                leading: const Icon(Icons.public, size: 20),
                title: const Text('All records'),
                trailing: current.type == ScopeType.all
                    ? const Icon(Icons.check, size: 18)
                    : null,
                onTap: () {
                  ref.read(appScopeProvider.notifier).setScope(AppScope.all);
                  Navigator.pop(ctx);
                },
              ),
              if (people.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Text(
                    'People',
                    style: Theme.of(ctx).textTheme.labelSmall,
                  ),
                ),
                for (final p in people)
                  ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 12,
                      child: Text(
                        p.initials as String,
                        style: const TextStyle(fontSize: 9),
                      ),
                    ),
                    title: Text(p.name as String),
                    trailing:
                        current.type == ScopeType.person && current.id == p.id
                        ? const Icon(Icons.check, size: 18)
                        : null,
                    onTap: () {
                      ref
                          .read(appScopeProvider.notifier)
                          .setScope(
                            AppScope(
                              type: ScopeType.person,
                              id: p.id as String,
                              label: p.name as String,
                            ),
                          );
                      Navigator.pop(ctx);
                    },
                  ),
              ],
              if (households.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Text(
                    'Households',
                    style: Theme.of(ctx).textTheme.labelSmall,
                  ),
                ),
                for (final h in households)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.home_work_outlined, size: 20),
                    title: Text(h.name as String),
                    trailing:
                        current.type == ScopeType.household &&
                            current.id == h.id
                        ? const Icon(Icons.check, size: 18)
                        : null,
                    onTap: () {
                      ref
                          .read(appScopeProvider.notifier)
                          .setScope(
                            AppScope(
                              type: ScopeType.household,
                              id: h.id as String,
                              label: h.name as String,
                            ),
                          );
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FixedGradientAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const _FixedGradientAppBar({
    required this.title,
    this.showLogo = false,
    this.centered = false,
    this.collapseProgress = 0.0,
    this.collapsedSubtitle,
    this.actions = const [],
  });

  final String title;
  final bool showLogo;
  final bool centered;
  final double collapseProgress;
  final String? collapsedSubtitle;
  final List<Widget> actions;

  @override
  Size get preferredSize => Size.fromHeight(centered ? 56 : 50);

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final t = collapseProgress.clamp(0.0, 1.0);
    return Container(
      decoration: BoxDecoration(gradient: tokens.chromeGradient),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: centered ? 56 : 50,
          child: centered
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    // Centered logo + title smoothly lifting up as user scrolls down
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 52),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.translate(
                            offset: Offset(0, -1.5 * t),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (showLogo) ...[
                                  SmartMoneyLogo(size: 28 - (4 * t)),
                                  const SizedBox(width: 7),
                                ],
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16.5 - (1.5 * t),
                                      fontWeight: FontWeight.w800,
                                      color: tokens.onChrome,
                                      letterSpacing: -0.2,
                                      height: 1.08,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (collapsedSubtitle != null)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: t,
                                child: Opacity(
                                  opacity: t,
                                  child: Transform.translate(
                                    offset: Offset(0, 6 * (1 - t)),
                                    child: Text(
                                      collapsedSubtitle!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: tokens.onChrome.withValues(
                                          alpha: 0.92,
                                        ),
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Right-aligned notification icon only
                    Positioned(
                      right: 0,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: actions,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    const SizedBox(width: 12),
                    if (showLogo) ...[
                      const SmartMoneyLogo(size: 30),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.onChrome,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Reusable gradient app bar for secondary pages with deterministic back button.
class SmartMoneySecondaryAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const SmartMoneySecondaryAppBar({
    super.key,
    required this.title,
    this.actions = const [],
  });

  final String title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(50);

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Container(
      decoration: BoxDecoration(gradient: tokens.chromeGradient),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/home');
                  }
                },
              ),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: tokens.onChrome,
                  ),
                ),
              ),
              ...actions,
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _FixedSevenSlotBottomBar extends StatelessWidget {
  const _FixedSevenSlotBottomBar({
    required this.currentBranchIndex,
    required this.onSelectBranch,
    required this.onFabPressed,
  });

  final int currentBranchIndex;
  final ValueChanged<int> onSelectBranch;
  final VoidCallback onFabPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 380;

    return Container(
      decoration: BoxDecoration(
        gradient: tokens.chromeGradient,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              // Slot 1: Home (branch 0)
              _NavSlot(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: 'Home',
                selected: currentBranchIndex == 0,
                compact: compact,
                onTap: () => onSelectBranch(0),
              ),
              // Slot 2: Transactions (branch 1)
              _NavSlot(
                icon: Icons.receipt_long_outlined,
                selectedIcon: Icons.receipt_long_rounded,
                label: compact ? 'Txns' : 'Trans.',
                tooltip: 'Transactions',
                selected: currentBranchIndex == 1,
                compact: compact,
                onTap: () => onSelectBranch(1),
              ),
              // Slot 3: Accounts (branch 2)
              _NavSlot(
                icon: Icons.account_balance_wallet_outlined,
                selectedIcon: Icons.account_balance_wallet_rounded,
                label: compact ? 'Accts' : 'Accounts',
                tooltip: 'Accounts',
                selected: currentBranchIndex == 2,
                compact: compact,
                onTap: () => onSelectBranch(2),
              ),
              // Slot 4: Central FAB (Action — NOT a route!)
              SizedBox(
                width: compact ? 52 : 58,
                child: Center(
                  child: Semantics(
                    button: true,
                    label: 'Add new record',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onFabPressed,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: tokens.fabGradient,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.7),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Slot 5: Wealth (branch 3)
              _NavSlot(
                icon: Icons.trending_up_outlined,
                selectedIcon: Icons.trending_up_rounded,
                label: 'Wealth',
                selected: currentBranchIndex == 3,
                compact: compact,
                onTap: () => onSelectBranch(3),
              ),
              // Slot 6: Analysis (branch 4)
              _NavSlot(
                icon: Icons.pie_chart_outline_rounded,
                selectedIcon: Icons.pie_chart_rounded,
                label: 'Analysis',
                selected: currentBranchIndex == 4,
                compact: compact,
                onTap: () => onSelectBranch(4),
              ),
              // Slot 7: Settings (branch 5)
              _NavSlot(
                icon: Icons.settings_outlined,
                selectedIcon: Icons.settings_rounded,
                label: 'Settings',
                selected: currentBranchIndex == 5,
                compact: compact,
                onTap: () => onSelectBranch(5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.tooltip,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String? tooltip;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Colors.white
        : Colors.white.withValues(alpha: 0.68);
    return Expanded(
      child: Tooltip(
        message: tooltip ?? label,
        child: Semantics(
          button: true,
          selected: selected,
          label: tooltip ?? label,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: selected
                        ? BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(10),
                          )
                        : null,
                    child: Icon(
                      selected ? selectedIcon : icon,
                      size: 20,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: compact ? 8.5 : 9.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: color,
                      ),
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

/// Compact universal Add sheet launched from Central FAB (all 8 real actions).
class _GlobalAddSheet extends StatelessWidget {
  const _GlobalAddSheet();

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final actions =
        <
          ({
            IconData icon,
            Color color,
            String title,
            String subtitle,
            String route,
          })
        >[
          (
            icon: Icons.arrow_upward_rounded,
            color: tokens.expense,
            title: 'Add Expense',
            subtitle: 'Money spent from an account',
            route: '/forms/transaction?type=expense',
          ),
          (
            icon: Icons.arrow_downward_rounded,
            color: tokens.income,
            title: 'Add Income',
            subtitle: 'Salary or money received',
            route: '/forms/transaction?type=income',
          ),
          (
            icon: Icons.swap_horiz_rounded,
            color: tokens.transfer,
            title: 'Transfer Between Accounts',
            subtitle: 'Move money between own accounts',
            route: '/forms/transaction?type=transfer',
          ),
          (
            icon: Icons.shopping_cart_outlined,
            color: tokens.primary,
            title: 'Add Purchase / Items',
            subtitle: 'Expense with itemised receipt lines',
            route: '/forms/transaction?type=expense&items=true',
          ),
          (
            icon: Icons.diversity_3_rounded,
            color: tokens.secondary,
            title: 'Add Shared Purchase',
            subtitle: 'Split items among saved people',
            route: '/forms/shared-purchase',
          ),
          (
            icon: Icons.show_chart_rounded,
            color: tokens.income,
            title: 'Add Investment',
            subtitle: 'Venture, shares, crypto or charity',
            route: '/forms/investment',
          ),
          (
            icon: Icons.account_balance_rounded,
            color: tokens.warning,
            title: 'Add Loan',
            subtitle: 'Personal, car, house or gold loan',
            route: '/forms/loan',
          ),
          (
            icon: Icons.payments_outlined,
            color: tokens.transfer,
            title: 'Record Loan Repayment',
            subtitle: 'Split principal, interest, fees',
            route: '/forms/loan-repayment',
          ),
        ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick Add',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.35,
                ),
                itemCount: actions.length,
                itemBuilder: (ctx, i) {
                  final a = actions[i];
                  return CompactPanel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(a.route);
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: a.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(a.icon, size: 17, color: a.color),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              Text(
                                a.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
