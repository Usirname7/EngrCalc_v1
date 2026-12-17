import 'package:flutter/gestures.dart' show DragStartBehavior;
import '../services/layout_pdf.dart';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import '../core/designer.dart';
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show compute;
import 'package:printing/printing.dart';
import '../core/trades.dart';
import '../services/estimate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/field_math.dart';
import '../services/local_data.dart';
import '../services/projects.dart';

part 'project_ui.dart';
part 'estimate_ui.dart';
part 'designer_ui.dart';
part 'studio.dart';
part 'tile_scene.dart';
part 'plans.dart';
part 'steel.dart';

class _JobScope extends InheritedWidget {
  final String? name;
  const _JobScope(this.name, {required super.child});
  static String? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_JobScope>()?.name;
  @override
  bool updateShouldNotify(_JobScope oldWidget) => oldWidget.name != name;
}

Future<void> showPage(BuildContext context, String title, Widget content) {
  final project = content is JobPage
      ? content.name
      : content is ProjectPage
          ? null
          : _JobScope.of(context);
  return Navigator.push<void>(
      context,
      MaterialPageRoute(
          builder: (_) => Scaffold(
              appBar: AppBar(title: Text(title)),
              body: SafeArea(child: _JobScope(project, child: content)))));
}

void notify(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

const keywords = {
  'Length': 'feet foot inches yards millimeters centimeters meters miles',
  'Mass': 'weight pounds kilograms ounces grams tons lbs',
  'Volume': 'gallons liters litres cubic yards quarts',
  'Area': 'square feet acres hectares',
  'Temperature': 'fahrenheit celsius kelvin',
  'Power': 'horsepower watts kilowatts',
  'Current': 'amps milliamps',
  'Resistance': 'ohms',
  'Angle': 'degrees radians',
  'Flow': 'gallons per minute',
};
const icons = {
  'Remodeling': Icons.format_paint_outlined,
  'Structural': Icons.domain_outlined,
  'Carpentry': Icons.carpenter_outlined,
  'Layout': Icons.architecture,
  'Masonry': Icons.foundation,
  'Plumbing': Icons.water_drop_outlined,
  'Electrical': Icons.bolt,
  'Welding': Icons.precision_manufacturing_outlined
};

class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});
  @override
  State<ToolsPage> createState() => _ToolsState();
}

class _ToolsState extends State<ToolsPage> {
  String query = '', trade = 'All';
  @override
  Widget build(BuildContext context) {
    final found = allTools.where((t) =>
        (trade == 'All' || trade == t.trade) &&
        matches('${t.title} ${t.trade} ${t.description}', query));
    final conversions = units.entries.where((e) =>
        query.trim().isNotEmpty &&
        trade == 'All' &&
        matches('${e.key} ${e.value.keys.join(" ")} ${keywords[e.key] ?? ""}',
            query.replaceAll(RegExp(r'\bto\b', caseSensitive: false), ' ')));
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (trade == 'All' &&
              matches(
                  'project designer room bathroom shower tile estimate window door',
                  query))
            Card(
                color: const Color(0xff123957),
                child: ListTile(
                    textColor: Colors.white,
                    iconColor: Colors.white,
                    leading: const Icon(Icons.design_services_outlined),
                    title: const Text('Project Designer'),
                    subtitle: const Text('Rooms, openings and shopping lists'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showPage(context, 'Project Designer',
                        DesignerPage(project: _JobScope.of(context))))),
          Row(children: [
            Expanded(
                child: FilledButton.icon(
                    onPressed: () =>
                        showPage(context, 'Convert', const ConvertPage()),
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Convert'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () =>
                        showPage(context, 'Projects', const ProjectPage()),
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Projects')))
          ]),
          if (matches('material weight catalog bars tubing', query) &&
              trade == 'All')
            Card(
                child: ListTile(
                    leading: const Icon(Icons.scale_outlined),
                    title: const Text('Material weight'),
                    subtitle: const Text('Search the offline catalog'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        showPage(context, 'Reference data', const DataPage()))),
          const SizedBox(height: 12),
          TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Find a tool or unit, e.g. psi',
                  border: OutlineInputBorder()),
              onChanged: (s) => setState(() => query = s)),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final name in ['All', ...icons.keys])
                  Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                          label: Text(name),
                          selected: name == trade,
                          onSelected: (_) => setState(() => trade = name)))
              ])),
          if ((trade == 'All' || trade == 'Carpentry') &&
              matches(
                  'mixed cuts board saw kerf stock optimizer carpentry', query))
            ListTile(
                leading: const Icon(Icons.content_cut),
                title: const Text('Mixed cuts'),
                subtitle:
                    const Text('Plan different lengths on one stock size'),
                onTap: () =>
                    showPage(context, 'Mixed cuts', const MixedCuts())),
          if ((trade == 'All' || trade == 'Structural') &&
              matches(
                  'steel profiles beam shapes structural AISC HSS pipe', query))
            ListTile(
                leading: const Icon(Icons.view_column_outlined),
                title: const Text('Steel profiles'),
                subtitle: const Text('AISC v16.0 • weight and beam response'),
                onTap: () =>
                    showPage(context, 'Steel profiles', const SteelPage())),
          for (final e in conversions)
            ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: Text('Convert ${e.key.toLowerCase()}'),
                subtitle: Text(e.value.keys.join(' • ')),
                onTap: () {
                  final hits = query
                      .split(RegExp(r'\s+'))
                      .expand((word) => e.value.keys
                          .where((u) => u.toLowerCase() == word.toLowerCase()))
                      .toSet();
                  final ordered = {...hits, ...e.value.keys};
                  showPage(
                      context,
                      'Convert',
                      ConvertPage(draft: {
                        'kind': e.key,
                        'from': ordered.first,
                        'to': ordered.elementAt(1)
                      }));
                }),
          if (found.isEmpty &&
              conversions.isEmpty &&
              !matches(
                  "mixed cuts board saw kerf stock optimizer carpentry steel profiles beam shapes structural AISC HSS pipe material weight catalog bars tubing project designer room bathroom shower tile estimate window door",
                  query))
            const Text('No tools match. Try another trade or search.'),
          for (final t in found)
            ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(icons[t.trade]),
                title: Text(t.title),
                subtitle: Text(t.trade),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showPage(context, t.title, Worksheet(t))),
        ]);
  }
}

