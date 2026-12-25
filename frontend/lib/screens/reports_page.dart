import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/report_detail.dart';
import '../widgets/report_list.dart';

/// Searchable list of reports. Each role supplies its own source and wording.
class ReportsPage extends StatefulWidget {
  const ReportsPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.load,
    required this.emptyTitle,
    required this.emptyMessage,
    this.emptyAction,
    this.onEmptyAction,
    this.sortable = false,
  });
  final String title, subtitle, emptyTitle, emptyMessage;
  final Future<List<Report>> Function(ReportService) load;
  final String? emptyAction;
  final VoidCallback? onEmptyAction;
  final bool sortable;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String _query = '';
  bool? _resolved = false; // null shows everything
  Severity? _severity;
  bool _byPriority = true;

  @override
  Widget build(BuildContext context) => PageBody(
        title: widget.title,
        subtitle: widget.subtitle,
        children: [
          Loader<List<Report>>(
            load: () => widget.load(ReportService(context.read<AuthProvider>().apiService)),
            builder: _buildList,
          ),
        ],
      );

  Widget _buildList(BuildContext context, List<Report> all, VoidCallback reload) {
    if (all.isEmpty) {
      return Notice(
        icon: Icons.assignment_outlined,
        title: widget.emptyTitle,
        message: widget.emptyMessage,
        actionLabel: widget.emptyAction,
        onAction: widget.onEmptyAction,
      );
    }
    final shown = all
        .where((r) => _resolved == null || r.isResolved == _resolved)
        .where((r) => _severity == null || r.severity == _severity)
        .where((r) => r.matches(_query))
        .toList();
    if (widget.sortable) {
      shown.sort((a, b) => _byPriority ? b.priorityScore.compareTo(a.priorityScore) : b.createdAt.compareTo(a.createdAt));
    }
    final open = all.where((r) => !r.isResolved).length;

    Widget stageChip(String label, bool? value) =>
        ChoiceChip(label: Text(label), selected: _resolved == value, onSelected: (_) => setState(() => _resolved = value));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        decoration: const InputDecoration(
          labelText: 'Search by number, problem or area',
          prefixIcon: Icon(Icons.search_rounded),
        ),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        stageChip('Open ($open)', false),
        stageChip('Fixed (${all.length - open})', true),
        stageChip('All (${all.length})', null),
        const SizedBox(width: 4),
        DropdownMenu<Severity?>(
          width: 178,
          label: const Text('Severity'),
          initialSelection: _severity,
          requestFocusOnTap: false,
          onSelected: (v) => setState(() => _severity = v),
          dropdownMenuEntries: [
            const DropdownMenuEntry(value: null, label: 'Any severity'),
            for (final s in Severity.values.reversed) DropdownMenuEntry(value: s, label: s.label),
          ],
        ),
        if (widget.sortable)
          DropdownMenu<bool>(
            width: 178,
            label: const Text('Sort by'),
            initialSelection: _byPriority,
            requestFocusOnTap: false,
            onSelected: (v) => setState(() => _byPriority = v ?? true),
            dropdownMenuEntries: const [
              DropdownMenuEntry(value: true, label: 'Priority'),
              DropdownMenuEntry(value: false, label: 'Newest'),
            ],
          ),
      ]),
      const SizedBox(height: Gap.m),
      if (shown.isEmpty)
        const Notice(
          icon: Icons.filter_alt_off_outlined,
          title: 'No reports match',
          message: 'Change the filters or search for something else.',
        )
      else
        ReportList(
          reports: shown,
          onOpen: (r) async {
            await showReport(context, r);
            reload();
          },
        ),
    ]);
  }
}
