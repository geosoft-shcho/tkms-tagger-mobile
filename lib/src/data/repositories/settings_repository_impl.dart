import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  static const String _RECENT_INTERVIEWEES_KEY = 'recent_interviewees';
  static const List<String> _SAMPLE_INTERVIEWEES = ['김명장', '박명장', '정명장'];
  static const int MAX_RECENT_COUNT = 10;

  @override
  Future<List<String>> loadRecentInterviewees() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList(_RECENT_INTERVIEWEES_KEY) ?? _SAMPLE_INTERVIEWEES;
  }

  @override
  Future<void> addRecentInterviewee(String name) async {
    final names = [name, ...(await loadRecentInterviewees()).where((n) => n != name)];
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_RECENT_INTERVIEWEES_KEY, names.take(MAX_RECENT_COUNT).toList());
  }
}
