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

/// Nested figure library shown in the Add Segment drawer. It lists every saved
/// Figure project (grouped by the same groups used on the main menu) plus the
/// built-in templates, so figures added elsewhere actually show up here.
class _FigureLibrary extends StatefulWidget {
  final EditorController controller;
  final AppPalette palette;
  final VoidCallback onClose;

  const _FigureLibrary({
    required this.controller,
    required this.palette,
    required this.onClose,
  });

  @override
  State<_FigureLibrary> createState() => _FigureLibraryState();
}

class _FigureLibraryState extends State<_FigureLibrary> {
  bool _loading = true;
  List<ProjectMeta> _projects = [];
  List<ProjectGroup> _groups = [];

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
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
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
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final groupIds = {for (final g in _groups) g.id};
    final ungrouped = _projects
        .where((p) => p.groupId == null || !groupIds.contains(p.groupId))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'FIGURE LIBRARY',
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        if (_projects.isEmpty && _groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No saved figures yet. Create one in the Figure tab.',
              style: TextStyle(color: palette.textSecondary, fontSize: 12),
            ),
          ),
        for (final group in _groups)
          _section(
            palette,
            title: group.name,
            icon: LucideIcons.folder,
            count: _projects.where((p) => p.groupId == group.id).length,
            initiallyExpanded: true,
            children: _projects
                .where((p) => p.groupId == group.id)
                .map((p) => _projectTile(p, palette))
                .toList(),
          ),
        if (ungrouped.isNotEmpty)
          _section(
            palette,
            title: 'My Figures',
            icon: LucideIcons.user,
            count: ungrouped.length,
            initiallyExpanded: true,
            children: ungrouped.map((p) => _projectTile(p, palette)).toList(),
          ),
        _section(
          palette,
          title: 'Templates',
          icon: LucideIcons.sparkles,
          count: 2,
          initiallyExpanded: true,
          children: [
            _templateTile('Stickman', LucideIcons.user, palette,
                () => _addTemplate(
                    'Stickman', PredefinedProjects.stickmanFigureJson)),
            _templateTile('Bounce Ball', LucideIcons.circle, palette,
                () => _addTemplate(
                    'Bounce Ball', PredefinedProjects.bounceFigureJson)),
          ],
        ),
      ],
    );
  }

  Widget _section(
    AppPalette palette, {
    required String title,
    required IconData icon,
    required int count,
    required List<Widget> children,
    bool initiallyExpanded = false,
  }) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: const EdgeInsets.only(left: 8, bottom: 4),
        iconColor: kToolColor,
        collapsedIconColor: palette.textSecondary,
        leading: Icon(icon, size: 16, color: palette.textSecondary),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(color: palette.textSecondary, fontSize: 10),
              ),
            ),
          ],
        ),
        children: children.isEmpty
            ? [
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.only(left: 8),
                  title: Text(
                    'No figures in this group',
                    style:
                        TextStyle(color: palette.textSecondary, fontSize: 12),
                  ),
                ),
              ]
            : children,
      ),
    );
  }

  Widget _projectTile(ProjectMeta meta, AppPalette palette) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 8, right: 0),
      leading: Icon(LucideIcons.user, size: 16, color: kToolColor),
      title: Text(
        meta.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.text, fontSize: 13),
      ),
      trailing: Icon(LucideIcons.plus, size: 16, color: kToolColor),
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
      contentPadding: const EdgeInsets.only(left: 8, right: 0),
      leading: Icon(icon, size: 16, color: kToolColor),
      title: Text(
        name,
        style: TextStyle(color: palette.text, fontSize: 13),
      ),
      trailing: Icon(LucideIcons.plus, size: 16, color: kToolColor),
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
