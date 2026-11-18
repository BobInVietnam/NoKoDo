class Unit {
  final String id;
  final String name;
  final String description;
  final int dateCreated; // epoch seconds, same as Lesson/Test
  final String readingContent;
  final String shortenedReadingContent;
  final String author;
  final double progress; // 0.0 - 1.0

  const Unit({
    required this.id,
    required this.name,
    required this.description,
    required this.dateCreated,
    required this.readingContent,
    required this.shortenedReadingContent,
    required this.author,
    this.progress = 0.0,
  }) : assert(progress >= 0.0 && progress <= 1.0);

  factory Unit.fromMap(Map<String, Object?> map) {
    return Unit(
      id: map['id'] as String,
      name: map['name'] as String,
      description: map['description'] as String,
      dateCreated: map['dateCreated'] as int,
      readingContent: map['readingContent'] as String,
      shortenedReadingContent: map['shortenedReadingContent'] as String,
      author: map['author'] as String,
      progress: ((map['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
    );
  }
}