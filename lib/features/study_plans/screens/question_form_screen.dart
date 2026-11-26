import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/files/uploads.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/utils/async_action.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/upload_tile.dart';
import '../../service_tier/widgets/limit_dialog.dart';
import '../data/models.dart';
import '../data/study_plans_repository.dart';
import '../study_plans_providers.dart';
import '../widgets/file_picking.dart';

const _maxAnswers = 10;

class QuestionFormScreen extends ConsumerWidget {
  const QuestionFormScreen({super.key, required this.planId, required this.topicId, this.questionId});

  final String planId;
  final String topicId;
  final String? questionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = questionId;

    if (id == null) return _QuestionForm(planId: planId, topicId: topicId);

    return ref.watch(topicQuestionsProvider((planId, topicId))).when(
      data: (questions) {
        final question = questions.where((x) => x.id == id).firstOrNull;

        if (question == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This question was deleted.')));

        return _QuestionForm(planId: planId, topicId: topicId, question: question);
      },
      loading: () => Scaffold(appBar: AppBar(), body: const SkeletonForm(fields: 5)),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(ApiException.from(error).message))),
      ),
    );
  }
}

class _AnswerRow {
  _AnswerRow({this.id, String? text, this.isCorrect = false, this.file}) : controller = TextEditingController(text: text);

  final String? id;
  final TextEditingController controller;
  bool isCorrect;
  StudyFile? file;

  /// A file picked in this form, not uploaded to the question yet.
  String? newFileId;

  /// A file picked in this form that's still uploading in the background.
  String? uploadId;

  String? get fileId => newFileId ?? file?.id;
}

class _QuestionForm extends ConsumerStatefulWidget {
  const _QuestionForm({required this.planId, required this.topicId, this.question});

  final String planId;
  final String topicId;
  final StudyQuestion? question;

  @override
  ConsumerState<_QuestionForm> createState() => _QuestionFormState();
}

class _QuestionFormState extends ConsumerState<_QuestionForm> with AsyncActionState<_QuestionForm> {
  late QuestionType _type = widget.question?.type ?? QuestionType.singleChoice;
  late final TextEditingController _title = TextEditingController(text: widget.question?.title);
  late final TextEditingController _explanation = TextEditingController(text: widget.question?.explanation);
  late final List<_AnswerRow> _answers = widget.question == null
      ? [_AnswerRow(), _AnswerRow()]
      : [
          for (final answer in widget.question!.answers)
            _AnswerRow(id: answer.id, text: answer.text ?? answer.url, isCorrect: answer.isCorrect, file: answer.file),
        ];

  bool get _editing => widget.question != null;

  @override
  void dispose() {
    _title.dispose();
    _explanation.dispose();

    for (final answer in _answers) {
      answer.controller.dispose();
    }

    super.dispose();
  }

  void _changeType(QuestionType type) {
    setState(() {
      _type = type;

      for (final answer in _answers) {
        answer.controller.dispose();
      }

      _answers
        ..clear()
        ..addAll(switch (type) {
          QuestionType.singleChoice || QuestionType.multipleChoice => [_AnswerRow(), _AnswerRow()],
          QuestionType.text || QuestionType.link => [_AnswerRow()],
          QuestionType.file => [],
        });
    });
  }

  void _toggleCorrect(_AnswerRow row) {
    setState(() {
      if (_type == QuestionType.singleChoice) {
        for (final answer in _answers) {
          answer.isCorrect = answer == row;
        }
      } else {
        row.isCorrect = !row.isCorrect;
      }
    });
  }

  void _remove(_AnswerRow row) {
    if (row.uploadId case final uploadId?) ref.read(uploadsProvider.notifier).dismiss(uploadId);
    setState(() => _answers.remove(row));
    row.controller.dispose();
  }

