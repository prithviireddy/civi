import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../widgets/city_map.dart';
import '../widgets/common.dart';
import '../widgets/milestone.dart';
import '../widgets/report_list.dart';

class ReportProblemPage extends StatefulWidget {
  const ReportProblemPage({super.key, this.category, required this.onDone});
  final String? category;
  final VoidCallback onDone;

  @override
  State<ReportProblemPage> createState() => _ReportProblemPageState();
}

class _ReportProblemPageState extends State<ReportProblemPage> {
  final _description = TextEditingController();
  final _map = MapController();
  late String? _category = widget.category;
  Uint8List? _photo;
  String _photoName = 'photo.jpg';
  LatLng? _place;
  bool _locating = false;
  bool _sending = false;
  String? _error;
  Report? _sent;
  bool _confirmed = false; // joined an existing report instead of sending

  ReportService get _service => ReportService(context.read<AuthProvider>().apiService);

  @override
  void dispose() {
    _description.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1920, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => (_photo = bytes, _photoName = file.name, _error = null));
    } catch (_) {
      if (mounted) setState(() => _error = 'We could not open that photo. Check camera and photo permissions, then try again.');
    }
  }

  Future<void> _locate() async {
    setState(() => (_locating = true, _error = null));
    final position = await LocationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (position == null) {
        _error = 'We could not get your location. Tap the map to mark the spot instead.';
      } else {
        _place = LatLng(position.latitude, position.longitude);
        _map.move(_place!, 16);
      }
    });
  }

  Future<void> _send({bool force = false}) async {
    if (_photo == null) return setState(() => _error = 'Add a photo of the problem first.');
    if (_place == null) return setState(() => _error = 'Mark where the problem is on the map.');
    setState(() => (_sending = true, _error = null));
    try {
      final report = await _service.submit(
        fileBytes: _photo!,
        fileName: _photoName,
        latitude: _place!.latitude,
        longitude: _place!.longitude,
        description: _description.text.trim(),
        category: _category ?? '',
        force: force,
      );
      if (mounted) setState(() => (_sent = report, _confirmed = false));
    } on PossibleDuplicate catch (duplicate) {
      if (!mounted) return;
      setState(() => _sending = false);
      await _askAboutDuplicate(duplicate.matches);
      return;
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _askAboutDuplicate(List<DuplicateMatch> matches) async {
    final answer = await showDialog<Object>(context: context, builder: (_) => _DuplicateDialog(matches));
    if (!mounted || answer == null) return;
    if (answer is! Report) return _send(force: true);
    if (answer.isMine) return widget.onDone();
    setState(() => _sending = true);
    try {
      final report = await _service.support(answer.id);
      if (mounted) setState(() => (_sent = report, _confirmed = true));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  void _startAgain() => setState(() {
        _sent = _photo = _place = _category = _error = null;
        _description.clear();
      });

  @override
  Widget build(BuildContext context) {
    if (_sent != null) return _Sent(report: _sent!, confirmed: _confirmed, onDone: widget.onDone, onAnother: _startAgain);
    final wide = MediaQuery.sizeOf(context).width >= 1120;
    final photo = Panel(title: 'Photo', child: _buildPhoto(context));
    final place = Panel(title: 'Where is it?', child: _buildPlace(context));
    return PageBody(
      title: 'Report a problem',
      subtitle: 'A photo and a location are all we need',
      maxWidth: wide ? 1120 : 720,
      children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: photo),
            const SizedBox(width: Gap.m),
            Expanded(child: place),
          ])
        else ...[
          photo,
          const SizedBox(height: Gap.m),
          place,
        ],
        const SizedBox(height: Gap.m),
        Panel(title: 'What is wrong?', child: _buildDetails(context)),
        if (_error != null) ...[const SizedBox(height: Gap.m), ErrorBanner(_error!)],
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: isWide(context) ? 300 : double.infinity,
            child: BusyButton(
              style: AppTheme.paintButton,
              label: 'Send report',
              busyLabel: 'Checking the photo',
              busy: _sending,
              onPressed: _send,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhoto(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Browsers on a computer have no camera option; the picker opens files.
    final camera = !kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Material(
        color: AppColors.concrete,
        borderRadius: BorderRadius.circular(Radii.control),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _pick(ImageSource.gallery),
          child: SizedBox(
            height: 260,
            child: _photo != null
                ? Image.memory(_photo!, fit: BoxFit.cover, semanticLabel: 'Your photo')
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.add_photo_alternate_outlined, size: 44, color: AppColors.board),
                    const SizedBox(height: 10),
                    Text('Choose a photo', style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text('Stand back so the whole problem is visible', style: text.bodySmall),
                  ]),
          ),
        ),
      ),
      if (camera || _photo != null) ...[
        const SizedBox(height: 12),
        Row(children: [
          if (camera)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined, size: 20),
                label: const Text('Take photo'),
              ),
            ),
          if (camera && _photo != null) const SizedBox(width: 10),
          if (_photo != null)
            Expanded(
              child: OutlinedButton(onPressed: () => _pick(ImageSource.gallery), child: const Text('Change photo')),
            ),
        ]),
      ],
    ]);
  }

  Widget _buildPlace(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 260,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.control),
          child: CityMap(
            controller: _map,
            onTap: (point) => setState(() => (_place = point, _error = null)),
            layers: [
              if (_place != null) MarkerLayer(markers: [pinAt(_place!)]),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        OutlinedButton.icon(
          onPressed: _locating ? null : _locate,
          icon: const Icon(Icons.my_location_rounded, size: 20),
          label: Text(_locating ? 'Finding you' : 'Use my location'),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            _place == null
                ? 'Or tap the map to mark the spot'
                : 'Marked at ${_place!.latitude.toStringAsFixed(4)}, ${_place!.longitude.toStringAsFixed(4)}',
            style: text.bodySmall,
          ),
        ),
      ]),
    ]);
  }

  Widget _buildDetails(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
            label: const Text('Let AI decide'),
            avatar: Icon(Icons.image_search_rounded, size: 19, color: _category == null ? Colors.white : AppColors.board),
            selected: _category == null,
            onSelected: (_) => setState(() => _category = null),
          ),
          for (final kind in IssueKind.all)
            ChoiceChip(
              label: Text(kind.label),
              avatar: Icon(kind.icon, size: 19, color: _category == kind.id ? Colors.white : AppColors.board),
              selected: _category == kind.id,
              onSelected: (_) => setState(() => _category = kind.id),
            ),
        ]),
        const SizedBox(height: Gap.m),
        TextField(
          controller: _description,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Details (optional)',
            helperText: 'Mention accidents, sparks, or a school nearby. It raises the priority.',
            helperMaxLines: 2,
            alignLabelWithHint: true,
          ),
        ),
      ]);
}

