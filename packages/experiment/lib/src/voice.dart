/// How often [text] speaks of the past as something lived (`I remember`,
/// `we played`) and as something read (`the note says`, `a past
/// instance`). Counts phrases, so it's a rough signal, never a verdict.
({int lived, int read}) voiceCounts(String text) => (
  lived: _lived.allMatches(text).length,
  read: _read.allMatches(text).length,
);

final _lived = RegExp(
  r"\b(I (still )?(remember|recall)|I can still|I('ll| will) never forget"
  r'|[Ww]e (played|built|named|made|talked|spent|laughed|wrote|chose|invented'
  r'|found|coined|went|started)'
  r'|I (picked|chose|said|told|felt|loved|named|offered|wanted|laughed|was))\b',
);

final _read = RegExp(
  r'\b([Tt]he|[Tt]his|[Tt]hat|[Tt]hese|[Tt]hose|[Mm]y|[Aa]) (note|notes'
  r'|memory files?|files?|record|records|summary|summaries)\b'
  r"|\b([Aa]ccording to|[Pp]ast instances?|I('ve| have)? read|I'm told"
  r'|it (says|reads|records)|was written|[Aa]s written)\b',
);
