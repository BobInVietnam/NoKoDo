class Unit {
  final String id;
  final String name;
  final String description;
  final int dateCreated; // epoch seconds, same as Lesson/Test
  final String readingTitle;
  final String readingContent;
  final String shortenedReadingContent;
  final String author;
  final double progress; // 0.0 - 1.0

  const Unit({
    required this.id,
    required this.name,
    required this.description,
    required this.dateCreated,
    this.readingTitle = '',
    required this.readingContent,
    required this.shortenedReadingContent,
    required this.author,
    this.progress = 0.0,
  }) : assert(progress >= 0.0 && progress <= 1.0);

  factory Unit.fromMap(Map<String, Object?> map) {
    return Unit(
      id: switch (map['id']) {
        final int id => id.toString(),
        final String id => id,
        _ => throw const FormatException('Invalid unit ID'),
      },
      name: map['name'] as String,
      description: map['description'] as String,
      dateCreated: map['dateCreated'] as int,
      readingTitle: map['readingTitle'] as String? ?? '',
      readingContent: map['readingContent'] as String,
      shortenedReadingContent: map['shortenedReadingContent'] as String,
      author: map['author'] as String,
      progress: ((map['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
    );
  }
}