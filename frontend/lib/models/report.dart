import '../config/api_config.dart';
import '../theme/app_theme.dart';

class Detection {
  final int id;
  final String issueType;
  final String? source; // 'ai', 'citizen', or null on older reports
  final double? confidence;

  Detection({required this.id, required this.issueType, this.source, this.confidence});

  factory Detection.fromJson(Map<String, dynamic> json) => Detection(
        id: json['id'],
        issueType: json['issue_type'],
        source: json['source'],
        confidence: (json['confidence'] as num?)?.toDouble(),
      );

  /// How the type was found, e.g. "AI, 91% sure".
  String get origin => switch (source) {
        'citizen' => 'chosen by the person who reported it',
        'ai' when confidence != null => 'found by AI, ${(confidence! * 100).round()}% sure',
        _ => 'found by AI',
      };
}

/// One part of a priority score, e.g. "Waiting 3 days", 3 of 12 points.
class ScorePart {
  final String label;
  final int points;
  final int max;

  ScorePart.fromJson(Map<String, dynamic> json)
      : label = json['label'],
        points = json['points'],
        max = json['max'];
}

class Report {
  final int id;
  final String issueNumber;
  final double latitude;
  final double longitude;
  final String? areaZone;
  final String? imageUrl;
  final String? description;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? resolvedAt;
  final String? resolutionNote;
  final List<Detection> detections;
  final Stage stage;
  final int supporters;
  final bool isMine;
  final Severity severity;
  final int severityScore;
  final List<String> severityReasons;
  final int priorityScore;
  final List<ScorePart> priorityReasons;

  Report.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        issueNumber = json['issue_number'],
        latitude = (json['latitude'] as num).toDouble(),
        longitude = (json['longitude'] as num).toDouble(),
        areaZone = json['area_zone'],
        imageUrl = _photo(json['image_url']),
        description = json['description'],
        createdAt = DateTime.parse(json['created_at']).toLocal(),
        startedAt = _date(json['started_at']),
        resolvedAt = _date(json['resolved_at']),
        resolutionNote = json['resolution_note'],
        detections = (json['detections'] as List).map((d) => Detection.fromJson(d)).toList(),
        stage = Stage.parse(json['stage']),
        supporters = json['supporters'],
        isMine = json['is_mine'],
        severity = Severity.parse(json['severity']),
        severityScore = json['severity_score'],
        severityReasons = List<String>.from(json['severity_reasons']),
        priorityScore = json['priority_score'],
        priorityReasons = (json['priority_reasons'] as List).map((p) => ScorePart.fromJson(p)).toList();

  /// Photos are loaded from the same server as everything else, whatever
  /// address it had when the report was saved.
  static String? _photo(String? url) {
    final at = url?.indexOf('/api/images/') ?? -1;
    return at < 0 ? url : '${ApiConfig.baseUrl}${url!.substring(at)}';
  }

  static DateTime? _date(String? value) => value == null ? null : DateTime.parse(value).toLocal();

  bool get isResolved => stage == Stage.resolved;

  /// "Pothole" or "Pothole and garbage".
  String get title {
    final names = detections.map((d) => IssueKind.of(d.issueType).label).toSet().toList();
    if (names.isEmpty) return 'Problem not identified';
    return [names.first, ...names.skip(1).map((n) => n.toLowerCase())].join(' and ');
  }

  IssueKind get kind => IssueKind.of(detections.isEmpty ? null : detections.first.issueType);
  String get area => areaZone ?? 'Unknown area';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty ||
        [issueNumber, title, area, description ?? ''].any((text) => text.toLowerCase().contains(q));
  }
}

/// An open report near a new one that may be the same problem.
class DuplicateMatch {
  final int distanceMetres;
  final bool samePhoto;
  final Report report;

  DuplicateMatch.fromJson(Map<String, dynamic> json)
      : distanceMetres = json['distance_m'],
        samePhoto = json['same_photo'],
        report = Report.fromJson(json['report']);
}

/// A square of the city, about 1 km across.
class RiskCell {
  final double south, west, north, east;
  final String area;
  final int score;
  final Severity level;
  final int openCount;
  final int resolvedCount;
  final String? topIssue;

  RiskCell.fromJson(Map<String, dynamic> json)
      : south = (json['south'] as num).toDouble(),
        west = (json['west'] as num).toDouble(),
        north = (json['north'] as num).toDouble(),
        east = (json['east'] as num).toDouble(),
        area = json['area_zone'],
        score = json['risk_score'],
        level = Severity.parse(json['risk']),
        openCount = json['open_count'],
        resolvedCount = json['resolved_count'],
        topIssue = json['top_issue'];
}
