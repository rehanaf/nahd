part of 'editor_screen.dart';

// =========================================================================
// Sidebar buttons & modal sheets
// =========================================================================

class _ExportOption {
  final String key;
  final String label;
  const _ExportOption.fps() : key = 'fps', label = 'Frames per second (1–60)';
  const _ExportOption.scale() : key = 'scale', label = 'Scale (1–8)';
}

class _ExportOptions {
  final double fps;
  final double scale;
  final bool loop;
  const _ExportOptions({
    required this.fps,
    required this.scale,
    this.loop = false,
  });
}

/// Figure library shown in the Add Figure sub side panel. The panel contains
/// nothing but a list of icon+name rows: at the root only groups (Basic
/// Shape first, then the saved figure groups, My Figures, and Default);
/// clicking a group replaces the list with that group's contents. Basic
/// Shape's contents are the Line/Circle/Image segment tools.
class _FigureLibrary extends StatefulWidget {
  final EditorController controller;
  final AppPalette palette;
  final VoidCallback onClose;
  final VoidCallback? onPickImage;

  const _FigureLibrary({
    required this.controller,
    required this.palette,
    required this.onClose,
    this.onPickImage,
  });

  @override
  State<_FigureLibrary> createState() => _FigureLibraryState();
}

class _FigureLibraryState extends State<_FigureLibrary> {
  List<ProjectMeta> _projects = [];
  List<ProjectGroup> _groups = [];

  /// Currently opened group key, or null for the root group list.
  /// Keys: `'basic'`, `'group:<id>'`, `'my'`, `'default'`.
  String? _openGroup;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final projects = await ProjectStorage.listProjects(ProjectType.figure);
      final groups = await ProjectStorage.listGroups(ProjectType.figure);
      if (!mounted) return;
      setState(() {
        // Predefined templates are shown in their own section below.
        _projects = projects.where((p) => p.predef != true).toList();
        _groups = groups;
      });
    } catch (_) {
      // Leave the list as-is (Basic Shape and Default are always shown).
    }
  }

  Future<void> _addProject(ProjectMeta meta) async {
    final data = await ProjectStorage.loadProjectData(meta.id);
    final raw = data?.figure;
    if (raw == null || raw.isEmpty) {
      _snack('${meta.name} has no figure data');
      return;
    }
    try {
      final fig = Figure.fromJsonString(raw);
      widget.controller.mergeImportedFigure(fig);
      widget.onClose();
      _snack('Added ${meta.name}');
    } catch (_) {
      _snack('Could not load ${meta.name}');
    }
  }

  void _addTemplate(String name, String json) {
    try {
      final fig = Figure.fromJsonString(json);
      widget.controller.mergeImportedFigure(fig);
      widget.onClose();
      _snack('Added $name');
    } catch (_) {
      _snack('Could not add $name');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final groupIds = {for (final g in _groups) g.id};
    final ungrouped = _projects
        .where((p) => p.groupId == null || !groupIds.contains(p.groupId))
        .toList();

    final List<Widget> items;
    final open = _openGroup;
    if (open == null) {
      items = [
        _groupRow(
          palette,
          title: 'Basic Shape',
          icon: LucideIcons.shapes,
          onTap: () => setState(() => _openGroup = 'basic'),
        ),
        for (final group in _groups)
          _groupRow(
            palette,
            title: group.name,
            icon: LucideIcons.folder,
            onTap: () => setState(() => _openGroup = 'group:${group.id}'),
          ),
        if (ungrouped.isNotEmpty)
          _groupRow(
            palette,
            title: 'My Figures',
            icon: LucideIcons.user,
            onTap: () => setState(() => _openGroup = 'my'),
          ),
        _groupRow(
          palette,
          title: 'Default',
          icon: LucideIcons.sparkles,
          onTap: () => setState(() => _openGroup = 'default'),
        ),
      ];
    } else if (open == 'basic') {
      items = [
        _templateTile(
          'Line',
          LucideIcons.pencil,
          palette,
          () => _addBasicSegment('line'),
        ),
        _templateTile(
          'Circle',
          LucideIcons.circle,
          palette,
          () => _addBasicSegment('circle'),
        ),
        _templateTile('Image', LucideIcons.image, palette, () {
          widget.onClose();
          widget.onPickImage?.call();
        }),
      ];
    } else if (open == 'my') {
      items = ungrouped.map((p) => _projectTile(p, palette)).toList();
    } else if (open == 'default') {
      items = [
        _templateTile(
          'Stickman',
          LucideIcons.user,
          palette,
          () => _addTemplate('Stickman', PredefinedProjects.stickmanFigureJson),
        ),
        _templateTile(
          'Bounce Ball',
          LucideIcons.circle,
          palette,
          () =>
              _addTemplate('Bounce Ball', PredefinedProjects.bounceFigureJson),
        ),
      ];
    } else {
      final gid = open.substring(6);
      final inGroup = _projects.where((p) => p.groupId == gid).toList();
      items = inGroup.map((p) => _projectTile(p, palette)).toList();
    }

    // The panel is nothing but the list of icon+name rows.
    return ListView(children: items);
  }

  void _addBasicSegment(String type) {
    widget.controller.addSegment(type);
    widget.onClose();
  }

  /// Uniform leading icon for every list row: fixed 24x24 slot with a
  /// 20px glyph, matching the tool buttons' icon size.
  Widget _leadingIcon(IconData icon, Color color) {
    return SizedBox(
      width: 24,
      height: 24,
      child: Icon(icon, size: 20, color: color),
    );
  }

  /// A group entry at the panel root: clicking it swaps the panel content
  /// to the group's contents.
  Widget _groupRow(
    AppPalette palette, {
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: _leadingIcon(icon, palette.textSecondary),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: palette.text,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      onTap: onTap,
    );
  }

  Widget _projectTile(ProjectMeta meta, AppPalette palette) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.only(left: 8, right: 0),
      leading: _leadingIcon(LucideIcons.user, kToolColor),
      title: Text(
        meta.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.text, fontSize: 13),
      ),
      onTap: () => _addProject(meta),
    );
  }

  Widget _templateTile(
    String name,
    IconData icon,
    AppPalette palette,
    VoidCallback onTap,
  ) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.only(left: 8, right: 0),
      leading: _leadingIcon(icon, kToolColor),
      title: Text(name, style: TextStyle(color: palette.text, fontSize: 13)),
      onTap: onTap,
    );
  }
}

