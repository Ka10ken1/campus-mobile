import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/async_action.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/chip_list_field.dart';
import '../../core/widgets/error_banner.dart';
import '../auth/session_controller.dart';
import '../files/files_repository.dart';

// Limits enforced by the API.
const _displayNameMaxLength = 100;
const _bioMaxLength = 500;
const _maxListItems = 10;
const _listItemMaxLength = 40;

const _avatarBucket = 'avatars';
const _avatarMaxSide = 512.0;
const _avatarQuality = 85;

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> with AsyncActionState<EditProfileScreen> {
  final _displayName = TextEditingController();
  final _bio = TextEditingController();
  List<String> _interests = [];
  List<String> _canTeach = [];
  List<String> _wantsToLearn = [];

  @override
  void initState() {
    super.initState();

    final user = ref.read(sessionProvider).value;

    if (user != null) {
      _displayName.text = user.displayName;
      _bio.text = user.bio ?? '';
      _interests = [...user.interests];
      _canTeach = [...user.canTeach];
      _wantsToLearn = [...user.wantsToLearn];
    }
  }

  @override
  void dispose() {
    _displayName.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _changeAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: _avatarMaxSide,
      maxHeight: _avatarMaxSide,
      imageQuality: _avatarQuality,
    );

    if (picked == null) return;

    final contentType = _contentTypeOf(picked.path);

    if (contentType == null) return showError('Choose a JPEG, PNG or WebP image.');

    await runAction(() async {
      final uploaded = await ref.read(filesRepositoryProvider).upload(
            bucket: _avatarBucket,
            bytes: await picked.readAsBytes(),
            contentType: contentType,
            fileName: picked.name,
          );

      final user = await ref.read(profileRepositoryProvider).setAvatar(uploaded.id);

      ref.read(sessionProvider.notifier).setUser(user);
    });
  }

  Future<void> _removeAvatar() async {
    await runAction(() async {
      final user = await ref.read(profileRepositoryProvider).removeAvatar();

      ref.read(sessionProvider.notifier).setUser(user);
    });
  }

  static String? _contentTypeOf(String path) {
    final dot = path.lastIndexOf('.');
    final extension = dot == -1 ? '' : path.substring(dot + 1).toLowerCase();

    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => null,
    };
  }

  Future<void> _save() async {
    final displayName = _displayName.text.trim();

    if (displayName.isEmpty) return showError('Display name is required.');

    final teaching = {for (final skill in _canTeach) skill.toLowerCase()};
    final clash = _wantsToLearn.where((skill) => teaching.contains(skill.toLowerCase())).firstOrNull;

    if (clash != null) return showError('"$clash" can\'t be in both skill lists.');

    await runAction(() async {
      final user = await ref.read(profileRepositoryProvider).updateProfile(
            displayName: displayName,
            bio: _bio.text.trim(),
            interests: _interests,
            canTeach: _canTeach,
            wantsToLearn: _wantsToLearn,
          );

      ref.read(sessionProvider.notifier).setUser(user);

      if (mounted) context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).value;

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
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: busy ? null : _changeAvatar,
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                UserAvatar(name: user?.displayName ?? '', url: user?.avatarUrl, radius: 52),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: busy
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Theme.of(context).colorScheme.onPrimary,
                                          ),
                                        )
                                      : Icon(
                                          Icons.photo_camera_outlined,
                                          size: 18,
                                          color: Theme.of(context).colorScheme.onPrimary,
                                        ),
                                ),
                              ],
                            ),
                          ),
                          if (user?.avatarUrl != null)
                            TextButton(
                              onPressed: busy ? null : _removeAvatar,
                              child: const Text('Remove photo'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 24),
                    ChipListField(
                      title: 'Interests',
                      noun: 'interests',
                      addLabel: 'Add an interest',
                      hint: 'e.g. Chess, Hiking, Machine learning',
                      icon: Icons.interests_outlined,
                      items: _interests,
                      maxItems: _maxListItems,
                      maxLength: _listItemMaxLength,
                      onChanged: (items) => setState(() => _interests = items),
                    ),
                    const SizedBox(height: 24),
                    ChipListField(
                      title: 'I can teach',
                      noun: 'skills',
                      addLabel: 'Add a skill',
                      hint: 'e.g. Python, Calculus, Photoshop',
                      icon: Icons.school_outlined,
                      items: _canTeach,
                      maxItems: _maxListItems,
                      maxLength: _listItemMaxLength,
                      onChanged: (items) => setState(() => _canTeach = items),
                    ),
                    const SizedBox(height: 24),
                    ChipListField(
                      title: 'I want to learn',
                      noun: 'skills',
                      addLabel: 'Add a skill',
                      hint: 'e.g. Statistics, Guitar, Public speaking',
                      icon: Icons.auto_stories_outlined,
                      items: _wantsToLearn,
                      maxItems: _maxListItems,
                      maxLength: _listItemMaxLength,
                      onChanged: (items) => setState(() => _wantsToLearn = items),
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
