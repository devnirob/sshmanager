import 'dart:io';
import 'package:dartssh2/dartssh2.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'data.dart';

class Files extends StatefulWidget {
  final SSHClient client;
  final String initial;
  const Files(this.client, this.initial, {super.key});
  @override
  State<Files> createState() => _FilesState();
}

class _FilesState extends State<Files> {
  SftpClient? service;
  late String path = widget.initial;
  Directory? local;
  List<FileSystemEntity> disk = [];
  List<SftpName> remote = [];
  bool busy = false;
  bool showHidden = true;
  final filter = TextEditingController();
  String status = '';
  @override
  void initState() {
    super.initState();
    run(() async {});
  }

  @override
  void dispose() {
    filter.dispose();
    service?.close();
    super.dispose();
  }

  String child(String name) {
    if (!allowed(name, 1)) throw const FormatException('Invalid file name');
    return path == '/' ? '/$name' : '$path/$name';
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '';
    });
    try {
      service ??= await widget.client.sftp();
      await action();
      await load(path);
    } catch (e) {
      status = '$e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> load(String next) async {
    final dest = await service!.absolute(next);
    final list = await service!.listdir(dest);
    remote = list.where((f) => allowed(f.filename, 1)).toList()
      ..sort(
        (a, b) => a.attr.isDirectory == b.attr.isDirectory
            ? a.filename.compareTo(b.filename)
            : a.attr.isDirectory
            ? -1
            : 1,
      );
    if (!mounted) return;
    if (path != dest) filter.clear();
    path = dest;
    if (local != null) {
      disk = await local!.list(followLinks: false).toList();
      disk.sort((a, b) => a.path.compareTo(b.path));
    }
  }

  void progress(int n) {
    if (mounted) {
      setState(
        () => status = '${(n / 1024).toStringAsFixed(1)} KiB transferred',
      );
    }
  }

  Future<void> upload(String name, Stream<Uint8List> stream) async {
    final f = await service!.open(
      child(name),
      mode:
          SftpFileOpenMode.create |
          SftpFileOpenMode.write |
          SftpFileOpenMode.exclusive,
    );
    try {
      await f.write(stream, onProgress: progress).done;
    } finally {
      await f.close();
    }
    status = 'Uploaded $name';
  }

  Future<void> download(String name) async {
    if (!allowed(name, 2)) throw const FormatException('Unsafe local filename');
    final f = await service!.open(child(name));
    try {
      final stream = f.read(onProgress: progress);
      if (FilePicker.supportsSaveFileFromStream) {
        if (await FilePicker.saveFileFromStream(fileName: name, data: stream) ==
            null) {
          return;
        }
      } else {
        final dir =
            local?.path ?? (await FilePicker.pickDirectory())?.toFilePath();
        if (dir == null) return;
        final target = File('$dir${Platform.pathSeparator}$name');
        await target.create(exclusive: true);
        try {
          await stream.cast<List<int>>().pipe(target.openWrite());
        } catch (_) {
          await target.delete();
          rethrow;
        }
      }
      status = 'Downloaded $name';
    } finally {
      await f.close();
    }
  }

  Future<String?> prompt(String title, [String value = '']) async {
    String name = value;
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          onChanged: (v) => name = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, name),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> menu(String choice, SftpName item) async {
    final name = item.filename;
    final full = child(name);
    if (choice == 'Copy path') {
      await Clipboard.setData(ClipboardData(text: full));
      return;
    }
    if (choice == 'Rename') {
      final next = await prompt('Rename', name);
      if (next != null) await service!.rename(full, child(next));
    } else if (choice == 'Delete') {
      if (await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Permanently delete?'),
              content: Text(full),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Delete'),
                ),
              ],
            ),
          ) ==
          true) {
        if (item.attr.isDirectory) {
          await service!.rmdir(full);
        } else {
          await service!.remove(full);
        }
      }
    }
  }

  Widget localFiles() => Column(
    children: [
      TextButton.icon(
        onPressed: () => run(() async {
          final dir = (await FilePicker.pickDirectory())?.toFilePath();
          if (dir != null) local = Directory(dir);
        }),
        icon: const Icon(Icons.folder_open),
        label: Text(local?.path ?? 'Choose local folder'),
      ),
      if (local != null)
        ListTile(
          leading: const Icon(Icons.arrow_upward),
          title: const Text('Parent folder'),
          onTap: () => run(() async {
            local = local!.parent;
          }),
        ),
      Expanded(
        child: ListView.builder(
          itemCount: disk.length,
          itemBuilder: (context, i) {
            final file = disk[i];
            final name = file.path.split(Platform.pathSeparator).last;
            return ListTile(
              title: Text(name),
              leading: Icon(
                file is Directory ? Icons.folder : Icons.upload_file,
              ),
              onTap: () => run(() async {
                if (file is Directory) local = file;
                if (file is File) {
                  await upload(name, file.openRead().map(Uint8List.fromList));
                }
              }),
            );
          },
        ),
      ),
    ],
  );
  Widget remoteFiles() {
    final query = filter.text.toLowerCase();
    final visible = remote
        .where(
          (f) =>
              (showHidden || !f.filename.startsWith('.')) &&
              f.filename.toLowerCase().contains(query),
        )
        .toList();
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              ListTile(
                title: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  tooltip: showHidden ? 'Hide dotfiles' : 'Show dotfiles',
                  icon: Icon(
                    showHidden ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => showHidden = !showHidden),
                ),
                leading: const Icon(Icons.arrow_upward),
                onTap: () => run(() async {
                  await load('$path/..');
                }),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: filter,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Filter this folder',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(filter.clear),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (visible.isEmpty)
          const SliverToBoxAdapter(
            child: Center(child: Text('No files to display')),
          )
        else
          SliverList.builder(
            itemCount: visible.length,
            itemBuilder: (context, i) {
              final f = visible[i];
              final dir = f.attr.isDirectory;
              return ListTile(
                leading: Icon(dir ? Icons.folder : Icons.download),
                title: Text(f.filename),
                subtitle: dir ? null : Text('${f.attr.size ?? 0} bytes'),
                onTap: () => run(() async {
                  if (dir) {
                    await load(child(f.filename));
                  } else {
                    await download(f.filename);
                  }
                }),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) => run(() => menu(v, f)),
                  itemBuilder: (_) => ['Copy path', 'Rename', 'Delete']
                      .map((v) => PopupMenuItem(value: v, child: Text(v)))
                      .toList(),
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: busy,
    child: Column(
      children: [
        Wrap(
          children: [
            TextButton.icon(
              onPressed: () => run(() async {
                for (final file in await FilePicker.pickFiles()) {
                  await upload(file.name, file.readAsByteStream());
                }
              }),
              icon: const Icon(Icons.upload),
              label: const Text('Upload'),
            ),
            IconButton(
              tooltip: 'New folder',
              onPressed: () => run(() async {
                final name = await prompt('New folder');
                if (name != null) await service!.mkdir(child(name));
              }),
              icon: const Icon(Icons.create_new_folder),
            ),
            IconButton(
              tooltip: 'Go to folder',
              onPressed: () => run(() async {
                final next = await prompt('Remote folder', path);
                if (next != null) await load(next);
              }),
              icon: const Icon(Icons.drive_file_move),
            ),
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => run(() async {}),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (busy) const LinearProgressIndicator(),
        if (status.isNotEmpty)
          Text(status, maxLines: 3, overflow: TextOverflow.ellipsis),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) => Platform.isWindows && c.maxWidth >= 640
                ? Row(
                    children: [
                      Expanded(child: localFiles()),
                      const VerticalDivider(),
                      Expanded(child: remoteFiles()),
                    ],
                  )
                : remoteFiles(),
          ),
        ),
      ],
    ),
  );
}
