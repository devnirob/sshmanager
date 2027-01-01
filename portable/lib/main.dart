import "package:flutter/foundation.dart";
import 'dart:convert';
import 'package:dartssh2/dartssh2.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'shell.dart';
import 'files.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Noto Sans Bengali',
    ], await rootBundle.loadString('assets/Noto-LICENSE'));
  });
  runApp(Manager(Library(await SharedPreferences.getInstance())));
}

class Manager extends StatefulWidget {
  final Library library;
  const Manager(this.library, {super.key});
  @override
  State<Manager> createState() => _ManagerState();
}

class _ManagerState extends State<Manager> {
  void toggleTheme() {
    setState(() => light = !light);
    widget.library.prefs.setBool('lightTheme', light);
  }

  late bool light = widget.library.prefs.getBool('lightTheme') ?? false;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SSH Manager',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: light ? Brightness.light : Brightness.dark,
      colorSchemeSeed: const Color(0xff46baff),
      scaffoldBackgroundColor: light ? null : const Color(0xff0e1622),
      fontFamilyFallback: const ['Bengali'],
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: Workspace(widget.library, toggleTheme),
  );
}

class Connection {
  final Server server;
  final SSHClient client;
  final bool files;
  Connection(this.server, this.client, this.files);
}

class Workspace extends StatefulWidget {
  final Library library;
  final VoidCallback toggleTheme;
  const Workspace(this.library, this.toggleTheme, {super.key});
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  late List<Server> servers = widget.library.load();
  final sessions = <Connection>[];
  Connection? active;
  bool busy = false;
  String query = '';
  @override
  void dispose() {
    for (final c in sessions) {
      c.client.close();
    }
    super.dispose();
  }

