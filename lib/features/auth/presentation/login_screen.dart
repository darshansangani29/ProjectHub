import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_management_dashboard/core/constants/app_enums.dart';

import '../../../app/app_theme.dart';
import '../../../app/workspace_state.dart';
import '../../../core/config/app_config.dart';
import '../../../data/demo/demo_data.dart';
import '../../../data/firebase/auth_service.dart';
import 'auth_gate.dart';

class _AuthUiRuntimePolicy {
  const _AuthUiRuntimePolicy({
    required this.newLoginSignupEnabled,
    required this.disableOnWeb,
    required this.allowEmailPassword,
    required this.allowSignUp,
    required this.allowPasswordReset,
    required this.socialProviders,
    required this.loginTitle,
    required this.signupTitle,
    required this.loginSubtitle,
    required this.signupSubtitle,
    required this.loginTabLabel,
    required this.signupTabLabel,
    required this.loginButtonLabel,
    required this.signupButtonLabel,
    required this.forgotPasswordLabel,
    required this.otherWaysLabel,
  });

  final bool newLoginSignupEnabled;
  final bool disableOnWeb;
  final bool allowEmailPassword;
  final bool allowSignUp;
  final bool allowPasswordReset;
  final List<_FirebaseProvider> socialProviders;
  final String loginTitle;
  final String signupTitle;
  final String loginSubtitle;
  final String signupSubtitle;
  final String loginTabLabel;
  final String signupTabLabel;
  final String loginButtonLabel;
  final String signupButtonLabel;
  final String forgotPasswordLabel;
  final String otherWaysLabel;

  factory _AuthUiRuntimePolicy.fromMap(Map<String, dynamic> raw) {
    final labels = raw['labels'] is Map
        ? (raw['labels'] as Map)
            .map((key, value) => MapEntry(key.toString(), value))
        : const <String, dynamic>{};
    final methods = _stringList(raw['methods'], fallback: const <String>[
      'emailPassword',
      'signUp',
      'passwordReset',
      'google',
      'apple',
      'facebook'
    ])
        .map((value) => value.toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), ''))
        .toSet();
    final providers = <_FirebaseProvider>[
      if (methods.contains('apple') || methods.contains('applecom'))
        _FirebaseProvider.apple,
      if (methods.contains('google') || methods.contains('googlecom'))
        _FirebaseProvider.google,
      if (methods.contains('facebook') ||
          methods.contains('facebookcom') ||
          methods.contains('fb'))
        _FirebaseProvider.facebook,
    ];
    return _AuthUiRuntimePolicy(
      newLoginSignupEnabled:
          _bool(raw['newLoginSignupEnabled'], fallback: true),
      disableOnWeb: _bool(raw['disableOnWeb'], fallback: true),
      allowEmailPassword: _bool(raw['allowEmailPassword'],
          fallback:
              methods.contains('emailpassword') || methods.contains('email')),
      allowSignUp: _bool(raw['allowSignUp'],
          fallback: methods.contains('signup') || methods.contains('register')),
      allowPasswordReset: _bool(raw['allowPasswordReset'],
          fallback: methods.contains('passwordreset') ||
              methods.contains('forgotpassword')),
      socialProviders: providers,
      loginTitle: _label(labels, 'loginTitle', 'Welcome back'),
      signupTitle:
          _label(labels, 'signupTitle', 'Create your workspace account'),
      loginSubtitle: _label(labels, 'loginSubtitle',
          'Big goals grow one thoughtful step at a time. Let’s make progress together.'),
      signupSubtitle: _label(labels, 'signupSubtitle',
          'Use company email to request access or create the first admin account.'),
      loginTabLabel: _label(labels, 'loginTab', 'Login'),
      signupTabLabel: _label(labels, 'signupTab', 'Sign Up'),
      loginButtonLabel: _label(labels, 'loginButton', 'Login'),
      signupButtonLabel: _label(labels, 'signupButton', 'Create account'),
      forgotPasswordLabel: _label(labels, 'forgotPassword', 'Forgot password?'),
      otherWaysLabel: _label(labels, 'otherWays', 'Other ways to sign in'),
    );
  }

  static bool _bool(dynamic value, {required bool fallback}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final raw = value?.toString().trim().toLowerCase();
    if (raw == 'true' || raw == '1' || raw == 'yes') return true;
    if (raw == 'false' || raw == '0' || raw == 'no') return false;
    return fallback;
  }

  static String _label(
      Map<String, dynamic> labels, String key, String fallback) {
    final value = labels[key]?.toString().trim();
    return value == null || value.isEmpty ? fallback : value;
  }
}

