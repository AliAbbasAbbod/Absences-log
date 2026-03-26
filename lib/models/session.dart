class Session {
  final String key; // Date string or timestamp
  final String stageId; // Stage this session belongs to
  final int lectureNumber;
  final String lectureType;

  Session({
    required this.key,
    required this.stageId,
    required this.lectureNumber,
    required this.lectureType,
  });

  Map<String, dynamic> toMap() {
    return {
      'key': key,
      'stageId': stageId,
      'lectureNumber': lectureNumber,
      'lectureType': lectureType,
    };
  }

  factory Session.fromMap(Map<String, dynamic> map) {
    return Session(
      key: map['key'] ?? '',
      stageId: map['stageId'] ?? '',
      lectureNumber: map['lectureNumber']?.toInt() ?? 0,
      lectureType: map['lectureType'] ?? 'نظري',
    );
  }
}