bool matches(String haystack, String query) => query
    .trim()
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .every(haystack.toLowerCase().contains);

// Keep calculation keys stable: only the display spelling changes.
String unitLabel(String unit) => unit == 'US gpm' ? 'US GPM' : unit;

double _labelWidth(BuildContext context, String text, TextStyle? style) {
  final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1)
    ..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

double _pickerWidth(
        BuildContext context, String label, Iterable<String> values) =>
    [label, ...values.map(unitLabel)]
        .map((text) =>
            _labelWidth(context, text, Theme.of(context).textTheme.titleMedium))
        .fold(0.0, (a, b) => a > b ? a : b) +
    64; // Outline padding, arrow and room for the focus border.

/// A caption outside the input can wrap without shrinking or hiding its unit.
Widget captionedInput(BuildContext context, String caption, Widget input) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(caption, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Semantics(label: caption, child: input),
    ]);

Widget picker(String label, String value, Iterable<String> values,
    ValueChanged<String> select) {
  final options = values.toList(growable: false);
  return DropdownButtonFormField<String>(
      key: ValueKey('$label:$value'),
      initialValue: value,
      isExpanded: true,
      isDense: false,
      itemHeight: null,
      decoration:
          InputDecoration(labelText: label, border: const OutlineInputBorder()),
      selectedItemBuilder: (_) => [
            for (final option in options)
              Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(unitLabel(option)))
          ],
      items: [
        for (final option in options)
          DropdownMenuItem(
              value: option,
              child: Text(option == 'US gpm'
                  ? 'US GPM (US gallons per minute)'
                  : unitLabel(option)))
      ],
      onChanged: (v) {
        if (v != null) select(v);
      });
}

class ConvertPage extends StatefulWidget {
  final Draft? draft;
  const ConvertPage({super.key, this.draft});
  @override
  State<ConvertPage> createState() => _ConvertState();
}

