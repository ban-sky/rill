const Map<String, String> _audioTypes = {
  'mp3': 'audio/mpeg',
  'flac': 'audio/flac',
  'm4a': 'audio/mp4',
  'mp4': 'audio/mp4',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
  'oga': 'audio/ogg',
  'opus': 'audio/ogg',
  'wav': 'audio/wav',
  'wma': 'audio/x-ms-wma',
  'ape': 'audio/x-ape',
  'aiff': 'audio/aiff',
  'aif': 'audio/aiff',
  'webm': 'audio/webm',
};

const Map<String, String> _imageTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'bmp': 'image/bmp',
};

const Set<String> audioExtensions = {
  'mp3',
  'flac',
  'm4a',
  'mp4',
  'aac',
  'ogg',
  'oga',
  'opus',
  'wav',
  'wma',
  'ape',
  'aiff',
  'aif',
};

String extensionOf(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0 || dot == path.length - 1) return '';
  return path.substring(dot + 1).toLowerCase();
}

String audioMimeType(String path) =>
    _audioTypes[extensionOf(path)] ?? 'application/octet-stream';

String imageMimeType(String path) =>
    _imageTypes[extensionOf(path)] ?? 'image/jpeg';
