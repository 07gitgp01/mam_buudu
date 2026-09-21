import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../theme/family_connect_theme.dart';
import '../models/timeline_event.dart';
import '../services/timeline_service.dart';

/// Carte d'événement pour la timeline
class TimelineEventCard extends StatefulWidget {
  final TimelineEvent event;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Function(String)? onReact;
  final Function(String)? onComment;
  final bool showActions;

  const TimelineEventCard({
    super.key,
    required this.event,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onReact,
    this.onComment,
    this.showActions = true,
  });

  @override
  State<TimelineEventCard> createState() => _TimelineEventCardState();
}

class _TimelineEventCardState extends State<TimelineEventCard>
    with TickerProviderStateMixin {
  late AnimationController _slideController;
  late AnimationController _scaleController;
  late Animation<double> _slideAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    
    _slideAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOut),
    );

    _slideController.forward();
    _scaleController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final eventColor = widget.event.color ?? widget.event.defaultColor;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return AnimatedBuilder(
      animation: _slideAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - _slideAnimation.value)),
          child: Transform.scale(
            scale: _scaleAnimation.value,
            child: GestureDetector(
              onTap: widget.onTap,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: FamilyConnectTheme.radiusXl,
                  boxShadow: FamilyConnectTheme.shadowSm,
                  border: Border(left: BorderSide(color: eventColor, width: 4)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(eventColor, onSurface),

                    if (widget.event.mediaUrls.isNotEmpty) _buildMediaSection(),

                    _buildContent(eventColor, onSurface),

                    if (widget.showActions) _buildSocialActions(onSurface),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(Color eventColor, Color onSurface) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: eventColor, shape: BoxShape.circle),
            child: Icon(
              _getIconData(widget.event.icon ?? widget.event.defaultIcon),
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.event.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: FamilyConnectTheme.bodyLarge.copyWith(
                color: onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Pastille compacte réutilisée pour date / personne / importance —
  /// dans un `Wrap` pour ne jamais déborder, quelle que soit la longueur du texte.
  Widget _metaChip(BuildContext context, IconData icon, String label, Color color, {bool filled = false}) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.14) : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: FamilyConnectTheme.radiusFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: filled ? color : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: FamilyConnectTheme.caption.copyWith(
                color: filled ? color : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                fontWeight: filled ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({Color color, String label}) _importanceStyle() {
    switch (widget.event.importance) {
      case TimelineEventImportance.low:
        return (color: Colors.grey, label: 'Faible');
      case TimelineEventImportance.medium:
        return (color: FamilyConnectTheme.secondaryColor, label: 'Moyenne');
      case TimelineEventImportance.high:
        return (color: FamilyConnectTheme.warningColor, label: 'Haute');
      case TimelineEventImportance.critical:
        return (color: FamilyConnectTheme.errorColor, label: 'Critique');
    }
  }

  Widget _buildMediaSection() {
    return Container(
      height: 200,
      child: PageView.builder(
        itemCount: widget.event.mediaUrls.length,
        itemBuilder: (context, index) {
          final mediaUrl = widget.event.mediaUrls[index];
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).colorScheme.surfaceVariant,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildMediaWidget(mediaUrl),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMediaWidget(String mediaUrl) {
    if (mediaUrl.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: mediaUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          color: Theme.of(context).colorScheme.surfaceVariant,
          child: const Center(
            child: CircularProgressIndicator(),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: Theme.of(context).colorScheme.surfaceVariant,
          child: Icon(
            Icons.broken_image,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    } else {
      return Image.file(
        File(mediaUrl),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Theme.of(context).colorScheme.surfaceVariant,
            child: Icon(
              Icons.broken_image,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          );
        },
      );
    }
  }

  Widget _buildContent(Color eventColor, Color onSurface) {
    final importance = _importanceStyle();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date / personne concernée / importance — en Wrap pour ne jamais déborder
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _metaChip(context, Icons.calendar_today, _formatDate(widget.event.eventDate), eventColor),
              if (widget.event.location != null)
                _metaChip(context, Icons.person, widget.event.location!, eventColor),
              if (widget.event.importance != TimelineEventImportance.medium)
                _metaChip(context, Icons.priority_high, importance.label, importance.color, filled: true),
            ],
          ),

          const SizedBox(height: 10),

          // Description
          if (widget.event.description.isNotEmpty)
            Text(
              widget.event.description,
              style: FamilyConnectTheme.bodyMedium.copyWith(
                color: onSurface.withValues(alpha: 0.85),
                height: 1.4,
              ),
            ),

          const SizedBox(height: 12),

          // Tags
          if (widget.event.tags.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: widget.event.tags.map((tag) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.event.color?.withValues(alpha: 0.1) ?? 
                           widget.event.defaultColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '#$tag',
                    style: FamilyConnectTheme.bodySmall.copyWith(
                      color: widget.event.color ?? widget.event.defaultColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }).toList(),
            ),
          
          const SizedBox(height: 12),
          
          // Participants
          if (widget.event.participantIds.isNotEmpty)
            Row(
              children: [
                Icon(
                  Icons.people,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 4),
                Text(
                  '${widget.event.participantIds.length} participant${widget.event.participantIds.length > 1 ? 's' : ''}',
                  style: FamilyConnectTheme.bodySmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSocialActions(Color onSurface) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _showReactionsSheet(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: widget.event.reactions.isNotEmpty
                    ? FamilyConnectTheme.accentColor.withValues(alpha: 0.12)
                    : onSurface.withValues(alpha: 0.05),
                borderRadius: FamilyConnectTheme.radiusFull,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.event.reactions.isNotEmpty) ...[
                    Text(_getTopReactionEmojis(), style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 4),
                  ] else
                    Icon(Icons.favorite_rounded, size: 15, color: onSurface.withValues(alpha: 0.5)),
                  const SizedBox(width: 4),
                  Text(
                    widget.event.reactions.length.toString(),
                    style: FamilyConnectTheme.caption.copyWith(
                      color: widget.event.reactions.isNotEmpty
                          ? FamilyConnectTheme.accentColor
                          : onSurface.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 8),

          GestureDetector(
            onTap: () => widget.onComment?.call(widget.event.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: widget.event.comments.isNotEmpty
                    ? FamilyConnectTheme.secondaryColor.withValues(alpha: 0.12)
                    : onSurface.withValues(alpha: 0.05),
                borderRadius: FamilyConnectTheme.radiusFull,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chat_bubble_rounded,
                    size: 15,
                    color: widget.event.comments.isNotEmpty
                        ? FamilyConnectTheme.secondaryColor
                        : onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.event.comments.length.toString(),
                    style: FamilyConnectTheme.caption.copyWith(
                      color: widget.event.comments.isNotEmpty
                          ? FamilyConnectTheme.secondaryColor
                          : onSurface.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const Spacer(),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: onSurface.withValues(alpha: 0.05),
              borderRadius: FamilyConnectTheme.radiusFull,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.visibility_outlined, size: 15, color: onSurface.withValues(alpha: 0.5)),
                const SizedBox(width: 4),
                Text(
                  widget.event.viewCount.toString(),
                  style: FamilyConnectTheme.caption.copyWith(
                    color: onSurface.withValues(alpha: 0.55),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          if (widget.onEdit != null || widget.onDelete != null) ...[
            const SizedBox(width: 4),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                size: 20,
                color: onSurface.withValues(alpha: 0.5),
              ),
              itemBuilder: (context) => [
                if (widget.onEdit != null)
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(Icons.edit, size: 16),
                        const SizedBox(width: 8),
                        Text('Modifier'),
                      ],
                    ),
                  ),
                if (widget.onDelete != null)
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(Icons.delete, size: 16, color: Colors.red),
                        const SizedBox(width: 8),
                        Text('Supprimer', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
              ],
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    widget.onEdit?.call();
                    break;
                  case 'delete':
                    widget.onDelete?.call();
                    break;
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  void _showReactionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                  const Expanded(
                    child: Text(
                      'Réagir',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            
            // Réactions disponibles
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                children: _getAvailableReactions().map((emoji) {
                  return GestureDetector(
                    onTap: () {
                      widget.onReact?.call(widget.event.id);
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceVariant,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 32),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  String _getTopReactionEmojis() {
    if (widget.event.reactions.isEmpty) return '';
    
    // Compter les réactions par emoji
    final reactionCounts = <String, int>{};
    for (final reaction in widget.event.reactions) {
      reactionCounts[reaction.emoji] = (reactionCounts[reaction.emoji] ?? 0) + 1;
    }
    
    // Trier par nombre et prendre les 3 premiers
    final sortedReactions = reactionCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return sortedReactions
        .take(3)
        .map((e) => e.key)
        .join('');
  }

  List<String> _getAvailableReactions() {
    return ['\u2764\ufe0f', '\ud83d\ude0d', '\ud83d\ude02', '\ud83d\ude2e', '\ud83d\ude22', '\ud83d\ude0a', '\ud83d\udd25', '\ud83c\udf89', '\ud83c\udf1f', '\ud83d\udc4d', '\ud83d\udc4e', '\ud83d\ude4c', '\ud83d\udcaa', '\ud83e\udd1d', '\ud83d\ude4f'];
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'baby_carriage': return Icons.child_care;
      case 'favorite': return Icons.favorite;
      case 'peace': return Icons.self_improvement;
      case 'cake': return Icons.cake;
      case 'school': return Icons.school;
      case 'work': return Icons.work;
      case 'flight': return Icons.flight;
      case 'emoji_events': return Icons.emoji_events;
      case 'groups': return Icons.groups;
      case 'event': return Icons.event;
      default: return Icons.event;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      return 'Aujourd\'hui';
    } else if (difference.inDays == 1) {
      return 'Hier';
    } else if (difference.inDays < 7) {
      return 'Il y a ${difference.inDays} jours';
    } else if (difference.inDays < 30) {
      return 'Il y a ${difference.inDays ~/ 7} semaines';
    } else if (difference.inDays < 365) {
      return 'Il y a ${difference.inDays ~/ 30} mois';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    _scaleController.dispose();
    super.dispose();
  }
}

/// Filtre de timeline
class TimelineFilterChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const TimelineFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<TimelineFilterChip> createState() => _TimelineFilterChipState();
}

class _TimelineFilterChipState extends State<TimelineFilterChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: widget.isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.surfaceVariant,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: widget.isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                widget.label,
                style: FamilyConnectTheme.bodySmall.copyWith(
                  color: widget.isSelected
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: widget.isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

/// Indicateur de chargement pour la timeline
class TimelineLoadingIndicator extends StatefulWidget {
  const TimelineLoadingIndicator({super.key});

  @override
  State<TimelineLoadingIndicator> createState() => _TimelineLoadingIndicatorState();
}

class _TimelineLoadingIndicatorState extends State<TimelineLoadingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.repeat(reverse: true);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      FamilyConnectTheme.primaryColor.withValues(alpha: _animation.value),
                      FamilyConnectTheme.secondaryColor.withValues(alpha: _animation.value),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.timeline,
                  color: Colors.white,
                  size: 30,
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Chargement de la timeline...',
            style: FamilyConnectTheme.bodyMedium.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
