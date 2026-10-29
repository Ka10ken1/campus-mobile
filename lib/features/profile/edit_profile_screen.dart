import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/async_action.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/error_banner.dart';
import '../auth/session_controller.dart';

// Limits enforced by the API.
const _displayNameMaxLength = 100;
const _bioMaxLength = 500;
const _maxInterests = 10;
const _interestMaxLength = 40;

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> with AsyncActionState<EditProfileScreen> {
  final _displayName = TextEditingController();
  final _bio = TextEditingController();
  final _avatarUrl = TextEditingController();
  final _interest = TextEditingController();
  List<String> _interests = [];

  @override
  void initState() {
    super.initState();

    final user = ref.read(sessionProvider).value;

    if (user != null) {
      _displayName.text = user.displayName;
      _bio.text = user.bio ?? '';
      _avatarUrl.text = user.avatarUrl ?? '';
      _interests = [...user.interests];
    }
  }

  @override
  void dispose() {
    _displayName.dispose();
    _bio.dispose();
    _avatarUrl.dispose();
    _interest.dispose();
    super.dispose();
  }

  void _addInterest() {
    final interest = _interest.text.trim();

    if (interest.isEmpty) return;

    if (_interests.any((x) => x.toLowerCase() == interest.toLowerCase())) {
      _interest.clear();
      return;
    }

    setState(() => _interests = [..._interests, interest]);
    _interest.clear();
  }

  Future<void> _save() async {
    final displayName = _displayName.text.trim();
    final avatarUrl = _avatarUrl.text.trim();

    if (displayName.isEmpty) return showError('Display name is required.');

    if (avatarUrl.isNotEmpty && Uri.tryParse(avatarUrl)?.scheme != 'https') {
      return showError('Avatar URL must start with https://');
    }

    await runAction(() async {
      final user = await ref.read(profileRepositoryProvider).updateProfile(
            displayName: displayName,
            bio: _bio.text.trim(),
            avatarUrl: avatarUrl,
            interests: _interests,
          );

      ref.read(sessionProvider.notifier).setUser(user);

      if (mounted) context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final canAddInterest = _interests.length < _maxInterests;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _displayName,
                      maxLength: _displayNameMaxLength,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _bio,
                      maxLength: _bioMaxLength,
                      minLines: 3,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Bio',
                        hintText: 'What are you into? What are you looking for?',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _avatarUrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Avatar URL',
                        hintText: 'https://…',
                        prefixIcon: Icon(Icons.image_outlined),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Interests', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    if (_interests.isNotEmpty) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final interest in _interests)
                            InputChip(
                              label: Text(interest),
                              onDeleted: () => setState(() => _interests = [..._interests]..remove(interest)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _interest,
                      enabled: canAddInterest,
                      maxLength: _interestMaxLength,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: canAddInterest ? 'Add an interest' : 'You can add up to $_maxInterests interests',
                        hintText: 'e.g. Chess, Hiking, Machine learning',
                        prefixIcon: const Icon(Icons.interests_outlined),
                        suffixIcon: IconButton(
                          tooltip: 'Add',
                          icon: const Icon(Icons.add),
                          onPressed: canAddInterest ? _addInterest : null,
                        ),
                      ),
                      onSubmitted: (_) => _addInterest(),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      ErrorBanner(message: error!),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: busy ? null : _save,
                      child: busy ? const ButtonSpinner() : const Text('Save'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