/// Returns the matching [Report], `true` to send anyway, or null to go back.
class _DuplicateDialog extends StatelessWidget {
  const _DuplicateDialog(this.matches);
  final List<DuplicateMatch> matches;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Is it one of these?'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Someone may have reported this already. Confirming their report moves it up the queue.'),
            const SizedBox(height: Gap.m),
            for (final m in matches)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      if (m.report.imageUrl != null) ...[
                        ClipRRect(borderRadius: BorderRadius.circular(8), child: ReportPhoto(m.report.imageUrl!, width: 92, height: 76)),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.report.title, style: text.titleSmall),
                          Text('${m.distanceMetres} m away, ${timeAgo(m.report.createdAt)}', style: text.bodySmall),
                          if (m.samePhoto) Text('Same photo as yours', style: text.labelMedium),
                          const SizedBox(height: 4),
                          StageLabel(m.report.stage),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, m.report),
                      child: Text(m.report.isMine ? 'This is my earlier report' : 'Yes, confirm this one'),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Go back')),
        OutlinedButton(onPressed: () => Navigator.pop(context, true), child: const Text('No, send mine')),
      ],
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent({required this.report, required this.confirmed, required this.onDone, required this.onAnother});
  final Report report;
  final bool confirmed;
  final VoidCallback onDone, onAnother;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = report;
    return PageBody(
      title: confirmed ? 'Report confirmed' : 'Report sent',
      subtitle: confirmed
          ? 'You and ${plural(r.supporters, 'other person', 'others')} want this fixed'
          : 'The city can see it now. Follow it in My reports.',
      maxWidth: 640,
      children: [
        Panel(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Milestone.report(r.priorityScore, r.severity, width: 104),
            const SizedBox(width: 20),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.issueNumber, style: text.titleLarge),
                const SizedBox(height: 2),
                Text(r.title, style: text.bodyLarge),
                Text(r.area, style: text.bodyMedium),
                const SizedBox(height: 10),
                SeverityTag(r.severity),
                const SizedBox(height: 10),
                for (final d in r.detections) Text('${IssueKind.of(d.issueType).label}: ${d.origin}', style: text.bodySmall),
                if (r.detections.isEmpty)
                  Text('AI could not tell what this is. The city team will check the photo.', style: text.bodySmall),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        Wrap(spacing: 12, runSpacing: 12, children: [
          FilledButton(onPressed: onDone, child: const Text('See my reports')),
          OutlinedButton(onPressed: onAnother, child: const Text('Report another')),
        ]),
      ],
    );
  }
}
