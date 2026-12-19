import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/identity_provider.dart';
import 'package:mornye/providers/theme_provider.dart';
import 'package:mornye/widgets/app_sliver_header.dart';
import 'package:mornye/widgets/identity_mark.dart';

/// Keep a small local thumbnail, never a permission or a gallery URI.
Future<Uint8List> identityThumbnail(Uint8List input) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(input),
    getTargetSize: (w, h) {
      final side = w > h ? w : h;
      if (side <= 768) return const ui.TargetImageSize();
      return ui.TargetImageSize(
        width: (w * 768 / side).round().clamp(1, 768),
        height: (h * 768 / side).round().clamp(1, 768),
      );
    },
  );
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final side = image.width < image.height ? image.width : image.height;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(
          (image.width - side) / 2,
          (image.height - side) / 2,
          side.toDouble(),
          side.toDouble(),
        ),
        const Rect.fromLTWH(0, 0, 256, 256),
        Paint()..filterQuality = FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      try {
        final out = await picture.toImage(256, 256);
        try {
          final data = await out.toByteData(format: ui.ImageByteFormat.png);
          return data!.buffer.asUint8List();
        } finally {
          out.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

class IdentityPage extends ConsumerStatefulWidget {
  const IdentityPage({super.key});
  @override
  ConsumerState<IdentityPage> createState() => _IdentityPageState();
}

class _IdentityPageState extends ConsumerState<IdentityPage> {
  late IdentityChoice name, icon;
  late TextEditingController controller;
  Uint8List? photo;
  bool busy = false;
  bool checked = false;
  bool? entryMatches;
  bool? shortcutResult;

  Future<void> verify({bool? retryShortcut}) async {
    setState(() => busy = true);
    final notifier = ref.read(identityProvider.notifier);
    try {
      if (retryShortcut != null) {
        final ok = await notifier.retryLauncher(shortcut: retryShortcut);
        if (!mounted) return;
        if (retryShortcut) shortcutResult = ok;
      }
      entryMatches = await notifier.matchesLauncher();
      checked = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final value = ref.read(identityProvider);
    name = value.name;
    icon = value.icon;
    photo = value.photo;
    controller = TextEditingController(text: value.text);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  AppIdentity get draft => AppIdentity(
    name: name,
    icon: icon,
    text: controller.text.trim(),
    photo: photo,
  );

  void notify(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> pick() async {
    setState(() => busy = true);
    try {
      final picked = await FilePicker.pickFiles(type: FileType.image);
      if (picked.isEmpty || !mounted) return;
      final file = picked.single;
      const limit = 20 * 1024 * 1024;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > limit) throw const FormatException();
        bytes.add(chunk);
      }
      final thumbnail = await identityThumbnail(bytes.takeBytes());
      if (mounted) {
        setState(() {
          photo = thumbnail;
          icon = IdentityChoice.custom;
        });
      }
    } on Object {
      if (mounted) notify(context.l10n.identityInvalid);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save({bool pin = false, bool restore = false}) async {
    final l = context.l10n;
    if (!restore &&
        name == IdentityChoice.custom &&
        controller.text.trim().isEmpty) {
      notify(l.identityEmpty);
      return;
    }
    setState(() => busy = true);
    try {
      final ok = await ref
          .read(identityProvider.notifier)
          .save(restore ? const AppIdentity() : draft, pin: pin);
      if (!mounted) return;
      if (restore) {
        name = icon = IdentityChoice.original;
        controller.clear();
        photo = null;
      }
      entryMatches = await ref
          .read(identityProvider.notifier)
          .matchesLauncher();
      if (!mounted) return;
      checked = true;
      shortcutResult = pin || (!ok && entryMatches == true) ? ok : null;
      notify(
        !ok
            ? l.identityFailed
            : pin
            ? l.identityRequested
            : l.identitySaved,
      );
    } on Object {
      if (mounted) notify(l.identitySaveError);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final style = ref.watch(themeProvider.select((t) => t.style));
    final draftValue = draft;
    Widget choices(bool forName) {
      final current = forName ? name : icon;
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final value in IdentityChoice.values)
            if (forName || value != IdentityChoice.custom || photo != null)
              ChoiceChip(
                label: Text(switch (value) {
                  IdentityChoice.automatic => l.identityAuto,
                  IdentityChoice.custom =>
                    forName ? l.identityCustom : l.identityPhoto,
                  _ => value.presetLabel,
                }),
                selected: current == value,
                onSelected: busy
                    ? null
                    : (_) => setState(() {
                        if (forName) {
                          name = value;
                        } else {
                          icon = value;
                        }
                      }),
              ),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            AppSliverHeader.page(title: l.identityTitle),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: IdentityMark(
                      value: draftValue,
                      style: style,
                      size: 80,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    draftValue.label(style),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 24),
                  Text(l.identityName, style: theme.textTheme.titleMedium),
                  choices(true),
                  if (name == IdentityChoice.custom)
                    TextField(
                      controller: controller,
                      maxLength: 35,
                      enabled: !busy,
                      decoration: InputDecoration(labelText: l.identityCustom),
                      onChanged: (_) => setState(() {}),
                    ),
                  const SizedBox(height: 20),
                  Text(l.identityIcon, style: theme.textTheme.titleMedium),
                  choices(false),
                  TextButton.icon(
                    onPressed: busy ? null : pick,
                    icon: const Icon(Icons.photo_outlined),
                    label: Text(l.identityGallery),
                  ),
                  Text(l.identityHint, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 10),
                  Text(l.identityHyper, style: theme.textTheme.bodySmall),
                  TextButton.icon(
                    icon: const Icon(Icons.fact_check_outlined),
                    label: Text(l.launcherCheck),
                    onPressed: busy ? null : () => verify(),
                  ),
                  if (checked) ...[
                    Text(switch (entryMatches) {
                      true => l.launcherMatched,
                      false => l.launcherMismatch,
                      null => l.launcherUnknown,
                    }),
                    if (entryMatches == false)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => verify(retryShortcut: false),
                        child: Text(l.launcherRetryEntry),
                      ),
                    if (shortcutResult != null)
                      Text(
                        shortcutResult!
                            ? l.identityRequested
                            : l.launcherPinFailed,
                      ),
                    if (shortcutResult == false && entryMatches == true)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => verify(retryShortcut: true),
                        child: Text(l.launcherRetryPin),
                      ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : () => save(),
                    child: Text(l.identityApply),
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : () => save(pin: true),
                    child: Text(l.identityPin),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => save(restore: true),
                    child: Text(l.identityRestore),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