List<String> _stringList(dynamic value, {required List<String> fallback}) {
  if (value is List)
    return value
        .map((item) => item.toString())
        .where((item) => item.trim().isNotEmpty)
        .toList();
  if (value is String && value.trim().isNotEmpty)
    return value
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  return fallback;
}

String? _platformLoginBackgroundAsset() {
  if (kIsWeb) return 'assets/images/login/login_web.png';
  return switch (defaultTargetPlatform) {
    TargetPlatform.windows => 'assets/images/login/login_windows.webp',
    TargetPlatform.android => 'assets/images/login/login_android.png',
    _ => null,
  };
}

class _LoginBackground extends StatelessWidget {
  const _LoginBackground();

  @override
  Widget build(BuildContext context) {
    final asset = _platformLoginBackgroundAsset();
    if (asset == null) {
      return const CustomPaint(painter: _GrowthBackdropPainter());
    }
    return Image.asset(asset, fit: BoxFit.cover);
  }
}

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authPolicy = _AuthUiRuntimePolicy.fromMap(
        ref.watch(workspaceProvider).mobileUiConfig.authUiPolicy);
    if (kIsWeb && authPolicy.disableOnWeb) return const _LegacyWebLoginScreen();
    if (!authPolicy.newLoginSignupEnabled) return const _LegacyWebLoginScreen();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F2EA),
      body: Stack(
        children: [
          const Positioned.fill(child: _LoginBackground()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.92),
                      borderRadius: BorderRadius.circular(34),
                      border: Border.all(color: const Color(0xFFD9DED2)),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x160F172A),
                            blurRadius: 36,
                            offset: Offset(0, 18))
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(34),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 880;
                          final hero = _LoginHero(compact: compact);
                          final form = _RoleLoginPanel(compact: compact);
                          if (compact) {
                            return Column(children: [hero, form]);
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 11, child: hero),
                              Expanded(flex: 10, child: form),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegacyWebLoginScreen extends StatelessWidget {
  const _LegacyWebLoginScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      body: Stack(
        children: [
          const Positioned.fill(child: _LoginBackground()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x120F172A),
                            blurRadius: 24,
                            offset: Offset(0, 12))
                      ],
                    ),
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(10, 18, 10, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _LegacyWebAuthHeader(),
                          _RoleLoginPanel(compact: true),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GrowthBackdropPainter extends CustomPainter {
  const _GrowthBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final chartWidth = size.width * .82;
    final chartLeft = (size.width - chartWidth) / 2;
    final baseline = size.height * .96;
    final maxBarHeight = math.min(size.height * .3, 250.0);
    final barWidth = chartWidth * .065;
    const growth = <double>[.16, .24, .32, .43, .58, .76];
    final bars = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..color = const Color(0x405F7F58)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path();

    for (var index = 0; index < growth.length; index++) {
      final x = chartLeft + chartWidth * (index + .5) / growth.length;
      final barHeight = maxBarHeight * growth[index];
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTWH(
            x - barWidth / 2, baseline - barHeight, barWidth, barHeight),
        const Radius.circular(8),
      );
      bars.color = const Color(0x145F7F58);
      canvas.drawRRect(bar, bars);
      final point = Offset(x, baseline - barHeight - 12);
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(path, line);
    final end = Offset(
      chartLeft + chartWidth * (growth.length - .5) / growth.length,
      baseline - maxBarHeight * growth.last - 12,
    );
    final arrow = Path()
      ..moveTo(end.dx - 12, end.dy + 2)
      ..lineTo(end.dx, end.dy)
      ..lineTo(end.dx - 2, end.dy + 12);
    canvas.drawPath(arrow, line);
  }

  @override
  bool shouldRepaint(covariant _GrowthBackdropPainter oldDelegate) => false;
}

