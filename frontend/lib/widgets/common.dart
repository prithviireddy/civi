import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

/// White surface that groups related content.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.title, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final String? title;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.stone,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.panel),
          side: const BorderSide(color: AppColors.kerb),
        ),
        child: Padding(
          padding: padding,
          child: title == null
              ? child
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(title!, style: Theme.of(context).textTheme.titleMedium)),
                  const SizedBox(height: Gap.m),
                  child,
                ]),
        ),
      );
}

/// Scrolling page with a heading and a comfortable maximum width.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, required this.children, this.subtitle, this.action, this.maxWidth = 1120});
  final String title;
  final String? subtitle;
  final Widget? action;
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final edge = isWide(context) ? Gap.xl : Gap.m;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(edge, isWide(context) ? 36 : 20, edge, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(title, style: text.headlineMedium)),
                  if (subtitle != null) ...[
                    const SizedBox(height: Gap.xs),
                    Text(subtitle!, style: text.bodyMedium?.copyWith(color: AppColors.gravel)),
                  ],
                ]),
              ),
              ?action,
            ]),
            const SizedBox(height: Gap.l),
            ...children,
          ]),
        ),
      ),
    );
  }
}

/// Icon, message and an optional way forward. Used for empty and error states.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 36, color: AppColors.board),
            const SizedBox(height: Gap.m),
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: Gap.xs),
            Text(message, style: text.bodyMedium, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ]),
        ),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.dangerTint,
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(color: AppColors.danger),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 21),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: Theme.of(context).textTheme.bodyMedium)),
          ]),
        ),
      );
}

/// Loads data and shows the loading, error and loaded states.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Old data stays on screen while a reload is running.
  Future<void> _load() async {
    try {
      final data = await widget.load();
      if (mounted) setState(() => (_data = data, _error = null));
    } catch (e) {
      if (mounted) setState(() => (_error = e, _data = null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data != null) return widget.builder(context, data, _load);
    if (_error != null) {
      return Notice(
        icon: Icons.cloud_off_rounded,
        title: 'This did not load',
        message: friendlyError(_error!),
        actionLabel: 'Try again',
        onAction: () {
          setState(() => _error = null);
          _load();
        },
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 72),
      child: Center(child: CircularProgressIndicator(semanticsLabel: 'Loading')),
    );
  }
}

/// Filled button that shows progress and ignores repeat taps.
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busyLabel, required this.busy, required this.onPressed, this.style, this.icon});
  final String label;
  final String busyLabel;
  final bool busy;
  final VoidCallback? onPressed;
  final ButtonStyle? style;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilledButton(
        style: style,
        onPressed: busy ? null : onPressed,
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (busy)
            const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.gravel))
          else if (icon != null)
            Icon(icon, size: 21),
          if (busy || icon != null) const SizedBox(width: 10),
          Flexible(child: Text(busy ? busyLabel : label, textAlign: TextAlign.center)),
        ]),
      );
}

class SeverityTag extends StatelessWidget {
  const SeverityTag(this.severity, {super.key});
  final Severity severity;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: severity.color, borderRadius: BorderRadius.circular(5)),
        child: Text(severity.label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: severity.onColor)),
      );
}

class StageLabel extends StatelessWidget {
  const StageLabel(this.stage, {super.key});
  final Stage stage;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(stage.icon, size: 17, color: stage.color),
        const SizedBox(width: 5),
        Text(stage.label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: stage.color)),
      ]);
}

void toast(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : many ?? '${one}s'}';

String timeAgo(DateTime when) {
  final d = DateTime.now().difference(when);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${plural(d.inMinutes, 'minute')} ago';
  if (d.inDays < 1) return '${plural(d.inHours, 'hour')} ago';
  return '${plural(d.inDays, 'day')} ago';
}
