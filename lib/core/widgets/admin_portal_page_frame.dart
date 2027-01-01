import 'package:flutter/material.dart';

class AdminPortalPageFrame extends StatelessWidget {
  const AdminPortalPageFrame({
    super.key,
    this.appBar,
    required this.child,
  });

  final PreferredSizeWidget? appBar;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF3F6FA),
        appBar: appBar,
        body: SafeArea(child: child),
      );
}

class AdminDashboardPanel extends StatelessWidget {
  const AdminDashboardPanel({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    required this.contentBuilder,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final Widget Function(BuildContext context, bool isWide) contentBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;
          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          );
          final header = isWide
              ? Row(
                  children: [
                    Expanded(child: heading),
                    if (action != null) ...[
                      const SizedBox(width: 12),
                      action!,
                    ],
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading,
                    if (action != null) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: action!,
                      ),
                    ],
                  ],
                );

          return ListView(
            padding:
                EdgeInsets.fromLTRB(isWide ? 24 : 14, 18, isWide ? 24 : 14, 32),
            children: [
              header,
              const SizedBox(height: 14),
              Container(
                padding: EdgeInsets.all(isWide ? 24 : 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDDE3EC)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A0F172A),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: contentBuilder(context, isWide),
              ),
            ],
          );
        },
      );
}