  void message(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<bool> confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: SelectableText(body)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> edit([Server? server]) async {
    final result = await showDialog<Server>(
      context: context,
      builder: (_) => Editor(server),
    );
    if (result == null || !mounted) return;
    final next = [...servers];
    if (server == null) {
      next.add(result);
    } else {
      next[next.indexOf(server)] = result;
    }
    await save(next);
  }

  Future<void> save(List<Server> next) async {
    try {
      await widget.library.save(next);
      if (mounted) setState(() => servers = next);
    } catch (e) {
      message(e);
    }
  }

  Future<void> connect(Server s, bool files) async {
    if (busy) return;
    final credentials = await showDialog<(String, String?)>(
      context: context,
      builder: (_) => Login(s),
    );
    if (credentials == null || !mounted) return;
    setState(() => busy = true);
    try {
      final client = await widget.library.connect(
        s,
        credentials.$1,
        credentials.$2,
        (key) async =>
            mounted &&
            await confirm(
              'Trust ${s.host}?',
              'Verify this fingerprint with the server administrator before connecting.\n\n$key',
              'Trust & connect',
            ),
      );
      if (!mounted) {
        client.close();
        return;
      }
      setState(() {
        active = Connection(s, client, files);
        sessions.add(active!);
      });
    } catch (e) {
      message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> close(Connection c) async {
    if (!await confirm(
          'Close session?',
          'This disconnects ${c.server.name} and interrupts outstanding transfers.',
          'Disconnect',
        ) ||
        !mounted) {
      return;
    }
    c.client.close();
    setState(() {
      sessions.remove(c);
      if (active == c) active = sessions.lastOrNull;
    });
  }

  Widget library() {
    final list = servers.where((s) => s.matches(query)).toList()
      ..sort(
        (a, b) => a.star == b.star
            ? a.name.compareTo(b.name)
            : a.star
            ? -1
            : 1,
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: TextFormField(
            initialValue: query,
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Find a server or tag',
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      servers.isEmpty
                          ? 'Add your first server to open a terminal or transfer files.'
                          : 'No matching servers.',
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final s = list[i];
                    return Card(
                      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: Column(
                        children: [
                          ListTile(
                            title: Text(
                              '${s.star ? "★  " : ""}${s.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              [
                                s.address,
                                if (s.tags.isNotEmpty) s.tags,
                              ].join('\n'),
                            ),
                            onTap: () => edit(s),
                            trailing: PopupMenuButton<String>(
                              onSelected: (a) async {
                                if (a == 'Edit') await edit(s);
                                if (a == 'Copy address') {
                                  await Clipboard.setData(
                                    ClipboardData(text: 'ssh://${s.address}'),
                                  );
                                }
                                if (a == 'Delete' &&
                                    await confirm(
                                      'Delete profile?',
                                      s.name,
                                      'Delete',
                                    )) {
                                  await save([...servers]..remove(s));
                                }
                              },
                              itemBuilder: (_) =>
                                  ['Edit', 'Copy address', 'Delete']
                                      .map(
                                        (a) => PopupMenuItem(
                                          value: a,
                                          child: Text(a),
                                        ),
                                      )
                                      .toList(),
                            ),
                          ),
                          Wrap(
                            spacing: 12,
                            children: [
                              TextButton.icon(
                                onPressed: busy
                                    ? null
                                    : () => connect(s, false),
                                icon: const Icon(Icons.terminal),
                                label: const Text('SSH'),
                              ),
                              TextButton.icon(
                                onPressed: busy ? null : () => connect(s, true),
                                icon: const Icon(Icons.folder_open),
                                label: const Text('SFTP'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: FilledButton.icon(
            onPressed: () => edit(),
            icon: const Icon(Icons.add),
            label: const Text('Add server'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 850;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'SSH Manager',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (active != null)
            IconButton(
              tooltip: 'New connection to this server',
              onPressed: busy
                  ? null
                  : () => connect(active!.server, active!.files),
              icon: const Icon(Icons.tab),
            ),
          IconButton(
            tooltip: 'Switch theme',
            onPressed: widget.toggleTheme,
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: 'About',
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'SSH Manager',
              applicationVersion: '2.3.0',
            ),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            if (sessions.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (!wide)
                      TextButton.icon(
                        onPressed: () => setState(() => active = null),
                        icon: const Icon(Icons.dns),
                        label: const Text('Servers'),
                      ),
                    for (final c in sessions)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: InputChip(
                          avatar: Icon(
                            c.files ? Icons.folder : Icons.terminal,
                            size: 18,
                          ),
                          label: Text(c.server.name),
                          selected: active == c,
                          onPressed: () => setState(() => active = c),
                          onDeleted: () => close(c),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: Row(
                children: [
                  if (wide) SizedBox(width: 310, child: library()),
                  Expanded(
                    child: IndexedStack(
                      index: active == null ? 0 : sessions.indexOf(active!) + 1,
                      children: [
                        if (!wide)
                          library()
                        else
                          const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.terminal,
                                  size: 72,
                                  color: Colors.lightBlueAccent,
                                ),
                                SizedBox(height: 20),
                                Text(
                                  'Choose SSH or SFTP from your server library.',
                                ),
                              ],
                            ),
                          ),
                        for (final c in sessions)
                          KeyedSubtree(
                            key: ObjectKey(c),
                            child: c.files
                                ? Files(c.client, c.server.path)
                                : Shell(c.client),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Editor extends StatefulWidget {
  final Server? original;
  const Editor(this.original, {super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final s = widget.original;
  late bool star = s?.star ?? false;
  late final fields = [
    s?.name ?? '',
    s?.host ?? '',
    s?.user ?? '',
    s?.port.toString() ?? '22',
    s?.tags ?? '',
    s?.path ?? '.',
    s?.notes ?? '',
  ].map((v) => TextEditingController(text: v)).toList();
  String? error;
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  void submit() {
    final a = fields.map((c) => c.text.trim()).toList();
    final port = int.tryParse(a[3]) ?? 0;
    if (!allowed(a[1], 0) || a[2].isEmpty || port < 1 || port > 65535) {
      setState(
        () => error = 'Enter a hostname or IP, username and valid port.',
      );
      return;
    }
    Navigator.pop(
      context,
      Server(
        a[0].isEmpty ? a[1] : a[0],
        a[1],
        a[2],
        port,
        a[4],
        a[6],
        star,
        a[5].isEmpty ? '.' : a[5],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(s == null ? 'New server' : 'Edit server'),
    content: SizedBox(
      width: 430,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (s == null)
              TextButton.icon(
                icon: const Icon(Icons.content_paste),
                label: const Text('Paste user@host:port'),
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (!mounted) return;
                  final address = parseAddress(data?.text ?? '');
                  if (address == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Copy user@host:port or user@[IPv6]:port first.',
                        ),
                      ),
                    );
                    return;
                  }
                  fields[1].text = address.host;
                  fields[2].text = address.user;
                  fields[3].text = address.port.toString();
                },
              ),
            for (int i = 0; i < fields.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: TextField(
                  controller: fields[i],
                  autocorrect: false,
                  keyboardType: i == 3
                      ? TextInputType.number
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: [
                      'Name',
                      'Host or IP',
                      'Username',
                      'Port',
                      'Tags',
                      'Remote folder',
                      'Notes',
                    ][i],
                  ),
                ),
              ),
            CheckboxListTile(
              title: const Text('Favorite'),
              value: star,
              onChanged: (v) => setState(() => star = v!),
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.orange)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Save')),
    ],
  );
}

class Login extends StatefulWidget {
  final Server server;
  const Login(this.server, {super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final secret = TextEditingController();
  String? key, filename, error;
  @override
  void dispose() {
    secret.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    try {
      final file = await FilePicker.pickFile();
      if (file == null) return;
      if ((await file.length() ?? 0) > 1048576) {
        throw Exception('Key file too large');
      }
      final text = utf8.decode(await file.readAsBytes());
      if (mounted) {
        setState(() {
          key = text;
          filename = file.name;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Could not read this key file.');
    }
  }

  void submit() => Navigator.pop(context, (secret.text, key));
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.server.address),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: secret,
            obscureText: true,
            autofocus: true,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: key == null ? 'Password' : 'Key passphrase (optional)',
            ),
          ),
          TextButton.icon(
            onPressed: key == null
                ? choose
                : () => setState(() {
                    key = null;
                    filename = null;
                    secret.clear();
                  }),
            icon: Icon(key == null ? Icons.key : Icons.close),
            label: Text(filename ?? 'Use a private key'),
          ),
          Text(error ?? 'Credentials are used for this session only.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Connect')),
    ],
  );
}
