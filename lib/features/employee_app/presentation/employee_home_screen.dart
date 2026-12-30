import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/deadline_countdown_chip.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/project.dart';
import '../../../data/models/task.dart';
import '../../../employee_app/employee_mobile_shell.dart'
    show employeeTabProvider;
import '../../tickets/presentation/tickets_screen.dart';

const Color _portalBg = Color(0xFFF4F7FC);
const Color _portalText = Color(0xFF0F172A);
const Color _portalMuted = Color(0xFF64748B);
const Color _portalBorder = Color(0xFFE5ECF6);

class EmployeeHomeScreen extends ConsumerWidget {
  const EmployeeHomeScreen({super.key});

  String _greetingForNow() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final member = state.currentMember;
    final config = state.mobileUiConfig;
    final compact = config.compactMode;
    final displayName = member.displayName.trim().isEmpty
        ? 'Patel Datt'
        : member.displayName.trim();
    final formattedDate =
        DateFormat('EEEE, dd MMM yyyy').format(DateTime.now());

    return ColoredBox(
      color: _portalBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          // Use generous breakpoints so Windows laptops at 125%/150% DPI scaling
          // and standard web browser windows always render the multi-column portal.
          final isDesktop = width >= 560;
          final isWideDesktop = width >= 840;
          final isTablet = width >= 440;
          final horizontalPad = isDesktop ? 26.0 : (compact ? 14.0 : 18.0);
          final verticalPad = isDesktop ? 22.0 : (compact ? 14.0 : 18.0);

          return ListView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            children: [
              // 1. Top Greeting & Date Badge Row (matches image_11c63d.png)
              _PortalGreetingHeaderRow(
                greeting: _greetingForNow(),
                displayName: displayName,
                dateLabel: formattedDate,
                compact: !isTablet,
              ),
              const SizedBox(height: 18),

              // 2. Teal Gradient Hero Banner with Person + Laptop + Plant Illustration & Open Tasks/Projects tiles
              // (matches image_11c623.png and image_11c61e.png)
              _PortalHeroBanner(
                compact: compact,
                showIllustration: width >= 520,
                onOpenTasks: () =>
                    ref.read(employeeTabProvider.notifier).state = 'tasks',
                onOpenProjects: () =>
                    ref.read(employeeTabProvider.notifier).state = 'projects',
              ),
              const SizedBox(height: 20),

              // 3. 4 KPI Summary Stat Cards Row (matches image_11c63d.png)
              _PortalKpiSummaryRow(
                isDesktop: isDesktop,
                isWideDesktop: isWideDesktop,
                onOpenTickets: () =>
                    ref.read(employeeTabProvider.notifier).state = 'tickets',
                onOpenTasks: () =>
                    ref.read(employeeTabProvider.notifier).state = 'tasks',
                onOpenProfile: () =>
                    ref.read(employeeTabProvider.notifier).state = 'profile',
                onOpenProjects: () =>
                    ref.read(employeeTabProvider.notifier).state = 'projects',
              ),
              const SizedBox(height: 18),

              // 4. 4 Quick Service Navigation Cards Row (matches image_11c623.png)
              _PortalServiceNavigationRow(
                isDesktop: isDesktop,
                isWideDesktop: isWideDesktop,
                onNavigateTab: (tab) =>
                    ref.read(employeeTabProvider.notifier).state = tab,
              ),
              const SizedBox(height: 20),
              if (member.role != UserRole.clientViewer) ...[
                _EmployeeGrowthReportShortcut(
                  onTap: () =>
                      ref.read(employeeTabProvider.notifier).state = 'reports',
                ),
                const SizedBox(height: 20),
              ],

              // 5. Quick Ticket Generation + Recent Tickets Split Row (matches image_11c623.png)
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _QuickTicketGenerationCard(
                        onGenerateTicket: () =>
                            TicketsScreen.showCreateTicketModal(context, ref),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      flex: 6,
                      child: _RecentTicketsDashboardCard(
                        onViewAll: () => ref
                            .read(employeeTabProvider.notifier)
                            .state = 'tickets',
                        onRaiseTicket: () =>
                            TicketsScreen.showCreateTicketModal(context, ref),
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    _QuickTicketGenerationCard(
                      onGenerateTicket: () =>
                          TicketsScreen.showCreateTicketModal(context, ref),
                    ),
                    const SizedBox(height: 14),
                    _RecentTicketsDashboardCard(
                      onViewAll: () => ref
                          .read(employeeTabProvider.notifier)
                          .state = 'tickets',
                      onRaiseTicket: () =>
                          TicketsScreen.showCreateTicketModal(context, ref),
                    ),
                  ],
                ),
              const SizedBox(height: 20),

              // 6. Quick Actions (Aqua Wave Card) + Recent Activity Split Row (matches image_11c63d.png)
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: _QuickActionsBannerCard(
                        onNavigateTab: (tab) =>
                            ref.read(employeeTabProvider.notifier).state = tab,
                        onRaiseTicket: () =>
                            TicketsScreen.showCreateTicketModal(context, ref),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      flex: 5,
                      child: _RecentActivityDashboardCard(
                        onNavigateTab: (tab) =>
                            ref.read(employeeTabProvider.notifier).state = tab,
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    _QuickActionsBannerCard(
                      onNavigateTab: (tab) =>
                          ref.read(employeeTabProvider.notifier).state = tab,
                      onRaiseTicket: () =>
                          TicketsScreen.showCreateTicketModal(context, ref),
                    ),
                    const SizedBox(height: 14),
                    _RecentActivityDashboardCard(
                      onNavigateTab: (tab) =>
                          ref.read(employeeTabProvider.notifier).state = tab,
                    ),
                  ],
                ),
              const SizedBox(height: 24),

              // 7. Your Workspace + LIVE OVERVIEW Row (matches image_11c61e.png)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your workspace',
                      style: TextStyle(
                        color: _portalText,
                        fontSize: 20.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFD5DFEC)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          size: 15,
                          color: Color(0xFF2563EB),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'LIVE OVERVIEW',
                          style: TextStyle(
                            color: Color(0xFF334155),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ClosestDeadlineWorkspaceCard(
                        onTap: () => ref
                            .read(employeeTabProvider.notifier)
                            .state = 'tasks',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _TodayTasksWorkspaceCard(
                        onTap: () => ref
                            .read(employeeTabProvider.notifier)
                            .state = 'tasks',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _MyOpenTasksWorkspaceCard(
                        onTap: () => ref
                            .read(employeeTabProvider.notifier)
                            .state = 'tasks',
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    _ClosestDeadlineWorkspaceCard(
                      onTap: () => ref
                          .read(employeeTabProvider.notifier)
                          .state = 'tasks',
                    ),
                    const SizedBox(height: 12),
                    _TodayTasksWorkspaceCard(
                      onTap: () => ref
                          .read(employeeTabProvider.notifier)
                          .state = 'tasks',
                    ),
                    const SizedBox(height: 12),
                    _MyOpenTasksWorkspaceCard(
                      onTap: () => ref
                          .read(employeeTabProvider.notifier)
                          .state = 'tasks',
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              _ProjectProgressCard(compact: compact),
            ],
          );
        },
      ),
    );
  }
}

class _EmployeeGrowthReportShortcut extends StatelessWidget {
  const _EmployeeGrowthReportShortcut({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _portalBorder),
            ),
            child: const Row(
              children: [
                Icon(Icons.insights_rounded, color: Color(0xFF2563EB)),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your growth report',
                        style: TextStyle(
                          color: _portalText,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Review your appraisal, delivery trends, and growth indicators.',
                        style: TextStyle(color: _portalMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: Color(0xFF2563EB),
                  size: 19,
                ),
              ],
            ),
          ),
        ),
      );
}

