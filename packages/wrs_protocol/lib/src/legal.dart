/// A page a server shows about itself, such as who runs it.
class LegalPage {
  const LegalPage(this.title, this.sections);

  LegalPage.fromJson(Map<String, dynamic> j)
    : title = j['title'] as String,
      sections = [
        for (final s in (j['sections'] as List).cast<Map<String, dynamic>>())
          (title: s['title'] as String, text: s['text'] as String),
      ];

  final String title;
  final List<({String title, String text})> sections;

  Map<String, dynamic> toJson() => {
    'title': title,
    'sections': [
      for (final s in sections) {'title': s.title, 'text': s.text},
    ],
  };
}
