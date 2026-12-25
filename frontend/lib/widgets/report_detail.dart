import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import 'city_map.dart';
import 'common.dart';
import 'milestone.dart';
import 'report_list.dart';

/// Opens a report in a panel from the right. Completes when it closes.
Future<void> showReport(BuildContext context, Report report) => showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close report',
      barrierColor: Colors.black45,
      transitionDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero)
            .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
      pageBuilder: (context, _, _) => Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: min(560, MediaQuery.sizeOf(context).width),
          // Its own messenger, so messages do not also show on the page behind.
          child: ScaffoldMessenger(child: ReportDetail(report: report)),
        ),
      ),
    );

class ReportDetail extends StatefulWidget {
  const ReportDetail({super.key, required this.report});
  final Report report;

  @override
  State<ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<ReportDetail> {
  late Report _report = widget.report;
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<Report> Function(ReportService) action, String done) async {
    setState(() => (_busy = true, _error = null));
    try {
      final updated = await action(ReportService(context.read<AuthProvider>().apiService));
      if (!mounted) return;
      setState(() => _report = updated);
      toast(context, done);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resolve() async {
    final note = await showDialog<String>(context: context, builder: (_) => const _ResolveDialog());
    if (note != null) await _run((s) => s.resolve(_report.issueNumber, note), 'Marked as fixed');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = _report;
    final point = LatLng(r.latitude, r.longitude);
    final canWork = context.read<AuthProvider>().role == 'authority' && !r.isResolved;
    const space = SizedBox(height: 28);

    Widget heading(String label) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Semantics(header: true, child: Text(label, style: text.titleMedium)),
        );

    return Scaffold(
      backgroundColor: AppColors.stone,
      appBar: AppBar(
        backgroundColor: AppColors.stone,
        surfaceTintColor: Colors.transparent,
        shape: const Border(bottom: BorderSide(color: AppColors.kerb)),
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
        title: Text(r.issueNumber, style: text.titleMedium),
      ),
      bottomNavigationBar: canWork
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.all(Gap.m),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.kerb))),
                child: Row(children: [
                  if (r.stage == Stage.reported) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _run((s) => s.startWork(r.issueNumber), 'Work started'),
                        child: const Text('Start work'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: BusyButton(
                      style: AppTheme.paintButton,
                      label: 'Mark as fixed',
                      busyLabel: 'Saving',
                      busy: _busy,
                      onPressed: _resolve,
                    ),
                  ),
                ]),
              ),
            )
          : null,
      body: ListView(padding: EdgeInsets.zero, children: [
        if (r.imageUrl != null)
          Semantics(
            button: true,
            label: 'Enlarge photo',
            child: InkWell(
              onTap: () => showDialog(
                context: context,
                builder: (context) => Dialog(
                  clipBehavior: Clip.antiAlias,
                  child: Stack(alignment: Alignment.topRight, children: [
                    InteractiveViewer(child: Image.network(r.imageUrl!)),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: IconButton.filled(
                        tooltip: 'Close photo',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ]),
                ),
              ),
              child: ReportPhoto(r.imageUrl!, height: 260, width: double.infinity),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: Gap.m)],
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Milestone.report(r.priorityScore, r.severity, width: 84, resolved: r.isResolved),
              const SizedBox(width: 18),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.title, style: text.titleLarge),
                  const SizedBox(height: 3),
                  Text(r.area, style: text.bodyMedium),
                  const SizedBox(height: 10),
                  Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    SeverityTag(r.severity),
                    if (r.supporters > 0)
                      Text('${plural(r.supporters, 'other person', 'other people')} confirmed it', style: text.labelMedium),
                  ]),
                ]),
              ),
            ]),
            if (r.description != null) ...[
              const SizedBox(height: 18),
              Text(r.description!, style: text.bodyLarge),
            ],
            space,
            heading('Progress'),
            _Progress(report: r),
            space,
            heading('Why it is ${r.severity.label.toLowerCase()} severity'),
            for (final reason in r.severityReasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7, right: 10),
                    child: Container(width: 7, height: 7, color: r.severity.color),
                  ),
                  Expanded(child: Text(reason, style: text.bodyMedium)),
                ]),
              ),
            for (final d in r.detections)
              Text('${IssueKind.of(d.issueType).label}: ${d.origin}', style: text.bodySmall),
            space,
            heading('How priority ${r.priorityScore} was worked out'),
            for (final p in r.priorityReasons) _ScoreRow(p),
            space,
            heading('Location'),
            SizedBox(
              height: 190,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.control),
                child: CityMap(center: point, zoom: 15, interactive: false, layers: [
                  MarkerLayer(markers: [pinAt(point)]),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            SelectableText('${r.latitude.toStringAsFixed(5)}, ${r.longitude.toStringAsFixed(5)}', style: text.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.report});
  final Report report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final format = DateFormat('d MMM, h:mm a');
    final r = report;
    final steps = [
      ('Reported', r.createdAt, null),
      // Some reports are fixed without anyone recording the start.
      if (r.startedAt != null || !r.isResolved) ('Work started', r.startedAt, null),
      ('Fixed', r.resolvedAt, r.resolutionNote),
    ];
    return Column(children: [
      for (final (i, (label, date, note)) in steps.indexed)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Icon(date == null ? Icons.radio_button_unchecked : Icons.check_circle_rounded,
                  size: 21, color: date == null ? AppColors.gravel : AppColors.board),
              if (i < steps.length - 1)
                Expanded(child: Container(width: 2, color: steps[i + 1].$2 == null ? AppColors.kerb : AppColors.board)),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(label, style: date == null ? text.bodyMedium?.copyWith(color: AppColors.gravel) : text.titleSmall),
                    ),
                    Text(date == null ? 'Not yet' : format.format(date), style: text.bodySmall),
                  ]),
                  if (note != null) Text(note, style: text.bodyMedium),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow(this.part);
  final ScorePart part;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(part.label, style: text.bodyMedium)),
          Text('${part.points} of ${part.max}', style: text.labelMedium),
        ]),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: part.points / part.max,
          minHeight: 6,
          backgroundColor: AppColors.concrete,
          borderRadius: BorderRadius.circular(3),
        ),
      ]),
    );
  }
}

class _ResolveDialog extends StatefulWidget {
  const _ResolveDialog();

  @override
  State<_ResolveDialog> createState() => _ResolveDialogState();
}

class _ResolveDialogState extends State<_ResolveDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Mark as fixed?'),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Everyone who reported it will see this. It cannot be undone.'),
            const SizedBox(height: Gap.m),
            TextField(
              controller: _note,
              autofocus: true,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'What was done (optional)', alignLabelWithHint: true),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, _note.text), child: const Text('Mark as fixed')),
        ],
      );
}