class _PortalGreetingHeaderRow extends StatelessWidget {
  const _PortalGreetingHeaderRow({
    required this.greeting,
    required this.displayName,
    required this.dateLabel,
    required this.compact,
  });

  final String greeting;
  final String displayName;
  final String dateLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final datePill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDCE6F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            size: 15,
            color: Color(0xFF475569),
          ),
          const SizedBox(width: 8),
          Text(
            dateLabel,
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$greeting, $displayName \u{1F44B}',
            style: const TextStyle(
              color: _portalText,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Here's what's happening with your work today.",
            style: TextStyle(
              color: _portalMuted,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          datePill,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting, $displayName \u{1F44B}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _portalText,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Here's what's happening with your work today.",
                style: TextStyle(
                  color: _portalMuted,
                  fontSize: 13.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        datePill,
      ],
    );
  }
}

class _PortalHeroBanner extends ConsumerWidget {
  const _PortalHeroBanner({
    required this.compact,
    required this.showIllustration,
    required this.onOpenTasks,
    required this.onOpenProjects,
  });

  final bool compact;
  final bool showIllustration;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenProjects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final member = state.currentMember;
    final openTasks = state.visibleTasks
        .where((task) => task.status != TaskStatus.completed)
        .length;
    final activeProjects = state.visibleProjects
        .where((project) => project.status != ProjectStatus.completed)
        .length;
    final displayName = member.displayName.trim().isEmpty
        ? 'Patel Datt'
        : member.displayName.trim();
    final initial = displayName.characters.first.toUpperCase();

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        constraints: const BoxConstraints(minHeight: 230),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A2239),
              Color(0xFF0E5A6D),
              Color(0xFF148887),
              Color(0xFF28B5A8),
            ],
            stops: [0.0, 0.36, 0.72, 1.0],
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x1F0A2239),
              blurRadius: 28,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _HeroWaveBackdropPainter(),
              ),
            ),
            if (showIllustration)
              const Positioned(
                right: 20,
                bottom: 0,
                top: 10,
                child: _HeroPersonLaptopIllustration(),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 20 : 28,
                compact ? 20 : 24,
                showIllustration ? 260 : (compact ? 20 : 28),
                compact ? 20 : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: Color(0xFFC8F7EA),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: Color(0xFF0B2545),
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Project Management Dashboard',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.88),
                                fontSize: 12.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Power by ',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.76),
                                      fontSize: 11,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: 'Sync Pro',
                                    style: TextStyle(
                                      color: Color(0xFFD4C0FF),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB9F5E3),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: member.available
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFD97706),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              member.available ? 'Available' : 'Busy',
                              style: const TextStyle(
                                color: Color(0xFF064E3B),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Welcome Back, $displayName!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your work, your progress, our priority.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.95),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Stay organized, get support, and manage everything from one place.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.84),
                      fontSize: 13.2,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, box) {
                      if (box.maxWidth < 380) {
                        return Column(
                          children: [
                            _HeroGlassMetricTile(
                              icon: Icons.event_available_rounded,
                              iconBg: const Color(0xFF2563EB),
                              value: '$openTasks',
                              label: 'Open tasks',
                              onTap: onOpenTasks,
                            ),
                            const SizedBox(height: 10),
                            _HeroGlassMetricTile(
                              icon: Icons.folder_rounded,
                              iconBg: const Color(0xFF10B981),
                              value: '$activeProjects',
                              label: 'Projects',
                              onTap: onOpenProjects,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: _HeroGlassMetricTile(
                              icon: Icons.event_available_rounded,
                              iconBg: const Color(0xFF2563EB),
                              value: '$openTasks',
                              label: 'Open tasks',
                              onTap: onOpenTasks,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _HeroGlassMetricTile(
                              icon: Icons.folder_rounded,
                              iconBg: const Color(0xFF10B981),
                              value: '$activeProjects',
                              label: 'Projects',
                              onTap: onOpenProjects,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroGlassMetricTile extends StatelessWidget {
  const _HeroGlassMetricTile({
    required this.icon,
    required this.iconBg,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.11),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 74,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.22)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.84),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withOpacity(0.88),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroWaveBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wave1 = Path()
      ..moveTo(w * 0.48, 0)
      ..quadraticBezierTo(w * 0.65, h * 0.42, w * 0.56, h)
      ..lineTo(w, h)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(
      wave1,
      Paint()..color = Colors.white.withOpacity(0.08),
    );

    final wave2 = Path()
      ..moveTo(w * 0.64, 0)
      ..quadraticBezierTo(w * 0.78, h * 0.50, w * 0.70, h)
      ..lineTo(w, h)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(
      wave2,
      Paint()..color = const Color(0xFF5EEAD4).withOpacity(0.14),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeroPersonLaptopIllustration extends StatelessWidget {
  const _HeroPersonLaptopIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 190,
      child: CustomPaint(
        painter: _HeroPersonLaptopPainter(),
      ),
    );
  }
}

class _HeroPersonLaptopPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft floor shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.55, h * 0.90),
        width: w * 0.82,
        height: 18,
      ),
      Paint()..color = const Color(0xFF072A36).withOpacity(0.32),
    );

    // Potted plant on the left of the armchair (matches image_11c623.png)
    final leafDark = Paint()..color = const Color(0xFF0A3D4C);
    final leafMid = Paint()..color = const Color(0xFF0F5466);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.22, h * 0.54), width: 14, height: 42),
      leafDark,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.16, h * 0.60), width: 13, height: 34),
      leafMid,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.28, h * 0.60), width: 13, height: 34),
      leafMid,
    );
    final potRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.17, h * 0.72, 24, 24),
      const Radius.circular(5),
    );
    canvas.drawRRect(potRect, Paint()..color = const Color(0xFF0D4456));

    // Modern wingback armchair behind the person
    final chairBack = Path()
      ..moveTo(w * 0.50, h * 0.85)
      ..lineTo(w * 0.56, h * 0.22)
      ..quadraticBezierTo(w * 0.74, h * 0.18, w * 0.88, h * 0.24)
      ..lineTo(w * 0.82, h * 0.85)
      ..close();
    canvas.drawPath(chairBack, Paint()..color = const Color(0xFF093A4D));

    // Chair cushion/arm
    final chairSeat = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.44, h * 0.68, w * 0.40, 20),
      const Radius.circular(10),
    );
    canvas.drawRRect(chairSeat, Paint()..color = const Color(0xFF0D4F66));

    // Person's legs (dark navy trousers)
    final legsPath = Path()
      ..moveTo(w * 0.46, h * 0.68)
      ..lineTo(w * 0.36, h * 0.88)
      ..lineTo(w * 0.44, h * 0.88)
      ..lineTo(w * 0.56, h * 0.72)
      ..lineTo(w * 0.52, h * 0.88)
      ..lineTo(w * 0.60, h * 0.88)
      ..lineTo(w * 0.68, h * 0.68)
      ..close();
    canvas.drawPath(legsPath, Paint()..color = const Color(0xFF082032));

    // Person's torso (cream/white sweater from image_11c623.png)
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.54, h * 0.38, 42, 38),
      const Radius.circular(12),
    );
    canvas.drawRRect(torsoRect, Paint()..color = const Color(0xFFFDF8F5));

    // Head & hair
    canvas.drawCircle(
      Offset(w * 0.63, h * 0.26),
      13,
      Paint()..color = const Color(0xFF092334),
    );
    canvas.drawCircle(
      Offset(w * 0.62, h * 0.28),
      10,
      Paint()..color = const Color(0xFFF4A27E),
    );
    final hairPath = Path()
      ..moveTo(w * 0.56, h * 0.24)
      ..quadraticBezierTo(w * 0.63, h * 0.16, w * 0.70, h * 0.26)
      ..quadraticBezierTo(w * 0.68, h * 0.20, w * 0.56, h * 0.24);
    canvas.drawPath(hairPath, Paint()..color = const Color(0xFF092334));

    // Laptop on lap
    final laptopScreen = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.39, h * 0.46, 36, 24),
      const Radius.circular(4),
    );
    canvas.drawRRect(laptopScreen, Paint()..color = const Color(0xFF082032));
    canvas.drawCircle(
      Offset(w * 0.465, h * 0.525),
      2.6,
      Paint()..color = Colors.white.withOpacity(0.85),
    );
    final laptopBase = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.37, h * 0.58, 44, 4),
      const Radius.circular(2),
    );
    canvas.drawRRect(laptopBase, Paint()..color = const Color(0xFF1E3A5F));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PortalKpiSummaryRow extends ConsumerWidget {
  const _PortalKpiSummaryRow({
    required this.isDesktop,
    required this.isWideDesktop,
    required this.onOpenTickets,
    required this.onOpenTasks,
    required this.onOpenProfile,
    required this.onOpenProjects,
  });

  final bool isDesktop;
  final bool isWideDesktop;
  final VoidCallback onOpenTickets;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenProjects;

  static const _queueViewerRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.devOps,
    UserRole.projectManager,
    UserRole.teamLead,
    UserRole.qaTester,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final member = state.currentMember;
    final openTasks = state.visibleTasks
        .where((t) => t.status != TaskStatus.completed)
        .length;
    final pendingReview = state.visibleTasks
        .where((t) =>
            t.status == TaskStatus.review || t.status == TaskStatus.testing)
        .length;
    final activeProjects = state.visibleProjects
        .where((p) => p.status != ProjectStatus.completed)
        .length;

    final companyId = state.company.companyId.trim();
    final canViewQueue = _queueViewerRoles.contains(member.role);
    Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
    if (AppConfig.useFirebase &&
        companyId.isNotEmpty &&
        companyId != 'platform') {
      Query<Map<String, dynamic>> q = FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('tickets');
      if (!canViewQueue) {
        q = q.where('createdBy', isEqualTo: member.uid);
      }
      stream = q.snapshots();
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final ticketDocs = snapshot.data?.docs;
        final activeTicketCount = ticketDocs?.where((doc) {
              final status =
                  (doc.data()['status'] ?? 'open').toString().toLowerCase();
              return status != 'resolved' && status != 'closed';
            }).length ??
            0;
        final ticketCount = ticketDocs?.length;
        final ticketCountLabel = snapshot.hasError
            ? '!'
            : stream == null
                ? '—'
                : ticketCount == null
                    ? '…'
                    : '$ticketCount';
        final ticketSubtitle = snapshot.hasError
            ? 'Could not load tickets'
            : stream == null
                ? 'Firebase is unavailable'
                : ticketCount == null
                    ? 'Loading tickets…'
                    : '$activeTicketCount active';

        final cards = [
          _PortalStatMetricCard(
            title: 'Total Tickets',
            value: ticketCountLabel,
            subtext: ticketSubtitle,
            subtextColor: const Color(0xFF10B981),
            icon: Icons.confirmation_number_rounded,
            iconBg: const Color(0xFFDBEAFE),
            iconColor: const Color(0xFF1D63DC),
            onTap: onOpenTickets,
          ),
          _PortalStatMetricCard(
            title: 'Open Tasks',
            value: '$openTasks Tasks',
            subtext: pendingReview > 0
                ? '+$pendingReview in review'
                : 'Assigned workspace tasks',
            subtextColor: const Color(0xFF10B981),
            icon: Icons.calendar_today_rounded,
            iconBg: const Color(0xFFDBEAFE),
            iconColor: const Color(0xFF2563EB),
            onTap: onOpenTasks,
          ),
          _PortalStatMetricCard(
            title: 'Attendance',
            value: member.isOnline || member.available ? 'Present' : 'Offline',
            subtext: 'Today',
            subtextColor: _portalMuted,
            icon: Icons.check_circle_rounded,
            iconBg: const Color(0xFFDCFCE7),
            iconColor: const Color(0xFF16A34A),
            onTap: onOpenProfile,
          ),
          _PortalStatMetricCard(
            title: 'Projects',
            value: activeProjects > 0 ? '$activeProjects Active' : 'Available',
            subtext: 'View now',
            subtextColor: const Color(0xFF2563EB),
            icon: Icons.description_outlined,
            iconBg: const Color(0xFFDBEAFE),
            iconColor: const Color(0xFF2563EB),
            onTap: onOpenProjects,
          ),
        ];

        if (isWideDesktop) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }

        if (isDesktop) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 14),
                  Expanded(child: cards[1]),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 14),
                  Expanded(child: cards[3]),
                ],
              ),
            ],
          );
        }

        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              cards[i],
            ],
          ],
        );
      },
    );
  }
}

