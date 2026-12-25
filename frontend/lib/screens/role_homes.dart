import 'package:flutter/material.dart';
import '../widgets/app_shell.dart';
import 'citizen_page.dart';
import 'overview_page.dart';
import 'report_problem_page.dart';
import 'reports_page.dart';
import 'risk_map_page.dart';

class CitizenHome extends StatefulWidget {
  const CitizenHome({super.key});

  @override
  State<CitizenHome> createState() => _CitizenHomeState();
}

class _CitizenHomeState extends State<CitizenHome> {
  int _index = 0;
  String? _category;

  void _report([String? category]) => setState(() => (_category = category, _index = 1));

  @override
  Widget build(BuildContext context) => AppShell(
        index: _index,
        onSelect: (i) => setState(() => (_index = i, _category = null)),
        pages: [
          ShellPage('Home', Icons.home_outlined, (_) => CitizenPage(onReport: _report, onSeeAll: () => setState(() => _index = 2))),
          ShellPage('Report', Icons.add_a_photo_outlined,
              (_) => ReportProblemPage(category: _category, onDone: () => setState(() => _index = 2))),
          ShellPage(
            'My reports',
            Icons.assignment_outlined,
            (_) => ReportsPage(
              title: 'My reports',
              subtitle: 'Problems you reported or confirmed',
              load: (s) => s.mine(),
              emptyTitle: 'You have not reported anything yet',
              emptyMessage: 'Take a photo of a problem on your street and we will pass it to the city.',
              emptyAction: 'Report a problem',
              onEmptyAction: _report,
            ),
          ),
          ShellPage('Risk map', Icons.map_outlined, (_) => const RiskMapPage()),
        ],
      );
}

class AuthorityHome extends StatefulWidget {
  const AuthorityHome({super.key});

  @override
  State<AuthorityHome> createState() => _AuthorityHomeState();
}

class _AuthorityHomeState extends State<AuthorityHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => AppShell(
        index: _index,
        onSelect: (i) => setState(() => _index = i),
        pages: [
          ShellPage(
            'Work queue',
            Icons.construction_rounded,
            (_) => ReportsPage(
              title: 'Work queue',
              subtitle: 'Most urgent first',
              load: (s) => s.workQueue(),
              emptyTitle: 'No reports yet',
              emptyMessage: 'New reports from citizens will appear here, most urgent first.',
            ),
          ),
          ShellPage('Risk map', Icons.map_outlined, (_) => RiskMapPage(loadReports: (s) => s.workQueue())),
        ],
      );
}

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => AppShell(
        index: _index,
        onSelect: (i) => setState(() => _index = i),
        pages: [
          ShellPage('Overview', Icons.bar_chart_rounded, (_) => const OverviewPage()),
          ShellPage(
            'Reports',
            Icons.assignment_outlined,
            (_) => ReportsPage(
              title: 'Reports',
              subtitle: 'Every problem citizens have sent in',
              load: (s) => s.all(),
              sortable: true,
              emptyTitle: 'No reports yet',
              emptyMessage: 'Reports appear here as soon as citizens send them.',
            ),
          ),
          ShellPage('Risk map', Icons.map_outlined, (_) => RiskMapPage(loadReports: (s) => s.all())),
        ],
      );
}
