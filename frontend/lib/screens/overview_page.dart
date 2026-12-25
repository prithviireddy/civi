import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/analytics.dart';
import '../providers/auth_provider.dart';
import '../services/analytics_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bars.dart';
import '../widgets/common.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) => PageBody(
        title: 'Overview',
        subtitle: 'How the city is doing right now',
        children: [
          Loader<AnalyticsSummary>(
            load: () => AnalyticsService(context.read<AuthProvider>().apiService).getAnalytics(),
            builder: (context, data, _) => data.totalReports == 0
                ? const Notice(
                    icon: Icons.bar_chart_rounded,
                    title: 'No reports yet',
                    message: 'Numbers and charts appear after the first report is sent.',
                  )
                : _Charts(data),
          ),
        ],
      );
}

class _Charts extends StatelessWidget {
  const _Charts(this.data);
  final AnalyticsSummary data;

  @override
  Widget build(BuildContext context) {
    final day = DateFormat('d MMM');
    final areas = data.topAreas.entries.take(5);
    final hours = data.averageResolutionHours;
    final wide = isWide(context);

    Widget pair(Widget a, Widget b) => wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            const SizedBox(width: Gap.m),
            Expanded(child: b),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: Gap.m), b]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
        child: Wrap(spacing: 48, runSpacing: 20, children: [
          _Figure('${data.pendingCount}', 'open'),
          _Figure('${data.inProgressCount}', 'being worked on'),
          _Figure('${data.resolvedCount}', 'fixed'),
          _Figure(
            hours == null ? 'None yet' : hours < 48 ? '${hours.round()} h' : '${(hours / 24).round()} days',
            'average time to fix',
          ),
        ]),
      ),
      const SizedBox(height: Gap.m),
      pair(
        Panel(
          title: 'New reports, last 14 days',
          child: Columns([for (final d in data.daily) Bar(day.format(d.date), d.count)]),
        ),
        Panel(
          title: 'Open reports by severity',
          child: BarList(
            [for (final s in Severity.values.reversed) Bar(s.label, data.severity[s.name] ?? 0, color: s.color)],
            empty: 'No open reports',
          ),
        ),
      ),
      const SizedBox(height: Gap.m),
      pair(
        Panel(
          title: 'Most common problems',
          child: BarList([for (final e in data.topIssues.entries.take(5)) Bar(IssueKind.of(e.key).label, e.value)]),
        ),
        Panel(title: 'Areas with the most reports', child: BarList([for (final e in areas) Bar(e.key, e.value)])),
      ),
      const SizedBox(height: Gap.m),
      Panel(
        title: 'When people report',
        child: Columns(
          height: 120,
          [for (final t in const ['Morning', 'Afternoon', 'Evening', 'Night']) Bar(t, data.timeOfDay[t] ?? 0)],
        ),
      ),
    ]);
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: text.headlineMedium),
        Text(label, style: text.bodyMedium?.copyWith(color: AppColors.gravel)),
      ]),
    );
  }
}
