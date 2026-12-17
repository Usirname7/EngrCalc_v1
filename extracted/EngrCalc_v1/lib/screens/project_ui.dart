part of 'field_tools.dart';

Future<bool> editLine(BuildContext context, String project,
    {Draft? line,
    bool labor = false,
    String? item,
    String? unit,
    String? amount}) async {
  final fields = [
    (labor ? 'Labor description' : 'Material', line?['title'] ?? item ?? ''),
    (
      labor ? 'Hours' : 'Quantity',
      line == null ? amount ?? '1' : fmt(line['amount'])
    ),
    ('Unit', line?['unit'] ?? unit ?? (labor ? 'hr' : 'pcs')),
    (
      labor ? 'Hourly rate (USD)' : 'Unit price (USD)',
      line == null || line['unpriced'] == true
          ? ''
          : money(line['cents']).substring(1)
    )
  ];
  final values = fields.map((x) => x.$2.toString()).toList();
  String? error;
  final entry = await showDialog<Draft>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
                  scrollable: true,
                  title: Text(labor ? 'Labor' : 'Shopping list'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (int i = 0; i < 4; i++)
                      if (!labor || i != 2)
                        TextFormField(
                            initialValue: values[i],
                            maxLength: i == 0 ? 120 : 24,
                            onChanged: (s) => values[i] = s.trim(),
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                                labelText: fields[i].$1,
                                counterText: '',
                                helperText:
                                    i == 3 ? 'Leave blank if unknown' : null)),
                    if (error != null)
                      Text(error!,
                          style:
                              TextStyle(color: Theme.of(ctx).colorScheme.error))
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () {
                          try {
                            if (values[0].trim().isEmpty || values[2].isEmpty) {
                              throw const FormatException(
                                  'Enter a description and unit');
                            }
                            final amount = readNumber(values[1], values[2]);
                            final data = <String, dynamic>{
                              'title': values[0].trim(),
                              'line': true,
                              'labor': labor,
                              'done': line?['done'] ?? false,
                              'amount': amount,
                              'unit': values[2],
                              'unpriced': values[3].isEmpty,
                              'cents':
                                  values[3].isEmpty ? 0 : parsePrice(values[3])
                            };
                            subtotal(data);
                            Navigator.pop(ctx, data);
                          } on FormatException catch (e) {
                            refresh(() => error = e.message);
                          }
                        },
                        child: const Text('Save'))
                  ])));
  if (entry == null) return false;
  try {
    if (line == null) {
      await Projects.save(project, entry);
    } else {
      await Projects.change(line['id'], entry);
    }
    return true;
  } catch (_) {
    if (context.mounted) notify(context, 'Could not save item');
    return false;
  }
}

class ProjectPage extends StatefulWidget {
  const ProjectPage({super.key});
  @override
  State<ProjectPage> createState() => _ProjectState();
}

class _ProjectState extends State<ProjectPage> {
  late Future<List<Draft>> items = Projects.list();
  void reload() {
    if (mounted) setState(() => items = Projects.list());
  }

  Future<void> open(String project) async {
    await showPage(context, project, JobPage(project));
    reload();
  }

  Future<void> create() async {
    String name = '';
    final project = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('New project'),
                content: TextField(
                    autofocus: true,
                    maxLength: 80,
                    decoration:
                        const InputDecoration(labelText: 'Project name'),
                    onChanged: (v) => name = v.trim()),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () {
                        if (name.isNotEmpty) Navigator.pop(ctx, name);
                      },
                      child: const Text('Continue'))
                ]));
    if (project != null && mounted) await open(project);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Draft>>(
      future: items,
      builder: (context, s) {
        if (s.hasError) {
          return const Center(child: Text('Unable to open local projects.'));
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final groups = <String, List<Draft>>{};
        for (final row in s.data!) {
          (groups[row['project']] ??= []).add(row);
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          FilledButton.icon(
              onPressed: create,
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('New project')),
          if (groups.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                    'Save your first calculation, material or labor item to keep a project on this device.')),
          for (final entry in groups.entries)
            Card(
                child: ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(entry.key),
                    subtitle: Text(
                        '${entry.value.length} entries • ${money(Estimate(entry.key, entry.value).cost)} priced'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(entry.key)))
        ]);
      });
}

