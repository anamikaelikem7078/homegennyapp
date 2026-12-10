import 'dart:typed_data';

/// Reads when a JPEG photo was taken from its EXIF block
/// (`DateTimeOriginal`, else `DateTime`), honouring `OffsetTimeOriginal`
/// when the camera wrote one. Returns null for non-JPEG data or a photo
/// without an EXIF time.
///
/// Must run on the original file: compressing strips EXIF.
DateTime? exifCaptureTime(Uint8List bytes) {
  try {
    return _read(ByteData.sublistView(bytes));
  } catch (_) {
    return null;
  }
}

const _tagDateTime = 0x0132;
const _tagExifIfd = 0x8769;
const _tagDateTimeOriginal = 0x9003;
const _tagOffsetTimeOriginal = 0x9011;

DateTime? _read(ByteData d) {
  if (d.lengthInBytes < 4 || d.getUint16(0) != 0xFFD8) return null;
  var p = 2;
  while (p + 4 <= d.lengthInBytes) {
    if (d.getUint8(p) != 0xFF) return null;
    final marker = d.getUint8(p + 1);
    // Start of scan / end of image: no EXIF before the picture data.
    if (marker == 0xDA || marker == 0xD9) return null;
    final len = d.getUint16(p + 2);
    final start = p + 4;
    if (marker == 0xE1 && len >= 8 && _isExifHeader(d, start)) {
      return _readTiff(ByteData.sublistView(d, start + 6, p + 2 + len));
    }
    p += 2 + len;
  }
  return null;
}

bool _isExifHeader(ByteData d, int at) =>
    at + 6 <= d.lengthInBytes &&
    d.getUint8(at) == 0x45 && // E
    d.getUint8(at + 1) == 0x78 && // x
    d.getUint8(at + 2) == 0x69 && // i
    d.getUint8(at + 3) == 0x66 && // f
    d.getUint8(at + 4) == 0 &&
    d.getUint8(at + 5) == 0;

DateTime? _readTiff(ByteData t) {
  final order = t.getUint16(0);
  final endian = switch (order) {
    0x4949 => Endian.little, // "II"
    0x4D4D => Endian.big, // "MM"
    _ => null,
  };
  if (endian == null || t.getUint16(2, endian) != 42) return null;

  final ifd0 = _entries(t, t.getUint32(4, endian), endian);
  String? original;
  String? offset;
  final exifAt = ifd0[_tagExifIfd];
  if (exifAt != null) {
    final exif = _entries(t, t.getUint32(exifAt + 8, endian), endian);
    original = _ascii(t, exif[_tagDateTimeOriginal], endian);
    offset = _ascii(t, exif[_tagOffsetTimeOriginal], endian);
  }
  final text = original ?? _ascii(t, ifd0[_tagDateTime], endian);
  return text == null ? null : parseExifDateTime(text, offset: offset);
}

/// tag → position of its 12-byte IFD entry.
Map<int, int> _entries(ByteData t, int at, Endian e) {
  if (at <= 0 || at + 2 > t.lengthInBytes) return const {};
  final count = t.getUint16(at, e);
  return {
    for (var i = 0; i < count; i++)
      if (at + 2 + i * 12 + 12 <= t.lengthInBytes) t.getUint16(at + 2 + i * 12, e): at + 2 + i * 12,
  };
}

String? _ascii(ByteData t, int? entry, Endian e) {
  if (entry == null || t.getUint16(entry + 2, e) != 2) return null; // type ASCII
  final count = t.getUint32(entry + 4, e);
  final at = count <= 4 ? entry + 8 : t.getUint32(entry + 8, e);
  if (count == 0 || at + count > t.lengthInBytes) return null;
  final chars = <int>[];
  for (var i = 0; i < count; i++) {
    final c = t.getUint8(at + i);
    if (c == 0) break;
    chars.add(c);
  }
  return String.fromCharCodes(chars).trim();
}

/// "2026:12:09 08:01:30" (camera local time) → a [DateTime]. With an
/// [offset] like "+05:30" the result is exact (UTC); without one it is the
/// phone's local time, which is what the camera used.
DateTime? parseExifDateTime(String text, {String? offset}) {
  final m = RegExp(r'^(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2}):(\d{2})').firstMatch(text);
  if (m == null) return null;
  final v = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
  if (v[0] < 1990 || v[1] < 1 || v[1] > 12 || v[2] < 1 || v[2] > 31) return null;
  final o = offset == null ? null : RegExp(r'^([+-])(\d{2}):(\d{2})$').firstMatch(offset.trim());
  if (o == null) return DateTime(v[0], v[1], v[2], v[3], v[4], v[5]);
  final sign = o.group(1) == '-' ? -1 : 1;
  final shift = Duration(hours: int.parse(o.group(2)!), minutes: int.parse(o.group(3)!)) * sign;
  return DateTime.utc(v[0], v[1], v[2], v[3], v[4], v[5]).subtract(shift);
}
