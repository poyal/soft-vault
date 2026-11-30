part of 'main.dart';

extension _HomeFeatures on _VaultHomeState {
  Future<void> relinkFile({int? mediaId}) => guard(() async {
    final item = mediaId == null
        ? current
        : await widget.library.mediaById(mediaId);
    if (item == null) return;
    final file = await openFile();
    if (file == null || !mounted) return;
    final duplicates = await widget.library.db.query(
      'media',
      where: 'path = ? AND id != ?',
      whereArgs: [file.path, item['id']],
    );
    var replace = false;
    if (duplicates.isNotEmpty) {
      replace =
          await showDeckDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('파일 연결 교체'),
              content: const Text(
                '선택한 경로가 이미 등록되어 있습니다. 해당 경로의 목록 항목을 현재 파일의 기록으로 교체합니다. 실제 파일은 삭제하지 않습니다.',
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('취소'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('기록 교체'),
                ),
              ],
            ),
          ) ??
          false;
      if (!replace) return;
    }
    await prepareFileWork();
    await widget.library.relink(
      item['id'] as int,
      file.path,
      replaceIndexEntry: replace,
    );
    update(() => current = null);
    await refresh();
    await watchFolders();
  });
  Future<void> externalSubtitle() => guard(() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: '자막', extensions: ['srt', 'ass', 'ssa', 'smi']),
      ],
    );
    if (file != null)
      await player.setSubtitleTrack(SubtitleTrack.uri(file.path));
  });
  Future<void> decoderSettings() async {
    await showDeckDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('디코더 · 싱크'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: player.state.track.audio.id,
                  decoration: const InputDecoration(labelText: '음성 트랙'),
                  items: player.state.tracks.audio
                      .map(
                        (track) => DropdownMenuItem(
                          value: track.id,
                          child: Text(
                            track.title ?? track.language ?? track.id,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id != null)
                      player.setAudioTrack(
                        player.state.tracks.audio.firstWhere(
                          (track) => track.id == id,
                        ),
                      );
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue:
                      player.state.tracks.subtitle.any(
                        (track) => track.id == player.state.track.subtitle.id,
                      )
                      ? player.state.track.subtitle.id
                      : null,
                  decoration: const InputDecoration(labelText: '자막 트랙'),
                  items: player.state.tracks.subtitle
                      .map(
                        (track) => DropdownMenuItem(
                          value: track.id,
                          child: Text(
                            track.title ?? track.language ?? track.id,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id != null)
                      player.setSubtitleTrack(
                        player.state.tracks.subtitle.firstWhere(
                          (track) => track.id == id,
                        ),
                      );
                  },
                ),
                OutlinedButton(
                  onPressed: externalSubtitle,
                  child: const Text('외부 자막 열기'),
                ),
                SwitchListTile(
                  title: const Text('소프트웨어 디코딩'),
                  subtitle: const Text('하드웨어 가속 오류 시 사용'),
                  value: softwareDecoding,
                  onChanged: (value) async {
                    await (player.platform as NativePlayer).setProperty(
                      'hwdec',
                      value ? 'no' : 'auto',
                    );
                    update(() => softwareDecoding = value);
                  },
                ),
                Text('자막 지연 ${subtitleDelay.toStringAsFixed(1)}초'),
                Slider(
                  value: subtitleDelay,
                  min: -5,
                  max: 5,
                  divisions: 100,
                  onChanged: (value) {
                    update(() => subtitleDelay = value);
                    guard(
                      () => (player.platform as NativePlayer).setProperty(
                        'sub-delay',
                        '$value',
                      ),
                    );
                  },
                ),
                Text('음성 지연 ${audioDelay.toStringAsFixed(1)}초'),
                Slider(
                  value: audioDelay,
                  min: -5,
                  max: 5,
                  divisions: 100,
                  onChanged: (value) {
                    update(() => audioDelay = value);
                    guard(
                      () => (player.platform as NativePlayer).setProperty(
                        'audio-delay',
                        '$value',
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('닫기'),
            ),
          ],
        ),
      ),
    );
  }

  List<int> get targets => [if (current != null) current!['id'] as int];
  Future<void> initialize() => guard(() async {
    await windowManager.setPreventClose(true);
    await keys.load();
    sidebarWidth = (await widget.library.readSetting('sidebar_width') as num?)
        ?.toDouble();
    final pendingTrash = await widget.library.readSetting('pending_trash');
    if (pendingTrash is Map &&
        pendingTrash['id'] is int &&
        pendingTrash['path'] is String) {
      if (pendingTrash['moved'] == true) {
        final rows = await widget.library.db.query(
          'media',
          where: 'id=? AND path=?',
          whereArgs: [pendingTrash['id'], pendingTrash['path']],
        );
        if (rows.isNotEmpty) {
          final row = rows.single;
          final path = row['path'] as String, folder = row['folder'] as String;
          if (p.isWithin(folder, path) &&
              (await widget.library.folders()).contains(folder) &&
              !await File(path).exists())
            await widget.library.forgetTrashed(pendingTrash['id']);
        }
      }
      await widget.library.setting('pending_trash', {});
    }
    await jobs.recover();
    if (closing || !mounted) return;
    await refresh();
    await watchFolders();
    if (closing || !mounted) return;
    playerEvents.add(
      player.stream.playing.listen((playing) {
        if (playing) {
          enrichmentCancelled = true;
        } else {
          resumeBackgroundWork();
        }
        update(() {});
      }),
    );
    playerEvents.add(player.stream.tracks.listen((_) => update(() {})));
    playerEvents.add(
      player.stream.position.listen((position) {
        if (playbackMediaId == null || closing) return;
        if (playbackCompleted &&
            player.state.playing &&
            position > Duration.zero &&
            position < player.state.duration * .9) {
          playbackCompleted = false;
          playbackSession = newPlaybackSession(playbackMediaId!, Duration.zero);
        }
        final session = playbackSession;
        if (session != null) {
          guard(
            () => session.observe(
              position,
              player.state.duration,
              player.state.playing,
            ),
          );
        }
      }),
    );
    playerEvents.add(
      player.stream.error.listen((message) => update(() => error = message)),
    );
    poll = Timer.periodic(const Duration(seconds: 30), (_) => rescanLibrary());
    progressTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => guard(persistProgress),
    );
    playerEvents.add(
      player.stream.completed.listen((completed) {
        if (completed) {
          playbackCompleted = true;
          guard(() => persistProgress(completed: true));
        }
      }),
    );
    await rescanLibrary();
    if (mounted &&
        folders.isEmpty &&
        items.isEmpty &&
        await widget.library.readSetting('welcome_seen') != true) {
      await widget.library.setting('welcome_seen', true);
      if (!mounted) return;
      final start = await showDeckDialog<bool>(
        context: context,
        builder: (_) => const WelcomeDialog(),
      );
      if (start == true) await connect();
    }
  });
  Future<void> watchFolders() async {
    for (final watcher in watchers) {
      await watcher.cancel();
    }
    watchers.clear();
    if (closing || !mounted) return;
    for (final root in await widget.library.folders()) {
      if (!await Directory(root).exists() ||
          !p.equals(await Library.canonicalPath(root), root))
        continue;
      if (closing || !mounted) return;
      try {
        watchers.add(
          Directory(root).watch(recursive: true).listen((_) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 800), rescanLibrary);
          }, onError: (_) {}),
        );
      } on FileSystemException {
        /* Periodic scanning remains available. */
      }
    }
  }

  Future<void> rescanLibrary({bool notify = false}) async {
    if (closing || scanFuture != null || jobs.running || !mounted) return;
    if (!notify && playbackBusy) {
      backgroundScanPending = true;
      return;
    }
    backgroundScanPending = false;
    final work = guard(() async {
      for (final root in await widget.library.folders()) {
        if (!notify && playbackBusy) {
          backgroundScanPending = true;
          break;
        }
        var interrupted = false;
        await widget.library.scan(
          root,
          verifyContents: false,
          cancelled: () {
            if (closing || (!notify && playbackBusy)) interrupted = true;
            return interrupted;
          },
        );
        if (interrupted) {
          backgroundScanPending = true;
          break;
        }
      }
      await refresh();
      if (!playbackBusy) {
        await rules.runAutomatic(
          skipIds: {if (playbackMediaId != null) playbackMediaId!},
        );
      }
      await refresh();
      if (notify && mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('전체 폴더 새로고침을 마쳤습니다.')));
    });
    scanFuture = work;
    if (mounted) update(() {});
    try {
      await work;
    } finally {
      scanFuture = null;
      if (mounted) update(() {});
    }
    unawaited(enrichLibrary());
  }

  Future<void> enrichLibrary() async {
    if (closing ||
        !mounted ||
        playbackBusy ||
        enrichmentPaused ||
        enrichmentFuture != null)
      return;
    enrichmentCancelled = false;
    final work = guard(() async {
      await mediaTools.enrich(
        cancelled: () =>
            enrichmentCancelled || playbackBusy || closing || !mounted,
        progress: (done, total) => update(() {
          enrichmentDone = done;
          enrichmentTotal = total;
        }),
        changed: refresh,
      );
    });
    update(() {
      enrichmentFuture = work;
    });
    try {
      await work;
    } finally {
      update(() => enrichmentFuture = null);
    }
  }

  Future<void> stopEnrichment() async {
    enrichmentCancelled = true;
    await enrichmentFuture;
  }

  bool get playbackBusy =>
      openingMedia ||
      seeks.busy ||
      (player.state.playing && !player.state.completed);

  void seekActivityChanged() {
    if (seeks.busy) {
      enrichmentCancelled = true;
    } else {
      resumeBackgroundWork();
    }
  }

  void resumeBackgroundWork() {
    backgroundResume?.cancel();
    if (closing || !mounted) return;
    backgroundResume = Timer(const Duration(milliseconds: 300), () async {
      if (closing || !mounted || playbackBusy) return;
      if (backgroundScanPending) await rescanLibrary();
      await enrichLibrary();
    });
  }

  Future<void> openMedia(
    Map<String, Object?> item, {
    bool fromStart = false,
    Duration? position,
  }) {
    // Queue preparation as well as the native open. Database reads and progress
    // persistence can otherwise reorder rapid requests before Playback sees them.
    final next = mediaOpenTail.then(
      (_) => guard(() async {
        if (closing || sessionLocking) return;
        await persistProgress();
        await seeks.suspend();
        seekKeys.clear();
        openingMedia = true;
        try {
          await stopEnrichment();
          item = await widget.library.mediaById(item['id'] as int);
          final path = await widget.library.checkedVideoPath(item);
          if (closing || sessionLocking) return;
          playbackMediaId = null;
          playbackSession = null;
          playbackCompleted = false;
          final resume =
              position ??
              (fromStart
                  ? Duration.zero
                  : Duration(milliseconds: item['resume_ms'] as int));
          await playback.open(path, start: resume);
          if (closing || sessionLocking) return;
          playbackMediaId = item['id'] as int;
          playbackRating = item['rating'] as int?;
          playbackSession = newPlaybackSession(playbackMediaId!, resume);
          await (player.platform as NativePlayer).setProperty('mute', 'no');
          update(() {
            current = item;
            playingView = true;
            view = 'files';
            muted = false;
          });
        } finally {
          openingMedia = false;
          if (!closing) seeks.resume();
          resumeBackgroundWork();
        }
      }),
    );
    mediaOpenTail = next;
    return next;
  }

  PlaybackSession newPlaybackSession(int mediaId, Duration start) {
    final startedAt = DateTime.now();
    return PlaybackSession(() async {
      await widget.library.recordPlayback(mediaId, startedAt, start);
      if (mounted && !closing) unawaited(refresh());
    });
  }

  Future<void> rateTargets(int? value) => guard(() async {
    if (playingView && playbackMediaId != null) {
      await ratePlayback(value);
      return;
    }
    await widget.library.batchEdit(targets, rating: value, setRating: true);
    await refresh();
  });

  Future<void> ratePlayback(int? value) => guard(() async {
    final id = playbackMediaId;
    if (id == null) return;
    await widget.library.edit(id, {'rating': value});
    if (mounted && playbackMediaId == id) {
      update(() => playbackRating = value);
    }
    await refresh();
  });
  Future<void> seekBy(int seconds) async {
    seeks.relative(Duration(seconds: seconds), precise: seconds.abs() == 1);
    await seeks.finish();
  }

  Future<void> changeVolume(double value) async {
    final raising = value > player.state.volume;
    await playback.setVolume(value);
    if (raising) {
      await (player.platform as NativePlayer).setProperty('mute', 'no');
      update(() => muted = false);
    }
  }

  Future<void> command(String command) => guard(() async {
    if (view != 'files' && !['search', 'help'].contains(command)) return;
    if (command.startsWith('rate')) {
      await rateTargets(int.parse(command.substring(4)));
      return;
    }
    switch (command) {
      case 'clearRating':
        await rateTargets(null);
        return;
      case 'search':
        await search();
        return;
      case 'move':
        await moveFiles();
        return;
      case 'detail':
      case 'actors':
        await edit();
        return;
      case 'tags':
        await edit();
        return;
      case 'help':
        if (expanded) {
          await setNativeFullscreen(false);
          expanded = false;
        }
        update(() => view = 'settings');
        return;
    }
    if (view != 'files' || current == null) return;
    if (command == 'next' || command == 'previous') {
      final index = items.indexWhere((item) => item['id'] == current!['id']);
      final next = index + (command == 'next' ? 1 : -1);
      if (next >= 0 && next < items.length) {
        if (playingView) {
          await openMedia(items[next]);
        } else {
          await select(items[next]);
        }
      }
      return;
    }
    if (current!['type'] != 'video') return;
    if (command == 'pause' && !playingView) {
      await openMedia(current!);
      return;
    }
    if (!playingView) return;
    switch (command) {
      case 'pause':
        await player.playOrPause();
        await persistProgress();
      case 'back':
        await seekBy(-5);
      case 'forward':
        await seekBy(5);
      case 'preciseBack':
        await seekBy(-1);
      case 'preciseForward':
        await seekBy(1);
      case 'volumeUp':
        await changeVolume(player.state.volume + 5);
      case 'volumeDown':
        await changeVolume(player.state.volume - 5);
      case 'mute':
        await (player.platform as NativePlayer).setProperty(
          'mute',
          muted ? 'no' : 'yes',
        );
        update(() => muted = !muted);
      case 'fullscreen':
        final nextFullscreen = !await windowManager.isFullScreen();
        await setNativeFullscreen(nextFullscreen);
        update(() => expanded = nextFullscreen);
      case 'slower':
        await player.setRate((player.state.rate - .25).clamp(.25, 3));
      case 'faster':
        await player.setRate((player.state.rate + .25).clamp(.25, 3));
      case 'normalSpeed':
        await player.setRate(1);
      case 'undoSeek':
        await seeks.undo();
    }
  });
  bool handleKey(KeyEvent event) {
    if (closing) return false;
    if (event is KeyUpEvent && seekKeys.remove(event.logicalKey)) {
      if (seekKeys.isEmpty) unawaited(seeks.finish());
      return true;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) {
        unawaited(seeks.cancel());
        seekKeys.clear();
        guard(playback.panic);
      }
      return true;
    }
    if (capturing || ModalRoute.of(context)?.isCurrent == false) return false;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus?.widget is EditableText ||
        focus?.findAncestorStateOfType<EditableTextState>() != null)
      return false;
    if ([
          LogicalKeyboardKey.digit0,
          LogicalKeyboardKey.numpad0,
        ].contains(event.logicalKey) &&
        !HardwareKeyboard.instance.isShiftPressed) {
      guard(playback.silence);
      return true;
    }
    final action = keys.resolve(event);
    // Settings owns activation/navigation; global search and help still work.
    if (view == 'settings' && action != 'search' && action != 'help')
      return false;
    if (action == null) return false;
    const seekSteps = {
      'back': -5,
      'forward': 5,
      'preciseBack': -1,
      'preciseForward': 1,
    };
    if (playingView && view == 'files' && seekSteps.containsKey(action)) {
      seekKeys.add(event.logicalKey);
      seeks.relative(
        Duration(seconds: seekSteps[action]!),
        repeat: event is KeyRepeatEvent,
        precise: action.startsWith('precise'),
      );
      return true;
    }
    if (event is KeyRepeatEvent &&
        ![
          'back',
          'forward',
          'preciseBack',
          'preciseForward',
          'volumeUp',
          'volumeDown',
        ].contains(action))
      return true;
    command(action);
    return true;
  }

  Future<void> moveFiles({
    String? destination,
    bool rename = false,
    List<int>? ids,
  }) async {
    await showFileJobs(
      context,
      widget.library,
      jobs,
      ids ?? targets,
      target: destination,
      rename: rename,
      prepare: () async {
        await scanFuture;
        await stopEnrichment();
        await persistProgress();
        await seeks.cancel();
        playbackMediaId = null;
        await playback.silence();
        await player.stop();
        update(() => playingView = false);
      },
      changed: () async {
        if (current != null) {
          final row = await widget.library.db.query(
            'media',
            where: 'id = ?',
            whereArgs: [current!['id']],
          );
          update(() => current = row.isEmpty ? null : row.single);
        }
        await refresh();
      },
    );
  }

  Future<void> filters() => guard(() async {
    final entities = await Future.wait([
      widget.library.entities('actors'),
      widget.library.entities('tags'),
    ]);
    filterActorNames = {
      for (final row in entities[0]) row['id'] as int: row['name'] as String,
    };
    filterTagNames = {
      for (final row in entities[1]) row['id'] as int: row['name'] as String,
    };
    if (!mounted) return;
    final result = await showDeckDialog<LibraryFilter>(
      context: context,
      builder: (_) => LibraryFilterDialog(
        initial: libraryFilter,
        actors: entities[0],
        tags: entities[1],
        validate: (draft) async {
          final latest = await Future.wait([
            widget.library.entities('actors'),
            widget.library.entities('tags'),
          ]);
          return draft.withIds(
            actors: draft.actorIds.where(
              (id) => latest[0].any((r) => r['id'] == id),
            ),
            tags: draft.tagIds.where(
              (id) => latest[1].any((r) => r['id'] == id),
            ),
          );
        },
      ),
    );
    if (result != null) {
      libraryFilter = result;
      minimumRating = null;
      unrated = false;
      await refresh();
    }
  });

  void changeLibraryFilter(LibraryFilter value) {
    update(() => libraryFilter = value);
    guard(refresh);
  }

  Future<void> exportBackup() => guard(() async {
    final location = await getSaveLocation(
      suggestedName: 'soft-vault-backup.json',
    );
    if (location != null) await widget.library.exportTo(File(location.path));
  });
  Future<void> restoreBackup() => guard(() async {
    if (jobs.running) throw StateError('파일 작업이 끝난 뒤 복원하세요.');
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: '백업', extensions: ['json']),
      ],
    );
    if (file == null || !mounted) return;
    final confirmed = await showDeckDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('라이브러리 백업 복원'),
        content: const Text(
          '현재 기록을 자동 백업하고 메타데이터를 교체합니다. 이 기기에서 연결한 적 없는 폴더와 이미지는 다시 선택해 주세요. 자동 이동 규칙은 복원 후 직접 켜야 합니다.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('복원'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await prepareFileWork();
    await widget.library.exportTo(
      File(
        p.join(
          p.dirname(widget.library.db.path),
          'before-restore-${DateTime.now().millisecondsSinceEpoch}.json',
        ),
      ),
    );
    await widget.library.restoreFrom(File(file.path));
    update(() {
      current = null;
      playingView = false;
    });
    await refresh();
    await watchFolders();
  });
  Future<void> openExternal({int? mediaId}) => guard(() async {
    final item = mediaId == null
        ? current
        : await widget.library.mediaById(mediaId);
    if (item == null) return;
    final path = await widget.library.checkedVideoPath(item);
    await DesktopFiles.openVideo(path);
  });
  Widget get navigation => Container(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 15),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0xff303c48))),
    ),
    child: Row(
      children: [
        for (final entry in {
          'files': ('파일', 'film'),
          'actors': ('배우', 'person'),
          'tags': ('태그', 'tag'),
        }.entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 7),
              child: OutlinedButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  backgroundColor: view == entry.key
                      ? const Color(0xff2a3b4b)
                      : Colors.transparent,
                  foregroundColor: view == entry.key
                      ? const Color(0xffa9cbe1)
                      : DeckDesign.muted,
                ),
                onPressed: () => update(() => view = entry.key),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    DesignIcon(
                      entry.value.$2,
                      size: 15,
                      color: view == entry.key
                          ? const Color(0xffa9cbe1)
                          : DeckDesign.muted,
                    ),
                    const SizedBox(width: 7),
                    Text(entry.value.$1, style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),
            ),
          ),
        DeckIconButton(
          'search',
          tooltip: '검색 · Ctrl/Cmd+K',
          onPressed: search,
          size: 16,
        ),
      ],
    ),
  );
  Widget get sortControl => PopupMenuButton<String>(
    tooltip: '정렬',
    initialValue: sort,
    onSelected: (value) {
      sort = value;
      refresh();
    },
    itemBuilder: (_) => [
      for (final entry in const {
        'recent': '최근 추가순',
        'name': '이름순',
        'rating': '평점순',
        'duration': '길이순',
      }.entries)
        PopupMenuItem(
          value: entry.key,
          child: Semantics(
            selected: sort == entry.key,
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: sort == entry.key
                      ? const DesignIcon('check', size: 16)
                      : null,
                ),
                const SizedBox(width: 8),
                Text(entry.value),
              ],
            ),
          ),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            const {
              'recent': '최근 추가순',
              'name': '이름순',
              'rating': '평점순',
              'duration': '길이순',
            }[sort]!,
            style: const TextStyle(fontSize: 13, color: DeckDesign.muted),
          ),
          const SizedBox(width: 6),
          const DesignIcon('down', size: 14),
        ],
      ),
    ),
  );
  Widget get toolbar => activeCriteria == null && libraryFilter.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            children: [
              if (activeCriteria != null)
                InputChip(
                  label: Text(
                    collectionName ?? '스마트 컬렉션',
                    style: const TextStyle(fontSize: 14),
                  ),
                  onDeleted: clearCollection,
                ),
              if (!libraryFilter.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (libraryFilter.playback != PlaybackFilter.all)
                        InputChip(
                          label: Text(libraryFilter.playback.label),
                          onDeleted: () => changeLibraryFilter(
                            libraryFilter.withPlayback(PlaybackFilter.all),
                          ),
                        ),
                      if (libraryFilter.rating != null || libraryFilter.unrated)
                        InputChip(
                          label: Text(
                            libraryFilter.ratingLabel,
                            style: const TextStyle(fontSize: 14),
                          ),
                          onDeleted: () => changeLibraryFilter(
                            libraryFilter.withoutRating(),
                          ),
                        ),
                      for (final kind in ['actors', 'tags']) ...[
                        if ((kind == 'actors'
                                ? libraryFilter.actorIds
                                : libraryFilter.tagIds)
                            .isNotEmpty)
                          ActionChip(
                            label: Text(
                              '${kind == 'actors' ? '배우' : '태그'} · ${(kind == 'actors' ? libraryFilter.actorsAll : libraryFilter.tagsAll) ? '모두' : '하나라도'}',
                              style: const TextStyle(fontSize: 14),
                            ),
                            onPressed: filters,
                          ),
                        for (final id
                            in (kind == 'actors'
                                    ? libraryFilter.actorIds
                                    : libraryFilter.tagIds)
                                .take(2))
                          InputChip(
                            label: SizedBox(
                              width: 125,
                              child: Text(
                                (kind == 'actors'
                                        ? filterActorNames[id]
                                        : filterTagNames[id]) ??
                                    '삭제된 항목',
                                style: const TextStyle(fontSize: 14),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            onPressed: filters,
                            onDeleted: () => changeLibraryFilter(
                              kind == 'actors'
                                  ? libraryFilter.withIds(
                                      actors: libraryFilter.actorIds.where(
                                        (v) => v != id,
                                      ),
                                    )
                                  : libraryFilter.withIds(
                                      tags: libraryFilter.tagIds.where(
                                        (v) => v != id,
                                      ),
                                    ),
                            ),
                          ),
                        if ((kind == 'actors'
                                    ? libraryFilter.actorIds
                                    : libraryFilter.tagIds)
                                .length >
                            2)
                          ActionChip(
                            label: Text(
                              '외 ${(kind == 'actors' ? libraryFilter.actorIds : libraryFilter.tagIds).length - 2}개',
                            ),
                            onPressed: filters,
                          ),
                      ],
                      OutlinedButton(
                        onPressed: () => changeLibraryFilter(LibraryFilter()),
                        child: const Text('필터 해제'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
  Widget? get contentPanel {
    final panel = switch (view) {
      'organize' => OrganizePanel(
        library: widget.library,
        rules: rules,
        openCollection: openCollection,
        openMedia: select,
        prepare: prepareFileWork,
        changed: refresh,
      ),
      'actors' || 'tags' => CatalogPanel(
        key: ValueKey(view),
        library: widget.library,
        kind: view,
        openAll: () {
          activeCriteria = null;
          activeCollectionId = null;
          collectionName = null;
          query = '';
          folder = null;
          typeFilter = null;
          minimumRating = null;
          unrated = false;
          libraryFilter = LibraryFilter();
          view = 'files';
          refresh();
        },
        open: (value) {
          activeCriteria = null;
          activeCollectionId = null;
          collectionName = null;
          query = value;
          view = 'files';
          refresh();
        },
        changed: refresh,
      ),
      'settings' => SettingsPanel(
        installUpdate: busy || jobs.running ? null : installUpdate,
        privacy: widget.privacy,
        lockNow: widget.lockNow == null || busy || jobs.running
            ? null
            : lockSession,
        keys: keys,
        metadataChanged: refresh,
        folderCount: folders.length,
        mediaTitle: current?['title'] as String?,
        busy: busy,
        connect: connect,
        folders: () => showFolderManager(context, widget.library, () async {
          await scanFuture;
          await refresh();
          await watchFolders();
        }),
        action: settingsAction,
        close: () => update(() => view = 'files'),
        capturing: (value) => capturing = value,
        backup: exportBackup,
        restore: restoreBackup,
        external: openExternal,
      ),
      _ => null,
    };
    if (panel == null) return null;
    if (view == 'settings') return panel;
    return Column(
      children: [
        Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 30),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xff323d49))),
          ),
          child: Row(
            children: [
              const DesignIcon('panel', size: 18),
              const SizedBox(width: 20),
              const Text(
                '라이브러리',
                style: TextStyle(color: Color(0xffb3c1cd), fontSize: 14),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Icon(Icons.chevron_right, size: 16),
              ),
              Text(
                view == 'actors'
                    ? '배우'
                    : view == 'tags'
                    ? '태그'
                    : view == 'organize'
                    ? '라이브러리 정리'
                    : '설정',
                style: const TextStyle(fontSize: 14),
              ),
              const Spacer(),
              DeckIconButton(
                'search',
                onPressed: search,
                tooltip: '검색 · Ctrl/Cmd+K',
              ),
              const SizedBox(width: 10),
              const KeyCap('Ctrl K'),
            ],
          ),
        ),
        Expanded(child: panel),
      ],
    );
  }
}