class _PortalStatMetricCard extends StatelessWidget {
  const _PortalStatMetricCard({
    required this.title,
    required this.value,
    required this.subtext,
    required this.subtextColor,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String value;
  final String subtext;
  final Color subtextColor;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _portalBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x080F172A),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _portalMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _portalText,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtext,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: subtextColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PortalServiceNavigationRow extends StatelessWidget {
  const _PortalServiceNavigationRow({
    required this.isDesktop,
    required this.isWideDesktop,
    required this.onNavigateTab,
  });

  final bool isDesktop;
  final bool isWideDesktop;
  final ValueChanged<String> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final items = [
      _ServiceNavigationTile(
        title: 'My Profile',
        subtitle: 'View and update your details',
        icon: Icons.person_outline_rounded,
        iconBg: const Color(0xFFE0ECFF),
        iconColor: const Color(0xFF2563EB),
        onTap: () => onNavigateTab('profile'),
      ),
      _ServiceNavigationTile(
        title: 'Task Management',
        subtitle: 'Apply updates & check status',
        icon: Icons.event_available_rounded,
        iconBg: const Color(0xFFDCFCE7),
        iconColor: const Color(0xFF10B981),
        onTap: () => onNavigateTab('tasks'),
      ),
      _ServiceNavigationTile(
        title: 'Project Timeline',
        subtitle: 'View milestones & deliverables',
        icon: Icons.description_outlined,
        iconBg: const Color(0xFFEDE9FE),
        iconColor: const Color(0xFF6366F1),
        onTap: () => onNavigateTab('timeline'),
      ),
      _ServiceNavigationTile(
        title: 'Support Tickets',
        subtitle: 'Get help when you need it',
        icon: Icons.confirmation_number_rounded,
        iconBg: const Color(0xFFDBEAFE),
        iconColor: const Color(0xFF1D63DC),
        onTap: () => onNavigateTab('tickets'),
      ),
    ];

    if (isWideDesktop) {
      return Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(child: items[i]),
          ],
        ],
      );
    }

    if (isDesktop) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: items[0]),
              const SizedBox(width: 14),
              Expanded(child: items[1]),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: items[2]),
              const SizedBox(width: 14),
              Expanded(child: items[3]),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          items[i],
        ],
      ],
    );
  }
}

