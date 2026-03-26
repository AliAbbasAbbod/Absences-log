class Stage {
  final String id;
  final String name;
  final String url;

  Stage({required this.id, required this.name, required this.url});

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'url': url};
  }

  factory Stage.fromMap(Map<String, dynamic> map) {
    return Stage(id: map['id'], name: map['name'], url: map['url']);
  }
}