/// Bottom sheet for the pose / template library: save the current figure as a
/// named pose, apply a saved pose to the rig, rename and delete entries.
class PoseLibrarySheet extends StatefulWidget {
  final EditorController controller;
  const PoseLibrarySheet({super.key, required this.controller});

  @override
  State<PoseLibrarySheet> createState() => _PoseLibrarySheetState();
}

class _PoseLibrarySheetState extends State<PoseLibrarySheet> {
  List<PoseTemplate> _poses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final poses = await PoseLibrary.load();
    if (!mounted) return;
    setState(() => _poses = poses);
  }

  Future<void> _promptName({
    required String initial,
    required Future<void> Function(String) onOk,
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF17191E),
        title: const Text('Pose name', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Colors.white24),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Colors.lightBlueAccent),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final name = controller.text.trim();
    controller.dispose();
    if (result == true && name.isNotEmpty) {
      await onOk(name);
    }
  }

  Future<void> _saveCurrent() async {
    final fig = widget.controller.figure;
    await _promptName(
      initial: 'Pose ${_poses.length + 1}',
      onOk: (name) async {
        _poses = await PoseLibrary.savePose(fig);
        if (_poses.isNotEmpty) _poses.last.name = name;
        await PoseLibrary.rename(_poses.last.id, name);
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _apply(PoseTemplate pose) async {
    final fig = pose.figure();
    widget.controller.setFigure(fig);
    widget.controller.forceUpdate();
    widget.controller.pushHistory();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete(PoseTemplate pose) async {
    _poses = await PoseLibrary.delete(pose.id);
    if (mounted) setState(() {});
  }

  Future<void> _rename(PoseTemplate pose) async {
    await _promptName(
      initial: pose.name,
      onOk: (name) async {
        _poses = await PoseLibrary.rename(pose.id, name);
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).appColors;
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.backgroundElement,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.backgroundSelected),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pose Library',
            style: TextStyle(
              color: palette.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Guides for posing your rig. Save a snapshot of the figure layout '
            'and re-apply it with one tap.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _saveCurrent,
            icon: const Icon(LucideIcons.save, size: 16),
            label: const Text('Save current pose'),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _poses.isEmpty
                ? Center(
                    child: Text(
                      'No poses yet',
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  )
                : ListView.separated(
                    itemCount: _poses.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final pose = _poses[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.accessibility),
                        title: Text(
                          pose.name,
                          style: const TextStyle(fontSize: 13),
                        ),
                        subtitle: Text(
                          '${pose.figure().points.length} points',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(LucideIcons.pencil, size: 16),
                              onPressed: () => _rename(pose),
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.trash, size: 16),
                              onPressed: () => _delete(pose),
                            ),
                          ],
                        ),
                        onTap: () => _apply(pose),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
