part of 'field_tools.dart';

Future<String> smallLogo(Uint8List bytes) async {
  if (bytes.length > 12 * 1024 * 1024) {
    throw const FormatException('Choose an image under 12 MB.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final scale =
          math.min(1, 384 / math.max(descriptor.width, descriptor.height));
      final codec = await descriptor.instantiateCodec(
          targetWidth: math.max(1, (descriptor.width * scale).round()),
          targetHeight: math.max(1, (descriptor.height * scale).round()));
      try {
        final frame = await codec.getNextFrame();
        try {
          final png =
              await frame.image.toByteData(format: ui.ImageByteFormat.png);
          return base64Encode(Uint8List.sublistView(png!));
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

class EstimateForm extends StatefulWidget {
  final String project;
  final Draft values;
  const EstimateForm(this.project, this.values, {super.key});
  @override
  State<EstimateForm> createState() => _EstimateFormState();
}

class _EstimateFormState extends State<EstimateForm> {
  late final info = Draft.of(widget.values);
  bool busy = false;
  Future<void> choose() async {
    setState(() => busy = true);
    try {
      final f = await openFile(acceptedTypeGroups: const [
        XTypeGroup(
            label: 'Logo',
            extensions: ['png', 'jpg', 'jpeg', 'webp'],
            mimeTypes: ['image/jpeg', 'image/png', 'image/webp'])
      ]);
      if (f == null) return;
      if (await f.length() > 12 * 1024 * 1024) {
        throw const FormatException('Choose an image under 12 MB.');
      }
      info['logo'] = await smallLogo(await f.readAsBytes());
    } catch (e) {
      if (mounted) {
        notify(
            context,
            e is FormatException
                ? e.message
                : 'Choose a readable JPG, PNG or WebP.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if ((info['company'] ?? '').isEmpty || (info['customer'] ?? '').isEmpty) {
      notify(context, 'Enter both names for a customer estimate.');
      return;
    }
    setState(() => busy = true);
    try {
      await Projects.putDetails(widget.project, info);
      if (mounted) Navigator.pop(context, info);
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        notify(context, 'Could not save estimate details.');
      }
    }
  }

  Widget field(String key, String label,
          {int limit = 90, TextInputType? type}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
              key: ValueKey(key),
              initialValue: info[key] ?? '',
              keyboardType: type,
              maxLength: limit,
              onChanged: (s) => info[key] = s.trim(),
              decoration: InputDecoration(
                  labelText: label,
                  counterText: '',
                  border: const OutlineInputBorder())));
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.project, style: Theme.of(context).textTheme.titleLarge),
        const Text(
            'Saved on this device for this project. The report uses the export date. Signature dates are left blank.'),
        const SizedBox(height: 16),
        field('ref', 'Estimate number', limit: 40),
        field('site', 'Job site address', limit: 160),
        for (final party in ['company', 'customer']) ...[
          Text(party == 'company' ? 'Prepared by' : 'Customer',
              style: Theme.of(context).textTheme.titleLarge),
          if (party == 'company')
            Row(children: [
              if (info['logo'] != null)
                Image.memory(base64Decode(info['logo']), width: 54, height: 54),
              Expanded(
                  child: TextButton.icon(
                      onPressed: busy ? null : choose,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(info['logo'] == null
                          ? 'Choose a logo or photo'
                          : 'Replace logo'))),
              if (info['logo'] != null)
                IconButton(
                    tooltip: 'Remove logo',
                    onPressed: () => setState(() => info.remove('logo')),
                    icon: const Icon(Icons.close))
            ]),
          const SizedBox(height: 12),
          field(
              party,
              party == 'company'
                  ? 'Company or individual *'
                  : 'Customer name *'),
          field('${party}Address', 'Address', limit: 160),
          field('${party}Phone', 'Phone', type: TextInputType.phone, limit: 32),
          field('${party}Email', 'Email',
              type: TextInputType.emailAddress, limit: 110),
        ],
        FilledButton(
            onPressed: busy ? null : save, child: const Text('Save details')),
        if (widget.values.isNotEmpty)
          TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      final yes = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                                  title: const Text(
                                      'Clear names, contact details and logo?'),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Cancel')),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('Clear'))
                                  ]));
                      if (yes == true && mounted) {
                        try {
                          await Projects.putDetails(widget.project, {});
                          if (context.mounted) Navigator.pop(context);
                        } catch (_) {
                          if (context.mounted) {
                            notify(context, 'Could not clear details');
                          }
                        }
                      }
                    },
              child: const Text('Clear saved details'))
      ]);
}

Future<Draft?> editDetails(BuildContext context, String name) async {
  final data = await Projects.details(name);
  if (!context.mounted) return null;
  return Navigator.push<Draft>(
      context,
      MaterialPageRoute(
          builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Estimate details')),
              body: SafeArea(child: EstimateForm(name, data)))));
}

Future<bool?> chooseCopy(BuildContext context) => showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Choose an estimate', style: Theme.of(ctx).textTheme.titleLarge),
          ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Customer copy'),
              subtitle: const Text(
                  'Review company, customer and logo. Includes two dated signature lines for receipt only.'),
              onTap: () => Navigator.pop(ctx, true)),
          ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Plain copy'),
              subtitle: const Text(
                  'Same totals without contact details, logo, project name or signatures. Check your own item descriptions for personal details.'),
              onTap: () => Navigator.pop(ctx, false)),
          const SizedBox(height: 14)
        ]))));
