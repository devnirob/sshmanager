import 'dart:io';
import 'reader.dart';
import 'data.dart';
import 'dart:convert';
import 'package:dartssh2/dartssh2.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:xterm/xterm.dart';

String previewPaste(String value) => value.replaceAllMapped(
  RegExp(r'[\x00-\x1f\x7f-\x9f\u200b-\u200f\u2028-\u202e\u2060-\u2069\ufeff]'),
  (m) =>
      '[U+${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, "0").toUpperCase()}]${m[0] == "\n" ? "\n" : ""}',
);

class Shell extends StatefulWidget {
  final SSHClient client;
  final Server server;
  const Shell(this.client, this.server, {super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final terminal = Terminal(maxLines: 10000);
  final controller = TerminalController();
  final view = GlobalKey<TerminalViewState>();
  SSHSession? shell;
  double size = 14;
  bool control = false, alt = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    final client = widget.client;
    try {
      final channel = await client.shell(
        pty: SSHPtyConfig(
          width: terminal.viewWidth,
          height: terminal.viewHeight,
        ),
      );
      if (!mounted) {
        channel.close();
        return;
      }
      shell = channel;
      terminal.onOutput = (s) {
        if (alt || control) {
          if (control && RegExp(r'^[a-zA-Z@\[\\\]\^_]$').hasMatch(s)) {
            s = String.fromCharCode(s.codeUnitAt(0) & 31);
          }
          if (alt) s = '\x1b$s';
          setState(() => control = alt = false);
        }
        channel.write(utf8.encode(s));
      };
      terminal.onResize = channel.resizeTerminal;
      channel.resizeTerminal(terminal.viewWidth, terminal.viewHeight);
      for (final stream in [channel.stdout, channel.stderr]) {
        stream
            .cast<List<int>>()
            .transform(const Utf8Decoder(allowMalformed: true))
            .listen(
              terminal.write,
              onError: (Object e) => terminal.write('\r\n$e\r\n'),
            );
      }
      await channel.done;
      terminal.write('\r\nSession ended.\r\n');
    } catch (e) {
      terminal.write('\r\n$e\r\n');
    } finally {
      client.close();
      terminal.onOutput = null;
      terminal.onResize = null;
    }
  }

  @override
  void dispose() {
    shell?.close();
    controller.dispose();
    super.dispose();
  }

  void read() {
    final text = terminal.buffer.getText(controller.selection);
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => Reader(text)),
    );
  }

  Future<void> paste() async {
    final data = await Clipboard.getData('text/plain');
    if (!mounted || data?.text == null) return;
    final text = data!.text!;
    final preview = previewPaste(text);
    if (widget.server.production || preview != text) {
      if (await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(
                widget.server.production
                    ? 'Paste into production?'
                    : 'Review terminal paste',
              ),
              content: SingleChildScrollView(
                child: Text("${widget.server.address}\n\n$preview"),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Paste'),
                ),
              ],
            ),
          ) !=
          true) {
        return;
      }
    }
    if (mounted) {
      setState(() => control = alt = false);
      terminal.paste(text);
    }
  }

  void zoom(int delta) =>
      setState(() => size = (size + delta).clamp(8, 32).toDouble());

  void sendKey(String label) {
    switch (label) {
      case 'CTRL':
        setState(() => control = !control);
        return;
      case 'ALT':
        setState(() => alt = !alt);
        return;
      case 'COPY':
        read();
        return;
      case 'PASTE':
        paste();
        return;
      case 'A+':
        zoom(1);
        return;
      case 'A−':
        zoom(-1);
        return;
      case 'KEYS':
        view.currentState?.requestKeyboard();
        return;
    }
    final key = specialKeys[label];
    if (key != null) {
      final ctrl = control, meta = alt;
      setState(() => control = alt = false);
      terminal.keyInput(key, ctrl: ctrl, alt: meta);
    } else {
      terminal.textInput(label);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: TerminalView(
          terminal,
          key: view,
          controller: controller,
          theme: Platform.isAndroid
              ? TerminalThemes.whiteOnBlack
              : TerminalThemes.defaultTheme,
          autofocus: true,
          textStyle: TerminalStyle(
            fontSize: size,
            fontFamilyFallback: const [
              'Consolas',
              'Bengali',
              'monospace',
              'sans-serif',
            ],
          ),
        ),
      ),
      if (Platform.isAndroid)
        ExtraKeys(control: control, alt: alt, send: sendKey)
      else
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Read & copy',
                icon: const Icon(Icons.copy),
                onPressed: read,
              ),
              IconButton(
                tooltip: 'Paste',
                icon: const Icon(Icons.paste),
                onPressed: paste,
              ),
              for (final label in [
                'CTRL',
                'ALT',
                ...specialKeys.keys,
                'A−',
                'A+',
              ])
                TextButton(
                  onPressed: () => sendKey(label),
                  child: Text(
                    (label == 'CTRL' && control || label == 'ALT' && alt)
                        ? '$label ✓'
                        : label,
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

const specialKeys = {
  'ESC': TerminalKey.escape,
  'TAB': TerminalKey.tab,
  '↑': TerminalKey.arrowUp,
  '↓': TerminalKey.arrowDown,
  '←': TerminalKey.arrowLeft,
  '→': TerminalKey.arrowRight,
  'HOME': TerminalKey.home,
  'END': TerminalKey.end,
  'PGUP': TerminalKey.pageUp,
  'PGDN': TerminalKey.pageDown,
  'F1': TerminalKey.f1,
  'F2': TerminalKey.f2,
  'F3': TerminalKey.f3,
  'F4': TerminalKey.f4,
  'F5': TerminalKey.f5,
  'F6': TerminalKey.f6,
  'F7': TerminalKey.f7,
  'F8': TerminalKey.f8,
  'F9': TerminalKey.f9,
  'F10': TerminalKey.f10,
  'F11': TerminalKey.f11,
  'F12': TerminalKey.f12,
};

class ExtraKeys extends StatefulWidget {
  final bool control, alt;
  final ValueChanged<String> send;
  const ExtraKeys({
    required this.control,
    required this.alt,
    required this.send,
    super.key,
  });
  @override
  State<ExtraKeys> createState() => _ExtraKeysState();
}

class _ExtraKeysState extends State<ExtraKeys> {
  static const pages = [
    [
      'ESC',
      '/',
      '−',
      'HOME',
      '↑',
      'END',
      'PGUP',
      'TAB',
      'CTRL',
      'ALT',
      '←',
      '↓',
      '→',
      'PGDN',
    ],
    [
      'COPY',
      'PASTE',
      'KEYS',
      'A−',
      'A+',
      '~',
      '|',
      '_',
      ':',
      ';',
      '&',
      '=',
      '[',
      ']',
    ],
    [
      'F1',
      'F2',
      'F3',
      'F4',
      'F5',
      'F6',
      'F7',
      'F8',
      'F9',
      'F10',
      'F11',
      'F12',
      '{',
      '}',
    ],
  ];
  int page = 0;
  final pager = PageController();
  @override
  void dispose() {
    pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xff6ce5b1);
    final compact = MediaQuery.sizeOf(context).height < 440;
    return Material(
      color: const Color(0xff101214),
      child: Column(
        children: [
          SizedBox(
            height: compact ? 62 : 80,
            child: PageView(
              controller: pager,
              onPageChanged: (value) => setState(() => page = value),
              children: [
                for (final keys in pages)
                  Column(
                    children: [
                      for (final start in [0, 7])
                        Expanded(
                          child: Row(
                            children: [
                              for (final label in keys.skip(start).take(7))
                                Expanded(
                                  child: Builder(
                                    builder: (context) {
                                      final selected =
                                          label == 'CTRL' && widget.control ||
                                          label == 'ALT' && widget.alt;
                                      return Semantics(
                                        button: true,
                                        selected: selected,
                                        child: Ink(
                                          color: selected
                                              ? accent
                                              : Colors.transparent,
                                          child: InkWell(
                                            canRequestFocus: false,
                                            onTap: () => widget.send(
                                              label == '−' ? '-' : label,
                                            ),
                                            child: Center(
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 3,
                                                    ),
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    label,
                                                    style: TextStyle(
                                                      color: selected
                                                          ? Colors.black
                                                          : Colors.white,
                                                      fontSize:
                                                          label.length == 1
                                                          ? 19
                                                          : 13,
                                                      fontFamily: 'monospace',
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Row(
            children: [
              for (int i = 0; i < pages.length; i++)
                Expanded(
                  child: Container(
                    height: 2,
                    color: page == i ? accent : Colors.white12,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
