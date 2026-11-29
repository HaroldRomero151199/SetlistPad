import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../widgets/playlist_heading.dart';

class ImportPlaylistUrlView extends StatelessWidget {
  const ImportPlaylistUrlView({
    super.key,
    required this.urlController,
    required this.formKey,
    required this.isLoading,
    required this.errorMessage,
    required this.onCancel,
    required this.onSubmit,
    this.nameController,
    this.validateName,
    this.onChanged,
  });

  final TextEditingController urlController;
  final TextEditingController? nameController;
  final FormFieldValidator<String>? validateName;
  final GlobalKey<FormState> formKey;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onCancel;
  final VoidCallback onSubmit;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canCreate = nameController != null;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: urlController,
      builder: (context, input, _) {
        final useLink = input.text.trim().isNotEmpty || !canCreate;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PlaylistHeading(
                        title: canCreate
                            ? l10n.createNewPlaylist
                            : l10n.importFromYoutubePlaylist,
                      ),
                      const SizedBox(height: 24),
                      if (canCreate) ...[
                        TextFormField(
                          key: ValueKey(useLink),
                          controller: useLink ? null : nameController,
                          enabled: !isLoading && !useLink,
                          validator: useLink ? null : validateName,
                          decoration: InputDecoration(
                            labelText: l10n.playlistName,
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            hintText: useLink
                                ? l10n.nameFromYoutube
                                : l10n.playlistNameHint,
                          ),
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 24),
                        const Divider(height: 1),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Icon(
                              Icons.video_library_outlined,
                              size: 19,
                              color: context.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.importFromYoutubePlaylist,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.optionalField,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: urlController,
                        enabled: !isLoading,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        enableSuggestions: false,
                        onChanged: onChanged,
                        onFieldSubmitted: (_) => onSubmit(),
                        decoration: InputDecoration(
                          labelText: l10n.youtubePlaylistUrl,
                          hintText: l10n.youtubePlaylistUrlHint,
                          hintMaxLines: 1,
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          prefixIcon: const Icon(Icons.link_rounded),
                        ),
                        validator: (value) {
                          if (!useLink) return null;
                          if (value == null || value.trim().isEmpty) {
                            return l10n.pleaseEnterUrl;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        canCreate
                            ? l10n.youtubeNameHint
                            : l10n.importYoutubePlaylistDescription,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            errorMessage!,
                            style: TextStyle(color: context.colorScheme.error),
                          ),
                        ),
                      ],
                      if (isLoading) ...[
                        const SizedBox(height: 16),
                        const LinearProgressIndicator(),
                        if (useLink)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(l10n.fetchingPlaylist),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: isLoading && !useLink ? null : onCancel,
                  child: Text(l10n.cancel),
                ),
                FilledButton.icon(
                  onPressed: isLoading ? null : onSubmit,
                  icon: Icon(
                    useLink ? Icons.arrow_forward_rounded : Icons.add,
                    size: 17,
                  ),
                  label: Text(
                    !canCreate
                        ? l10n.importButton
                        : useLink
                        ? l10n.playlistPreviewTitle
                        : l10n.create,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
