import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/error_banner.dart';
import '../../core/widgets/skeleton.dart';
import 'actions.dart';
import 'file_picking.dart';
import 'models.dart';
import 'study_plans_providers.dart';
import 'study_plans_repository.dart';
import 'widgets.dart';

class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key, required this.planId, required this.topicId});

  final String planId;
  final String topicId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(studyPlanProvider(planId)).value;
    final questions = ref.watch(topicQuestionsProvider((planId, topicId)));
    final topic = details?.topics.where((x) => x.id == topicId).firstOrNull;

    if (details == null || topic == null || !questions.hasValue) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: questions.hasError
              ? Text(ApiException.from(questions.error!).message)
              : const SkeletonCards(count: 1, height: 260),
        ),
      );
    }

    return _Practice(plan: details.plan, topic: topic, questions: questions.requireValue);
  }
}

class _Practice extends ConsumerStatefulWidget {
  const _Practice({required this.plan, required this.topic, required this.questions});

  final StudyPlan plan;
  final StudyTopic topic;
  final List<StudyQuestion> questions;

  @override
  ConsumerState<_Practice> createState() => _PracticeState();
}

class _PracticeState extends ConsumerState<_Practice> {
  /// Fixed at the start, so reloads while practicing don't reshuffle the session.
  late final List<StudyQuestion> _questions = [...widget.questions];
  var _index = 0;
  var _correct = 0;
  var _finished = false;

  void _answered(bool correct) {
    setState(() {
      if (correct) _correct++;
    });
  }

  void _next() {
    setState(() {
      if (_index + 1 < _questions.length) {
        _index++;
      } else {
        _finished = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _questions.length;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(tooltip: 'Stop practicing', icon: const Icon(Icons.close), onPressed: () => context.pop()),
        title: _finished
            ? null
            : Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(value: (_index + 1) / total, minHeight: 8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${_index + 1} / $total', style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
      ),
      body: SafeArea(
        child: _finished
            ? _Summary(plan: widget.plan, topic: widget.topic, correct: _correct, total: total)
            : _QuestionCard(
                key: ValueKey(_questions[_index].id),
                plan: widget.plan,
                question: _questions[_index],
                isLast: _index + 1 == total,
                onAnswered: _answered,
                onNext: _next,
              ),
      ),
    );
  }
}

class _QuestionCard extends ConsumerStatefulWidget {
  const _QuestionCard({
    super.key,
    required this.plan,
    required this.question,
    required this.isLast,
    required this.onAnswered,
    required this.onNext,
  });

  final StudyPlan plan;
  final StudyQuestion question;
  final bool isLast;
  final ValueChanged<bool> onAnswered;
  final VoidCallback onNext;

  @override
  ConsumerState<_QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends ConsumerState<_QuestionCard> {
  final _selected = <String>{};
  final _response = TextEditingController();
  String? _responseFileId;

  /// Self-graded types show the model answer before the student marks themselves.
  var _revealed = false;
  bool? _result;
  var _busy = false;
  String? _error;

  StudyQuestion get _question => widget.question;

  @override
  void dispose() {
    _response.dispose();
    super.dispose();
  }

  Future<void> _submit({bool? selfGrade}) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final response = _response.text.trim();
      final attempt = await ref.read(studyPlansRepositoryProvider).answerQuestion(
        widget.plan.id,
        _question.topicId,
        _question.id,
        answerIds: _question.type.isChoice ? _selected.toList() : const [],
        responseText: _question.type == QuestionType.text ? response : null,
        responseUrl: _question.type == QuestionType.link ? (response.startsWith('http') ? response : 'https://$response') : null,
        responseFileId: _question.type == QuestionType.file ? _responseFileId : null,
        isCorrect: selfGrade,
      );

      widget.onAnswered(attempt.isCorrect);

      if (mounted) setState(() => _result = attempt.isCorrect);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uploadResponse() async {
    final fileId = await pickAndUploadStudyFile(context, ref);

    if (fileId != null && mounted) setState(() => _responseFileId = fileId);
  }

  bool get _canReveal => switch (_question.type) {
    QuestionType.text || QuestionType.link => _response.text.trim().isNotEmpty,
    QuestionType.file => _responseFileId != null,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final question = _question;
    final checked = _result != null;

    final hint = switch (question.type) {
      QuestionType.singleChoice => 'Pick one',
      QuestionType.multipleChoice => 'Pick all that apply',
      QuestionType.text => 'Write your answer',
      QuestionType.file => 'Upload your answer',
      QuestionType.link => 'Add a link',
    };

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: InfoChip(label: hint, background: scheme.primaryContainer, foreground: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 10),
              Text(question.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 20),
              if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
              if (question.type.isChoice)
                for (final answer in question.answers) _option(answer, checked)
              else ...[
                if (question.type == QuestionType.file)
                  _responseFileId == null
                      ? OutlinedButton.icon(
                          onPressed: _busy || _revealed ? null : _uploadResponse,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Upload your answer'),
                        )
                      : const ListTile(leading: Icon(Icons.check_circle_outline), title: Text('Your answer is uploaded'))
                else
                  TextField(
                    controller: _response,
                    enabled: !_revealed,
                    minLines: question.type == QuestionType.text ? 2 : 1,
                    maxLines: question.type == QuestionType.text ? 6 : 1,
                    keyboardType: question.type == QuestionType.link ? TextInputType.url : TextInputType.multiline,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(hintText: question.type == QuestionType.link ? 'https://' : 'Your answer'),
                  ),
                if (_revealed) ...[
                  const SizedBox(height: 16),
                  _ModelAnswer(question: question),
                ],
              ],
              if ((checked || _revealed) && question.explanation != null) ...[
                const SizedBox(height: 16),
                Text(question.explanation!, style: TextStyle(color: scheme.onSurfaceVariant)),
              ],
              if (checked) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _result! ? AppColors.mintContainer : scheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    _result! ? 'Correct' : 'Not quite',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: _result! ? AppColors.onMintContainer : scheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: _actions()),
      ],
    );
  }

