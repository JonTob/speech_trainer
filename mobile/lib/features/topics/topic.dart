class Topic {
  const Topic({required this.title, required this.category});

  factory Topic.fromJson(Object? json) {
    if (json case {
      'title': final String title,
      'category': final String category,
    } when title.trim().isNotEmpty && category.trim().isNotEmpty) {
      return Topic(title: title, category: category);
    }
    throw const FormatException('Unerwartetes Themenformat.');
  }

  final String title;
  final String category;
}
