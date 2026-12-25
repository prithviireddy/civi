class AnalyticsSummary {
  final int totalReports;
  final int pendingCount;
  final int inProgressCount;
  final int resolvedCount;
  final double? averageResolutionHours;
  final Map<String, int> topAreas;
  final Map<String, int> topIssues;
  final Map<String, int> timeOfDay;
  final Map<String, int> severity;
  final List<({DateTime date, int count})> daily;

  AnalyticsSummary.fromJson(Map<String, dynamic> json)
      : totalReports = json['total_reports'],
        pendingCount = json['pending_count'],
        inProgressCount = json['in_progress_count'],
        resolvedCount = json['resolved_count'],
        averageResolutionHours = (json['average_resolution_hours'] as num?)?.toDouble(),
        topAreas = _counts(json['top_areas']),
        topIssues = _counts(json['top_issues_globally']),
        timeOfDay = _counts(json['time_of_day_distribution']),
        severity = _counts(json['severity_distribution']),
        daily = (json['daily_reports'] as List)
            .map((d) => (date: DateTime.parse(d['date']), count: d['count'] as int))
            .toList();

  static Map<String, int> _counts(Map json) =>
      json.map((key, value) => MapEntry(key.toString(), (value as num).toInt()));
}