class _ServiceNavigationTile extends StatelessWidget {
  const _ServiceNavigationTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _portalBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060F172A),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _portalText,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _portalMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickTicketGenerationCard extends StatelessWidget {
  const _QuickTicketGenerationCard({
    required this.onGenerateTicket,
  });

  final VoidCallback onGenerateTicket;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 205),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFF3F8FF),
            Color(0xFFE6F1FE),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE8FA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 0,
            bottom: 0,
            child: CustomPaint(
              size: const Size(110, 78),
              painter: _DualTicketIllustrationPainter(),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: _portalText,
                    letterSpacing: -0.3,
                  ),
                  children: [
                    TextSpan(
                      text: 'Quick Ticket ',
                      style: TextStyle(color: Color(0xFF1D63DC)),
                    ),
                    TextSpan(text: 'Generation'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.only(right: 84),
                child: Text(
                  'Create a support ticket for any issue.',
                  style: TextStyle(
                    color: _portalMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1D63DC),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shadowColor: const Color(0x441D63DC),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onGenerateTicket,
                child: const Text(
                  'Generate Ticket',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DualTicketIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final backTicket = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.26, h * 0.12, w * 0.68, h * 0.66),
      const Radius.circular(10),
    );
    canvas.drawRRect(backTicket, Paint()..color = const Color(0xFF1D63DC));

    final frontTicket = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.30, w * 0.68, h * 0.62),
      const Radius.circular(10),
    );
    canvas.drawRRect(frontTicket, Paint()..color = const Color(0xFF93C5FD));

    final innerBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.16, h * 0.42, w * 0.24, h * 0.36),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      innerBox,
      Paint()
        ..color = const Color(0xFF1D63DC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final linePaint = Paint()
      ..color = const Color(0xFF1D63DC)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.46, h * 0.50),
      Offset(w * 0.66, h * 0.50),
      linePaint,
    );
    canvas.drawLine(
      Offset(w * 0.46, h * 0.62),
      Offset(w * 0.62, h * 0.62),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RecentTicketsDashboardCard extends ConsumerWidget {
  const _RecentTicketsDashboardCard({
    required this.onViewAll,
    required this.onRaiseTicket,
  });

  final VoidCallback onViewAll;
  final VoidCallback onRaiseTicket;

  static const _queueViewerRoles = <UserRole>{
    UserRole.superAdmin,
    UserRole.admin,
    UserRole.itAdmin,
    UserRole.devOps,
    UserRole.projectManager,
    UserRole.teamLead,
    UserRole.qaTester,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(workspaceProvider);
    final companyId = workspace.company.companyId.trim();
    final member = workspace.currentMember;
    final canViewQueue = _queueViewerRoles.contains(member.role);

    Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
    if (AppConfig.useFirebase &&
        companyId.isNotEmpty &&
        companyId != 'platform') {
      Query<Map<String, dynamic>> q = FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('tickets');
      if (!canViewQueue) {
        q = q.where('createdBy', isEqualTo: member.uid);
      }
      stream = q.snapshots();
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 205),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _portalBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recent Tickets',
                  style: TextStyle(
                    color: _portalText,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onViewAll,
                icon: const Text(
                  'View all',
                  style: TextStyle(
                    color: Color(0xFF1D63DC),
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                label: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 15,
                  color: Color(0xFF1D63DC),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load tickets: ${snapshot.error}',
                  style: const TextStyle(
                    color: Color(0xFFB42318),
                    fontWeight: FontWeight.w600,
                  ),
                );
              }
              if (stream == null) {
                return const Text(
                  'Connect Firebase to view your support tickets.',
                  style: TextStyle(
                    color: _portalMuted,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              final docs = snapshot.data?.docs ?? const [];
              final items = docs
                  .map((doc) => <String, dynamic>{
                        ...doc.data(),
                        'id': doc.id,
                      })
                  .toList();
              items.sort((a, b) {
                final ta = _parseTimestamp(a['createdAt']) ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                final tb = _parseTimestamp(b['createdAt']) ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                return tb.compareTo(ta);
              });

              final displayItems = items.take(3).toList();

              if (displayItems.isEmpty) {
                return Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'No support tickets yet.',
                        style: TextStyle(
                          color: _portalMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onRaiseTicket,
                      child: const Text('Raise a ticket'),
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  for (var i = 0; i < displayItems.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 16, color: Color(0xFFF1F5F9)),
                    _RecentTicketRow(
                      data: displayItems[i],
                      index: i,
                      onTap: onViewAll,
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

class _RecentTicketRow extends StatelessWidget {
  const _RecentTicketRow({
    required this.data,
    required this.index,
    required this.onTap,
  });

  final Map<String, dynamic> data;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subject = (data['subject'] ?? 'Support Ticket').toString();
    final rawStatus = (data['status'] ?? 'open').toString();
    final ticketNumber = (data['ticketNumber'] ?? data['id'] ?? '').toString();
    final createdAt =
        _RecentTicketsDashboardCard._parseTimestamp(data['createdAt']);
    final dateText = createdAt == null
        ? 'Date unavailable'
        : DateFormat('dd MMM yyyy').format(createdAt);

    final (statusLabel, statusBg, statusFg) = switch (rawStatus) {
      'inProgress' => (
          'In Progress',
          const Color(0xFFDBEAFE),
          const Color(0xFF1D4ED8)
        ),
      'resolved' || 'closed' => (
          'Resolved',
          const Color(0xFFEDE9FE),
          const Color(0xFF6D28D9)
        ),
      _ => ('Open', const Color(0xFFDCFCE7), const Color(0xFF15803D)),
    };

    final avatarStyles = const [
      (Color(0xFFFFEDD5), Color(0xFFEA580C), Icons.bolt_rounded),
      (Color(0xFFE0F2FE), Color(0xFF0284C7), Icons.sync_rounded),
      (Color(0xFFEDE9FE), Color(0xFF7C3AED), Icons.confirmation_number_rounded),
    ];
    final (avatarBg, avatarFg, avatarIcon) =
        avatarStyles[index % avatarStyles.length];

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: avatarBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                avatarIcon,
                size: 16,
                color: avatarFg,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                subject,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _portalText,
                  fontSize: 13.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  color: statusFg,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              ticketNumber.isEmpty
                  ? 'Ticket number unavailable'
                  : ticketNumber.startsWith('#')
                      ? ticketNumber
                      : '#$ticketNumber',
              style: const TextStyle(
                color: _portalMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              dateText,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsBannerCard extends StatelessWidget {
  const _QuickActionsBannerCard({
    required this.onNavigateTab,
    required this.onRaiseTicket,
  });

  final ValueChanged<String> onNavigateTab;
  final VoidCallback onRaiseTicket;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 220),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFDFF2FA),
              Color(0xFFC7E8F3),
              Color(0xFFAEDCEB),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBFE3F0)),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _QuickActionsBotanicalPainter(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Quick Actions',
                    style: TextStyle(
                      color: _portalText,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Access your important services quickly.',
                    style: TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, box) {
                      final tiles = [
                        _QuickActionSquareTile(
                          icon: Icons.task_alt_rounded,
                          iconColor: const Color(0xFF2563EB),
                          label: 'My Tasks',
                          onTap: () => onNavigateTab('tasks'),
                        ),
                        _QuickActionSquareTile(
                          icon: Icons.description_rounded,
                          iconColor: const Color(0xFF2563EB),
                          label: 'View Projects',
                          onTap: () => onNavigateTab('projects'),
                        ),
                        _QuickActionSquareTile(
                          icon: Icons.confirmation_number_rounded,
                          iconColor: const Color(0xFF7C3AED),
                          label: 'Raise Ticket',
                          onTap: onRaiseTicket,
                        ),
                        _QuickActionSquareTile(
                          icon: Icons.person_rounded,
                          iconColor: const Color(0xFF2563EB),
                          label: 'My Profile',
                          onTap: () => onNavigateTab('profile'),
                        ),
                      ];

                      if (box.maxWidth < 420) {
                        return Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: tiles[0]),
                                const SizedBox(width: 10),
                                Expanded(child: tiles[1]),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: tiles[2]),
                                const SizedBox(width: 10),
                                Expanded(child: tiles[3]),
                              ],
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          for (var i = 0; i < tiles.length; i++) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(child: tiles[i]),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsBotanicalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wave = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.45, h * 0.62, w * 0.78, h * 0.82)
      ..quadraticBezierTo(w * 0.92, h * 0.90, w, h * 0.75)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave,
      Paint()..color = Colors.white.withOpacity(0.32),
    );

    // Decorative botanical leaves on the right (matches image_11c63d.png)
    final leafPaint1 = Paint()
      ..color = const Color(0xFF3898B3).withOpacity(0.45);
    final leafPaint2 = Paint()
      ..color = const Color(0xFF227C9D).withOpacity(0.55);

    canvas.save();
    canvas.translate(w * 0.88, h * 0.44);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 18, height: 64),
      leafPaint2,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(w * 0.94, h * 0.52);
    canvas.rotate(0.22);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 16, height: 52),
      leafPaint1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _QuickActionSquareTile extends StatelessWidget {
  const _QuickActionSquareTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.95),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 92,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 26),
              const SizedBox(height: 10),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _portalText,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentActivityDashboardCard extends ConsumerWidget {
  const _RecentActivityDashboardCard({
    required this.onNavigateTab,
  });

  final ValueChanged<String> onNavigateTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final notifications = state.myNotifications.take(3).toList();

    final activities = notifications.isNotEmpty
        ? notifications
            .map(
              (n) => (
                title: n.title,
                time: DateText.compact(n.createdAt),
                route: n.isMeetingInvite ? 'meetings' : 'notifications',
              ),
            )
            .toList()
        : [
            (
              title: 'Task progress synchronized',
              time: '2 hours ago',
              route: 'tasks',
            ),
            (
              title: 'Support ticket queue active',
              time: '4 hours ago',
              route: 'tickets',
            ),
            (
              title: 'Project timeline updated',
              time: '1 day ago',
              route: 'timeline',
            ),
          ];

    final styles = const [
      (
        Color(0xFFDCFCE7),
        Color(0xFF16A34A),
        Icons.check_circle_outline_rounded
      ),
      (
        Color(0xFFDBEAFE),
        Color(0xFF2563EB),
        Icons.confirmation_number_outlined
      ),
      (Color(0xFFEDE9FE), Color(0xFF7C3AED), Icons.description_outlined),
    ];

    return Container(
      constraints: const BoxConstraints(minHeight: 220),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _portalBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Activity',
            style: TextStyle(
              color: _portalText,
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < activities.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onNavigateTab(activities[i].route),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: styles[i % styles.length].$1,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      styles[i % styles.length].$3,
                      color: styles[i % styles.length].$2,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activities[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _portalText,
                            fontSize: 13.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activities[i].time,
                          style: const TextStyle(
                            color: _portalMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClosestDeadlineWorkspaceCard extends ConsumerWidget {
  const _ClosestDeadlineWorkspaceCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = _visibleTasks(ref)
        .where((task) => task.status != TaskStatus.completed)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final task = tasks.isEmpty ? null : tasks.first;

    return _WorkspaceCardShell(
      title: 'Closest deadline',
      icon: Icons.calendar_today_rounded,
      iconBg: const Color(0xFFEAF2FF),
      iconColor: const Color(0xFF2563EB),
      onTap: onTap,
      child: task == null
          ? const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 12),
                _WorkspaceEmptyIllustration(
                  primaryColor: Color(0xFF3B82F6),
                  badgeColor: Color(0xFF2563EB),
                  badgeIcon: Icons.access_time_filled_rounded,
                  mainIcon: Icons.calendar_month_rounded,
                ),
                SizedBox(height: 18),
                Text(
                  'No open task deadlines.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _portalMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Center(
                  child: _WorkspaceEmptyIllustration(
                    primaryColor: Color(0xFF3B82F6),
                    badgeColor: Color(0xFF2563EB),
                    badgeIcon: Icons.access_time_filled_rounded,
                    mainIcon: Icons.calendar_month_rounded,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _portalText,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    DeadlineCountdownChip(
                        deadline: task.dueDate, compact: true),
                    StatusBadge(
                      label: task.priority.label,
                      color: task.priority.color,
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _TodayTasksWorkspaceCard extends ConsumerWidget {
  const _TodayTasksWorkspaceCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final tasks = _visibleTasks(ref)
        .where((task) =>
            task.dueDate.year == now.year &&
            task.dueDate.month == now.month &&
            task.dueDate.day == now.day)
        .toList();

    return _WorkspaceCardShell(
      title: 'Today tasks',
      icon: Icons.event_available_rounded,
      iconBg: const Color(0xFFE6F9F1),
      iconColor: const Color(0xFF059669),
      onTap: onTap,
      child: tasks.isEmpty
          ? const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 12),
                _WorkspaceEmptyIllustration(
                  primaryColor: Color(0xFF3B82F6),
                  badgeColor: Color(0xFF10B981),
                  badgeIcon: Icons.check_circle_rounded,
                  mainIcon: Icons.assignment_rounded,
                ),
                SizedBox(height: 18),
                Text(
                  'No tasks due today.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _portalMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
              ],
            )
          : Column(
              children: tasks
                  .take(3)
                  .map(
                    (task) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(DateText.compact(task.dueDate)),
                      trailing: StatusBadge(
                        label: task.status.label,
                        color: task.status.color,
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _MyOpenTasksWorkspaceCard extends ConsumerWidget {
  const _MyOpenTasksWorkspaceCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = _visibleTasks(ref)
        .where((task) => task.status != TaskStatus.completed)
        .toList();

    return _WorkspaceCardShell(
      title: 'My open tasks',
      icon: Icons.check_circle_outline_rounded,
      iconBg: const Color(0xFFEEF0FF),
      iconColor: const Color(0xFF4F46E5),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 8),
          const _WorkspaceEmptyIllustration(
            primaryColor: Color(0xFF6366F1),
            badgeColor: Color(0xFF4F46E5),
            badgeIcon: Icons.check_circle_rounded,
            mainIcon: Icons.description_rounded,
          ),
          const SizedBox(height: 12),
          Text(
            '${tasks.length}',
            style: const TextStyle(
              color: _portalText,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Assigned and not completed',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _portalMuted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceCardShell extends StatelessWidget {
  const _WorkspaceCardShell({
    required this.title,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.child,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 242),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _portalBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: _portalText,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF64748B),
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 150),
                child: Center(child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceEmptyIllustration extends StatelessWidget {
  const _WorkspaceEmptyIllustration({
    required this.primaryColor,
    required this.badgeColor,
    required this.badgeIcon,
    required this.mainIcon,
  });

  final Color primaryColor;
  final Color badgeColor;
  final IconData badgeIcon;
  final IconData mainIcon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 82,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 78,
            height: 64,
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          Positioned(
            top: 6,
            right: 12,
            child: Icon(
              Icons.auto_awesome,
              size: 12,
              color: primaryColor.withOpacity(0.35),
            ),
          ),
          Positioned(
            bottom: 10,
            left: 10,
            child: Icon(
              Icons.auto_awesome,
              size: 10,
              color: primaryColor.withOpacity(0.28),
            ),
          ),
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              mainIcon,
              size: 30,
              color: primaryColor.withOpacity(0.75),
            ),
          ),
          Positioned(
            right: 14,
            bottom: 8,
            child: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                badgeIcon,
                size: 20,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectProgressCard extends ConsumerWidget {
  const _ProjectProgressCard({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workspaceProvider);
    final projects = state.visibleProjects.take(4).toList();
    return Container(
      padding: EdgeInsets.all(compact ? 16 : 22),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _portalBorder),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFE0F2FE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.trending_up_rounded,
                  color: Color(0xFF0284C7),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Project progress',
                  style: TextStyle(
                    color: _portalText,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${projects.length} active',
                style: const TextStyle(
                  color: _portalMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (projects.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No visible projects assigned yet.',
                style: TextStyle(
                  color: _portalMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            for (final project in projects) ...[
              _ProjectRow(project: project),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                project.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _portalText,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${project.progress}%',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: Color(0xFF2563EB),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (project.progress / 100).clamp(0.0, 1.0),
            minHeight: 8,
            color: const Color(0xFF2563EB),
            backgroundColor: const Color(0xFFE2E8F0),
          ),
        ),
      ],
    );
  }
}

List<ProjectTask> _visibleTasks(WidgetRef ref) {
  final state = ref.watch(workspaceProvider);
  final tasks = state.visibleTasks;
  if (state.mobileUiConfig.taskListConfig['showCompletedTab'] != false) {
    return tasks;
  }
  return tasks.where((task) => task.status != TaskStatus.completed).toList();
}
