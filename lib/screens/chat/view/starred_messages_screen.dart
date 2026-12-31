import 'dart:convert';

import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/helper/link_helper.dart';
import 'package:chat_app/services/firestore_service.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class StarredMessagesScreen extends StatelessWidget {
  const StarredMessagesScreen({super.key});

  String _formatDate(Timestamp? ts) {
    final dt = ts?.toDate() ?? DateTime.now();
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day}/${dt.month}/${dt.year} • $hour:$min $period';
  }

  Uint8List? _decodeBase64(String raw) {
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.responsiveSize(16),
                  context.responsiveSize(12),
                  context.responsiveSize(16),
                  context.responsiveSize(10),
                ),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAltOf(context),
                        borderRadius:
                            BorderRadius.circular(context.responsiveSize(14)),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: IconButton(
                        onPressed: () => Get.back(),
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppColors.textPrimaryOf(context),
                          size: context.responsiveSize(18),
                        ),
                      ),
                    ),
                    SizedBox(width: context.responsiveSize(14)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShaderMask(
                            shaderCallback: (bounds) =>
                                AppColors.goldGradient.createShader(bounds),
                            child: Text(
                              'Starred Messages',
                              style: TextStyle(
                                color: const Color(0xFFFFFFFF),
                                fontSize: context.responsiveFontSize(22),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          Text(
                            'Your saved important messages',
                            style: TextStyle(
                              color: AppColors.textMutedOf(context),
                              fontSize: context.responsiveFontSize(12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.star_rounded,
                      color: gold,
                      size: context.responsiveSize(24),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FireStoreService.service.streamStarredMessages(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snapshot.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: EdgeInsets.all(context.responsiveSize(28)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding:
                                    EdgeInsets.all(context.responsiveSize(22)),
                                decoration: BoxDecoration(
                                  color: gold.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: gold.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Icon(
                                  Icons.star_outline_rounded,
                                  color: gold,
                                  size: context.responsiveSize(42),
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(16)),
                              Text(
                                'No starred messages yet',
                                style: TextStyle(
                                  color: AppColors.textPrimaryOf(context),
                                  fontSize: context.responsiveFontSize(17),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: context.responsiveSize(6)),
                              Text(
                                'Long-press any chat message and tap Star to keep it handy here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textMutedOf(context),
                                  fontSize: context.responsiveFontSize(13),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        context.responsiveSize(16),
                        context.responsiveSize(8),
                        context.responsiveSize(16),
                        context.responsiveSize(24),
                      ),
                      itemCount: docs.length,
                      separatorBuilder: (_, __) =>
                          SizedBox(height: context.responsiveSize(10)),
                      itemBuilder: (context, idx) {
                        final doc = docs[idx];
                        final data = doc.data();
                        final peerName = FireStoreService.formatDisplayName(
                          data['peerName']?.toString(),
                          fallbackId: data['peerId']?.toString(),
                        );
                        final msg = data['msg']?.toString() ?? '';
                        final type = data['type']?.toString() ?? 'text';
                        final isImage = type == 'image';
                        final bytes = isImage ? _decodeBase64(msg) : null;
                        final ts = data['time'] is Timestamp
                            ? data['time'] as Timestamp
                            : null;

                        return GlassCard(
                          padding: EdgeInsets.all(context.responsiveSize(14)),
                          borderRadius: context.responsiveSize(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AuroraAvatar(
                                    radius: context.responsiveSize(15),
                                    fallbackText: peerName,
                                  ),
                                  SizedBox(width: context.responsiveSize(10)),
                                  Expanded(
                                    child: Text(
                                      peerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textPrimaryOf(context),
                                        fontWeight: FontWeight.w700,
                                        fontSize:
                                            context.responsiveFontSize(14),
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.star_rounded,
                                    color: gold,
                                    size: context.responsiveSize(16),
                                  ),
                                  SizedBox(width: context.responsiveSize(6)),
                                  IconButton(
                                    tooltip: 'Unstar',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => FireStoreService.service
                                        .removeStarredEntry(
                                      starId: doc.id,
                                      roomId: data['roomId']?.toString(),
                                      messageId: data['messageId']?.toString(),
                                    ),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: context.responsiveSize(18),
                                      color: AppColors.textMutedOf(context),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: context.responsiveSize(10)),
                              if (isImage && bytes != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    context.responsiveSize(14),
                                  ),
                                  child: Image.memory(
                                    bytes,
                                    height: context.responsiveSize(160),
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else
                                InkWell(
                                  borderRadius: BorderRadius.circular(
                                    context.responsiveSize(10),
                                  ),
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: msg));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Message copied'),
                                      ),
                                    );
                                  },
                                  child: buildLinkifiedText(
                                    text: msg,
                                    linkColor: gold,
                                    context: context,
                                    style: TextStyle(
                                      color: AppColors.textPrimaryOf(context),
                                      fontSize:
                                          context.responsiveFontSize(14.5),
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              SizedBox(height: context.responsiveSize(8)),
                              Row(
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: context.responsiveSize(13),
                                    color: accent,
                                  ),
                                  SizedBox(width: context.responsiveSize(5)),
                                  Text(
                                    _formatDate(ts),
                                    style: TextStyle(
                                      color: AppColors.textMutedOf(context),
                                      fontSize:
                                          context.responsiveFontSize(11.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
