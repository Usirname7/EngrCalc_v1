part of 'field_tools.dart';

List<Draft> decodeSteel(Uint8List compressed) {
  final raw = jsonDecode(utf8.decode(gzip.decode(compressed)));
  return [
    for (final row in raw['rows'])
      {
        'label': row['label'],
        'type': row['type'],
        'name': row['designation'],
        for (final column in [
          'E',
          'F',
          'G',
          'L',
          'I',
          'N',
          'K',
          'P',
          'Q',
          'T',
          'X',
          'AM',
          'AO',
          'AQ'
        ])
          if (row['valuesByColumn'][column] != null)
            column: row['valuesByColumn'][column]
      }
  ];
}

Future<List<Draft>> steelCatalog() async {
  final data = await rootBundle
      .load('assets/data/steel_fabrication/beam_tables_v16_native.min.json.gz');
  return compute(decodeSteel, Uint8List.sublistView(data));
}

class SteelPage extends StatefulWidget {
  const SteelPage({super.key});
  @override
  State<SteelPage> createState() => _SteelPageState();
}

class _SteelPageState extends State<SteelPage> {
  late final catalog = steelCatalog();
  String query = '';
  String norm(String s) =>
      s.toUpperCase().replaceAll('×', 'X').replaceAll(' ', '');
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
                decoration: const InputDecoration(
                    labelText: 'AISC v16.0 • W12X26, HSS, PIPE…',
                    border: OutlineInputBorder()),
                onChanged: (s) => setState(() => query = norm(s)))),
        Expanded(
            child: FutureBuilder<List<Draft>>(
                future: catalog,
                builder: (context, s) {
                  if (s.hasError) {
                    return const Text('Cannot load steel profiles');
                  }
                  if (!s.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final results = s.data!
                      .where((r) =>
                          norm(r['label']).contains(query) ||
                          norm(r['name']).contains(query))
                      .toList();
                  if (results.isEmpty) return const Text('No matching shapes');
                  return ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final m = results[i];
                        return ExpansionTile(
                            key: ValueKey(m['label']),
                            title: Text(m['label']),
                            subtitle: Text('${m["E"]} lb/ft'),
                            children: [
                              Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Wrap(
                                      spacing: 12,
                                      runSpacing: 8,
                                      children: [
                                        for (final e in const {
                                          'G': 'Depth',
                                          'L': 'Flange width',
                                          'I': 'Height',
                                          'N': 'Width',
                                          'K': 'OD',
                                          'P': 'ID',
                                          'Q': 'Web',
                                          'T': 'Flange thickness',
                                          'X': 'Design wall',
                                          'F': 'Area',
                                          'AM': 'Ix',
                                          'AQ': 'Iy',
                                          'AO': 'Sx'
                                        }.entries)
                                          if (m[e.key] != null)
                                            Text(
                                                '${e.value}  ${m[e.key]} in${switch (e.key) {
                                              "F" => "²",
                                              "AM" || "AQ" => "⁴",
                                              "AO" => "³",
                                              _ => ""
                                            }}'),
                                      ])),
                              Wrap(children: [
                                if (double.tryParse(m['E'] ?? '') != null)
                                  TextButton.icon(
                                      onPressed: () {
                                        final material = <String, dynamic>{
                                          'name': m['label'],
                                          'linear': true,
                                          'rate': double.parse(m['E'])
                                        };
                                        showPage(
                                            context,
                                            'Steel weight',
                                            Worksheet(weightTool(material),
                                                draft: {'material': material}));
                                      },
                                      icon: const Icon(Icons.scale),
                                      label: const Text('Weight')),
                                if (m['type'] == 'W' &&
                                    double.tryParse(m['AM'] ?? '') != null &&
                                    double.tryParse(m['AO'] ?? '') != null)
                                  TextButton.icon(
                                      onPressed: () => showPage(
                                          context,
                                          m['label'],
                                          Worksheet(beamTool(m),
                                              draft: {'beam': m})),
                                      icon: const Icon(Icons.architecture),
                                      label: const Text('Beam response'))
                              ])
                            ]);
                      });
                }))
      ]);
}
