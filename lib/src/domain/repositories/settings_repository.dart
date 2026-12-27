abstract class SettingsRepository {
  Future<List<String>> loadRecentInterviewees();

  /// 새로 입력한 이름을 맨 앞에 넣는다.
  Future<void> addRecentInterviewee(String name);
}
