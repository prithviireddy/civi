import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/report.dart';
import 'api_service.dart';

/// Thrown when nearby open reports may be the same problem.
class PossibleDuplicate implements Exception {
  PossibleDuplicate(this.matches);
  final List<DuplicateMatch> matches;
}

class ReportService {
  ReportService(this._api);
  final ApiService _api;

  /// Sends a new report. Throws [PossibleDuplicate] unless [force] is set.
  Future<Report> submit({
    required Uint8List fileBytes,
    required String fileName,
    required double latitude,
    required double longitude,
    String description = '',
    String category = '',
    bool force = false,
  }) async {
    final response = await _api.postMultipart(
      ApiConfig.submitReport,
      fileBytes: fileBytes,
      fileName: fileName,
      fields: {
        'lat': '$latitude',
        'lon': '$longitude',
        'description': description,
        'category': category,
        'force': '$force',
      },
    );
    final body = await response.stream.bytesToString();
    if (response.statusCode == 201) return Report.fromJson(jsonDecode(body));
    if (response.statusCode == 409) {
      final matches = jsonDecode(body)['detail']['matches'] as List;
      throw PossibleDuplicate(matches.map((m) => DuplicateMatch.fromJson(m)).toList());
    }
    throw ApiException.from(body, 'Your report was not sent. Try again.');
  }

  Future<Report> support(int id) async => _one(await _api.post(ApiConfig.supportReport(id)));

  Future<Report> startWork(String number) async =>
      _one(await _api.patch(ApiConfig.startWork, body: {'issue_number': number}));

  Future<Report> resolve(String number, String note) async =>
      _one(await _api.patch(ApiConfig.resolveIssue, body: {'issue_number': number, 'note': note}));

  Future<List<Report>> mine() => _list(ApiConfig.myReports, Report.fromJson);
  Future<List<Report>> all() => _list(ApiConfig.allReports, Report.fromJson);
  Future<List<Report>> workQueue() => _list(ApiConfig.workQueue, Report.fromJson);
  Future<List<RiskCell>> riskMap() => _list(ApiConfig.riskMap, RiskCell.fromJson);

  Report _one(http.Response response) {
    if (response.statusCode == 200) return Report.fromJson(jsonDecode(response.body));
    throw ApiException.from(response.body, 'That change was not saved. Try again.');
  }

  Future<List<T>> _list<T>(String path, T Function(Map<String, dynamic>) read) async {
    final response = await _api.get(path);
    if (response.statusCode == 200) {
      return (jsonDecode(response.body) as List).map((item) => read(item)).toList();
    }
    throw ApiException.from(response.body, 'This page did not load. Try again.');
  }
}