class _LegacyWebAuthHeader extends StatelessWidget {
  const _LegacyWebAuthHeader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(22, 10, 22, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Project ',
                  style: TextStyle(
                    color: Color(0xFF0D174F),
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                  ),
                ),
                TextSpan(
                  text: 'Hub',
                  style: TextStyle(
                    color: Color(0xFF5514DB),
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Powered by ',
                  style: TextStyle(color: Color(0xFF0D174F), fontSize: 14),
                ),
                TextSpan(
                  text: 'Sync Pro',
                  style: TextStyle(
                    color: Color(0xFF5514DB),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 8),
          Text(
            'Web portal login',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppTheme.slate700,
                fontWeight: FontWeight.w800,
                fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _LoginHero extends StatelessWidget {
  const _LoginHero({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 430 : 720),
      padding: EdgeInsets.fromLTRB(compact ? 22 : 38, compact ? 22 : 36,
          compact ? 22 : 38, compact ? 26 : 36),
      decoration: const BoxDecoration(
        color: Color(0xFFF2F5EC),
        border: Border(right: BorderSide(color: Color(0xFFDDE4D5))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF5F7F58),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF5F7F58).withOpacity(.20),
                        blurRadius: 18,
                        offset: const Offset(0, 8))
                  ],
                ),
                child: const Icon(Icons.task_alt_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Project Management',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: AppTheme.navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 18),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 24 : 52),
          AspectRatio(
            aspectRatio: compact ? 1.55 : 1.25,
            child: const _ProjectWireframeCard(),
          ),
          const SizedBox(height: 28),
          Text(
            'Streamline Your Team\'s Perfect Project',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppTheme.navy,
                  fontSize: compact ? 28 : 34,
                  height: 1.04,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.2,
                ),
          ),
          const SizedBox(height: 12),
          Text(
            'Team setup, tasks, projects and progress stay connected with Firebase Auth and Firestore.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.slate700,
                height: 1.45,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: const [
              _HeroChip(
                  icon: Icons.verified_user_rounded, label: 'Secure login'),
              _HeroChip(icon: Icons.groups_rounded, label: 'Team roles'),
              _HeroChip(
                  icon: Icons.notifications_active_rounded,
                  label: 'Task alerts'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProjectWireframeCard extends StatelessWidget {
  const _ProjectWireframeCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.68),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFBECBB8), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: CustomPaint(
          painter: _ProjectWireframePainter(),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ProjectWireframePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final border = Paint()
      ..color = const Color(0xFF223423).withOpacity(.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final soft = Paint()
      ..color = const Color(0xFF5F7F58).withOpacity(.18)
      ..style = PaintingStyle.fill;
    final green = Paint()
      ..color = const Color(0xFF5F7F58)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    canvas.drawRect(rect, border);
    canvas.drawLine(rect.topLeft, rect.bottomRight,
        border..color = const Color(0xFF223423).withOpacity(.28));
    canvas.drawLine(rect.topRight, rect.bottomLeft, border);

    final center = Offset(size.width * .52, size.height * .55);
    canvas.drawCircle(center, math.min(size.width, size.height) * .11, soft);
    canvas.drawCircle(center, math.min(size.width, size.height) * .075,
        border..color = const Color(0xFF223423).withOpacity(.82));
    final check = Path()
      ..moveTo(center.dx - 12, center.dy)
      ..lineTo(center.dx - 3, center.dy + 9)
      ..lineTo(center.dx + 16, center.dy - 13);
    canvas.drawPath(check, green);

    final peoplePaint = Paint()
      ..color = const Color(0xFF111827).withOpacity(.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    _drawPerson(
        canvas, Offset(size.width * .52, size.height * .22), peoplePaint);
    _drawPerson(
        canvas, Offset(size.width * .22, size.height * .55), peoplePaint);

    final card = RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * .62, size.height * .42, size.width * .18,
            size.height * .20),
        const Radius.circular(2));
    canvas.drawRRect(
        card, border..color = const Color(0xFF223423).withOpacity(.80));
    canvas.drawLine(card.outerRect.topLeft, card.outerRect.bottomRight, border);
    canvas.drawLine(card.outerRect.topRight, card.outerRect.bottomLeft, border);

    final chart = Rect.fromLTWH(size.width * .55, size.height * .65,
        size.width * .33, size.height * .16);
    canvas.drawRRect(
        RRect.fromRectAndRadius(chart, const Radius.circular(4)), border);
    final path = Path()
      ..moveTo(chart.left + 18, chart.bottom - 18)
      ..lineTo(chart.left + 55, chart.bottom - 28)
      ..lineTo(chart.left + 82, chart.bottom - 26)
      ..lineTo(chart.left + 110, chart.top + 26)
      ..lineTo(chart.right - 18, chart.top + 20);
    canvas.drawPath(path, green..strokeWidth = 2.2);
  }

  void _drawPerson(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(center.translate(0, -18), 9, paint);
    final path = Path()
      ..moveTo(center.dx - 22, center.dy + 12)
      ..quadraticBezierTo(
          center.dx, center.dy - 10, center.dx + 22, center.dy + 12);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.70),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD4DDCD)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF5F7F58)),
          const SizedBox(width: 7),
          Text(label,
              style: const TextStyle(
                  color: AppTheme.navy,
                  fontWeight: FontWeight.w900,
                  fontSize: 12)),
        ],
      ),
    );
  }
}

