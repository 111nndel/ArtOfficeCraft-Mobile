import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../capture/document_scan.dart';
import '../l10n/app_strings.dart';
import '../platform/application_storage.dart';
import '../platform/offline_models.dart';

const offlineModelKinds = [
  (
    id: scanModelId,
    format: scanModelFormat,
    label: 'Текст и таблицы на сканах',
  ),
  (id: 'dictation', format: 'sherpa-nemo-ctc-16k-64', label: 'Диктовка'),
];

class OfflineModelPanel extends StatefulWidget {
  const OfflineModelPanel({super.key, required this.storage});
  final AndroidApplicationStorage storage;

  @override
  State<OfflineModelPanel> createState() => _OfflineModelPanelState();
}

class _OfflineModelPanelState extends State<OfflineModelPanel> {
  late var _models = _readModels();
  bool _working = false;
  String? _notice;

  Future<List<({String id, String label, String name, bool imported})>>
  _readModels() async {
    final missing = tr(context, 'Пакет не установлен');
    final catalog = await loadOfflineModels();
    final workspace = await widget.storage.workspaceDirectory();
    final result = <({String id, String label, String name, bool imported})>[];
    for (final kind in offlineModelKinds) {
      final bundled = catalog.requirePack(kind.id, kind.format);
      final selected = await installedOfflineModel(workspace, kind.id, bundled);
      result.add((
        id: kind.id,
        label: kind.label,
        name:
            selected?.pack.name ??
            (kind.id == scanModelId
                ? '${bundled.name} · $missing'
                : bundled.name),
        imported: selected != null,
      ));
    }
    return result;
  }

  Future<void> _change(String? restore) async {
    if (_working) return;
    setState(() {
      _working = true;
      _notice = null;
    });
    try {
      if (restore != null) {
        await widget.storage.restoreBundledModel(restore);
        _notice = restore == scanModelId
            ? 'Пакет модели удалён.'
            : 'Выбрана встроенная модель.';
      } else {
        final path = await FlutterFileDialog.pickFile(
          params: const OpenFileDialogParams(
            fileExtensionsFilter: ['zip'],
            mimeTypesFilter: ['application/zip', 'application/octet-stream'],
          ),
        );
        if (path == null) return;
        await widget.storage.installModelPack(path);
        _notice = 'Пакет модели установлен.';
      }
      if (mounted) _models = _readModels();
    } catch (_) {
      _notice = restore == null
          ? 'Не удалось установить пакет. Проверьте подпись, совместимость и свободное место.'
          : 'Не удалось изменить выбранную модель.';
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder(
        future: _models,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              title: UiText('Не удалось прочитать список моделей.'),
            );
          }
          return Column(
            children: [
              for (final model in snapshot.data ?? [])
                ListTile(
                  title: UiText(model.label),
                  subtitle: Text(model.name),
                  trailing: model.imported
                      ? IconButton(
                          onPressed: _working ? null : () => _change(model.id),
                          tooltip: tr(
                            context,
                            model.id == scanModelId
                                ? 'Удалить пакет модели'
                                : 'Вернуть встроенную модель',
                          ),
                          icon: Icon(
                            model.id == scanModelId
                                ? Icons.delete_outline
                                : Icons.restore,
                          ),
                        )
                      : null,
                ),
            ],
          );
        },
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: OutlinedButton.icon(
          onPressed: _working ? null : () => _change(null),
          icon: const Icon(Icons.file_open_outlined),
          label: const UiText('Установить пакет из файла'),
        ),
      ),
      if (_working) const LinearProgressIndicator(),
      if (_notice case final String notice)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: UiText(notice),
        ),
    ],
  );
}
