import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Keep original line breaks and merge overlapping context windows.
List<String> excerpts(List<String> lines, String query, int radius) {
  if (query.isEmpty) return [lines.join('\n')];
  final needle = query.toLowerCase();
  final result = <String>[];
  int start = 0, end = 0;
  for (var i = 0; i < lines.length; i++) {
    if (!lines[i].toLowerCase().contains(needle)) continue;
    final left = (i - radius).clamp(0, lines.length);
    if (left > end) {
      if (end > start) result.add(lines.sublist(start, end).join('\n'));
      start = left;
    }
    end = (i + radius + 1).clamp(0, lines.length);
  }
  if (end > start) result.add(lines.sublist(start, end).join('\n'));
  return result;
}

class Reader extends StatefulWidget {
  final String text;
  const Reader(this.text, {super.key});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  late final lines = widget.text.split('\n');
  String query = '';
  int? index;
  bool contextLines = true;

  @override
  Widget build(BuildContext context) {
    final blocks = excerpts(lines, query, contextLines ? 3 : 0);
    final value = index != null ? blocks[index!] : blocks.join('\n…\n');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Read & copy'),
        actions: [
          IconButton(
            tooltip: 'Copy displayed text',
            icon: const Icon(Icons.copy_all),
            onPressed: value.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: value));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied displayed text')),
                      );
                    }
                  },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() {
                  index = null;
                  query = v;
                }),
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: 'Filter lines',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Include three surrounding lines',
                    isSelected: contextLines,
                    icon: const Icon(Icons.short_text),
                    selectedIcon: const Icon(Icons.subject),
                    onPressed: () => setState(() {
                      index = null;
                      contextLines = !contextLines;
                    }),
                  ),
                ),
              ),
              if (query.isNotEmpty)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${RegExp(RegExp.escape(query), caseSensitive: false).allMatches(widget.text).length} matches · ${index == null ? "all" : index! + 1}/${blocks.length}',
                      ),
                    ),
                    if (blocks.length > 1) ...[
                      IconButton(
                        tooltip: 'Previous excerpt',
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => setState(
                          () => index = ((index ?? 0) - 1) % blocks.length,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next excerpt',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => setState(
                          () => index = ((index ?? -1) + 1) % blocks.length,
                        ),
                      ),
                      IconButton(
                        tooltip: 'All excerpts',
                        icon: const Icon(Icons.list),
                        onPressed: () => setState(() => index = null),
                      ),
                    ],
                  ],
                ),
              Expanded(
                child: blocks.isEmpty
                    ? const Center(child: Text('No matching lines'))
                    : SingleChildScrollView(
                        key: ValueKey((query, contextLines, index)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: SizedBox(
                          width: double.infinity,
                          child: SelectableText(
                            value,
                            key: ValueKey((query, contextLines, index)),
                            style: const TextStyle(fontSize: 17, height: 1.55),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