class _ConvertState extends State<ConvertPage> {
  late String kind = widget.draft?['kind'] ?? 'Length',
      from = widget.draft?['from'] ?? 'in',
      to = widget.draft?['to'] ?? 'mm';
  late final value = TextEditingController(text: widget.draft?['value'] ?? '1');
  late int precision = widget.draft?['precision'] ?? 16;
  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choices = units[kind]!.keys;
    Results results = {};
    String? error;
    try {
      final source = readNumber(value.text, from);
      final output = convert(kind, source, from, to);
      results = {
        '$kind • ${unitLabel(to)}': '${fmt(output)} ${unitLabel(to)}',
        if (kind == 'Length')
          'Tape':
              tape(convert(kind, source, from, 'in'), denominator: precision)
      };
    } on FormatException catch (e) {
      error = e.message;
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      picker(
          'Measurement',
          kind,
          units.keys,
          (v) => setState(() {
                kind = v;
                from = units[v]!.keys.first;
                to = units[v]!.keys.elementAt(1);
                value.text = '1';
              })),
      const SizedBox(height: 16),
      Text('Value in ${unitLabel(from)}'),
      const SizedBox(height: 4),
      TextField(
          controller: value,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              hintText: 'Enter value',
              helperMaxLines: 3,
              errorMaxLines: 3,
              border: const OutlineInputBorder(),
              helperText: kind == 'Length'
                  ? 'Also accepts 5′ 3 1/2″'
                  : 'Decimal or fraction',
              errorText: error)),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, constraints) {
        final sideWidth = _pickerWidth(context, 'From', choices);
        final inline = constraints.maxWidth >= sideWidth * 2 + 56;
        final fromPicker =
            picker('From', from, choices, (s) => setState(() => from = s));
        final toPicker =
            picker('To', to, choices, (s) => setState(() => to = s));
        final swap = IconButton(
            tooltip: 'Swap units',
            icon: Icon(inline ? Icons.swap_horiz : Icons.swap_vert),
            onPressed: () => setState(() {
                  final previous = from;
                  from = to;
                  to = previous;
                }));
        return inline
            ? Row(children: [
                Expanded(child: fromPicker),
                swap,
                Expanded(child: toPicker),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                fromPicker,
                Align(alignment: AlignmentDirectional.centerEnd, child: swap),
                toPicker,
              ]);
      }),
      if (kind == 'Length')
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: picker(
                'Tape rounding',
                '1/$precision in',
                [
                  for (final d in [2, 4, 8, 16, 32, 64]) '1/$d in'
                ],
                (s) => setState(() =>
                    precision = int.parse(s.split('/')[1].split(' ')[0])))),
      if (results.isNotEmpty)
        Output(
            results,
            {
              'title': '$kind • $from → $to',
              'kind': kind,
              'from': from,
              'to': to,
              'value': value.text,
              'inputs': '${value.text} $from',
              'precision': precision
            },
            widget.draft?['project']),
    ]);
  }
}

class Worksheet extends StatefulWidget {
  final Tool tool;
  final Draft? draft;
  const Worksheet(this.tool, {super.key, this.draft});
  @override
  State<Worksheet> createState() => _WorksheetState();
}

class _WorksheetState extends State<Worksheet> {
  late final fields = widget.tool.fields;
  late final selected =
      List<String>.from(widget.draft?['units'] ?? fields.map((e) => e.unit));
  late final values = List<String>.from(
      widget.draft?['values'] ?? fields.map((e) => e.initial));
  Widget _field(BuildContext context, int i) {
    final field = fields[i];
    final hasPicker = field.options.length > 1;
    final caption =
        hasPicker ? field.label : '${field.label} (${unitLabel(selected[i])})';
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context);
      final unitWidth =
          hasPicker ? _pickerWidth(context, 'Unit', field.options) : 0.0;
      final inline = hasPicker &&
          constraints.maxWidth >= unitWidth + scale.scale(128) + 12;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(caption, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Flex(
          direction: inline ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment:
              inline ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
          children: [
            Flexible(
              flex: inline ? 1 : 0,
              child: Semantics(
                label: caption,
                child: TextFormField(
                  initialValue: values[i],
                  onChanged: (v) => setState(() => values[i] = v),
                  textInputAction: i == fields.length - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  decoration:
                      const InputDecoration(border: OutlineInputBorder()),
                ),
              ),
            ),
            if (hasPicker) ...[
              const SizedBox(width: 12, height: 12),
              SizedBox(
                width: inline ? unitWidth : null,
                child: picker('Unit', selected[i], field.options,
                    (v) => setState(() => selected[i] = v)),
              ),
            ],
          ],
        ),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    Results result = {};
    String? error;
    if (values.every((s) => s.trim().isNotEmpty)) {
      try {
        result = widget.tool.run(values, selected);
      } on FormatException catch (e) {
        error = e.message;
      }
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.tool.description,
          style: Theme.of(context).textTheme.titleMedium),
      if (fields.any((f) => f.options.contains('in')))
        const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
                'Enter decimals, fractions or tape marks like 5′ 3 1/2″.')),
      for (int i = 0; i < fields.length; i++)
        Padding(
            padding: const EdgeInsets.only(top: 16), child: _field(context, i)),
      if (error != null)
        Padding(
            padding: const EdgeInsets.all(12),
            child: Text(error,
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
      if (result.isNotEmpty &&
          (const [
                'Stair layout',
                'Tile layout',
                'Fillet weld volume',
                'Weld consumables',
                'Pipe offset',
                'Common rafter',
                'Simple beam'
              ].contains(widget.tool.title) ||
              widget.draft?['beam'] != null))
        Drawing(widget.tool.title, [
          for (int i = 0; i < fields.length; i++)
            fields[i].parse(values[i], selected[i])
        ]),
      if (result.isNotEmpty)
        Output(
            result,
            {
              'title': widget.tool.title,
              if (widget.draft?['beam'] != null) 'beam': widget.draft!['beam'],
              'inputs': [
                for (int i = 0; i < fields.length; i++)
                  '${fields[i].label} ${values[i]} ${selected[i]}'
              ].join(' • '),
              'values': List.of(values),
              'units': List.of(selected),
              if (widget.draft?['material'] != null)
                'material': widget.draft!['material']
            },
            widget.draft?['project']),
    ]);
  }
}

