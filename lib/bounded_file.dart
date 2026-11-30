import 'dart:io';
import 'dart:typed_data';

Future<Uint8List> readBoundedFile(File file, int maximumBytes) async {
  final handle = await file.open();
  try {
    final size = await handle.length();
    if (size > maximumBytes) throw const FormatException('파일 크기 제한을 초과했습니다.');
    final bytes = await handle.read(size);
    if (bytes.length != size || await handle.length() != size) {
      throw const FormatException('읽는 동안 파일이 변경되었습니다.');
    }
    return bytes;
  } finally {
    await handle.close();
  }
}
