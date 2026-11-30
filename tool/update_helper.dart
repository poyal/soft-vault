import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import '../lib/update_protocol.dart';
import '../lib/bounded_file.dart';

String systemTool(String name) =>
    p.join(Platform.environment['SystemRoot']!, 'System32', '$name.exe');

Future<bool> alive(int id) async {
  final result = Platform.isWindows
      ? await Process.run(systemTool('tasklist'), [
          '/FI',
          'PID eq $id',
          '/FO',
          'CSV',
          '/NH',
        ])
      : await Process.run('/bin/kill', ['-0', '$id']);
  return Platform.isWindows
      ? result.stdout.toString().contains('"$id"')
      : result.exitCode == 0;
}

/// Only a tree that still matches a previously verified installation can be
/// discarded on a later update. In particular, preserve legacy portable apps.
Future<String> treeDigest(Directory directory) async {
  final entries = <String, String>{};
  await for (final entity in directory.list(
    recursive: true,
    followLinks: false,
  )) {
    final name = p.relative(entity.path, from: directory.path);
    if (entity is File) {
      entries[name] = (await sha256.bind(entity.openRead()).first).toString();
    } else if (entity is Link) {
      entries[name] = 'link:${await entity.target()}';
    } else if (entity is Directory) {
      entries[name] = 'directory';
    }
  }
  final sorted = [
    for (final name in entries.keys.toList()..sort()) [name, entries[name]],
  ];
  return sha256.convert(utf8.encode(jsonEncode(sorted))).toString();
}

