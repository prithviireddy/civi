import 'package:civicsafe/models/report.dart';
import 'package:civicsafe/theme/app_theme.dart';
import 'package:civicsafe/widgets/report_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Map<String, dynamic> json({List detections = const [], String stage = 'reported'}) => {
      'id': 1,
      'issue_number': 'CIV-000001',
      'latitude': 17.4,
      'longitude': 78,
      'area_zone': null,
      'image_url': null,
      'description': null,
      'created_at': '2026-01-01T10:00:00Z',
      'started_at': null,
      'resolved_at': null,
      'resolution_note': null,
      'detections': detections,
      'stage': stage,
      'supporters': 2,
      'is_mine': true,
      'severity': 'high',
      'severity_score': 60,
      'severity_reasons': ['Pothole'],
      'priority_score': 46,
      'priority_reasons': [
        {'label': 'Severity 60 of 100', 'points': 36, 'max': 60},
      ],
    };

void main() {
  test('titles join every problem found', () {
    expect(Report.fromJson(json()).title, 'Problem not identified');
    final both = [
      {'id': 1, 'issue_type': 'pothole'},
      {'id': 2, 'issue_type': 'garbage'},
    ];
    final report = Report.fromJson(json(detections: both));
    expect(report.title, 'Pothole and garbage');
    expect(report.createdAt.isUtc, isFalse);
    expect(report.matches('garb'), isTrue);
    expect(report.matches('divider'), isFalse);
  });

  testWidgets('a report row shows severity in words and opens on tap', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(375, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Report? opened;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ReportList(reports: [Report.fromJson(json())], onOpen: (r) => opened = r)),
    ));
    expect(find.text('High'), findsOneWidget);
    expect(find.text('2 confirmed'), findsOneWidget);
    expect(find.byIcon(Stage.reported.icon), findsOneWidget);
    await tester.tap(find.text('Problem not identified'));
    expect(opened?.id, 1);
  });
}
