import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_shell.dart';
import '../widgets/common.dart';
import '../widgets/milestone.dart';

/// Log in and create an account.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _joining = false;
  bool _hidden = true;
  String _role = 'citizen';

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;
    if (_joining) {
      await auth.register(
        email: _email.text.trim(),
        password: _password.text,
        fullName: _name.text.trim(),
        role: _role,
        staffCode: _role == 'citizen' ? null : _code.text.trim(),
      );
    } else {
      await auth.login(email: _email.text.trim(), password: _password.text);
    }
  }

  void _switchMode() {
    context.read<AuthProvider>().clearError();
    _form.currentState?.reset();
    setState(() => _joining = !_joining);
  }

  @override
  Widget build(BuildContext context) {
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: _buildForm(context)),
      ),
    );
    return Scaffold(
      body: isWide(context)
          ? Row(children: [const Expanded(flex: 11, child: RoadScene()), Expanded(flex: 10, child: form)])
          : Column(children: [
              const SizedBox(height: 190, width: double.infinity, child: RoadScene(compact: true)),
              Expanded(child: form),
            ]),
    );
  }

  Widget _buildForm(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final text = Theme.of(context).textTheme;
    const space = SizedBox(height: Gap.m);
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(_joining ? 'Create your account' : 'Log in', style: text.headlineMedium)),
          const SizedBox(height: Gap.l),
          if (_joining) ...[
            SegmentedButton<String>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                minimumSize: const Size(0, 48),
                selectedBackgroundColor: AppColors.board,
                selectedForegroundColor: Colors.white,
                backgroundColor: AppColors.stone,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
                textStyle: text.labelMedium,
              ),
              segments: const [
                ButtonSegment(value: 'citizen', label: Text('Citizen')),
                ButtonSegment(value: 'authority', label: Text('Authority')),
                ButtonSegment(value: 'admin', label: Text('Admin')),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            const SizedBox(height: Gap.s),
            Text(
              switch (_role) {
                'authority' => 'For municipal teams who fix problems.',
                'admin' => 'For staff who oversee every report.',
                _ => 'For anyone who wants to report a problem.',
              },
              style: text.bodySmall,
            ),
            space,
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Full name'),
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              validator: (v) => v!.trim().isEmpty ? 'Enter your name' : null,
            ),
            space,
          ],
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'Email'),
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            validator: (v) =>
                RegExp(r'^\S+@\S+\.\S+$').hasMatch(v!.trim()) ? null : 'Enter an email like name@example.com',
          ),
          space,
          TextFormField(
            controller: _password,
            obscureText: _hidden,
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: _joining ? 'At least 6 characters' : null,
              suffixIcon: IconButton(
                tooltip: _hidden ? 'Show password' : 'Hide password',
                icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
            autofillHints: [_joining ? AutofillHints.newPassword : AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            validator: (v) {
              if (v!.isEmpty) return 'Enter your password';
              return _joining && v.length < 6 ? 'Use at least 6 characters' : null;
            },
          ),
          if (_joining && _role != 'citizen') ...[
            space,
            TextFormField(
              controller: _code,
              decoration: const InputDecoration(labelText: 'Staff code', helperText: 'Ask your CivicSafe administrator'),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) => v!.trim().isEmpty ? 'Enter your staff code' : null,
            ),
          ],
          if (auth.error != null) ...[space, ErrorBanner(auth.error!)],
          const SizedBox(height: Gap.l),
          BusyButton(
            style: AppTheme.paintButton,
            label: _joining ? 'Create account' : 'Log in',
            busyLabel: _joining ? 'Creating your account' : 'Logging in',
            busy: auth.isLoading,
            onPressed: _submit,
          ),
          const SizedBox(height: Gap.s),
          TextButton(
            onPressed: auth.isLoading ? null : _switchMode,
            child: Text(_joining ? 'I already have an account' : 'Create an account'),
          ),
        ]),
      ),
    );
  }
}

/// A road running to the horizon past a kilometre stone.
class RoadScene extends StatelessWidget {
  const RoadScene({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ClipRect(
      child: CustomPaint(
        painter: _RoadPainter(horizon: compact ? 0.68 : 0.5),
        child: LayoutBuilder(
          builder: (context, box) => Stack(children: [
            Positioned(
              left: compact ? 24 : 48,
              top: compact ? 30 : 44,
              right: compact ? 150 : 48,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Brand(),
                SizedBox(height: compact ? 14 : 36),
                Text(
                  'Report a broken street. See it get fixed.',
                  style: (compact ? text.titleMedium : text.displaySmall)?.copyWith(color: Colors.white),
                ),
              ]),
            ),
            Positioned(
              right: compact ? 28 : box.maxWidth * 0.06,
              bottom: compact ? 10 : box.maxHeight * 0.07,
              child: ExcludeSemantics(
                child: Milestone(text: '0', caption: 'potholes', cap: AppColors.paint, width: compact ? 92 : 168),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.horizon});
  final double horizon;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, horizon = h * this.horizon;
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.board);
    // Low rocky hills, like the edge of Hyderabad.
    final hills = Path()
      ..moveTo(0, horizon)
      ..quadraticBezierTo(w * 0.12, horizon - h * 0.09, w * 0.27, horizon - h * 0.015)
      ..quadraticBezierTo(w * 0.42, horizon - h * 0.12, w * 0.62, horizon - h * 0.02)
      ..quadraticBezierTo(w * 0.82, horizon - h * 0.1, w, horizon - h * 0.03)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hills, Paint()..color = AppColors.boardDeep);

    double y(double t) => horizon + (h - horizon) * t;
    double centre(double t) => w * (0.5 - 0.16 * t);
    double half(double t) => w * (0.012 + 0.36 * t);
    Path strip(double from, double to, double a, double b) => Path()
      ..moveTo(centre(from) + half(from) * a, y(from))
      ..lineTo(centre(from) + half(from) * b, y(from))
      ..lineTo(centre(to) + half(to) * b, y(to))
      ..lineTo(centre(to) + half(to) * a, y(to))
      ..close();

    canvas.drawPath(strip(0, 1, -1, 1), Paint()..color = AppColors.tar);
    final white = Paint()..color = const Color(0xFFDDE5E3);
    canvas.drawPath(strip(0, 1, -0.93, -0.89), white);
    canvas.drawPath(strip(0, 1, 0.89, 0.93), white);
    final yellow = Paint()..color = AppColors.paint;
    for (var t = 0.04; t < 1; t *= 1.62) {
      canvas.drawPath(strip(t, (t * 1.3).clamp(0, 1), -0.028, 0.028), yellow);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.horizon != horizon;
}