Future<void> main(List<String> args) async {
  final root = Directory(args[0]),
      target = Directory(args[1]),
      data = Directory(args[2]);
  final oldPid = int.parse(args[3]);
  if (!p.isAbsolute(target.path) ||
      target.path == p.dirname(target.path) ||
      p.isWithin(target.path, data.path) ||
      p.isWithin(data.path, target.path) ||
      target.path == data.path ||
      !p.equals(root.path, p.join(data.path, 'updates')) ||
      !p.equals(await root.resolveSymbolicLinks(), root.path) ||
      !p.equals(
        await target.parent.resolveSymbolicLinks(),
        target.parent.path,
      ) ||
      (await target.exists() &&
          !p.equals(await target.resolveSymbolicLinks(), target.path))) {
    throw StateError('Unsafe update directories');
  }
  final lock = await File(
    p.join(root.path, 'helper.lock'),
  ).open(mode: FileMode.append);
  await lock.lock(FileLock.exclusive);
  final journal = File(p.join(root.path, 'transaction.json'));
  // Reject invalid recovery input before entering the rollback handler.
  late final Map<String, dynamic>? prior;
  try {
    prior = await readUpdateJournal(journal, target.path, data.path);
    if (prior != null && ['prepared', 'installed'].contains(prior['state'])) {
      await checkRecoveryFiles(prior, root);
    }
  } catch (_) {
    await lock.close();
    rethrow;
  }
  final recovering =
      prior != null && ['prepared', 'installed'].contains(prior['state']);
  String? snapshotHash = recovering ? prior['snapshotHash'] as String : null;
  String? installedTreeHash = recovering
      ? prior['installedTreeHash'] as String?
      : null;
  final previousTreeHash =
      prior?[prior['state'] == 'complete'
          ? 'installedTreeHash'
          : 'previousTreeHash'];
  final random = Random.secure();
  final token = recovering
      ? prior['transaction'] as String
      : List.generate(
          16,
          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
  Directory workFor(String id) => Directory('${target.path}.update-$id');
  Directory snapshotFor(String id) =>
      Directory(p.join(root.path, 'database-$id'));
  final work = workFor(token), snapshot = snapshotFor(token);
  final backup = Directory(p.join(work.path, 'previous'));
  final stage = Directory(p.join(work.path, 'stage'));
  const dbNames = ['vault.sqlite', 'privacy.sqlite'];
  final names = [
    for (final name in dbNames)
      for (final suffix in ['', '-wal', '-shm']) '$name$suffix',
  ];
  Future<bool> owned(Directory dir, String id) async {
    if (!await dir.exists() ||
        !p.equals(await dir.resolveSymbolicLinks(), dir.path))
      return false;
    final marker = File(p.join(dir.path, 'transaction-id'));
    return await marker.exists() &&
        utf8.decode(await readBoundedFile(marker, 32)) == id;
  }

  Future<void> reserve(Directory dir) async {
    if (await FileSystemEntity.type(dir.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError('Update workspace already exists');
    }
    await dir.create();
    await File(
      p.join(dir.path, 'transaction-id'),
    ).writeAsString(token, flush: true);
  }

  final health = File(p.join(root.path, 'healthy-$token'));
  Future<bool> healthReady() async =>
      await health.exists() &&
      utf8.decode(await readBoundedFile(health, 5)) == 'ready';
  var replaced = false;
  var prepared = recovering;
  var workReserved = false;
  var snapshotReserved = false;
  var phase = 'waiting';
  Future<void> retryFile(Future<void> Function() action) async {
    for (var attempt = 0; ; attempt++) {
      try {
        await action();
        return;
      } on FileSystemException {
        if (attempt >= 20) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
  }

  Process? child;
  Future<void> record(String state) async {
    final next = File('${journal.path}.$token.tmp');
    await next.writeAsString(
      jsonEncode({
        'state': state,
        'transaction': token,
        'snapshotHash': snapshotHash,
        'installedTreeHash': installedTreeHash,
        'previousTreeHash': previousTreeHash,
        'target': target.path,
        'data': data.path,
        'childPid': child?.pid,
      }),
      flush: true,
    );
    await next.rename(journal.path);
  }

  Future<void> launch({bool check = false}) async {
    final exe = Platform.isWindows
        ? p.join(target.path, 'soft_vault.exe')
        : p.join(target.path, 'Contents', 'MacOS', 'Soft Vault');
    child = await Process.start(
      exe,
      check ? ['--update-ready', health.path] : [],
      workingDirectory: root.path,
    );
    unawaited(child!.stdout.drain<void>());
    unawaited(child!.stderr.drain<void>());
  }

  try {
    for (var i = 0; await alive(oldPid); i++) {
      if (i >= 120) throw StateError('App did not exit');
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (args.contains('--recover') && !recovering) return;
    if (prior != null) {
      final state = prior['state'];
      if (state != 'complete' && state != 'rolledBack') {
        final running =
            prior['childPid'] is int && await alive(prior['childPid']);
        if (state == 'installed' && await healthReady()) {
          await record('complete');
          if (!running) await launch();
          return;
        }
        if (running) return;
        replaced = await backup.exists();
        if (!replaced && !await target.exists())
          throw StateError('Installation and backup missing');
        throw StateError('Recover interrupted transaction');
      }
    }
    phase = 'verify';
    final manifest = await verifyManifest(
      await readBoundedFile(
        File(p.join(root.path, 'update.json')),
        2 * 1024 * 1024,
      ),
      utf8.decode(
        await readBoundedFile(File(p.join(root.path, 'update.json.sig')), 256),
      ),
      args[4],
    );
    if (args.length >= 7 &&
        (compareVersions(manifest['version'], args[5]) <= 0 ||
            compareVersions(manifest['version'], args[6]) != 0)) {
      throw const FormatException(
        'Update version differs from the selected release',
      );
    }
    final asset =
        manifest['platforms'][Platform.isWindows
                ? 'windows-x64'
                : 'macos-arm64']
            as Map<String, dynamic>;
    final zip = File(p.join(root.path, 'package.zip'));
    final bytes = await readBoundedFile(zip, 512 * 1024 * 1024);
    if (bytes.length != asset['size'] ||
        sha256.convert(bytes).toString() != asset['sha256']) {
      throw const FormatException(
        'Downloaded package does not match the manifest',
      );
    }
    phase = 'extract';
    await reserve(work);
    workReserved = true;
    await stage.create();
    final archive = ZipDecoder().decodeBytes(bytes);
    if (archive.length > 65536)
      throw const FormatException('Too many archive entries');
    var expanded = 0;
    final prefix = Platform.isWindows
        ? 'SoftVault-Windows/app/'
        : 'SoftVault-macOS-arm64/Soft Vault.app/';
    final links = <ArchiveFile>[];
    for (final entry in archive) {
      expanded += entry.size;
      if (entry.size < 0 ||
          entry.size > 512 * 1024 * 1024 ||
          expanded > 2 * 1024 * 1024 * 1024) {
        throw const FormatException('Update package expands beyond its limit');
      }
      final name = entry.name.replaceAll('\\', '/');
      if (name.startsWith('/') ||
          name.split('/').contains('..') ||
          name.contains(':'))
        throw const FormatException('Unsafe archive path');
      if (!name.startsWith(prefix)) continue;
      final relative = name.substring(prefix.length);
      if (relative.isEmpty) continue;
      final destination = p.join(stage.path, relative);
      if (!p.isWithin(stage.path, p.normalize(destination)))
        throw const FormatException('Unsafe archive path');
      if (entry.isSymbolicLink) {
        final link = entry.symbolicLink!;
        if (p.isAbsolute(link) ||
            !p.isWithin(
              stage.path,
              p.normalize(p.join(p.dirname(destination), link)),
            ))
          throw const FormatException('Unsafe link');
        links.add(entry);
        continue;
      }
      if (entry.isFile) {
        final file = File(destination);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(entry.content);
        if (!Platform.isWindows)
          await Process.run('/bin/chmod', [
            (entry.unixPermissions & 0x1ff).toRadixString(8),
            destination,
          ]);
      } else {
        await Directory(destination).create(recursive: true);
      }
    }
    for (final entry in links) {
      final link = Link(
        p.join(stage.path, entry.name.substring(prefix.length)),
      );
      await link.parent.create(recursive: true);
      await link.create(entry.symbolicLink!);
    }
    final exe = Platform.isWindows
        ? p.join(stage.path, 'soft_vault.exe')
        : p.join(stage.path, 'Contents', 'MacOS', 'Soft Vault');
    if (!await File(exe).exists()) throw StateError('Incomplete package');
    installedTreeHash = await treeDigest(stage);
    phase = 'backup-database';
    await reserve(snapshot);
    snapshotReserved = true;
    final hashes = <String, String>{};
    for (final name in names) {
      final file = File(p.join(data.path, name));
      if (!await file.exists()) continue;
      final saved = await file.copy(p.join(snapshot.path, name));
      hashes[name] = (await sha256.bind(saved.openRead()).first).toString();
    }
    final inventory = utf8.encode(jsonEncode(hashes));
    snapshotHash = sha256.convert(inventory).toString();
    await File(
      p.join(snapshot.path, 'contents.json'),
    ).writeAsBytes(inventory, flush: true);
    if (await health.exists()) await health.delete();
    await record('prepared');
    prepared = true;
    phase = 'backup-application';
    await retryFile(() async {
      await target.rename(backup.path);
    });
    replaced = true;
    phase = 'install-application';
    await retryFile(() async {
      await stage.rename(target.path);
    });
    await record('installed');
    phase = 'startup-health';
    await launch(check: true);
    await record('installed');
    for (var i = 0; !await healthReady(); i++) {
      if ((i >= 90 || !await alive(child!.pid)) && !await healthReady())
        throw StateError('Startup failed');
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    await record('complete');
    // Cleanup must not roll back an already healthy installation.
    try {
      final oldError = File(p.join(root.path, 'last-error.txt'));
      if (await oldError.exists()) await oldError.delete();
      final previousToken = prior?['transaction'];
      if (previousToken is! String) return;
      final oldWork = workFor(previousToken);
      if (await owned(oldWork, previousToken)) {
        var disposable = true;
        await for (final entry in oldWork.list(followLinks: false)) {
          if (entry is File && p.basename(entry.path) == 'transaction-id')
            continue;
          final expected = switch (p.basename(entry.path)) {
            'previous' => prior?['previousTreeHash'],
            'failed-install' || 'stage' => prior?['installedTreeHash'],
            _ => null,
          };
          if (entry is! Directory ||
              expected is! String ||
              await treeDigest(entry) != expected) {
            disposable = false;
            break;
          }
        }
        if (disposable) await oldWork.delete(recursive: true);
      }
      final oldSnapshot = snapshotFor(previousToken);
      if (await owned(oldSnapshot, previousToken))
        await oldSnapshot.delete(recursive: true);
      final previousHealth = File(p.join(root.path, 'healthy-$previousToken'));
      if (await previousHealth.exists()) await previousHealth.delete();
    } on Exception catch (error) {
      stderr.writeln('Could not remove prior update files: $error');
    }
  } catch (failure) {
    await File(
      p.join(root.path, 'failure-type.txt'),
    ).writeAsString(failure.runtimeType.toString());
    if (await alive(oldPid)) return;
    if (child != null && await alive(child!.pid)) {
      if (Platform.isWindows) {
        await Process.run(systemTool('taskkill'), [
          '/PID',
          '${child!.pid}',
          '/T',
          '/F',
        ]);
      } else {
        child!.kill(ProcessSignal.sigkill);
      }
    }
    if (child != null) await child!.exitCode;
    if (replaced) {
      if (!await owned(work, token) ||
          !await owned(snapshot, token) ||
          !p.equals(await backup.resolveSymbolicLinks(), backup.path)) {
        throw StateError('Cannot verify rollback directories');
      }
      final inventory = await readBoundedFile(
        File(p.join(snapshot.path, 'contents.json')),
        4096,
      );
      if (sha256.convert(inventory).toString() != snapshotHash)
        throw StateError('Snapshot inventory changed');
      final hashes = jsonDecode(utf8.decode(inventory)) as Map;
      for (final entry in hashes.entries) {
        if (!names.contains(entry.key)) throw StateError('Invalid snapshot');
        final saved = File(p.join(snapshot.path, entry.key));
        if ((await sha256.bind(saved.openRead()).first).toString() !=
            entry.value) {
          throw StateError('Incomplete database snapshot');
        }
      }
      if (await target.exists()) {
        await retryFile(() async {
          await target.rename(p.join(work.path, 'failed-install'));
        });
      }
      for (final name in names) {
        final file = File(p.join(data.path, name));
        if (hashes.containsKey(name)) {
          await File(p.join(snapshot.path, name)).copy(file.path);
        } else if (await file.exists()) {
          await file.delete();
        }
      }
      await backup.rename(target.path);
    }
    if (recovering &&
        (!await owned(work, token) || !await owned(snapshot, token)))
      rethrow;
    if (prepared) {
      await record('rolledBack');
    } else {
      if (workReserved && await owned(work, token))
        await work.delete(recursive: true);
      if (snapshotReserved && await owned(snapshot, token))
        await snapshot.delete(recursive: true);
    }
    await File(p.join(root.path, 'last-error.txt')).writeAsString(
      'Update failed at $phase: $failure.',
    );
    if (await target.exists()) await launch();
  } finally {
    await lock.unlock();
    await lock.close();
  }
}
