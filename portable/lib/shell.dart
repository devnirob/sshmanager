import 'dart:convert';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xterm/xterm.dart';

class Shell extends StatefulWidget {
  final SSHClient client;
  const Shell(this.client, {super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final terminal = Terminal(maxLines: 10000);
  final controller = TerminalController();
  SSHSession? shell;
  double size = 14;
  bool control = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final channel = await widget.client.shell(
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
        if (control && s.length == 1) {
          s = String.fromCharCode(s.codeUnitAt(0) & 31);
          setState(() => control = false);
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
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Read & copy'),
        content: SizedBox(
          width: 720,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: const TextStyle(fontSize: 17, height: 1.55),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              Navigator.pop(c);
            },
            child: const Text('Copy all'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: TerminalView(
          terminal,
          controller: controller,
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
              onPressed: () async {
                final data = await Clipboard.getData('text/plain');
                if (!context.mounted || data?.text == null) return;
                final text = data!.text!;
                if (text.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
                  if (await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text(
                            'Paste control characters or multiple lines?',
                          ),
                          content: SingleChildScrollView(child: Text(text)),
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
                if (mounted) terminal.paste(text);
              },
            ),
            TextButton(
              onPressed: () => setState(() => control = !control),
              child: Text(control ? 'Ctrl ✓' : 'Ctrl'),
            ),
            for (final pair in {
              'Esc': TerminalKey.escape,
              'Tab': TerminalKey.tab,
              '↑': TerminalKey.arrowUp,
              '↓': TerminalKey.arrowDown,
              '←': TerminalKey.arrowLeft,
              '→': TerminalKey.arrowRight,
            }.entries)
              TextButton(
                onPressed: () => terminal.keyInput(pair.value),
                child: Text(pair.key),
              ),
            for (final d in [-1, 1])
              IconButton(
                onPressed: () =>
                    setState(() => size = (size + d).clamp(8, 32).toDouble()),
                icon: Icon(d < 0 ? Icons.remove : Icons.add),
              ),
          ],
        ),
      ),
    ],
  );
}
