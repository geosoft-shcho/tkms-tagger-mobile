import '../../domain/entities/net_condition.dart';

/// 통신 상황별 문구를 한곳에 모은다. 정상일 때는 보여줄 문구가 없다.
class NetConditionTexts {
  final String title;
  final String detail;

  /// 사용자가 확인해야 하는 상황만 강조색 테두리를 쓴다.
  final bool isWarning;

  const NetConditionTexts(this.title, this.detail, {this.isWarning = false});

  static const Map<NetCondition, NetConditionTexts> _TEXTS_BY_CONDITION = {
    NetCondition.offline: NetConditionTexts('통신 끊김', '계속 녹화할 수 있습니다'),
    NetCondition.serverUnreachable: NetConditionTexts('서버에 연결할 수 없습니다', '누르면 다시 확인합니다'),
    NetCondition.unstable: NetConditionTexts('통신이 불안정합니다', '끊긴 곳부터 이어서 보냅니다'),
    NetCondition.slow: NetConditionTexts('통신이 느립니다', '전송에 시간이 걸립니다'),
    NetCondition.recovering: NetConditionTexts('다시 연결됐습니다', '밀린 전송을 마쳤습니다'),
    NetCondition.expired: NetConditionTexts('처음부터 다시 올립니다', '서버 보관 기간이 지났습니다', isWarning: true),
    NetCondition.rejected: NetConditionTexts('서버가 받지 않은 파일이 있습니다', '눌러서 확인하세요', isWarning: true),
  };

  static NetConditionTexts? of(NetCondition condition) => _TEXTS_BY_CONDITION[condition];

  static String detailOf(NetCondition condition, int pendingCount) {
    final detail = of(condition)?.detail ?? '';
    if (pendingCount == 0 || condition == NetCondition.rejected) return detail;
    return '보낼 것 $pendingCount건 · ${condition == NetCondition.recovering ? '보내는 중' : detail}';
  }

  /// 답변을 저장했거나 확인할 때 보여주는 전송 안내
  static String savedNoticeOf(NetCondition condition, int pendingCount) => switch (condition) {
        NetCondition.normal => '',
        _ when pendingCount == 0 => '기기에 저장했습니다.',
        NetCondition.offline ||
        NetCondition.serverUnreachable =>
          '기기에 저장했습니다. 연결되면 $pendingCount건을 올립니다.',
        NetCondition.expired => '기기 보관본으로 다시 올리고 있습니다.',
        _ => '기기에 저장했습니다. $pendingCount건을 올리고 있으며 앱을 닫아도 됩니다.',
      };
}