  Widget _actions() {
    if (_result != null) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: widget.onNext, child: Text(widget.isLast ? 'See results' : 'Next question')),
      );
    }

    if (_question.type.isChoice) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy || _selected.isEmpty ? null : () => _submit(),
          child: _busy ? const ButtonSpinner() : const Text('Check answer'),
        ),
      );
    }

    if (!_revealed) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _canReveal ? () => setState(() => _revealed = true) : null,
          child: const Text('Show answer'),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton(onPressed: _busy ? null : () => _submit(selfGrade: false), child: const Text('I missed it')),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            onPressed: _busy ? null : () => _submit(selfGrade: true),
            child: _busy ? const ButtonSpinner() : const Text('I got it'),
          ),
        ),
      ],
    );
  }

  Widget _option(QuestionAnswer answer, bool checked) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected.contains(answer.id);

    var border = selected ? scheme.primary : scheme.outline;
    var background = selected ? scheme.primaryContainer : Colors.white;
    String? note;

    if (checked && answer.isCorrect) {
      border = AppColors.mint;
      background = AppColors.mintContainer;
      note = selected ? 'Correct' : 'Missed';
    } else if (checked && selected) {
      border = AppColors.coral;
      background = scheme.tertiaryContainer;
      note = 'Wrong';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: checked || _busy
              ? null
              : () => setState(() {
                  if (_question.type == QuestionType.singleChoice) _selected.clear();
                  selected ? _selected.remove(answer.id) : _selected.add(answer.id);
                }),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border, width: selected || note != null ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(
                  _question.type == QuestionType.singleChoice
                      ? (selected ? Icons.radio_button_checked : Icons.radio_button_unchecked)
                      : (selected ? Icons.check_box : Icons.check_box_outline_blank),
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(answer.text ?? '', style: const TextStyle(fontSize: 16))),
                if (note != null) Text(note, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModelAnswer extends StatelessWidget {
  const _ModelAnswer({required this.question});

  final StudyQuestion question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final answers = question.answers;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(answers.length > 1 ? 'Accepted answers' : 'Model answer', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (answers.isEmpty) const Text('No model answer. Judge it yourself.'),
          for (final answer in answers)
            if (answer.file case final file?)
              StudyFileTile(file: file)
            else
              SelectableText(answer.text ?? answer.url ?? ''),
        ],
      ),
    );
  }
}

class _Summary extends ConsumerStatefulWidget {
  const _Summary({required this.plan, required this.topic, required this.correct, required this.total});

  final StudyPlan plan;
  final StudyTopic topic;
  final int correct;
  final int total;

  @override
  ConsumerState<_Summary> createState() => _SummaryState();
}

class _SummaryState extends ConsumerState<_Summary> {
  late var _confidence = widget.topic.confidence;
  var _busy = false;

  Future<void> _done() async {
    final topic = widget.topic;

    if (_confidence == topic.confidence || !widget.plan.isEditable) {
      refreshStudyPlans(ref);
      context.pop();
      return;
    }

    setState(() => _busy = true);

    final router = GoRouter.of(context);
    final ok = await runStudyAction(
      context,
      ref,
      () => ref.read(studyPlansRepositoryProvider).updateTopic(
        widget.plan.id,
        topic.id,
        TopicInput(title: topic.title, notes: topic.notes, confidence: _confidence, estimatedMinutes: topic.estimatedMinutes),
      ),
    );

    if (ok) {
      router.pop();
    } else if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 24),
        Text('${widget.correct} of ${widget.total} correct', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(widget.topic.title, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 32),
        if (widget.plan.isEditable) ...[
          Text('How well do you know it now?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          ConfidencePicker(value: _confidence, onChanged: _busy ? null : (value) => setState(() => _confidence = value)),
          const SizedBox(height: 24),
        ],
        FilledButton(onPressed: _busy ? null : _done, child: _busy ? const ButtonSpinner() : const Text('Done')),
      ],
    );
  }
}
