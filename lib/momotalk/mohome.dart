import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:neonote/deepseek/ai_chat_page.dart';
import 'package:neonote/l10n/app_localizations.dart';
import 'package:neonote/main.dart' show DeviceInfo;
import 'package:neonote/momotalk/mochat.dart';
import 'package:neonote/momotalk/student.dart';
import 'package:neonote/services/deepseek_service.dart';
import 'package:neonote/services/gesture_settings.dart';
import 'package:neonote/services/kivo_gallery_service.dart';
import 'package:neonote/services/platform_media.dart';
import 'package:neonote/store/note_store.dart';
import 'package:neonote/ui/app_layout.dart';
import 'package:neonote/widgets/app_drawer.dart';
import 'package:neonote/widgets/ball_actions.dart';
import 'package:neonote/widgets/floating_ball.dart';
import 'package:neonote/widgets/deepseek_icon.dart';
import 'package:neonote/widgets/image_source_view.dart';
import 'package:neonote/widgets/app_toast.dart';
import 'package:path_provider/path_provider.dart';

class MoHomePage extends StatefulWidget {
  const MoHomePage({super.key});

  static const String routeName = '/momotalk';

  @override
  State<MoHomePage> createState() => _MoHomePageState();
}

class _MoHomePageState extends State<MoHomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _openAiChat(AppLocalizations l10n) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiChatPage(
          title: l10n.ai_assistant,
          welcome: l10n.ai_welcome,
          systemPrompt:
              'You are a flexible Deepseek assistant in MomoTalk. Reply warmly, '
              'help with conversations, everyday topics, ideas and requested '
              'role-play, and keep Deepseek as your underlying identity.',
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(NoteStore.ensureGroups());
      unawaited(_showMomotalkGreeting());
    });
  }

  Future<void> _showMomotalkGreeting() async {
    final greeting = NoteStore.getString('mochar_custom_greeting', '').trim();
    if (greeting.isEmpty || !mounted) return;
    final customStudents = await CustomStudentRepository.loadAll();
    if (!mounted) return;
    final custom = customStudents.isNotEmpty ? customStudents.first : null;
    final chats = NoteStore.activeChats();
    final fallbackChat = chats.isNotEmpty ? chats.first : null;
    final displayName = custom?.displayName ?? fallbackChat?.name ?? '';
    final avatar = custom?.avatarUrl ?? fallbackChat?.avatarUrl ?? '';
    final l10n = AppLocalizations.of(context)!;
    await showAdaptiveSurface<void>(
      context: context,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _MoAvatar(
                      name: displayName.isEmpty
                          ? l10n.message_teacher
                          : displayName,
                      imageUrl: avatar,
                      size: DeviceInfo.pt(48),
                    ),
                    SizedBox(width: DeviceInfo.pt(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.custom_greeting,
                            style: TextStyle(
                              fontFamily: 'ResourceHanCN',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          if (displayName.isNotEmpty)
                            Text(
                              displayName,
                              style: TextStyle(
                                fontFamily: 'ResourceHanCN',
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: DeviceInfo.pt(16)),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    greeting,
                    style: TextStyle(
                      fontFamily: 'ResourceHanCN',
                      fontSize: 15,
                      height: 1.55,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                SizedBox(height: DeviceInfo.pt(14)),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: Text(l10n.confirm),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: FaIcon(
              FontAwesomeIcons.bars,
              color: scheme.onSurface,
              size: DeviceInfo.pt(20),
            ),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        centerTitle: true,
        title: Text(
          'MomoTalk',
          style: TextStyle(
            fontFamily: 'ResourceHanCN',
            color: scheme.onSurface,
            fontSize: DeviceInfo.pt(25),
          ),
        ),
        backgroundColor: scheme.surface,
        actions: [
          IconButton(
            tooltip: l10n.ai_chat,
            onPressed: () => _openAiChat(l10n),
            icon: DeepseekIcon(
              color: scheme.onSurface,
              size: DeviceInfo.pt(20),
            ),
          ),
        ],
      ),
      drawerEnableOpenDragGesture: true,
      drawerEdgeDragWidth: DeviceInfo.pt(125),
      drawer: const AppDrawer(activePage: AppDrawerPage.momoTalk),
      body: Stack(
        children: [
          Positioned.fill(
            child: ValueListenableBuilder<int>(
              valueListenable: NoteStore.revision,
              builder: (context, _, _) {
                final groups = NoteStore.groups();
                final chatsByGroup = <String, List<MoChat>>{};
                for (final chat in NoteStore.activeChats()) {
                  (chatsByGroup[chat.groupId] ??= <MoChat>[]).add(chat);
                }

                for (final chats in chatsByGroup.values) {
                  chats.sort((a, b) {
                    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
                    return b.updatedAt.compareTo(a.updatedAt);
                  });
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    DeviceInfo.pt(12),
                    DeviceInfo.pt(8),
                    DeviceInfo.pt(12),
                    DeviceInfo.pt(150),
                  ),
                  children: [
                    for (final group in groups)
                      _buildGroupCard(
                        context,
                        group,
                        chatsByGroup[group.id] ?? const <MoChat>[],
                      ),
                  ],
                );
              },
            ),
          ),
          FloatingBallMenu(items: buildMomotalkBallItems(context)),
        ],
      ),
    );
  }

  Widget _buildGroupCard(
    BuildContext context,
    MoGroup group,
    List<MoChat> chats,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              DeviceInfo.pt(8),
              DeviceInfo.pt(group.expanded ? 10 : 8),
              DeviceInfo.pt(8),
              DeviceInfo.pt(group.expanded ? 0 : 8),
            ),
            child: Row(
              children: [
                _buildGroupMenu(context, l10n, group, scheme),
                Expanded(
                  child: Text(
                    group.name.isEmpty ? l10n.default_group : group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'ResourceHanCN',
                      fontSize: DeviceInfo.pt(22),
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      NoteStore.setGroupExpanded(group.id, !group.expanded),
                  icon: _chevron(context, group.expanded),
                ),
              ],
            ),
          ),
          if (group.expanded) ...[
            if (chats.isEmpty)
              _emptyRow(context, l10n.no_chats_in_group)
            else
              for (final chat in chats) _buildChatRow(context, chat),
            SizedBox(height: DeviceInfo.pt(6)),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupMenu(
    BuildContext context,
    AppLocalizations l10n,
    MoGroup group,
    ColorScheme scheme,
  ) {
    return PopupMenuButton<String>(
      icon: Icon(Icons.menu, size: DeviceInfo.pt(22), color: scheme.onSurface),
      tooltip: l10n.rename,
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'rename') {
          _renameGroup(context, l10n, group);
        } else if (value == 'delete') {
          _deleteGroup(context, l10n, group);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'rename',
          child: Text(
            l10n.rename,
            style: const TextStyle(fontFamily: 'ResourceHanCN'),
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          child: Text(
            l10n.delete,
            style: const TextStyle(fontFamily: 'ResourceHanCN'),
          ),
        ),
      ],
    );
  }

  Widget _buildChatRow(BuildContext context, MoChat chat) {
    final scheme = Theme.of(context).colorScheme;
    final rightAction = GestureSettings.rightAction;
    final leftAction = GestureSettings.leftAction;

    final row = InkWell(
      onTap: () => _openChat(context, chat),
      onLongPress: () => _deleteChat(context, chat),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          DeviceInfo.pt(14),
          DeviceInfo.pt(8),
          DeviceInfo.pt(14),
          DeviceInfo.pt(8),
        ),
        child: Row(
          children: [
            _MoAvatar(
              name: chat.displayName,
              imageUrl: chat.avatarUrl,
              size: DeviceInfo.pt(48),
            ),
            SizedBox(width: DeviceInfo.pt(16)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (chat.pinned)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.push_pin,
                            size: DeviceInfo.pt(15),
                            color: scheme.primary,
                          ),
                        ),
                      if (chat.marked)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.flag,
                            size: DeviceInfo.pt(15),
                            color: Colors.purple,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          chat.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'ResourceHanCN',
                            fontSize: DeviceInfo.pt(17),
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (chat.lastMessage.isNotEmpty) ...[
                    SizedBox(height: DeviceInfo.pt(2)),
                    Text(
                      chat.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'ResourceHanCN',
                        fontSize: DeviceInfo.pt(14),
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('chat_${chat.id}'),
      direction: DismissDirection.horizontal,
      background: _chatGestureBackground(rightAction, Alignment.centerLeft),
      secondaryBackground: _chatGestureBackground(
        leftAction,
        Alignment.centerRight,
      ),
      confirmDismiss: (direction) async {
        final action = direction == DismissDirection.startToEnd
            ? rightAction
            : leftAction;
        await _applyChatGesture(context, chat, action);
        return false;
      },
      child: row,
    );
  }

  Widget _chatGestureBackground(GestureAction action, Alignment alignment) {
    final l10n = AppLocalizations.of(context)!;
    final color = switch (action) {
      GestureAction.pin => Colors.blue,
      GestureAction.archive => Colors.orange,
      GestureAction.mark => Colors.purple,
      GestureAction.delete => Colors.red,
    };

    final icon = switch (action) {
      GestureAction.pin => Icons.push_pin,
      GestureAction.archive => Icons.archive_outlined,
      GestureAction.mark => Icons.flag_outlined,
      GestureAction.delete => Icons.delete_outline,
    };

    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      color: color,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            action.label(l10n),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _applyChatGesture(
    BuildContext context,
    MoChat chat,
    GestureAction action,
  ) async {
    switch (action) {
      case GestureAction.pin:
        await NoteStore.setChatPinned(chat.id, !chat.pinned);
        return;
      case GestureAction.archive:
        await NoteStore.setChatArchived(chat.id, true);
        return;
      case GestureAction.mark:
        await NoteStore.setChatMarked(chat.id, !chat.marked);
        return;
      case GestureAction.delete:
        await _deleteChat(context, chat);
        return;
    }
  }

  void _openChat(BuildContext context, MoChat chat) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoChatDetailPage(
          chatId: chat.id,
          title: chat.name,
          familyName: chat.familyName,
          givenName: chat.givenName,
          familyNames: chat.familyNames,
          givenNames: chat.givenNames,
          fullNames: chat.fullNames,
          variant: chat.variant,
          variantNames: chat.variantNames,
          avatarUrl: chat.avatarUrl,
          studentId: chat.studentId,
        ),
      ),
    );
  }

  Future<void> _renameGroup(
    BuildContext context,
    AppLocalizations l10n,
    MoGroup group,
  ) async {
    final name = await showTextInputDialog(
      context,
      title: l10n.rename,
      hint: l10n.input_name_hint,
      confirmLabel: l10n.confirm,
      initialValue: group.name,
    );
    if (name == null || name.isEmpty) return;
    await NoteStore.renameGroup(group.id, name);
  }

  Future<void> _deleteGroup(
    BuildContext context,
    AppLocalizations l10n,
    MoGroup group,
  ) async {
    final confirmed = await _confirm(
      context,
      l10n.delete,
      l10n.group_delete_confirm(
        group.name.isEmpty ? l10n.default_group : group.name,
      ),
      l10n,
    );
    if (!confirmed) return;
    await NoteStore.deleteGroup(group.id);
  }

  Future<void> _deleteChat(BuildContext context, MoChat chat) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirm(
      context,
      l10n.delete,
      l10n.chat_delete_confirm(chat.name),
      l10n,
    );
    if (!confirmed) return;
    await NoteStore.deleteChat(chat.id);
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String message,
    AppLocalizations l10n,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: const TextStyle(fontFamily: 'ResourceHanCN')),
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'ResourceHanCN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              l10n.cancel,
              style: const TextStyle(fontFamily: 'ResourceHanCN'),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              l10n.confirm,
              style: const TextStyle(fontFamily: 'ResourceHanCN'),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Widget _card(BuildContext context, {required Widget child}) {
    return Container(
      margin: EdgeInsets.only(bottom: DeviceInfo.pt(14)),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(DeviceInfo.pt(22)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _chevron(BuildContext context, bool expanded) {
    return AnimatedRotation(
      turns: expanded ? 0.5 : 0,
      duration: const Duration(milliseconds: 200),
      child: Icon(
        Icons.keyboard_arrow_down,
        size: DeviceInfo.pt(26),
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  Widget _emptyRow(BuildContext context, String message) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        DeviceInfo.pt(20),
        DeviceInfo.pt(4),
        DeviceInfo.pt(20),
        DeviceInfo.pt(18),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontFamily: 'ResourceHanCN',
          fontSize: DeviceInfo.pt(15),
          color: scheme.onSurface.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class _MoAvatar extends StatelessWidget {
  const _MoAvatar({
    required this.name,
    required this.imageUrl,
    required this.size,
  });

  final String name;
  final String imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: imageUrl.isEmpty
            ? _fallback(scheme)
            : SourceImageView(
                source: imageUrl,
                fit: BoxFit.cover,
                loading: _fallback(scheme),
                error: _fallback(scheme),
              ),
      ),
    );
  }

  Widget _fallback(ColorScheme scheme) {
    final trimmed = name.trim();
    return Container(
      color: scheme.primary.withValues(alpha: 0.16),
      alignment: Alignment.center,
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.substring(0, 1),
        style: TextStyle(
          fontFamily: 'ResourceHanCN',
          fontWeight: FontWeight.w600,
          color: scheme.primary,
          fontSize: size * 0.4,
        ),
      ),
    );
  }
}

class MoChatDetailPage extends StatefulWidget {
  const MoChatDetailPage({
    super.key,
    required this.chatId,
    required this.title,
    required this.avatarUrl,
    this.studentId = 0,
    this.familyName = '',
    this.givenName = '',
    this.familyNames = const <String, String>{},
    this.givenNames = const <String, String>{},
    this.fullNames = const <String, String>{},
    this.variant = '',
    this.variantNames = const <String, String>{},
  });

  final String chatId;
  final String title;
  final String familyName;
  final String givenName;
  final String avatarUrl;
  final int studentId;
  final Map<String, String> familyNames;
  final Map<String, String> givenNames;
  final Map<String, String> fullNames;
  final String variant;
  final Map<String, String> variantNames;

  @override
  State<MoChatDetailPage> createState() => _MoChatDetailPageState();
}

class _MoChatDetailPageState extends State<MoChatDetailPage> {
  late final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _chatCaptureKey = GlobalKey();
  bool _aiTyping = false;
  bool _sendingAttachment = false;
  bool _sendAsStudent = false;
  String _specialRole = 'teacher';
  final Map<String, GlobalKey> _messageCaptureKeys = <String, GlobalKey>{};
  late String _studentName = widget.title;
  late String _studentFamilyName = widget.familyName;
  late String _studentGivenName = widget.givenName;
  late Map<String, String> _studentFamilyNames = widget.familyNames;
  late Map<String, String> _studentGivenNames = widget.givenNames;
  late Map<String, String> _studentFullNames = widget.fullNames;
  late final String _studentVariant = widget.variant;
  late final Map<String, String> _studentVariantNames = widget.variantNames;
  late String _studentAvatar = widget.avatarUrl;
  late int _studentId = widget.studentId;

  String get _studentDisplayName => studentDisplayName(
    fullName: _studentName,
    familyName: _studentFamilyName,
    givenName: _studentGivenName,
    familyNames: _studentFamilyNames,
    givenNames: _studentGivenNames,
    fullNames: _studentFullNames,
    variant: _studentVariant,
    variantNames: _studentVariantNames,
  );

  @override
  void initState() {
    super.initState();
    NoteStore.revision.addListener(_onStoreRevisionChanged);
  }

  void _onStoreRevisionChanged() {
    if (mounted) setState(() {});
  }

  void _showNotice(String message) {
    AppToast.show(context, message);
  }

  Future<void> _sendImage(
    String imageSource, {
    bool isTeacher = true,
    String kind = 'image',
  }) async {
    final l10n = AppLocalizations.of(context)!;
    if (_sendingAttachment || imageSource.trim().isEmpty) return;
    setState(() => _sendingAttachment = true);
    try {
      await NoteStore.addMessage(
        chatId: widget.chatId,
        text: '',
        isTeacher: isTeacher,
        imageUrl: imageSource,
        kind: kind,
      );
      if (!mounted) return;
      setState(() {});
      _scrollToBottom();
    } catch (error) {
      if (mounted) _showNotice(l10n.image_send_failed(error.toString()));
    } finally {
      if (mounted) setState(() => _sendingAttachment = false);
    }
  }

  Future<void> _pickImageFromGallery() async {
    final l10n = AppLocalizations.of(context)!;
    final path = await PlatformMediaService.pickImageFromGallery();
    if (!mounted) return;
    if (path == null || path.isEmpty) {
      _showNotice(l10n.image_pick_failed);
      return;
    }
    final role = _specialRole;
    final isImageNarrator = role == 'image_narrator';
    await _sendImage(
      path,
      isTeacher: role == 'teacher',
      kind: isImageNarrator ? 'narrator_image' : 'image',
    );
    if (mounted) setState(() => _specialRole = 'teacher');
  }

  Future<void> _showRoleOptions() async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showAdaptiveSurface<String>(
      context: context,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        Widget tile(String value, IconData icon, String label) {
          final selected = _specialRole == value;
          return ListTile(
            leading: Icon(icon, color: selected ? scheme.primary : null),
            title: Text(label),
            trailing: selected
                ? Icon(Icons.check_circle, color: scheme.primary)
                : null,
            onTap: () => Navigator.pop(sheetContext, value),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Text(
                    l10n.choose_role,
                    style: TextStyle(
                      fontFamily: 'ResourceHanCN',
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.person_search_outlined),
                  title: Text(l10n.select_student),
                  onTap: () => Navigator.pop(sheetContext, 'pick_student'),
                ),
                const Divider(height: 1),
                tile('teacher', Icons.school_outlined, l10n.role_teacher),
                tile('student', Icons.person_outline, l10n.student),
                tile(
                  'narrator',
                  Icons.record_voice_over_outlined,
                  l10n.role_narrator,
                ),
                tile(
                  'narrator_transparent',
                  Icons.format_quote_outlined,
                  l10n.role_narrator_transparent,
                ),
                tile(
                  'image_narrator',
                  Icons.image_outlined,
                  l10n.role_image_narrator,
                ),
                tile('reply', Icons.reply_rounded, l10n.role_reply),
                tile('bond', Icons.favorite_border_rounded, l10n.role_bond),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || selected == null) return;
    if (selected == 'pick_student') {
      await _switchStudent();
      return;
    }
    setState(() {
      _specialRole = selected;
      _sendAsStudent = selected == 'student';
    });
    if (selected == 'image_narrator') {
      await _pickImageFromGallery();
      return;
    }
    final label = switch (selected) {
      'teacher' => l10n.role_teacher,
      'narrator' => l10n.role_narrator,
      'narrator_transparent' => l10n.role_narrator_transparent,
      'reply' => l10n.role_reply,
      'bond' => l10n.role_bond,
      _ => l10n.student,
    };
    _showNotice(label);
  }

  Future<void> _switchStudent() async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(builder: (_) => const StudentPickerPage()),
    );
    if (!mounted || result == null) return;

    String? name;
    String? familyName;
    String? givenName;
    String? avatar;
    var familyNames = const <String, String>{};
    var givenNames = const <String, String>{};
    var fullNames = const <String, String>{};
    int id = 0;
    if (result is BuiltInStudent) {
      name = result.name;
      familyName = result.familyName;
      givenName = result.givenName;
      familyNames = result.familyNames;
      givenNames = result.givenNames;
      fullNames = result.fullNames;
      avatar = result.avatarUrl;
      id = result.id;
    } else if (result is CustomStudent) {
      name = result.name;
      familyName = result.familyName;
      givenName = result.givenName;
      avatar = result.avatarUrl;
    }
    if (name == null || name.isEmpty) return;

    await NoteStore.updateChatStudent(
      widget.chatId,
      name: name,
      familyName: familyName ?? '',
      givenName: givenName ?? '',
      avatarUrl: avatar ?? '',
      studentId: id,
      familyNames: familyNames,
      givenNames: givenNames,
      fullNames: fullNames,
    );
    if (!mounted) return;
    setState(() {
      _studentName = name!;
      _studentFamilyName = familyName ?? '';
      _studentGivenName = givenName ?? '';
      _studentFamilyNames = familyNames;
      _studentGivenNames = givenNames;
      _studentFullNames = fullNames;
      _studentAvatar = avatar ?? '';
      _studentId = id;
    });
  }

  Future<void> _openEmojiPicker({MoMessage? replaceMessage}) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final screen = MediaQuery.sizeOf(dialogContext);
        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: DeviceInfo.pt(20),
            vertical: DeviceInfo.pt(24),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          backgroundColor: Theme.of(dialogContext).colorScheme.surface,
          child: SizedBox(
            width: screen.width * 0.9,
            height: screen.height * 0.72,
            child: FutureBuilder<List<String>>(
              future: KivoGalleryService.initialPortraitVariants(
                studentName: _studentName,
                studentId: _studentId,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final images = snapshot.data ?? const <String>[];
                final l10n = AppLocalizations.of(context)!;
                if (snapshot.hasError || images.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.face_retouching_natural, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            snapshot.hasError
                                ? l10n.gallery_load_failed
                                : l10n.gallery_not_found,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                      child: Text(
                        l10n.portrait_variants,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                            ),
                        itemCount: images.length,
                        itemBuilder: (context, index) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              Navigator.pop(dialogContext);
                              if (replaceMessage != null) {
                                await NoteStore.updateMessage(
                                  chatId: widget.chatId,
                                  messageId: replaceMessage.id,
                                  imageUrl: images[index],
                                  kind: 'student_expression',
                                );
                                if (mounted) setState(() {});
                              } else {
                                await _sendImage(
                                  images[index],
                                  isTeacher: false,
                                  kind: 'student_expression',
                                );
                              }
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                images[index],
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const ColoredBox(
                                      color: Color(0x11000000),
                                      child: Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _takeMessageScreenshot(MoMessage message) async {
    final l10n = AppLocalizations.of(context)!;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    try {
      final key = _messageCaptureKeys[message.id];
      final boundary =
          key?.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        _showNotice(l10n.screenshot_failed);
        return;
      }
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) {
        _showNotice(l10n.screenshot_failed);
        return;
      }
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/neonote_message_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      await _sendImage(file.path, isTeacher: !message.isTeacher);
    } catch (error) {
      if (mounted) _showNotice('${l10n.screenshot_failed}: $error');
    }
  }

  Future<void> _takeScreenshot() async {
    final l10n = AppLocalizations.of(context)!;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    try {
      final boundary =
          _chatCaptureKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        _showNotice(l10n.screenshot_failed);
        return;
      }
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) {
        _showNotice(l10n.screenshot_failed);
        return;
      }
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/neonote_chat_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      await _sendImage(file.path, isTeacher: !_sendAsStudent);
    } catch (error) {
      if (mounted) _showNotice('${l10n.screenshot_failed}: $error');
    }
  }

  Future<void> _showMessageMenu(
    MoMessage message,
    Offset globalPosition,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    final overlaySize = overlay?.size ?? MediaQuery.sizeOf(context);
    final left = globalPosition.dx.clamp(8.0, overlaySize.width - 8).toDouble();
    final top = globalPosition.dy.clamp(8.0, overlaySize.height - 8).toDouble();
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        left,
        top,
        overlaySize.width - left,
        overlaySize.height - top,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: Theme.of(context).colorScheme.surfaceContainer,
      items: [
        PopupMenuItem<String>(
          value: 'reorder',
          child: Row(
            children: [
              const Icon(Icons.swap_vert),
              const SizedBox(width: 12),
              Text(l10n.message_reorder),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_outlined),
              const SizedBox(width: 12),
              Text(l10n.message_edit),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'transform',
          child: Row(
            children: [
              const Icon(Icons.transform),
              const SizedBox(width: 12),
              Text(l10n.message_transform),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'screenshot',
          child: Row(
            children: [
              const Icon(Icons.screenshot_monitor),
              const SizedBox(width: 12),
              Text(l10n.screenshot_this_message),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Icons.delete_outline),
              const SizedBox(width: 12),
              Text(l10n.delete),
            ],
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'reorder':
        await _showReorderMessages();
      case 'edit':
        await _changeMessage(message);
      case 'transform':
        _showNotice(l10n.transform_developing);
      case 'screenshot':
        await _takeMessageScreenshot(message);
      case 'delete':
        await NoteStore.deleteMessage(
          chatId: widget.chatId,
          messageId: message.id,
        );
        if (mounted) setState(() {});
    }
  }

  Future<void> _changeMessage(MoMessage message) async {
    final l10n = AppLocalizations.of(context)!;
    if (message.hasImage) {
      if (message.isStudentExpression) {
        await _openEmojiPicker(replaceMessage: message);
        return;
      }
      final path = await PlatformMediaService.pickImageFromGallery();
      if (!mounted || path == null || path.isEmpty) return;
      await NoteStore.updateMessage(
        chatId: widget.chatId,
        messageId: message.id,
        imageUrl: path,
        kind: 'image',
      );
      if (mounted) setState(() {});
      return;
    }

    final controller = TextEditingController(text: message.text);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(l10n.edit_message),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 6,
          decoration: InputDecoration(hintText: l10n.enter_new_message),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || result == null) return;
    final next = result.trim();
    if (next.isEmpty) return;
    await NoteStore.updateMessage(
      chatId: widget.chatId,
      messageId: message.id,
      text: next,
      kind: 'text',
    );
    if (mounted) setState(() {});
  }

  Future<void> _showReorderMessages() async {
    final l10n = AppLocalizations.of(context)!;
    final messages = NoteStore.messages(widget.chatId);
    if (messages.length < 2) {
      _showNotice(l10n.not_enough_messages);
      return;
    }
    await showAdaptiveSurface<void>(
      context: context,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(sheetContext).height * 0.68,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                      child: Text(
                        l10n.drag_to_reorder,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ReorderableListView.builder(
                        itemCount: messages.length,
                        onReorderItem: (oldIndex, newIndex) async {
                          final item = messages.removeAt(oldIndex);
                          messages.insert(newIndex, item);
                          setSheetState(() {});
                          await NoteStore.replaceMessages(
                            widget.chatId,
                            messages,
                          );
                          if (mounted) setState(() {});
                        },
                        itemBuilder: (context, index) {
                          final item = messages[index];
                          return ListTile(
                            key: ValueKey<String>(item.id),
                            leading: Icon(
                              item.hasImage
                                  ? Icons.image_outlined
                                  : Icons.chat_bubble_outline,
                            ),
                            title: Text(
                              item.text.trim().isEmpty
                                  ? l10n.ai_image_placeholder
                                  : item.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.drag_handle),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    NoteStore.revision.removeListener(_onStoreRevisionChanged);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    final role = _specialRole;
    final kind = switch (role) {
      'narrator' => 'narrator',
      'narrator_transparent' => 'narrator_transparent',
      'reply' => 'reply',
      'bond' => 'bond',
      _ => 'text',
    };
    final isTeacher = role == 'teacher';
    await NoteStore.addMessage(
      chatId: widget.chatId,
      text: text,
      isTeacher: isTeacher,
      kind: kind,
    );
    if (!mounted) return;
    setState(() => _specialRole = 'teacher');
    _scrollToBottom();
    if (role != 'teacher') return;
    final config = DeepseekConfig.load();
    if (config.isActive && !_aiTyping) {
      await _requestAiReply(config);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  Future<void> _requestAiReply(DeepseekConfig config) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _aiTyping = true);
    try {
      final history = NoteStore.messages(widget.chatId);
      final reply = await DeepseekService.complete(
        config: config,
        messages: [
          DeepseekMessage(
            role: 'system',
            content: _buildPersona(config.systemPrompt),
          ),
          for (final message in history)
            if (!message.hasImage && message.text.trim().isNotEmpty)
              DeepseekMessage(
                role: message.isTeacher ? 'user' : 'assistant',
                content: message.text,
              ),
        ],
      );
      await NoteStore.addMessage(
        chatId: widget.chatId,
        text: reply,
        isTeacher: false,
      );
      if (!mounted) return;
      setState(() {});
      _scrollToBottom();
    } on DeepseekException catch (error) {
      if (!mounted) return;
      _showAiError(l10n.ai_error, error.message);
    } catch (error) {
      if (!mounted) return;
      _showAiError(l10n.ai_error, error.toString());
    } finally {
      if (mounted) setState(() => _aiTyping = false);
    }
  }

  String _buildPersona(String basePrompt) {
    final parts = <String>[
      if (basePrompt.trim().isNotEmpty) basePrompt.trim(),
      'You are role-playing as the student $_studentName in a chat with a teacher. '
          'Stay in character, reply naturally and concisely, and use the same language as the teacher.',
    ];
    return parts.join('\n\n');
  }

  void _showAiError(String label, String message) {
    AppToast.show(
      context,
      '$label: $message',
      duration: const Duration(seconds: 3),
    );
  }

  Widget _buildMessageContent(
    MoMessage message,
    ColorScheme scheme,
    double radius,
    Color bubbleColor,
    Color bubbleText,
    double emojiSize,
  ) {
    final corner = radius < 8 ? 8.0 : radius;
    if (message.kind == 'narrator' || message.kind == 'narrator_transparent') {
      final transparent = message.kind == 'narrator_transparent';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: transparent
              ? Colors.transparent
              : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(corner),
        ),
        child: Text(
          message.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'ResourceHanCN',
            fontSize: DeviceInfo.pt(14),
            height: 1.45,
            color: transparent
                ? scheme.onSurface.withValues(alpha: 0.62)
                : bubbleText,
          ),
        ),
      );
    }
    if (message.kind == 'reply') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: bubbleColor.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(corner),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            fontFamily: 'ResourceHanCN',
            fontSize: DeviceInfo.pt(14),
            color: bubbleText,
          ),
        ),
      );
    }
    if (message.kind == 'bond') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [scheme.primaryContainer, scheme.secondaryContainer],
          ),
          borderRadius: BorderRadius.circular(corner + 4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_rounded, color: scheme.primary, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message.text,
                style: TextStyle(
                  fontFamily: 'ResourceHanCN',
                  fontSize: DeviceInfo.pt(14),
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (message.hasImage) {
      final expression = message.isStudentExpression;
      return ClipRRect(
        borderRadius: BorderRadius.circular(corner),
        child: SizedBox(
          width: expression ? emojiSize : null,
          height: expression ? emojiSize : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: expression
                  ? emojiSize
                  : MediaQuery.sizeOf(context).width * 0.58,
              maxHeight: expression ? emojiSize : DeviceInfo.pt(300),
            ),
            child: SourceImageView(
              source: message.imageUrl,
              fit: expression ? BoxFit.contain : BoxFit.cover,
              loading: const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Bubble(
      text: message.text,
      color: bubbleColor,
      textColor: bubbleText,
      cornerRadius: corner,
      showTail: true,
      tailLeft: !message.isTeacher,
    );
  }

  Widget _buildTypingIndicator(ColorScheme scheme) {
    return Padding(
      padding: EdgeInsets.only(bottom: DeviceInfo.pt(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: _switchStudent,
            child: _MoAvatar(
              name: _studentDisplayName,
              imageUrl: _studentAvatar,
              size: DeviceInfo.pt(48),
            ),
          ),
          SizedBox(width: DeviceInfo.pt(8)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _studentDisplayName,
                  style: TextStyle(
                    fontFamily: 'ResourceHanCN',
                    fontSize: DeviceInfo.pt(16),
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                SizedBox(height: DeviceInfo.pt(4)),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: DeviceInfo.pt(14),
                    vertical: DeviceInfo.pt(10),
                  ),
                  decoration: BoxDecoration(
                    color: Color(
                      NoteStore.getInt('mo_dialogColorNormal', 0xFF4C5B70),
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(
                            NoteStore.getInt('mo_textColorNormal', 0xFFFFFFFF),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppLocalizations.of(context)!.ai_typing,
                        style: TextStyle(
                          fontFamily: 'ResourceHanCN',
                          fontSize: DeviceInfo.pt(13),
                          color: Color(
                            NoteStore.getInt('mo_textColorNormal', 0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openChatStyleSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MoSettingPage()));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final messages = NoteStore.messages(widget.chatId);
    final studentBubbleColor = Color(
      NoteStore.getInt('mo_dialogColorNormal', 0xFF4C5B70),
    );
    final studentTextColor = Color(
      NoteStore.getInt('mo_textColorNormal', 0xFFFFFFFF),
    );
    final teacherBubbleColor = Color(
      NoteStore.getInt('mo_dialogColorTeacher', 0xFF4A80CB),
    );
    final teacherTextColor = Color(
      NoteStore.getInt('mo_textColorTeacher', 0xFFFFFFFF),
    );
    final radius = NoteStore.getDouble('mo_cornerRadius', 8);
    final teacherAvatar = NoteStore.getString('mochar_teacher_avatar', '');
    final teacherRemark = NoteStore.getString('mochar_remark', '').trim();

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: scheme.onSurface),
          onPressed: () => Navigator.maybePop(context),
        ),
        titleSpacing: 0,
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _switchStudent,
          child: Row(
            children: [
              _MoAvatar(
                name: _studentDisplayName,
                imageUrl: _studentAvatar,
                size: DeviceInfo.pt(32),
              ),
              SizedBox(width: DeviceInfo.pt(12)),
              Expanded(
                child: Text(
                  _studentDisplayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'ResourceHanCN',
                    fontSize: DeviceInfo.pt(18),
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: l10n.settings,
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openChatStyleSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: RepaintBoundary(
              key: _chatCaptureKey,
              child: messages.isEmpty
                  ? Center(
                      child: Text(
                        l10n.no_messages,
                        style: TextStyle(
                          fontFamily: 'ResourceHanCN',
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: EdgeInsets.all(DeviceInfo.pt(16)),
                      itemCount: messages.length + (_aiTyping ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= messages.length) {
                          return _buildTypingIndicator(scheme);
                        }
                        final message = messages[index];
                        final isTeacher = message.isTeacher;
                        final bubbleColor = isTeacher
                            ? teacherBubbleColor
                            : studentBubbleColor;
                        final bubbleText = isTeacher
                            ? teacherTextColor
                            : studentTextColor;
                        final avatarSize = DeviceInfo.pt(48);
                        final emojiSize = NoteStore.getInt(
                          'mo_emojiSize',
                          130,
                        ).toDouble();
                        final isNarrator =
                            message.kind == 'narrator' ||
                            message.kind == 'narrator_transparent' ||
                            message.kind == 'narrator_image';
                        final studentAvatarWidget = GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _switchStudent,
                          child: Tooltip(
                            message: l10n.switch_student,
                            child: _MoAvatar(
                              name: _studentDisplayName,
                              imageUrl: _studentAvatar,
                              size: avatarSize,
                            ),
                          ),
                        );
                        final teacherAvatarWidget = _MoAvatar(
                          name: teacherRemark.isEmpty ? 'T' : teacherRemark,
                          imageUrl: teacherAvatar,
                          size: avatarSize,
                        );
                        final content = GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onLongPressStart: (details) =>
                              _showMessageMenu(message, details.globalPosition),
                          child: _buildMessageContent(
                            message,
                            scheme,
                            radius,
                            bubbleColor,
                            bubbleText,
                            emojiSize,
                          ),
                        );
                        final messageColumn = Column(
                          crossAxisAlignment: isTeacher
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            if (!isTeacher && !isNarrator) ...[
                              Text(
                                _studentDisplayName,
                                style: TextStyle(
                                  fontFamily: 'ResourceHanCN',
                                  fontSize: DeviceInfo.pt(16),
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurface,
                                ),
                              ),
                              SizedBox(height: DeviceInfo.pt(4)),
                            ],
                            if (isTeacher &&
                                !isNarrator &&
                                teacherRemark.isNotEmpty) ...[
                              Text(
                                teacherRemark,
                                style: TextStyle(
                                  fontFamily: 'ResourceHanCN',
                                  fontSize: DeviceInfo.pt(16),
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurface,
                                ),
                              ),
                              SizedBox(height: DeviceInfo.pt(4)),
                            ],
                            content,
                          ],
                        );
                        final captureKey = _messageCaptureKeys.putIfAbsent(
                          message.id,
                          GlobalKey.new,
                        );
                        return RepaintBoundary(
                          key: captureKey,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: DeviceInfo.pt(10)),
                            child: Row(
                              mainAxisAlignment: isTeacher
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: isNarrator
                                  ? [
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.center,
                                          child: messageColumn,
                                        ),
                                      ),
                                    ]
                                  : isTeacher
                                  ? [
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: messageColumn,
                                        ),
                                      ),
                                      if (teacherAvatar.isNotEmpty) ...[
                                        SizedBox(width: DeviceInfo.pt(8)),
                                        teacherAvatarWidget,
                                      ],
                                    ]
                                  : [
                                      studentAvatarWidget,
                                      SizedBox(width: DeviceInfo.pt(8)),
                                      Expanded(child: messageColumn),
                                    ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              DeviceInfo.pt(8),
              DeviceInfo.pt(2),
              DeviceInfo.pt(8),
              0,
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: l10n.emoji,
                  onPressed: _openEmojiPicker,
                  icon: const Icon(Icons.emoji_emotions_outlined),
                ),
                IconButton(
                  tooltip: l10n.image,
                  onPressed: _sendingAttachment ? null : _pickImageFromGallery,
                  icon: const Icon(Icons.image_outlined),
                ),
                GestureDetector(
                  onLongPress: _showRoleOptions,
                  child: IconButton(
                    tooltip: l10n.add_student,
                    onPressed: _switchStudent,
                    icon: Icon(
                      _specialRole == 'student'
                          ? Icons.person_add_alt_1
                          : Icons.record_voice_over_outlined,
                      color: _specialRole == 'student'
                          ? null
                          : Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.screenshot,
                  onPressed: _sendingAttachment ? null : _takeScreenshot,
                  icon: const Icon(Icons.screenshot_monitor),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                DeviceInfo.pt(12),
                DeviceInfo.pt(6),
                DeviceInfo.pt(12),
                DeviceInfo.pt(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: DeviceInfo.pt(6),
                        bottom: 4,
                      ),
                      child: Text(
                        _sendAsStudent
                            ? l10n.send_as_student
                            : l10n.send_as_teacher,
                        style: TextStyle(
                          fontFamily: 'ResourceHanCN',
                          fontSize: DeviceInfo.pt(11),
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          cursorColor: scheme.primary,
                          style: TextStyle(
                            fontFamily: 'ResourceHanCN',
                            color: scheme.onSurface,
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.message_hint,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: DeviceInfo.pt(16),
                              vertical: DeviceInfo.pt(12),
                            ),
                          ),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      SizedBox(width: DeviceInfo.pt(8)),
                      IconButton(
                        onPressed: _send,
                        tooltip: l10n.send,
                        icon: Icon(Icons.send, color: scheme.primary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
