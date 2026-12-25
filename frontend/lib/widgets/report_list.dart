import 'package:flutter/material.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'milestone.dart';

/// Reports as rows in one panel.
class ReportList extends StatelessWidget {
  const ReportList({super.key, required this.reports, required this.onOpen});
  final List<Report> reports;
  final ValueChanged<Report> onOpen;

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (i, r) in reports.indexed) ...[
            if (i > 0) const Divider(),
            _ReportRow(report: r, onTap: () => onOpen(r)),
          ],
        ]),
      );
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.report, required this.onTap});
  final Report report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = report;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Milestone.report(r.priorityScore, r.severity, resolved: r.isResolved),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.title, style: text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(r.area, style: text.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 7),
              Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (!r.isResolved) SeverityTag(r.severity),
                StageLabel(r.stage),
                Text('${r.issueNumber}, ${timeAgo(r.createdAt)}', style: text.bodySmall),
                if (r.supporters > 0) Text('${r.supporters} confirmed', style: text.bodySmall),
              ]),
            ]),
          ),
          if (r.imageUrl != null) ...[
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ReportPhoto(r.imageUrl!, width: isWide(context) ? 104 : 72, height: 72),
            ),
          ],
        ]),
      ),
    );
  }
}

class ReportPhoto extends StatelessWidget {
  const ReportPhoto(this.url, {super.key, this.width, this.height});
  final String url;
  final double? width, height;

  @override
  Widget build(BuildContext context) => Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        semanticLabel: 'Photo of the problem',
        errorBuilder: (_, _, _) => Container(
          width: width,
          height: height,
          color: AppColors.concrete,
          child: const Icon(Icons.image_not_supported_outlined, color: AppColors.gravel),
        ),
      );
}
