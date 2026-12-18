class Offerwall {
  final String id;
  final String name;
  final String url;
  Offerwall(this.id, this.name, this.url);
  factory Offerwall.fromJson(Map<String, dynamic> j) =>
      Offerwall(j['id'] as String, j['name'] as String, j['url'] as String);
}
