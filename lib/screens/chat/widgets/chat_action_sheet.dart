import 'package:chat_app/models/user_model.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:chat_app/helper/context_extensions.dart';

/// Enum representing every action selectable from [ChatActionsBottomSheet].
enum ChatMessageAction {
  reply,
  edit,
  copy,
  cut,
  forward,
  pinToggle,
  starToggle,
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
              padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(10),
                  vertical: context.responsiveSize(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _emojis.map((emoji) {
                  return InkWell(
                    borderRadius:
                        BorderRadius.circular(context.responsiveSize(24)),
                    onTap: () => onEmojiTap(emoji),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.responsiveSize(8),
                        vertical: context.responsiveSize(4),
                      ),
                      child: Text(
                        emoji,
                        style:
                            TextStyle(fontSize: context.responsiveFontSize(25)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            Divider(
                height: context.responsiveSize(1),
                thickness: 1,
                color: AppColors.border),
            SizedBox(
              height: context.responsiveSize(50),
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
              Icon(icon, size: context.responsiveSize(18), color: color),
              SizedBox(width: context.responsiveSize(6)),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: context.responsiveFontSize(14),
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
  final bool isStarred;

  const ChatActionsBottomSheet({
    super.key,
    required this.previewText,
    required this.isMine,
    required this.isText,
    required this.isPinned,
    this.isStarred = false,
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
        action: ChatMessageAction.starToggle,
        icon: isStarred ? Icons.star_rounded : Icons.star_outline_rounded,
        label: isStarred ? 'Unstar' : 'Star',
        color: AppColors.gold,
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
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.responsiveSize(26))),
        border: const Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
          context.responsiveSize(18),
          context.responsiveSize(10),
          context.responsiveSize(18),
          context.responsiveSize(24)),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: context.responsiveSize(40),
                height: context.responsiveSize(4),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(4)),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(14)),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                  horizontal: context.responsiveSize(14),
                  vertical: context.responsiveSize(10)),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                previewText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: context.responsiveFontSize(13),
                ),
              ),
            ),
            SizedBox(height: context.responsiveSize(16)),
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
                  borderRadius:
                      BorderRadius.circular(context.responsiveSize(16)),
                  onTap: () => Navigator.pop(ctx, item.action),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius:
                          BorderRadius.circular(context.responsiveSize(16)),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: EdgeInsets.all(context.responsiveSize(8)),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(
                                context.responsiveSize(12)),
                          ),
                          child: Icon(item.icon,
                              size: context.responsiveSize(20),
                              color: item.color),
                        ),
                        SizedBox(height: context.responsiveSize(6)),
                        Text(
                          item.label,
                          style: TextStyle(
                            color: item.color,
                            fontSize: context.responsiveFontSize(11),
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
  final Color? accentColor;
  final Color? backgroundColor;
  final Color? borderColor;

  const PinnedMessageBanner({
    super.key,
    required this.preview,
    required this.onTap,
    required this.onUnpin,
    this.accentColor,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.accentOf(context);
    final bg = backgroundColor ?? AppColors.surfaceAltOf(context);
    final border = borderColor ?? AppColors.borderOf(context);
    return Material(
      color: bg,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
              horizontal: context.responsiveSize(14),
              vertical: context.responsiveSize(8)),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: border),
              left: BorderSide(color: accent, width: context.responsiveSize(3)),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.push_pin_rounded,
                size: context.responsiveSize(16),
                color: accent,
              ),
              SizedBox(width: context.responsiveSize(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Pinned message',
                      style: TextStyle(
                        color: accent,
                        fontSize: context.responsiveFontSize(11),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimaryOf(context),
                        fontSize: context.responsiveFontSize(13),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onUnpin,
                icon: Icon(
                  Icons.close_rounded,
                  size: context.responsiveSize(18),
                  color: AppColors.textMutedOf(context),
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
        borderRadius: BorderRadius.circular(context.responsiveSize(22)),
        side: const BorderSide(color: AppColors.border),
      ),
      title: Row(
        children: [
          Icon(Icons.edit_rounded,
              color: AppColors.mint, size: context.responsiveSize(20)),
          SizedBox(width: context.responsiveSize(8)),
          Text(
            'Edit Message',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: context.responsiveFontSize(18),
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
              borderRadius: BorderRadius.circular(context.responsiveSize(12)),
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
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.responsiveSize(26))),
        border: const Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: context.responsiveSize(10)),
          Container(
            width: context.responsiveSize(40),
            height: context.responsiveSize(4),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(context.responsiveSize(4)),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                context.responsiveSize(18),
                context.responsiveSize(14),
                context.responsiveSize(18),
                context.responsiveSize(8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.forward_rounded,
                        color: AppColors.cyan,
                        size: context.responsiveSize(22)),
                    SizedBox(width: context.responsiveSize(8)),
                    Text(
                      'Forward to...',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: context.responsiveFontSize(18),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.responsiveSize(6)),
                Text(
                  widget.previewText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: context.responsiveFontSize(12),
                  ),
                ),
                SizedBox(height: context.responsiveSize(12)),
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
                  padding: EdgeInsets.fromLTRB(
                      context.responsiveSize(16),
                      context.responsiveSize(4),
                      context.responsiveSize(16),
                      context.responsiveSize(16)),
                  itemCount: users.length,
                  separatorBuilder: (_, __) =>
                      SizedBox(height: context.responsiveSize(8)),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(context.responsiveSize(16)),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      tileColor: AppColors.surfaceAlt,
                      leading: AuroraAvatar(
                        imageUrl: user.image,
                        radius: context.responsiveSize(20),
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
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: context.responsiveFontSize(12),
                        ),
                      ),
                      trailing: Container(
                        padding: EdgeInsets.all(context.responsiveSize(8)),
                        decoration: BoxDecoration(
                          color: AppColors.mint.withValues(alpha: 0.14),
                          borderRadius:
                              BorderRadius.circular(context.responsiveSize(10)),
                        ),
                        child: Icon(
                          Icons.send_rounded,
                          size: context.responsiveSize(16),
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

  Widget _row(BuildContext context, String label, String value,
      {Color? valueColor}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.responsiveSize(6)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: context.responsiveSize(86),
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: context.responsiveFontSize(13),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? AppColors.textPrimary,
                fontSize: context.responsiveFontSize(13),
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
        borderRadius: BorderRadius.circular(context.responsiveSize(22)),
        side: const BorderSide(color: AppColors.border),
      ),
      title: Row(
        children: [
          Icon(Icons.info_outline_rounded,
              color: AppColors.mint, size: context.responsiveSize(20)),
          SizedBox(width: context.responsiveSize(8)),
          Text(
            'Message Info',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: context.responsiveFontSize(18),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _row(context, 'Sender', senderLabel),
          _row(context, 'Type', typeLabel),
          _row(
            context,
            'Status',
            statusLabel,
            valueColor:
                statusLabel == 'Seen' ? AppColors.mint : AppColors.textPrimary,
          ),
          _row(context, 'Sent', sentAtLabel),
          if (seenAtLabel != null) _row(context, 'Seen at', seenAtLabel!),
          _row(context, 'Edited', isEdited ? 'Yes' : 'No'),
          _row(context, 'Pinned', isPinned ? 'Yes' : 'No'),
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