class Output extends StatelessWidget {
  final Results results;
  final Draft data;
  final String? project;
  const Output(this.results, this.data, this.project, {super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary =
        results.entries.map((e) => '${e.key}: ${e.value}').join('\n');
    return Card(
        margin: const EdgeInsets.only(top: 20, bottom: 24),
        color: theme.colorScheme.primaryContainer,
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final item in results.entries) ...[
                Text(item.key),
                SelectableText(item.value,
                    style: item.key == results.keys.first
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.titleMedium),
                const SizedBox(height: 8)
              ],
              Wrap(children: [
                FilledButton.icon(
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: const Text('Save to project'),
                    onPressed: () => saveEntry(
                        context, {...data, 'summary': summary}, project)),
                TextButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: summary));
                      if (context.mounted) notify(context, 'Results copied');
                    })
              ])
            ])));
  }
}

Future<void> saveEntry(
    BuildContext context, Draft data, String? project) async {
  try {
    final names =
        (await Projects.list()).map((e) => e['project'] as String).toSet();
    if (!context.mounted) return;
    project ??= _JobScope.of(context);
    String name = project ?? '';
    final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: const Text('Save calculation'),
                    scrollable: true,
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextFormField(
                          initialValue: project,
                          autofocus: true,
                          maxLength: 80,
                          decoration:
                              const InputDecoration(labelText: 'Project name'),
                          onChanged: (s) => refresh(() => name = s.trim())),
                      for (final n in names)
                        ListTile(
                            leading: const Icon(Icons.folder_outlined),
                            title: Text(n),
                            onTap: () => Navigator.pop(ctx, n))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: name.isEmpty
                              ? null
                              : () => Navigator.pop(ctx, name),
                          child: const Text('Save'))
                    ])));
    if (choice == null) return;
    await Projects.save(choice, data);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Saved to $choice'),
          action: SnackBarAction(
              label: 'Open',
              onPressed: () {
                if (context.mounted) showPage(context, choice, JobPage(choice));
              })));
    }
  } catch (_) {
    if (context.mounted) notify(context, 'Unable to save on this device.');
  }
}

Tool weightTool(Draft m) {
  final linear = m['linear'] as bool;
  return Tool(
      m['name'],
      'Materials',
      '${m["name"]}\n${m["rate"]} lb/${linear ? "ft" : "ft²"} • estimated weight only',
      [length, if (!linear) width, qty], (a) {
    final lb = a.first * (linear ? 1 : a[1]) * a.last * (m['rate'] as num);
    return {
      'Estimated weight': '${fmt(lb)} lb',
      'Metric': '${fmt(lb * pound)} kg'
    };
  });
}

class DataPage extends StatefulWidget {
  final Future<dynamic> Function() loader;
  const DataPage({super.key, this.loader = LocalData.materials});
  @override
  State<DataPage> createState() => _DataState();
}

class _DataState extends State<DataPage> {
  String query = '';
  late final items = load();
  Future<List<Draft>> load() async {
    final data = await widget.loader();
    return [
      for (final group in data['groups'])
        for (final type in group['productTypes'])
          for (final p in type['products'])
            if (p['lbs_per_foot'] != null || p['lbs_per_square_foot'] != null)
              {
                'name': '${group["name"]} • ${type["name"]} • ${p["name"]}',
                'linear': p['lbs_per_foot'] != null,
                'rate': p['lbs_per_foot'] ?? p['lbs_per_square_foot']
              }
    ];
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
                decoration: const InputDecoration(
                    labelText: 'Search material, type or size',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder()),
                onChanged: (v) => setState(() => query = v))),
        Expanded(
            child: FutureBuilder<List<Draft>>(
                future: items,
                builder: (context, s) {
                  if (s.hasError) {
                    return const Text('Unable to open the material catalog.');
                  }
                  if (!s.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final rows =
                      s.data!.where((m) => matches(m['name'], query)).toList();
                  return ListView.builder(
                      itemCount: rows.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                  '${rows.length} materials with weight data'));
                        }
                        final m = rows[i - 1];
                        return ListTile(
                            title: Text(m['name']),
                            subtitle: Text(
                                '${m["rate"]} lb/${m["linear"] ? "ft" : "ft²"}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => showPage(
                                context,
                                'Material weight',
                                Worksheet(weightTool(m),
                                    draft: {'material': m})));
                      });
                }))
      ]);
}
