part of 'import_playlist_dialog.dart';

class _ImportPlaylistDialogState extends ConsumerState<ImportPlaylistDialog> {
  final _urlController = TextEditingController();
  final _playlistNameController = TextEditingController();
  final _manualNameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isImporting = false;
  int _importCurrent = 0;
  int _importTotal = 0;
  String? _errorMessage;

  YouTubePlaylistMetadata? _metadata;
  final Set<int> _selectedIndices = {};
  bool _createPlaylist = true;

  @override
  void initState() {
    super.initState();
    _urlController.text = widget.initialUrl ?? '';
    if (widget.initialMetadata != null) {
      _applyMetadata(widget.initialMetadata!);
    } else if (widget.initialUrl != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchPlaylist();
      });
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _playlistNameController.dispose();
    _manualNameController.dispose();
    super.dispose();
  }

  String _getUniqueName(String baseName) {
    final existing = ref.read(playlistsNotifierProvider).value ?? [];
    return PlaylistNameHelper.getUniquePlaylistName(baseName, existing);
  }

  String? _validateManualName(String? input) {
    final name = input?.trim() ?? '';
    if (name.isEmpty) return context.l10n.playlistNameRequired;
    if (_getUniqueName(name) != name) return context.l10n.playlistAlreadyExists;
    return null;
  }

  Future<void> _submit() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (_urlController.text.trim().isNotEmpty) {
      await _fetchPlaylist();
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(playlistsNotifierProvider.notifier)
          .createPlaylist(name: _manualNameController.text.trim());
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = context.l10n.errorCreatingPlaylist;
      });
    }
  }

  void _applyMetadata(YouTubePlaylistMetadata meta) {
    setState(() {
      _metadata = meta;
      _playlistNameController.text = meta.title.isEmpty
          ? ''
          : _getUniqueName(meta.title);
      _selectedIndices.clear();
      for (int i = 0; i < meta.items.length; i++) {
        _selectedIndices.add(i);
      }
      _isLoading = false;
      _errorMessage = null;
    });
  }

  Future<void> _fetchPlaylist() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;

    final youtubeService = ref.read(youtubeServiceProvider);
    final playlistId = youtubeService.extractPlaylistId(url);
    final videoId = youtubeService.extractVideoId(url);

    if (playlistId == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = videoId == null
            ? context.l10n.errorInvalidPlaylistUrl
            : context.l10n.errorSingleVideoNotPlaylist;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final metadata = await youtubeService.fetchPlaylistMetadata(url);

      if (!mounted) return;

      if (metadata.items.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.l10n.errorPlaylistEmpty;
        });
      } else {
        _applyMetadata(metadata);
      }
    } catch (e) {
      debugPrint('Error fetching YouTube playlist: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (e is FormatException) {
          _errorMessage = context.l10n.errorInvalidPlaylistUrl;
        } else {
          _errorMessage = context.l10n.errorFetchingPlaylist;
        }
      });
    }
  }

  void _toggleSelectAll() {
    setState(() {
      if (_metadata == null) return;
      if (_selectedIndices.length == _metadata!.items.length) {
        _selectedIndices.clear();
      } else {
        _selectedIndices.clear();
        for (int i = 0; i < _metadata!.items.length; i++) {
          _selectedIndices.add(i);
        }
      }
    });
  }

  void _toggleItem(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        _selectedIndices.add(index);
      }
    });
  }

  Future<void> _handleImport() async {
    if (_isImporting || _metadata == null || _selectedIndices.isEmpty) return;
    if (_createPlaylist &&
        _metadata!.title.trim().isEmpty &&
        _playlistNameController.text.trim().isEmpty) {
      setState(() => _errorMessage = context.l10n.playlistNameRequired);
      return;
    }

    final selectedItems = [
      for (int i = 0; i < _metadata!.items.length; i++)
        if (_selectedIndices.contains(i)) _metadata!.items[i],
    ];

    setState(() {
      _isImporting = true;
      _importCurrent = 0;
      _importTotal = selectedItems.length;
    });

    try {
      final messenger = ScaffoldMessenger.of(context);
      final l10n = context.l10n;
      final navigator = Navigator.of(context);
      final playlistsNotifier = ref.read(playlistsNotifierProvider.notifier);
      final songsNotifier = ref.read(songsNotifierProvider.notifier);

      String? targetPlaylistId;

      if (_createPlaylist) {
        final rawName = _playlistNameController.text.trim().isNotEmpty
            ? _playlistNameController.text.trim()
            : _metadata!.title;
        final playlistName = _getUniqueName(rawName);

        final newPlaylist = await playlistsNotifier.createPlaylist(
          name: playlistName,
          youtubePlaylistUrl: _urlController.text.trim().isNotEmpty
              ? _urlController.text.trim()
              : null,
        );
        targetPlaylistId = newPlaylist.id;
      }

      final imported = await songsNotifier.importSongsBatch(
        selectedItems,
        targetPlaylistId: targetPlaylistId,
        onProgress: (current, total) {
          if (mounted) {
            setState(() {
              _importCurrent = current;
              _importTotal = total;
            });
          }
        },
      );

      if (!mounted) return;

      navigator.pop(imported);
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.playlistImportSuccess(imported.length)),
          backgroundColor: AppTheme.successColor,
        ),
      );
    } catch (e) {
      debugPrint('Error importing batch songs: $e');
      if (mounted) {
        setState(() {
          _isImporting = false;
          _errorMessage = context.l10n.errorImportingSong;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop:
          !_isImporting &&
          (!_isLoading || _urlController.text.trim().isNotEmpty),
      child: Dialog(
        alignment: MediaQuery.sizeOf(context).width < 600
            ? Alignment.bottomCenter
            : Alignment.center,
        backgroundColor: AppTheme.surfaceColor,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppTheme.hairline),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 540,
            maxHeight: MediaQuery.sizeOf(context).height * 0.94,
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: _isImporting
                ? SingleChildScrollView(
                    child: ImportPlaylistProgressView(
                      current: _importCurrent,
                      total: _importTotal,
                      onHideDialog: () => Navigator.of(context).pop(),
                    ),
                  )
                : _metadata == null
                ? ImportPlaylistUrlView(
                    urlController: _urlController,
                    nameController: widget.fromNewPlaylist
                        ? _manualNameController
                        : null,
                    validateName: _validateManualName,
                    formKey: _formKey,
                    isLoading: _isLoading,
                    errorMessage: _errorMessage,
                    onCancel: () => Navigator.of(context).pop(),
                    onChanged: (_) {
                      if (_errorMessage != null) {
                        setState(() => _errorMessage = null);
                      }
                    },
                    onSubmit: _submit,
                  )
                : ImportPlaylistPreviewView(
                    metadata: _metadata!,
                    selectedIndices: _selectedIndices,
                    playlistNameController: _playlistNameController,
                    createPlaylist: _createPlaylist,
                    onCreatePlaylistChanged: (val) {
                      setState(() {
                        _createPlaylist = val ?? true;
                      });
                    },
                    onToggleSelectAll: _toggleSelectAll,
                    onToggleItem: _toggleItem,
                    errorMessage: _errorMessage,
                    onCancel: () => Navigator.of(context).pop(),
                    onBack: widget.fromNewPlaylist
                        ? () => setState(() {
                            _metadata = null;
                            _errorMessage = null;
                          })
                        : null,
                    onImport: _handleImport,
                  ),
          ),
        ),
      ),
    );
  }
}