class JobPage extends StatefulWidget {
  final String name;
  final Future<List<Draft>> Function() load;
  const JobPage(this.name, {super.key, this.load = Projects.list});
  @override
  State<JobPage> createState() => _JobState();
}

class _JobState extends State<JobPage> {
  late Future<List<Draft>> items = widget.load();
  void reload() {
    if (mounted) setState(() => items = widget.load());
  }

  Future<void> reopen(Draft d) async {
    if (d['design'] != null) {
      await showPage(context, 'Project Designer',
          DesignerPage(project: widget.name, existing: d));
    } else if (d['mixed'] == true) {
      await showPage(context, 'Mixed cuts', MixedCuts(draft: d));
    } else if (d['kind'] != null) {
      await showPage(context, 'Convert', ConvertPage(draft: d));
    } else {
      final t = d['beam'] != null
          ? beamTool(d['beam'])
          : d['material'] != null
              ? weightTool(d['material'])
              : allTools.where((t) => t.title == d['title']).firstOrNull;
      if (t == null) {
        notify(context, 'This tool is unavailable.');
        return;
      }
      await showPage(
          context,
          d['material'] != null ? 'Material weight' : t.title,
          Worksheet(t, draft: d));
    }
    reload();
  }

  Future<void> remove(Draft d) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Remove from project?'),
                content: Text(d['design'] == null
                    ? d['title']
                    : 'Remove this room and all its generated shopping items?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Remove'))
                ]));
    if (yes != true) return;
    try {
      if (d['design'] != null) {
        await Projects.deleteRoom(widget.name, d['id']);
      } else {
        await Projects.remove(d['id']);
      }
      reload();
    } catch (_) {
      if (mounted) notify(context, 'Could not remove item');
    }
  }

  Future<void> edit(bool labor, [Draft? line]) async {
    if (await editLine(context, widget.name, labor: labor, line: line)) {
      reload();
    }
  }

  Future<void> export(Estimate job, bool share) async {
    try {
      final named = await chooseCopy(context);
      if (!mounted || named == null) return;
      final details = named ? await editDetails(context, widget.name) : null;
      if (!mounted || (named && details == null)) return;
      final bytes = await estimatePdf(job, details: details);
      final outputName = named ? filename(job.name) : 'Estimate.pdf';
      if (!mounted) return;
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: outputName);
      } else {
        await Printing.layoutPdf(
            name: outputName, onLayout: (_) => bytes, dynamicLayout: false);
      }
    } catch (_) {
      if (mounted) notify(context, 'Could not open PDF. Try sharing instead.');
    }
  }

  Future<void> fromResult(Draft row) async {
    final lines = (row['summary'] as String).split('\n');
    final selected = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              const ListTile(title: Text('Choose a quantity to add')),
              for (final l in lines)
                ListTile(title: Text(l), onTap: () => Navigator.pop(ctx, l))
            ])));
    if (!mounted || selected == null) return;
    final pair = selected.split(': ');
    final parts = pair.last.split(' ');
    final n = double.tryParse(parts.first);
    final unit = parts.length >= 2 && n != null && !parts.contains('×')
        ? parts.skip(1).join(' ')
        : 'pcs';
    if (await editLine(context, widget.name,
        item: '${row["title"]} • ${pair.first}',
        unit: unit,
        amount: n != null && n > 0 ? parts.first : '')) {
      reload();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Draft>>(
      future: items,
      builder: (context, s) {
        if (s.hasError) {
          return const Center(child: Text('Could not open project'));
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final job = Estimate(widget.name,
            s.data!.where((r) => r['project'] == widget.name).toList());
        final lines = job.lines;
        final style = Theme.of(context).textTheme;
        return ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 32),
            children: [
              Card(
                  color: const Color(0xff123957),
                  child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(job.label,
                                style: const TextStyle(color: Colors.white70)),
                            Text(money(job.cost),
                                style: style.headlineMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Text(
                                'Materials  ${money(job.total(false))}    Labor  ${money(job.total(true))}',
                                style: const TextStyle(color: Colors.white)),
                            Text(
                                'USD • Before taxes and fees${job.missing > 0 ? " • ${job.missing} unpriced" : ""}',
                                style: const TextStyle(color: Colors.white70))
                          ]))),
              FilledButton.icon(
                  onPressed: () async {
                    await showPage(context, 'Project Designer',
                        DesignerPage(project: widget.name));
                    reload();
                  },
                  icon: const Icon(Icons.design_services_outlined),
                  label: const Text('Design a room')),
              Wrap(spacing: 8, children: [
                FilledButton.tonalIcon(
                    onPressed: () => edit(false),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Material')),
                FilledButton.tonalIcon(
                    onPressed: () => edit(true),
                    icon: const Icon(Icons.schedule),
                    label: const Text('Labor')),
                OutlinedButton.icon(
                    onPressed: () async {
                      await showPage(context, 'Tools', const ToolsPage());
                      reload();
                    },
                    icon: const Icon(Icons.calculate_outlined),
                    label: const Text('Calculate')),
                if (job.entries.isNotEmpty) ...[
                  OutlinedButton.icon(
                      onPressed: () => export(job, false),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Print / save PDF')),
                  IconButton(
                      tooltip: 'Share PDF',
                      onPressed: () => export(job, true),
                      icon: const Icon(Icons.share_outlined))
                ]
              ]),
              if (job.entries.isEmpty)
                const Text(
                    'Add a material or labor item to keep this project.'),
              for (final labor in [false, true])
                if (lines.any((e) => e['labor'] == labor)) ...[
                  const SizedBox(height: 16),
                  Text(labor ? 'Labor' : 'Shopping list',
                      style: style.titleLarge),
                  for (final d in lines.where((l) => l['labor'] == labor))
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: labor
                            ? null
                            : Checkbox(
                                value: d['done'],
                                onChanged: (v) async {
                                  try {
                                    await Projects.change(
                                        d['id'], {...d, 'done': v});
                                    reload();
                                  } catch (_) {
                                    if (context.mounted) {
                                      notify(context, 'Could not update item');
                                    }
                                  }
                                }),
                        title: Text(d['title']),
                        subtitle: Text(
                            '${fmt(d["amount"])} ${d["unit"]} • ${d["unpriced"] ? "Price pending" : money(subtotal(d))}'),
                        trailing: d['roomId'] != null
                            ? const Icon(Icons.design_services_outlined)
                            : IconButton(
                                tooltip: 'Remove item',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => remove(d)),
                        onTap: () => d['roomId'] != null
                            ? reopen(job.calculations
                                .firstWhere((r) => r['id'] == d['roomId']))
                            : edit(labor, d))
                ],
              if (job.calculations.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text('Calculations', style: style.titleLarge)),
              for (final d in job.calculations)
                Card(
                    child: Column(children: [
                  ListTile(
                      title: Text(d['title']),
                      subtitle: Text(d['summary']),
                      onTap: () => reopen(d),
                      trailing: IconButton(
                          tooltip: 'Remove calculation',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => remove(d))),
                  if (d['design'] != null)
                    TextButton.icon(
                        onPressed: () => reopen(d),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit room & quantities'))
                  else
                    TextButton.icon(
                        onPressed: () => fromResult(d),
                        icon: const Icon(Icons.add_shopping_cart),
                        label: const Text('Use result in shopping list'))
                ]))
            ]);
      });
}
