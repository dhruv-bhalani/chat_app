import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Enum representing every action selectable from [ChatActionsBottomSheet].
enum ChatMessageAction {
  reply,
  edit,
  copy,
  cut,
  forward,
  pinToggle,
  info,
  delete,
}

/// Stacked long-press popup showing emoji reactions ABOVE the Reply/Action row
/// so they never overlap each other on any message position.
class MessageQuickPopup extends StatelessWidget {
  final bool isMine;
  final ValueChanged<String> onEmojiTap;
  final VoidCallback onReply;
  final VoidCallback onMiddleAction;
  final VoidCallback onMore;

  static const List<String> _emojis = [
    '❤️',
    '😂',
    '😮',
    '😢',
    '😠',
    '👍',
    '🔥',
  ];

  const MessageQuickPopup({
    super.key,
    required this.isMine,
    required this.onEmojiTap,
    required this.onReply,
    required this.onMiddleAction,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _emojis.map((emoji) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => onEmojiTap(emoji),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        emoji,
                        style: const TextStyle(fontSize: 25),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: AppColors.border),
            SizedBox(
              height: 50,
              child: Row(
                children: [
                  _QuickPopupButton(
                    icon: Icons.reply_rounded,
                    label: 'Reply',
                    color: AppColors.mint,
                    onTap: onReply,
                  ),
                  _QuickPopupButton(
                    icon: isMine
                        ? Icons.delete_outline_rounded
                        : Icons.info_outline_rounded,
                    label: isMine ? 'Delete' : 'Info',
                    color: isMine ? AppColors.coral : AppColors.textPrimary,
                    onTap: onMiddleAction,
                  ),
                  _QuickPopupButton(
                    icon: Icons.more_horiz_rounded,
                    label: 'More',
                    color: AppColors.textPrimary,
                    onTap: onMore,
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

class _QuickPopupButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickPopupButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full Midnight Aurora bottom sheet with a clear grid of message actions.
class ChatActionsBottomSheet extends StatelessWidget {
  final String previewText;
  final bool isMine;
  final bool isText;
  final bool isPinned;

  const ChatActionsBottomSheet({
    super.key,
    required this.previewText,
    required this.isMine,
    required this.isText,
    required this.isPinned,
  });

  @override
  Widget build(BuildContext context) {
    final items = <_SheetActionTile>[
      const _SheetActionTile(
        action: ChatMessageAction.reply,
        icon: Icons.reply_rounded,
        label: 'Reply',
        color: AppColors.mint,
      ),
      if (isMine && isText)
        const _SheetActionTile(
          action: ChatMessageAction.edit,
          icon: Icons.edit_rounded,
          label: 'Edit',
          color: AppColors.cyan,
        ),
      if (isText)
        const _SheetActionTile(
          action: ChatMessageAction.copy,
          icon: Icons.copy_rounded,
          label: 'Copy',
          color: AppColors.textPrimary,
        ),
      if (isMine && isText)
        const _SheetActionTile(
          action: ChatMessageAction.cut,
          icon: Icons.content_cut_rounded,
          label: 'Cut',
          color: AppColors.iris,
        ),
      const _SheetActionTile(
        action: ChatMessageAction.forward,
        icon: Icons.forward_rounded,
        label: 'Forward',
        color: AppColors.cyan,
      ),
      _SheetActionTile(
        action: ChatMessageAction.pinToggle,
        icon: isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
        label: isPinned ? 'Unpin' : 'Pin',
        color: AppColors.mint,
      ),
      const _SheetActionTile(
        action: ChatMessageAction.info,
        icon: Icons.info_outline_rounded,
        label: 'Info',
        color: AppColors.textSecondary,
      ),
      if (isMine)
        const _SheetActionTile(
          action: ChatMessageAction.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          color: AppColors.coral,
        ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                previewText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (ctx, index) {
                final item = items[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(ctx, item.action),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(item.icon, size: 20, color: item.color),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.label,
                          style: TextStyle(
                            color: item.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetActionTile {
  final ChatMessageAction action;
  final IconData icon;
  final String label;
  final Color color;

  const _SheetActionTile({
    required this.action,
    required this.icon,
    required this.label,
    required this.color,
  });
}

/// Banner showing the latest pinned message under the Chat AppBar.
class PinnedMessageBanner extends StatelessWidget {
  final String preview;
  final VoidCallback onTap;
  final VoidCallback onUnpin;

  const PinnedMessageBanner({
    super.key,
    required this.preview,
    required this.onTap,
    required this.onUnpin,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceAlt,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.border),
              left: BorderSide(color: AppColors.mint, width: 3),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.push_pin_rounded,
                size: 16,
                color: AppColors.mint,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Pinned message',
                      style: TextStyle(
                        color: AppColors.mint,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onUnpin,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog for editing/updating a sent text message.
class EditMessageDialog extends StatefulWidget {
  final String initialText;

  const EditMessageDialog({super.key, required this.initialText});

  @override
  State<EditMessageDialog> createState() => _EditMessageDialogState();
}

class _EditMessageDialogState extends State<EditMessageDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border),
      ),
      title: const Row(
        children: [
          Icon(Icons.edit_rounded, color: AppColors.mint, size: 20),
          SizedBox(width: 8),
          Text(
            'Edit Message',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: const InputDecoration(
          hintText: 'Update your message...',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.mint,
            foregroundColor: AppColors.onMint,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () {
            final text = _controller.text.trim();
            if (text.isNotEmpty) {
              Navigator.pop(context, text);
            }
          },
          child: const Text(
            'Update',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet listing users to forward a message to.
class ForwardMessageSheet extends StatefulWidget {
  final String previewText;

  const ForwardMessageSheet({super.key, required this.previewText});

  @override
  State<ForwardMessageSheet> createState() => _ForwardMessageSheetState();
}

class _ForwardMessageSheetState extends State<ForwardMessageSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.62,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.forward_rounded, color: AppColors.cyan, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Forward to...',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.previewText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Search users...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FireStoreService.service.fetchUsers(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Failed to load users: ${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.coral),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final users = snapshot.data!.docs
                    .map((d) => UserModel.fromMap(data: d.data()))
                    .where((u) =>
                        _query.isEmpty ||
                        u.name.toLowerCase().contains(_query) ||
                        u.email.toLowerCase().contains(_query))
                    .toList();

                if (users.isEmpty) {
                  return const Center(
                    child: Text(
                      'No users found',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      tileColor: AppColors.surfaceAlt,
                      leading: AuroraAvatar(
                        imageUrl: user.image,
                        radius: 20,
                        fallbackText:
                            user.name.isNotEmpty ? user.name : user.email,
                      ),
                      title: Text(
                        user.name.isNotEmpty ? user.name : 'User',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.mint.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.send_rounded,
                          size: 16,
                          color: AppColors.mint,
                        ),
                      ),
                      onTap: () => Navigator.pop(context, user),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog showing detailed metadata for a single message.
class MessageInfoDialog extends StatelessWidget {
  final String senderLabel;
  final String typeLabel;
  final String statusLabel;
  final String sentAtLabel;
  final String? seenAtLabel;
  final bool isEdited;
  final bool isPinned;

  const MessageInfoDialog({
    super.key,
    required this.senderLabel,
    required this.typeLabel,
    required this.statusLabel,
    required this.sentAtLabel,
    this.seenAtLabel,
    required this.isEdited,
    required this.isPinned,
  });

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border),
      ),
      title: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.mint, size: 20),
          SizedBox(width: 8),
          Text(
            'Message Info',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _row('Sender', senderLabel),
          _row('Type', typeLabel),
          _row(
            'Status',
            statusLabel,
            valueColor:
                statusLabel == 'Seen' ? AppColors.mint : AppColors.textPrimary,
          ),
          _row('Sent', sentAtLabel),
          if (seenAtLabel != null) _row('Seen at', seenAtLabel!),
          _row('Edited', isEdited ? 'Yes' : 'No'),
          _row('Pinned', isPinned ? 'Yes' : 'No'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Close',
            style: TextStyle(
              color: AppColors.mint,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