  /// Picks a model solution and uploads it in the background; the rest of the form stays usable meanwhile.
  Future<void> _pickModelFile() async {
    final file = await pickStudyFile(context, ref);

    if (file == null || !mounted) return;

    final uploadId = startStudyUpload(ref, file, tag: 'question:${widget.topicId}');
    final row = _answers.firstOrNull ?? (_AnswerRow()..isCorrect = true);

    setState(() {
      if (_answers.isEmpty) _answers.add(row);

      row.uploadId = uploadId;
      row.newFileId = null;
      row.file = null;
    });

    // A failure shows on the upload's tile, where it can be retried.
    ref.read(uploadsProvider.notifier).result(uploadId).then((fileId) {
      if (mounted && row.uploadId == uploadId) {
        setState(() {
          row.newFileId = fileId;
          row.uploadId = null;
        });
      }
    }).ignore();
  }

  /// Waits for files still uploading. Returns false if one failed (the error is shown).
  Future<bool> _finishUploads() async {
    final pending = _answers.where((row) => row.uploadId != null).toList();

    if (pending.isEmpty) return true;

    var finished = false;

    await runAction(() async {
      final uploads = ref.read(uploadsProvider.notifier);

      for (final row in pending) {
        row.newFileId = await uploads.result(row.uploadId!);
        row.uploadId = null;
      }

      finished = true;
    });

    return finished && mounted;
  }

  List<AnswerDraft>? _drafts() {
    final rows = _answers.where((x) => x.controller.text.trim().isNotEmpty || x.fileId != null).toList();

    switch (_type) {
      case QuestionType.singleChoice || QuestionType.multipleChoice:
        if (rows.length < 2) {
          showError('Add at least two options.');
          return null;
        }

        final correct = rows.where((x) => x.isCorrect).length;

        if (_type == QuestionType.singleChoice && correct != 1) {
          showError('Mark the one correct option.');
          return null;
        }

        if (correct == 0) {
          showError('Mark at least one correct option.');
          return null;
        }

        return [for (final row in rows) AnswerDraft(id: row.id, text: row.controller.text.trim(), isCorrect: row.isCorrect)];
      case QuestionType.text:
        return [for (final row in rows) AnswerDraft(id: row.id, text: row.controller.text.trim(), isCorrect: true)];
      case QuestionType.file:
        return [for (final row in rows) AnswerDraft(id: row.id, fileId: row.fileId, isCorrect: true)];
      case QuestionType.link:
        return [
          for (final row in rows)
            AnswerDraft(
              id: row.id,
              url: row.controller.text.trim().startsWith('http') ? row.controller.text.trim() : 'https://${row.controller.text.trim()}',
              isCorrect: true,
            ),
        ];
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();

    if (title.isEmpty) return showError('Write the question.');

    final navigator = Navigator.of(context);

    // Only saving waits for the model file, and only if it's still uploading.
    if (!await _finishUploads()) return;

    final answers = _drafts();

    if (answers == null) return;

    await runAction(() async {
      final repository = ref.read(studyPlansRepositoryProvider);
      final input = QuestionInput(
        type: _type,
        title: title,
        explanation: _explanation.text.trim().isEmpty ? null : _explanation.text.trim(),
        answers: answers,
      );

      try {
        if (_editing) {
          await repository.updateQuestion(widget.planId, widget.topicId, widget.question!.id, input);
        } else {
          await repository.createQuestion(widget.planId, widget.topicId, input);
        }
      } catch (e) {
        if (showServiceTierLimit(navigator, e)) return;

        rethrow;
      }

      refreshStudyPlans(ref);

      if (mounted) context.pop();
    });
  }

  Future<void> _delete() async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Delete this question?',
      message: 'Its practice history is deleted too.',
      confirmLabel: 'Delete',
    );

    if (!confirmed) return;