class _RoleLoginPanel extends ConsumerWidget {
  const _RoleLoginPanel({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (AppConfig.useFirebase) {
      return _FirebaseLoginPanel(
        compact: compact,
        policy: _AuthUiRuntimePolicy.fromMap(
            ref.watch(workspaceProvider).mobileUiConfig.authUiPolicy),
      );
    }

    final state = ref.watch(workspaceProvider);
    final demoUsers = DemoData.demoUsers
        .where((user) => state.isPortalPostActive(user.role))
        .toList();
    return Padding(
      padding: EdgeInsets.all(compact ? 22 : 34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _AuthModeHeader(loginLabel: 'Login', signupLabel: 'Sign Up'),
          const SizedBox(height: 20),
          Text('Choose demo login',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          Text('Active roles: ${demoUsers.length}/${DemoData.demoUsers.length}',
              style: const TextStyle(
                  color: AppTheme.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          TextFormField(
            initialValue: 'select-role@company.demo',
            decoration: const InputDecoration(
                labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
            readOnly: true,
          ),
          const SizedBox(height: 12),
          const TextField(
            obscureText: true,
            readOnly: true,
            decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
                hintText: 'demo123'),
          ),
          const SizedBox(height: 18),
          _SocialAuthRow(
            enabled: false,
            providers: const <_FirebaseProvider>[
              _FirebaseProvider.apple,
              _FirebaseProvider.google,
              _FirebaseProvider.facebook
            ],
            onProvider: (_) {},
          ),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: demoUsers.length,
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: compact ? 230 : 250,
              mainAxisExtent: 104,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemBuilder: (context, index) {
              final user = demoUsers[index];
              return _RoleLoginCard(
                name: user.displayName,
                email: user.email,
                role: user.role.shortLabel,
                description: user.role.department,
                color: user.role.color,
                onTap: () {
                  ref.read(workspaceProvider.notifier).selectDemoUser(user.uid);
                  ref.read(demoLoggedInProvider.notifier).state = true;
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FirebaseLoginPanel extends ConsumerStatefulWidget {
  const _FirebaseLoginPanel({required this.compact, required this.policy});

  final bool compact;
  final _AuthUiRuntimePolicy policy;

  @override
  ConsumerState<_FirebaseLoginPanel> createState() =>
      _FirebaseLoginPanelState();
}

class _FirebaseLoginPanelState extends ConsumerState<_FirebaseLoginPanel> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registerMode = false;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.policy;
    if (_registerMode && !policy.allowSignUp) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _registerMode = false);
      });
    }

    return Padding(
      padding: EdgeInsets.all(widget.compact ? 22 : 34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (policy.allowSignUp)
            _AuthModeHeader(
              loginLabel: policy.loginTabLabel,
              signupLabel: policy.signupTabLabel,
              signupSelected: _registerMode,
              onLoginTap: _registerMode && !_loading
                  ? () => setState(() => _registerMode = false)
                  : null,
              onSignupTap: !_registerMode && !_loading
                  ? () => setState(() => _registerMode = true)
                  : null,
            ),
          if (policy.allowSignUp) const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, .08),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              _registerMode ? policy.signupTitle : policy.loginTitle,
              key: ValueKey<bool>(_registerMode),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, .06),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              _registerMode ? policy.signupSubtitle : policy.loginSubtitle,
              key: ValueKey<bool>(_registerMode),
              style: const TextStyle(
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w700,
                  height: 1.35),
            ),
          ),
          const SizedBox(height: 22),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => SizeTransition(
              axisAlignment: -1,
              sizeFactor: animation,
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: _registerMode
                ? Padding(
                    key: const ValueKey<String>('signup-name-field'),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline_rounded)),
                    ),
                  )
                : const SizedBox(
                    key: ValueKey<String>('login-name-field-hidden'),
                    width: double.infinity,
                    height: 0,
                  ),
          ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
                labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            onSubmitted: (_) {
              if (!_loading) _submit();
            },
            decoration: const InputDecoration(
                labelText: 'Password',
                prefixIcon: Icon(Icons.lock_outline_rounded)),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: _loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      _registerMode
                          ? Icons.person_add_alt_1_rounded
                          : Icons.login_rounded,
                      key: ValueKey<bool>(_registerMode),
                    ),
                  ),
            label: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, .1),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: Text(
                _registerMode
                    ? policy.signupButtonLabel
                    : policy.loginButtonLabel,
                key: ValueKey<bool>(_registerMode),
              ),
            ),
          ),
          if (policy.socialProviders.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(policy.otherWaysLabel,
                      style: const TextStyle(
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 14),
            _SocialAuthRow(
              enabled: !_loading,
              providers: policy.socialProviders,
              onProvider: _oauth,
            ),
          ],
          if (policy.allowPasswordReset) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _loading ? null : _resetPassword,
              icon: const Icon(Icons.password_rounded),
              label: Text(policy.forgotPasswordLabel),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Enter a valid email and at least 6 characters password.')));
      return;
    }
    setState(() => _loading = true);
    try {
      final auth = ref.read(authServiceProvider);
      if (_registerMode) {
        if (!widget.policy.allowSignUp) {
          throw Exception('Sign up is disabled by the active auth UI policy.');
        }
        await auth.signUpEmailPassword(
          email: email,
          password: password,
          displayName: _name.text.trim().isEmpty
              ? email.split('@').first
              : _name.text.trim(),
        );
      } else {
        await auth.signInEmailPassword(email: email, password: password);
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AuthService.friendlyAuthError(error))));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _oauth(_FirebaseProvider provider) async {
    setState(() => _loading = true);
    try {
      final auth = ref.read(authServiceProvider);
      await auth.signInWithProviderId(provider.name);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Provider sign-in failed. ${AuthService.friendlyAuthError(error)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter email first.')));
      return;
    }
    try {
      await ref.read(authServiceProvider).sendPasswordResetEmail(email);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password reset email sent.')));
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AuthService.friendlyAuthError(error))));
    }
  }
}

