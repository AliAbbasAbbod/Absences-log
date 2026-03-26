class Student {
  final String name;
  bool isPresent;
  String? notes;
  Map<String, bool> history; // Date (YYYY-MM-DD) -> isPresent
  bool isArchived;

  Student({
    required this.name,
    this.isPresent = true,
    this.notes,
    Map<String, bool>? history,
    this.isArchived = false,
  }) : history = history ?? {};

  int get absenceCount => history.values.where((v) => v == false).length;
  int get presenceCount => history.values.where((v) => v == true).length;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'isPresent': isPresent,
      'notes': notes,
      'history': history,
      'isArchived': isArchived,
    };
  }

  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      name: map['name'],
      isPresent: map['isPresent'] ?? true,
      notes: map['notes'],
      history: map['history'] != null
          ? Map<String, bool>.from(map['history'])
          : {},
      isArchived: map['isArchived'] ?? false,
    );
  }
}
