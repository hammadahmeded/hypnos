import 'dart:convert';
import 'class_reminder.dart';

class FriendTimetable {
  final String id;
  final String name;
  final List<ClassReminder> classes;
  final int addedAtMillis;

  const FriendTimetable({
    required this.id,
    required this.name,
    required this.classes,
    required this.addedAtMillis,
  });

  FriendTimetable copyWith({
    String? id,
    String? name,
    List<ClassReminder>? classes,
    int? addedAtMillis,
  }) {
    return FriendTimetable(
      id: id ?? this.id,
      name: name ?? this.name,
      classes: classes ?? this.classes,
      addedAtMillis: addedAtMillis ?? this.addedAtMillis,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'classes': classes.map((c) => c.toJson()).toList(),
        'addedAtMillis': addedAtMillis,
      };

  factory FriendTimetable.fromJson(Map<String, dynamic> json) {
    final rawClasses = json['classes'] as List<dynamic>? ?? [];
    return FriendTimetable(
      id: json['id'] as String? ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? 'Friend',
      classes: rawClasses
          .map((e) => ClassReminder.fromJson(e as Map<String, dynamic>))
          .toList(),
      addedAtMillis: (json['addedAtMillis'] as num?)?.toInt() ?? 0,
    );
  }

  static String encodeList(List<FriendTimetable> list) =>
      jsonEncode(list.map((e) => e.toJson()).toList());

  static List<FriendTimetable> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => FriendTimetable.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