enum _FirebaseProvider { google, apple, facebook }

class _AuthModeHeader extends StatelessWidget {
  const _AuthModeHeader({
    required this.loginLabel,
    required this.signupLabel,
    this.signupSelected = false,
    this.onLoginTap,
    this.onSignupTap,
  });

  final String loginLabel;
  final String signupLabel;
  final bool signupSelected;
  final VoidCallback? onLoginTap;
  final VoidCallback? onSignupTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5EC),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD8E1D1)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment:
                  signupSelected ? Alignment.centerRight : Alignment.centerLeft,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeInOutCubic,
              child: FractionallySizedBox(
                widthFactor: .5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6D8B64), Color(0xFF55764E)],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x245F7F58),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _AuthModePill(
                  label: loginLabel,
                  active: !signupSelected,
                  onTap: onLoginTap,
                ),
              ),
              Expanded(
                child: _AuthModePill(
                  label: signupLabel,
                  active: signupSelected,
                  onTap: onSignupTap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AuthModePill extends StatelessWidget {
  const _AuthModePill(
      {required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: SizedBox.expand(
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeInOut,
            style: TextStyle(
              color: active ? Colors.white : AppTheme.slate700,
              fontWeight: FontWeight.w900,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: child,
              ),
              child: Text(
                label,
                key: ValueKey<String>(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialAuthRow extends StatelessWidget {
  const _SocialAuthRow(
      {required this.enabled,
      required this.providers,
      required this.onProvider});

  final bool enabled;
  final List<_FirebaseProvider> providers;
  final ValueChanged<_FirebaseProvider> onProvider;

  @override
  Widget build(BuildContext context) {
    if (providers.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: providers.asMap().entries.expand((entry) sync* {
        if (entry.key > 0) yield const SizedBox(width: 12);
        final provider = entry.value;
        yield switch (provider) {
          _FirebaseProvider.apple => _SocialAuthButton(
              label: 'Apple',
              icon: Icons.apple_rounded,
              enabled: enabled,
              onTap: () => onProvider(provider)),
          _FirebaseProvider.google => _SocialAuthButton(
              label: 'Google',
              textIcon: 'G',
              enabled: enabled,
              onTap: () => onProvider(provider)),
          _FirebaseProvider.facebook => _SocialAuthButton(
              label: 'Facebook',
              textIcon: 'f',
              enabled: enabled,
              onTap: () => onProvider(provider)),
        };
      }).toList(),
    );
  }
}

class _SocialAuthButton extends StatelessWidget {
  const _SocialAuthButton(
      {required this.label,
      required this.enabled,
      required this.onTap,
      this.icon,
      this.textIcon});

  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final IconData? icon;
  final String? textIcon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: enabled ? 1 : .42,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFD8E1D1)),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x0F0F172A),
                    blurRadius: 14,
                    offset: Offset(0, 6))
              ],
            ),
            child: icon != null
                ? Icon(icon, color: AppTheme.navy)
                : Text(textIcon ?? '?',
                    style: const TextStyle(
                        color: AppTheme.navy,
                        fontWeight: FontWeight.w900,
                        fontSize: 20)),
          ),
        ),
      ),
    );
  }
}

class _RoleLoginCard extends StatelessWidget {
  const _RoleLoginCard({
    required this.name,
    required this.email,
    required this.role,
    required this.description,
    required this.color,
    required this.onTap,
  });

  final String name;
  final String email;
  final String role;
  final String description;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFBF8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFD8E1D1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                    radius: 17,
                    backgroundColor: color,
                    child: Text(role.characters.first,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w900))),
                const SizedBox(width: 9),
                Expanded(
                    child: Text(role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900))),
              ],
            ),
            const Spacer(),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w900, color: AppTheme.navy)),
            const SizedBox(height: 2),
            Text(description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
