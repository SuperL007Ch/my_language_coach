import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../learning/course.dart';

enum WritingLanguage {
  german('de', Course.englishGerman, 'German · Swiss Standard'),
  english('en', Course.germanEnglish, 'English'),
  french('fr', Course.germanFrench, 'French'),
  latin('la', Course.germanLatin, 'Latin');

  const WritingLanguage(this.code, this.course, this.label);
  final String code, label;
  final Course course;
  String get nameForDisplay => course.target;
}

enum Edit { same, removed, added }

typedef Change = ({Edit edit, String text});

// Compare whole words and punctuation in order. Never look up corrections by
// their first occurrence. Limit matrix size even for punctuation-heavy input.
List<Change> changes(String original, String corrected) {
  final token = RegExp(r'[\p{L}\p{M}\p{N}]+|\s+|.', unicode: true);
  List<String> split(String s) =>
      token.allMatches(s).map((m) => m[0]!).toList();
  final a = split(original), b = split(corrected);
  final out = <Change>[];
  void add(Edit edit, String text) {
    if (text.isEmpty) return;
    if (out.isNotEmpty && out.last.edit == edit) {
      final prev = out.removeLast();
      out.add((edit: edit, text: prev.text + text));
    } else {
      out.add((edit: edit, text: text));
    }
  }

  int i = 0, j = 0, m = a.length, n = b.length;
  while (i < m && j < n && a[i] == b[j]) {
    i++;
    j++;
  }
  add(Edit.same, a.take(i).join());
  while (m > i && n > j && a[m - 1] == b[n - 1]) {
    m--;
    n--;
  }
  final cols = n - j + 1, rows = m - i + 1;
  if (rows * cols <= 2000000) {
    final matrix = Uint16List(rows * cols);
    final startI = i, startJ = j;
    int pos(int x, int y) => (x - startI) * cols + y - startJ;
    for (var x = m - 1; x >= i; x--) {
      for (var y = n - 1; y >= j; y--) {
        final k = pos(x, y);
        final down = matrix[k + cols], right = matrix[k + 1];
        matrix[k] = a[x] == b[y]
            ? 1 + matrix[k + cols + 1]
            : (down > right ? down : right);
      }
    }
    while (i < m && j < n) {
      if (a[i] == b[j]) {
        add(Edit.same, a[i++]);
        j++;
      } else if (matrix[pos(i + 1, j)] >= matrix[pos(i, j + 1)]) {
        add(Edit.removed, a[i++]);
      } else {
        add(Edit.added, b[j++]);
      }
    }
  } else {
    // For very long edits, resynchronise at nearby matching token pairs.
    while (i < m && j < n) {
      if (a[i] == b[j]) {
        final start = i;
        while (i < m && j < n && a[i] == b[j]) {
          i++;
          j++;
        }
        add(Edit.same, a.sublist(start, i).join());
        continue;
      }
      int left = 0, right = 0;
      search:
      for (int d = 1; d <= 32; d++) {
        for (int x = 0; x <= d; x++) {
          final y = d - x;
          if (i + x + 1 < m &&
              j + y + 1 < n &&
              a[i + x] == b[j + y] &&
              a[i + x + 1] == b[j + y + 1]) {
            left = x;
            right = y;
            break search;
          }
        }
      }
      if (left + right == 0) {
        left = (m - i).clamp(0, 16);
        right = (n - j).clamp(0, 16);
      }
      add(Edit.removed, a.sublist(i, i + left).join());
      add(Edit.added, b.sublist(j, j + right).join());
      i += left;
      j += right;
    }
  }
  add(Edit.removed, a.sublist(i, m).join());
  add(Edit.added, b.sublist(j, n).join());
  add(Edit.same, a.skip(m).join());
  return out;
}

class WritingCard extends StatefulWidget {
  const WritingCard({
    super.key,
    required this.title,
    required this.text,
    required this.subtitle,
    required this.onCopy,
    this.original,
  });
  final String title, text, subtitle;
  final String? original;
  final VoidCallback onCopy;
  @override
  State<WritingCard> createState() => _WritingCardState();
}

class _WritingCardState extends State<WritingCard> {
  bool compare = false;
  late List<Change> parts;
  void refresh() {
    compare = false;
    parts = widget.original == null
        ? []
        : changes(widget.original!, widget.text);
  }

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void didUpdateWidget(WritingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.original != oldWidget.original ||
        widget.text != oldWidget.text) {
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final changed = widget.original != null && widget.original != widget.text;

    const body = TextStyle(fontSize: 19, height: 1.55);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.title, style: theme.textTheme.titleLarge),
                ),
                IconButton(
                  tooltip: 'Copy ${widget.title}',
                  onPressed: widget.onCopy,
                  icon: const Icon(Icons.content_copy),
                ),
              ],
            ),
            Text(
              widget.original != null && !changed
                  ? 'No corrections needed.'
                  : widget.subtitle,
              style: theme.textTheme.bodyLarge,
            ),
            if (changed)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: Icon(
                    compare
                        ? Icons.visibility_off_outlined
                        : Icons.compare_arrows,
                  ),
                  onPressed: () => setState(() => compare = !compare),
                  label: Text(
                    compare ? 'Hide original wording' : 'Show original wording',
                  ),
                ),
              ),
            const SizedBox(height: 10),
            if (changed && compare) ...[
              Text('Original', style: theme.textTheme.titleSmall),
              SelectableText.rich(
                TextSpan(
                  children: [
                    for (final part in parts)
                      if (part.edit != Edit.added)
                        TextSpan(
                          text: part.text,
                          style: part.edit == Edit.removed
                              ? const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                  color: Color(0xff8e2522),
                                  backgroundColor: Color(0xffffe2de),
                                )
                              : null,
                        ),
                  ],
                ),
                style: body,
              ),
              const Divider(height: 24),
              Text('Corrected', style: theme.textTheme.titleSmall),
            ],
            if (!changed)
              SelectableText(widget.text, style: body)
            else
              SelectableText.rich(
                TextSpan(
                  children: [
                    for (final part in parts)
                      if (part.edit != Edit.removed)
                        TextSpan(
                          text: part.text,
                          style: part.edit == Edit.added
                              ? const TextStyle(
                                  decoration: TextDecoration.underline,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xff00534a),
                                  backgroundColor: Color(0xffc7f5e7),
                                )
                              : null,
                        ),
                  ],
                ),
                style: body,
              ),
          ],
        ),
      ),
    );
  }
}
