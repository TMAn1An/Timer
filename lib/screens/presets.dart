import 'package:material_ui/material_ui.dart';

import '../engine.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Asks for a name and saves [config] as a preset.
Future<void> savePreset(BuildContext context, SessionConfig config) async {
  final name = await askName(context, title: 'Name this preset');
  if (name == null) return;
  await presets.add(Preset(name, config));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Saved “$name”')),
  );
}

/// Saved presets, shared by the tab and the setup flow.
class PresetStore extends ChangeNotifier {
  List<Preset>? list;

  Future<void> load() async {
    list = await Preset.load();
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    await Preset.saveAll(list!);
  }

  Future<void> add(Preset p) async {
    list ??= await Preset.load();
    list = [...list!, p];
    await _save();
  }

  Future<void> removeAt(int i) async {
    list = [...list!]..removeAt(i);
    await _save();
  }

  Future<void> insert(int i, Preset p) async {
    list = [...list!]..insert(i.clamp(0, list!.length), p);
    await _save();
  }

  Future<void> rename(int i, String name) async {
    list = [...list!]..[i] = Preset(name, list![i].config);
    await _save();
  }
}

final presets = PresetStore();

/// One line describing a setup: "20 min · 3 sections · warnings 5, 1 min".
String describe(SessionConfig c) {
  final parts = <String>[minutesLabel(c.minutes)];
  if (c.hasSections) parts.add('${c.sections.length} sections');
  final w = c.activeWarnings;
  if (w.isNotEmpty) parts.add('warn at ${w.join(', ')} min');
  return parts.join(' · ');
}

class PresetsTab extends StatefulWidget {
  /// Called after a preset is loaded, e.g. to show the Talk tab.
  final VoidCallback onLoaded;
  const PresetsTab({super.key, required this.onLoaded});

  @override
  State<PresetsTab> createState() => _PresetsTabState();
}

class _PresetsTabState extends State<PresetsTab> {
  @override
  void initState() {
    super.initState();
    if (presets.list == null) presets.load();
  }

  void _load(Preset p) {
    talk.set(p.config);
    widget.onLoaded();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Loaded “${p.name}”')),
    );
  }

  Future<void> _delete(int i) async {
    final removed = presets.list![i];
    await presets.removeAt(i);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted “${removed.name}”'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => presets.insert(i, removed),
        ),
      ),
    );
  }

  Future<void> _rename(int i) async {
    final name = await askName(
      context,
      title: 'Rename preset',
      initial: presets.list![i].name,
    );
    if (name != null) await presets.rename(i, name);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: Listenable.merge([presets, talk]),
      builder: (context, _) {
        final list = presets.list;
        return CustomScrollView(
          slivers: [
            const TabHeader(
              'Presets',
              hint: 'Saved setups. Tap one to use it for your next talk.',
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList.list(
                children: [
                  BigButton(
                    'Save current setup',
                    soft: true,
                    onPressed: () => savePreset(context, talk.config),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Current: ${describe(talk.config)}',
                    style: Type.small(p.grey),
                  ),
                  const SizedBox(height: 20),
                  if (list == null)
                    const SizedBox(height: 120)
                  else if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'No presets yet. Set up a talk, then save it here.',
                        textAlign: TextAlign.center,
                        style: Type.body(p.grey),
                      ),
                    )
                  else
                    for (var i = 0; i < list.length; i++)
                      _PresetCard(
                        preset: list[i],
                        onTap: () => _load(list[i]),
                        onRename: () => _rename(i),
                        onDelete: () => _delete(i),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PresetCard extends StatelessWidget {
  final Preset preset;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  const _PresetCard({
    required this.preset,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = preset.config;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.tint,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.brand,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        c.minutes < 60
                            ? '${c.minutes}'
                            : '${c.minutes ~/ 60}h${c.minutes % 60 == 0 ? '' : (c.minutes % 60).toString().padLeft(2, '0')}',
                        style: Type.figure(20, p.onBrand),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        preset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.head(p.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        describe(c),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.small(p.grey),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More for ${preset.name}',
                  icon: Icon(Icons.more_vert, color: p.grey),
                  color: p.paper,
                  onSelected: (v) => v == 'rename' ? onRename() : onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
