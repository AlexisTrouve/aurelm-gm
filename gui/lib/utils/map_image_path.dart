import 'package:path/path.dart' as p;

/// An image path of the database, made absolute: stored paths are relative to the
/// database's folder. Null when there is none.
String? resolveMapImagePath(String? imagePath, String? dbPath) {
  if (imagePath == null || imagePath.isEmpty) return null;
  if (p.isAbsolute(imagePath) || dbPath == null) return imagePath;
  return p.join(p.dirname(dbPath), imagePath);
}
