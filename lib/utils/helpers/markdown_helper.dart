import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

class MarkdownHelper {
  static markdownStyleSheet(BuildContext context) => MarkdownStyleSheet(
    h1: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
    h2: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
    h3: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
    h4: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
    p: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
    tableHead: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
    tableBody: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
    tableHeadAlign: TextAlign.left,
    //tableBodyAlign: TextAlign.left,
    tableBorder: TableBorder.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    tableCellsDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(4),
    ),
    checkbox: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
  );
}
