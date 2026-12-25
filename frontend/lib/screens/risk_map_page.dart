import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../services/location_service.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../widgets/city_map.dart';
import '../widgets/common.dart';
import '../widgets/milestone.dart';
import '../widgets/report_detail.dart';

/// Where problems are building up. Staff can also see single reports.
class RiskMapPage extends StatefulWidget {
  const RiskMapPage({super.key, this.loadReports});
  final Future<List<Report>> Function(ReportService)? loadReports;

  @override
  State<RiskMapPage> createState() => _RiskMapPageState();
}

typedef _MapData = ({List<RiskCell> cells, List<Report> reports});

class _RiskMapPageState extends State<RiskMapPage> {
  final _map = MapController();
  RiskCell? _selected;
  bool _showReports = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<_MapData> _load() async {
    final service = ReportService(context.read<AuthProvider>().apiService);
    final cells = service.riskMap();
    final reports = widget.loadReports?.call(service);
    return (
      cells: await cells,
      reports: [...?await reports].where((r) => !r.isResolved).toList(),
    );
  }

  LatLng _centre(RiskCell c) => LatLng((c.south + c.north) / 2, (c.west + c.east) / 2);

  void _select(RiskCell cell) {
    setState(() => _selected = cell);
    _map.move(_centre(cell), 14);
  }

  @override
  Widget build(BuildContext context) => PageBody(
        title: 'Risk map',
        subtitle: 'Each square is about 1 km wide. The score combines how many open problems it has and how urgent they are.',
        maxWidth: 1280,
        action: widget.loadReports == null || !isWide(context) ? null : _toggle(context),
        children: [
          if (widget.loadReports != null && !isWide(context)) ...[_toggle(context), const SizedBox(height: 12)],
          Loader<_MapData>(load: _load, builder: _buildMap),
        ],
      );

  Widget _toggle(BuildContext context) => SegmentedButton<bool>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 46),
          backgroundColor: AppColors.stone,
          selectedBackgroundColor: AppColors.board,
          selectedForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
        ),
        segments: const [
          ButtonSegment(value: false, label: Text('Areas')),
          ButtonSegment(value: true, label: Text('Reports')),
        ],
        selected: {_showReports},
        onSelectionChanged: (s) => setState(() => _showReports = s.first),
      );

  Widget _buildMap(BuildContext context, _MapData data, VoidCallback reload) {
    if (data.cells.isEmpty) {
      return const Notice(
        icon: Icons.map_outlined,
        title: 'No risk areas yet',
        message: 'Areas appear on the map after the first report is sent.',
      );
    }
    final wide = isWide(context);
    // One far-away report should not zoom the map out to the whole country.
    final inCity = data.cells.where((c) => LocationService.isInHyderabad(c.south, c.west)).toList();
    final map = SizedBox(
      height: wide ? 620 : 400,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.panel),
        child: CityMap(
          controller: _map,
          fit: LatLngBounds.fromPoints([
            for (final c in inCity.isEmpty ? data.cells : inCity) ...[LatLng(c.south, c.west), LatLng(c.north, c.east)],
          ]),
          layers: _showReports ? [_reportPins(data.reports, reload)] : _areaLayers(data.cells),
        ),
      ),
    );
    final list = _AreaList(cells: data.cells, selected: _selected, onSelect: _select);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: map),
          const SizedBox(width: Gap.m),
          SizedBox(width: 330, child: list),
        ])
      else ...[
        map,
        const SizedBox(height: Gap.m),
        list,
      ],
    ]);
  }

  List<Widget> _areaLayers(List<RiskCell> cells) => [
        PolygonLayer(polygons: [
          for (final c in cells)
            Polygon(
              points: [LatLng(c.south, c.west), LatLng(c.south, c.east), LatLng(c.north, c.east), LatLng(c.north, c.west)],
              color: c.level.color.withValues(alpha: c == _selected ? 0.7 : 0.45),
              borderColor: c == _selected ? AppColors.tar : c.level.color,
              borderStrokeWidth: c == _selected ? 3 : 1.5,
            ),
        ]),
        MarkerLayer(markers: [
          for (final c in cells)
            Marker(
              point: _centre(c),
              width: 44,
              height: 44,
              child: Tooltip(
                message: '${c.area}\n${c.level.label} risk, ${plural(c.openCount, 'open report')}',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _select(c),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(color: c.level.color, borderRadius: BorderRadius.circular(5)),
                      child: Text('${c.score}', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: c.level.onColor)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ];

  // Most urgent last, so they are drawn on top.
  Widget _reportPins(List<Report> reports, VoidCallback reload) => MarkerLayer(markers: [
        for (final r in [...reports]..sort((a, b) => a.priorityScore.compareTo(b.priorityScore)))
          Marker(
            point: LatLng(r.latitude, r.longitude),
            width: 40,
            height: 49,
            alignment: Alignment.topCenter,
            child: Tooltip(
              message: '${r.title}\n${r.issueNumber}',
              child: GestureDetector(
                onTap: () async {
                  await showReport(context, r);
                  reload();
                },
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Milestone.report(r.priorityScore, r.severity, width: 40),
                ),
              ),
            ),
          ),
      ]);
}

class _AreaList extends StatelessWidget {
  const _AreaList({required this.cells, required this.selected, required this.onSelect});
  final List<RiskCell> cells;
  final RiskCell? selected;
  final ValueChanged<RiskCell> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Semantics(header: true, child: Text('Highest risk first', style: text.titleMedium)),
        ),
        for (final c in cells.take(7)) ...[
          const Divider(),
          Material(
            color: c == selected ? AppColors.boardTint : AppColors.stone,
            child: InkWell(
              onTap: () => onSelect(c),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  SizedBox(width: 38, child: Text('${c.score}', style: text.titleLarge)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.area, style: text.titleSmall),
                      Text(
                        c.openCount == 0
                            ? 'Everything here is fixed'
                            : '${c.openCount} open${c.topIssue == null ? '' : ', mostly ${IssueKind.of(c.topIssue).label.toLowerCase()}'}',
                        style: text.bodySmall,
                      ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  SeverityTag(c.level),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
