import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'common.dart';

class Bar {
  const Bar(this.label, this.value, {this.color = AppColors.board, this.detail});
  final String label;
  final int value;
  final Color color;
  final String? detail;
}

/// Horizontal bars with the value written at the end of each one.
class BarList extends StatelessWidget {
  const BarList(this.bars, {super.key, this.empty = 'Nothing to show yet'});
  final List<Bar> bars;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (bars.every((b) => b.value == 0)) return Text(empty, style: text.bodyMedium?.copyWith(color: AppColors.gravel));
    final top = bars.map((b) => b.value).reduce((a, b) => a > b ? a : b);
    return Column(children: [
      for (final b in bars)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Semantics(
            label: '${b.label}: ${b.value}',
            excludeSemantics: true,
            child: Tooltip(
              message: b.detail ?? '${b.label}: ${plural(b.value, 'report')}',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(b.label, style: text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: Gap.s),
                  Text('${b.value}', style: text.titleSmall),
                ]),
                const SizedBox(height: 5),
                LayoutBuilder(
                  builder: (context, box) => Stack(children: [
                    Container(height: 8, color: AppColors.concrete),
                    Container(
                      height: 8,
                      width: box.maxWidth * b.value / top,
                      decoration: BoxDecoration(
                        color: b.color,
                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
    ]);
  }
}

/// Vertical bars for values in time order. Labels only the first, last and
/// highest so the numbers stay readable; hover shows the rest.
class Columns extends StatelessWidget {
  const Columns(this.bars, {super.key, this.height = 150});
  final List<Bar> bars;
  final double height;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final top = bars.fold(1, (m, b) => b.value > m ? b.value : m);
    final peak = bars.indexWhere((b) => b.value == top);
    final few = bars.length <= 5;
    return Column(children: [
      SizedBox(
        height: height,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, b) in bars.indexed)
            Expanded(
              child: Semantics(
                label: '${b.label}: ${b.value}',
                excludeSemantics: true,
                child: Tooltip(
                  message: '${b.label}: ${plural(b.value, 'report')}',
                  child: Container(
                    color: Colors.transparent, // the whole column responds to hover
                    alignment: Alignment.bottomCenter,
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (few || i == peak) Text('${b.value}', style: text.labelMedium),
                      const SizedBox(height: 3),
                      Container(
                        constraints: const BoxConstraints(maxWidth: 28),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height: (height - 26) * b.value / top,
                        decoration: BoxDecoration(
                          color: b.color,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const Divider(color: AppColors.gravel),
      const SizedBox(height: 6),
      if (few)
        Row(children: [
          for (final b in bars) Expanded(child: Text(b.label, textAlign: TextAlign.center, style: text.labelSmall)),
        ])
      else
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(bars.first.label, style: text.labelSmall),
          Text(bars.last.label, style: text.labelSmall),
        ]),
    ]);
  }
}
