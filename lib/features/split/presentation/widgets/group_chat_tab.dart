import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:unified_app/core/supabase/supabase_client.dart';
import 'package:unified_app/core/theme/app_colors.dart';
import 'package:unified_app/features/split/domain/entities/split_models.dart';
import '../controllers/split_controller.dart';

/// WhatsApp-style group chat tab with live `@mention` autocomplete and highlighting.
class GroupChatTab extends ConsumerStatefulWidget {
  final String groupId;
  final List<SplitGroupMember> members;

  const GroupChatTab({
    super.key,
    required this.groupId,
    required this.members,
  });

  @override
  ConsumerState<GroupChatTab> createState() => _GroupChatTabState();
}

class _GroupChatTabState extends ConsumerState<GroupChatTab> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();

  bool _isSending = false;
  int _lastMessageCount = 0;

  // Mention autocomplete state
  String? _mentionQuery;
  int _mentionTriggerIndex = -1;
  final Set<String> _selectedMentions = {};

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = _textController.text;
    final cursor = _textController.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) {
      if (_mentionQuery != null) {
        setState(() {
          _mentionQuery = null;
          _mentionTriggerIndex = -1;
        });
      }
      return;
    }

    final beforeCursor = text.substring(0, cursor);
    final atIndex = beforeCursor.lastIndexOf('@');
    if (atIndex != -1) {
      final charBefore = atIndex > 0 ? beforeCursor[atIndex - 1] : ' ';
      final query = beforeCursor.substring(atIndex + 1);
      final validBoundary = charBefore == ' ' || charBefore == '\n' || atIndex == 0;
      if (validBoundary && !query.contains(' ') && !query.contains('\n')) {
        setState(() {
          _mentionQuery = query.toLowerCase();
          _mentionTriggerIndex = atIndex;
        });
        return;
      }
    }

    if (_mentionQuery != null) {
      setState(() {
        _mentionQuery = null;
        _mentionTriggerIndex = -1;
      });
    }
  }

  void _insertMention(SplitGroupMember member) {
    final text = _textController.text;
    final cursor = _textController.selection.baseOffset.clamp(0, text.length);
    if (_mentionTriggerIndex < 0 || _mentionTriggerIndex > cursor) return;

    final mentionTag = '@${member.name} ';
    final newText = text.replaceRange(_mentionTriggerIndex, cursor, mentionTag);
    final newCursor = _mentionTriggerIndex + mentionTag.length;

    _selectedMentions.add(member.name);
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    setState(() {
      _mentionQuery = null;
      _mentionTriggerIndex = -1;
    });
    _focusNode.requestFocus();
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _isSending) return;

    final activeMentions = _selectedMentions
        .where((name) => text.toLowerCase().contains('@${name.toLowerCase()}'))
        .toList();

    setState(() => _isSending = true);
    final ok = await ref.read(splitControllerProvider.notifier).sendGroupChatMessage(
          groupId: widget.groupId,
          text: text,
          mentions: activeMentions,
        );
    if (!mounted) return;
    setState(() => _isSending = false);

    if (ok) {
      _textController.clear();
      _selectedMentions.clear();
      setState(() {
        _mentionQuery = null;
        _mentionTriggerIndex = -1;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  List<SplitGroupMember> _filteredMembers() {
    final q = _mentionQuery;
    if (q == null) return const [];
    return widget.members.where((m) {
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          (m.username?.toLowerCase().contains(q) ?? false) ||
          (m.invitedEmail?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Widget _buildHighlightedText(
    String text,
    AppPalette p,
    bool isMe,
    String currentUserName,
  ) {
    final baseStyle = GoogleFonts.inter(
      fontSize: 14,
      color: p.textPrimary,
      height: 1.35,
    );

    final mentionRegex = RegExp(r'@([A-Za-z0-9._-]+(?:\s[A-Za-z0-9._-]+)?)');
    final spans = <TextSpan>[];
    int start = 0;

    // Match known member names accurately first, fallback to @word
    final memberNames = widget.members.map((m) => m.name).where((n) => n.isNotEmpty).toList()
      ..sort((a, b) => b.length.compareTo(a.length));

    while (start < text.length) {
      final atIndex = text.indexOf('@', start);
      if (atIndex == -1) {
        spans.add(TextSpan(text: text.substring(start), style: baseStyle));
        break;
      }
      if (atIndex > start) {
        spans.add(TextSpan(text: text.substring(start, atIndex), style: baseStyle));
      }

      String? matchedMember;
      final afterAt = text.substring(atIndex + 1);
      for (final name in memberNames) {
        if (afterAt.toLowerCase().startsWith(name.toLowerCase())) {
          matchedMember = text.substring(atIndex, atIndex + 1 + name.length);
          break;
        }
      }

      if (matchedMember != null) {
        final isMentioningMe = currentUserName.isNotEmpty &&
            matchedMember.substring(1).toLowerCase() == currentUserName.toLowerCase();
        spans.add(
          TextSpan(
            text: matchedMember,
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: isMentioningMe ? AppColors.warning : (isMe ? p.bg : p.accent),
              backgroundColor: isMentioningMe
                  ? AppColors.warning.withValues(alpha: 0.16)
                  : Colors.transparent,
            ),
          ),
        );
        start = atIndex + matchedMember.length;
      } else {
        final match = mentionRegex.matchAsPrefix(text, atIndex);
        if (match != null) {
          final token = match.group(0)!;
          spans.add(
            TextSpan(
              text: token,
              style: baseStyle.copyWith(
                fontWeight: FontWeight.w700,
                color: isMe ? p.bg : p.accent,
              ),
            ),
          );
          start = match.end;
        } else {
          spans.add(TextSpan(text: '@', style: baseStyle));
          start = atIndex + 1;
        }
      }
    }

    return RichText(
      text: TextSpan(
        style: isMe ? baseStyle.copyWith(color: p.bg) : baseStyle,
        children: spans.map((s) {
          if (!isMe) return s;
          if (s.style?.fontWeight == FontWeight.w700) return s;
          return TextSpan(text: s.text, style: baseStyle.copyWith(color: p.bg));
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chatAsync = ref.watch(splitGroupChatProvider(widget.groupId));
    final currentUser = ref.watch(supabaseClientProvider)?.auth.currentUser;
    final currentUserId = currentUser?.id ?? '';
    final currentUserName = currentUser?.userMetadata?['display_name']?.toString().trim() ??
        currentUser?.email?.split('@').first ??
        '';
    final mentionSuggestions = _filteredMembers();

    return Column(
      children: [
        Expanded(
          child: chatAsync.when(
            loading: () => Center(child: CircularProgressIndicator(color: p.accent)),
            error: (err, _) => Center(
              child: Text('Failed to load chat: $err', style: TextStyle(color: p.expense)),
            ),
            data: (messages) {
              if (messages.length != _lastMessageCount) {
                _lastMessageCount = messages.length;
                _scrollToBottom();
              }

              if (messages.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.forum_outlined, size: 42, color: p.textMuted),
                        const SizedBox(height: 10),
                        Text(
                          'Start the conversation',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Type @ to mention anyone in this group.',
                          style: GoogleFonts.inter(fontSize: 13, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final msg = messages[index];
                  final isMe = msg.senderId == currentUserId;
                  final timeStr = DateFormat('h:mm a').format(msg.createdAt.toLocal());

                  return Align(
                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.78,
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
                      decoration: BoxDecoration(
                        color: isMe ? p.accent : p.surface,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(14),
                          topRight: const Radius.circular(14),
                          bottomLeft: Radius.circular(isMe ? 14 : 4),
                          bottomRight: Radius.circular(isMe ? 4 : 14),
                        ),
                        border: isMe ? null : Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          if (!isMe) ...[
                            Text(
                              msg.senderName,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.accent,
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          _buildHighlightedText(msg.text, p, isMe, currentUserName),
                          const SizedBox(height: 3),
                          Text(
                            timeStr,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              color: isMe ? p.bg.withValues(alpha: 0.72) : p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),

        // WhatsApp-style @mention autocomplete sheet
        if (_mentionQuery != null && mentionSuggestions.isNotEmpty)
          Container(
            constraints: const BoxConstraints(maxHeight: 190),
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: mentionSuggestions.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: p.border),
              itemBuilder: (context, index) {
                final m = mentionSuggestions[index];
                return InkWell(
                  onTap: () => _insertMention(m),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: p.accent.withValues(alpha: 0.16),
                          child: Text(
                            m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                m.isPlaceholder
                                    ? (m.invitedEmail ?? 'Invited')
                                    : '@${m.username ?? 'member'}',
                                style: GoogleFonts.inter(fontSize: 11, color: p.textMuted),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

        // Message composer
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: p.bg,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Mention member',
                icon: Icon(Icons.alternate_email_rounded, color: p.accent, size: 20),
                onPressed: () {
                  final text = _textController.text;
                  final prefix = text.isEmpty || text.endsWith(' ') ? '@' : ' @';
                  final newText = '$text$prefix';
                  _textController.value = TextEditingValue(
                    text: newText,
                    selection: TextSelection.collapsed(offset: newText.length),
                  );
                  _focusNode.requestFocus();
                },
              ),
              Expanded(
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  style: GoogleFonts.inter(fontSize: 14, color: p.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Message group... (@ to mention)',
                    hintStyle: GoogleFonts.inter(fontSize: 13, color: p.textMuted),
                    isDense: true,
                    filled: true,
                    fillColor: p.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: p.accent),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 20,
                backgroundColor: p.accent,
                child: IconButton(
                  icon: _isSending
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.bg),
                        )
                      : Icon(Icons.send_rounded, size: 18, color: p.bg),
                  onPressed: _isSending ? null : _sendMessage,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