    await runAction(() async {
      await ref.read(studyPlansRepositoryProvider).deleteQuestion(widget.planId, widget.topicId, widget.question!.id);

      refreshStudyPlans(ref);

      if (mounted) context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit question' : 'New question'),
        actions: [
          if (_editing) IconButton(tooltip: 'Delete question', onPressed: busy ? null : _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: FilledButton(onPressed: busy ? null : _save, child: busy ? const ButtonSpinner() : const Text('Save question')),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (error != null) ...[ErrorBanner(message: error!), const SizedBox(height: 16)],
            const SectionLabel('Answer type'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in QuestionType.values)
                  ChoiceChip(
                    label: Text(type.label),
                    selected: _type == type,
                    onSelected: busy || _editing ? null : (_) => _changeType(type),
                  ),
              ],
            ),
            if (_editing) ...[
              const SizedBox(height: 6),
              Text('The type can\'t change once a question exists.', style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _title,
              maxLength: 1000,
              enabled: !busy,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Question', counterText: ''),
            ),
            const SizedBox(height: 20),
            SectionLabel(switch (_type) {
              QuestionType.singleChoice => 'Options · one is correct',
              QuestionType.multipleChoice => 'Options · mark every correct one',
              QuestionType.text => 'Accepted answers',
              QuestionType.file => 'Model answer (optional)',
              QuestionType.link => 'Model answer link (optional)',
            }),
            const SizedBox(height: 10),
            ..._answerFields(theme),
            const SizedBox(height: 20),
            TextField(
              controller: _explanation,
              maxLength: 4000,
              enabled: !busy,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Explanation (shown after answering)', counterText: ''),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _answerFields(ThemeData theme) {
    final scheme = theme.colorScheme;

    switch (_type) {
      case QuestionType.file:
        final row = _answers.firstOrNull;
        final file = row?.file;

        final upload = row?.uploadId == null
            ? null
            : ref.watch(uploadsProvider).where((upload) => upload.id == row!.uploadId).firstOrNull;

        return [
          if (file != null)
            StudyFileTile(file: file, onRemove: busy ? null : () => _remove(row!))
          else if (upload != null)
            UploadTile(upload: upload, onRemove: () => setState(() => row!.uploadId = null))
          else if (row?.newFileId != null || row?.uploadId != null)
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('Model answer uploaded'),
              trailing: IconButton(tooltip: 'Remove file', icon: const Icon(Icons.close), onPressed: busy ? null : () => _remove(row!)),
            )
          else
            OutlinedButton.icon(
              onPressed: busy ? null : _pickModelFile,
              icon: const Icon(Icons.attach_file),
              label: const Text('Upload a model solution'),
            ),
        ];
      case QuestionType.link:
        return [
          TextField(
            controller: _answers.first.controller,
            enabled: !busy,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Link', hintText: 'https://'),
          ),
        ];
      case QuestionType.text || QuestionType.singleChoice || QuestionType.multipleChoice:
        return [
          for (final row in _answers)
            Padding(
              key: ObjectKey(row),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: row.controller,
                      enabled: !busy,
                      maxLength: 4000,
                      decoration: InputDecoration(hintText: _type.isChoice ? 'Option' : 'Accepted answer', counterText: ''),
                    ),
                  ),
                  if (_type.isChoice) ...[
                    const SizedBox(width: 8),
                    FilterChip(
                      label: Text(row.isCorrect ? 'Correct' : 'Wrong'),
                      selected: row.isCorrect,
                      onSelected: busy ? null : (_) => _toggleCorrect(row),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: busy || _answers.length <= (_type.isChoice ? 2 : 0) ? null : () => _remove(row),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          if (_answers.length < _maxAnswers)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: busy ? null : () => setState(() => _answers.add(_AnswerRow())),
                icon: const Icon(Icons.add),
                label: Text(_type.isChoice ? 'Add option' : 'Add accepted answer'),
              ),
            ),
          if (_type == QuestionType.text)
            Text(
              'A matching answer counts as correct. Anything else, you mark yourself.',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
        ];
    }
  }
}
