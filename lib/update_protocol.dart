import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'bounded_file.dart';

Future<Map<String, dynamic>?> readUpdateJournal(
  File file,
  String target,
  String data,
) async {
  if (!await file.exists()) return null;
  final value = jsonDecode(utf8.decode(await readBoundedFile(file, 8192)));
  if (value is! Map<String, dynamic> ||
      ![
        'prepared',
        'installed',
        'complete',
        'rolledBack',
      ].contains(value['state']) ||
      value['target'] is! String ||
      value['data'] is! String ||
      (value['childPid'] != null &&
          (value['childPid'] is! int || value['childPid'] <= 0))) {
    throw const FormatException('업데이트 복구 기록을 확인할 수 없습니다.');
  }
  if (!p.equals(value['target'], target) || !p.equals(value['data'], data)) {
    if (['complete', 'rolledBack'].contains(value['state'])) return null;
    throw const FormatException('업데이트 복구 기록의 설치 위치가 다릅니다.');
  }
  final token = value['transaction'];
  final active = ['prepared', 'installed'].contains(value['state']);
  final digest = RegExp(r'^[a-f0-9]{64}$');
  for (final field in ['previousTreeHash', 'installedTreeHash']) {
    final hash = value[field];
    if (hash != null && (hash is! String || !digest.hasMatch(hash))) {
      throw const FormatException('설치 사본의 해시를 확인할 수 없습니다.');
    }
  }
  if (active &&
      (value['snapshotHash'] is! String ||
          !digest.hasMatch(value['snapshotHash']))) {
    throw const FormatException('복구 데이터 목록을 확인할 수 없습니다.');
  }
  if ((token != null || ['prepared', 'installed'].contains(value['state'])) &&
      (token is! String || !RegExp(r'^[a-f0-9]{32}$').hasMatch(token))) {
    throw const FormatException('업데이트 복구 사본을 직접 확인해 주세요.');
  }
  return value;
}

Future<void> checkRecoveryFiles(
  Map<String, dynamic> record,
  Directory root,
) async {
  final token = record['transaction'] as String;
  final work = Directory('${record['target']}.update-$token');
  final snapshot = Directory(p.join(root.path, 'database-$token'));
  for (final dir in [work, snapshot]) {
    if (!p.equals(await dir.resolveSymbolicLinks(), dir.path) ||
        utf8.decode(
              await readBoundedFile(
                File(p.join(dir.path, 'transaction-id')),
                32,
              ),
            ) !=
            token) {
      throw const FormatException('업데이트 복구 사본의 위치가 변경되었습니다.');
    }
  }
  final inventory = await readBoundedFile(
    File(p.join(snapshot.path, 'contents.json')),
    4096,
  );
  if (record['state'] == 'installed' &&
      !await Directory(p.join(work.path, 'previous')).exists()) {
    throw const FormatException('이전 설치 사본을 찾을 수 없습니다.');
  }
  if (sha256.convert(inventory).toString() != record['snapshotHash']) {
    throw const FormatException('업데이트 복구 목록이 손상되었습니다.');
  }
  final files = jsonDecode(utf8.decode(inventory)) as Map;
  for (final file in files.entries) {
    if (!RegExp(
      r'^(vault|privacy)\.sqlite(-wal|-shm)?$',
    ).hasMatch(file.key as String)) {
      throw const FormatException('잘못된 복구 목록');
    }
    final saved = File(p.join(snapshot.path, file.key));
    if ((await sha256.bind(saved.openRead()).first).toString() != file.value) {
      throw const FormatException('데이터베이스 보호 사본이 손상되었습니다.');
    }
  }
}

int compareVersions(String a, String b) {
  List<int> parse(String s) {
    final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$').firstMatch(s);
    if (m == null) throw const FormatException('Invalid stable version');
    return [for (var i = 1; i <= 4; i++) int.parse(m.group(i) ?? '0')];
  }

  final x = parse(a), y = parse(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

Future<Map<String, dynamic>> verifyManifest(
  List<int> bytes,
  String signature,
  String key,
) async {
  if (!await Ed25519().verify(
    bytes,
    signature: Signature(
      base64Decode(signature.trim()),
      publicKey: SimplePublicKey(base64Decode(key), type: KeyPairType.ed25519),
    ),
  )) {
    throw const FormatException('업데이트 서명을 확인할 수 없습니다.');
  }
  final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  compareVersions(manifest['version'] as String, '0.0.0');
  return manifest;
}

Uri downloadUri(String value) {
  final uri = Uri.parse(value);
  if (uri.scheme != 'https' ||
      uri.host != 'github.com' ||
      !uri.path.startsWith('/poyal/soft-vault/releases/download/') ||
      uri.userInfo.isNotEmpty) {
    throw const FormatException('Invalid update URL');
  }
  return uri;
}

Future<void> verifyPackage(File file, Map<String, dynamic> asset) async {
  if (await file.length() != asset['size'] ||
      (await sha256.bind(file.openRead()).first).toString() !=
          asset['sha256']) {
    throw const FormatException('다운로드 파일이 손상되었습니다. 다시 다운로드하세요.');
  }
}
