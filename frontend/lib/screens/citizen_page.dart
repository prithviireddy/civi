import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/report_detail.dart';
import '../widgets/report_list.dart';

class CitizenPage extends StatelessWidget {
  const CitizenPage({super.key, required this.onReport, required this.onSeeAll});
  final void Function([String? category]) onReport;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final auth = context.read<AuthProvider>();
    final edge = isWide(context) ? Gap.xl : Gap.m;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(edge, isWide(context) ? 36 : 16, edge, 48),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _SignBoard(onReport: onReport),
            const SizedBox(height: 36),
            Row(children: [
              Expanded(child: Semantics(header: true, child: Text('Your latest reports', style: text.titleLarge))),
              TextButton(onPressed: onSeeAll, child: const Text('See all')),
            ]),
            const SizedBox(height: Gap.s),
            Loader<List<Report>>(
              load: () => ReportService(auth.apiService).mine(),
              builder: (context, reports, reload) => reports.isEmpty
                  ? const Notice(
                      icon: Icons.signpost_outlined,
                      title: 'Nothing reported yet',
                      message: 'Your reports will show here, with each step until they are fixed.',
                    )
                  : ReportList(
                      reports: reports.take(3).toList(),
                      onOpen: (r) async {
                        await showReport(context, r);
                        reload();
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Styled like an overhead highway sign: green board, white inner line.
class _SignBoard extends StatelessWidget {
  const _SignBoard({required this.onReport});
  final void Function([String? category]) onReport;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final wide = isWide(context);
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(color: AppColors.board, borderRadius: BorderRadius.circular(18)),
      child: Container(
        padding: EdgeInsets.all(wide ? 32 : 20),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white, width: 2.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            header: true,
            child: Text('What needs fixing on your street?',
                style: (wide ? text.displaySmall : text.headlineMedium)?.copyWith(color: Colors.white)),
          ),
          const SizedBox(height: Gap.l),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final kind in IssueKind.all)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white, width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: text.titleSmall,
                ),
                onPressed: () => onReport(kind.id),
                icon: Icon(kind.icon, size: 21),
                label: Text(kind.label),
              ),
          ]),
          const SizedBox(height: Gap.l),
          SizedBox(
            width: wide ? null : double.infinity,
            child: FilledButton.icon(
              style: AppTheme.paintButton,
              onPressed: onReport.call,
              icon: const Icon(Icons.add_a_photo_rounded, size: 21),
              label: const Text('Report a problem'),
            ),
          ),
        ]),
      ),
    );
  }
}
