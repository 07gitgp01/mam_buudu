import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/mb_theme.dart';

/// Logo de l'app (« L'étreinte ») en blanc dans une pastille aux couleurs du
/// thème : deux parents dont les bras forment la cour, l'enfant au centre.
class MBLogo extends StatelessWidget {
  final double size;
  const MBLogo({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primary, c.night],
        ),
      ),
      alignment: Alignment.center,
      child: SvgPicture.asset(
        'assets/images/logo_blanc.svg',
        width: size * 0.62,
        height: size * 0.62,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// En-tête des écrans principaux (maquette) : logo, « Mam Buudu » + nom
/// de la section, cloche de notifications et avatar de l'utilisateur.
class MBTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String section;
  final String? userInitials;
  final String? userPhoto;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onBellTap;
  final bool hasUnread;
  final List<Widget> actions;

  const MBTopBar({
    super.key,
    required this.section,
    this.userInitials,
    this.userPhoto,
    this.onAvatarTap,
    this.onBellTap,
    this.hasUnread = false,
    this.actions = const [],
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Material(
      color: c.bgApp,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MBSpace.page),
            child: Row(
              children: [
                // Écran ouvert par-dessus un autre (ex. l'arbre depuis une
                // fiche) : bouton retour à la place du logo.
                if (ModalRoute.of(context)?.canPop ?? false)
                  const BackButton()
                else
                  const MBLogo(),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mam Buudu',
                          style: MBText.h3.copyWith(color: c.primaryDark, height: 1.1)),
                      Text(section.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MBText.overline.copyWith(
                              fontSize: 10, color: MBColors.textSecondary)),
                    ],
                  ),
                ),
                ...actions,
                if (onBellTap != null)
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: onBellTap,
                    icon: Badge(
                      isLabelVisible: hasUnread,
                      backgroundColor: MBColors.terre,
                      smallSize: 8,
                      child: const Icon(Icons.notifications_none_rounded),
                    ),
                  ),
                if (onAvatarTap != null) ...[
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: onAvatarTap,
                    child: MBAvatar(
                      initials: userInitials ?? '?',
                      photo: userPhoto,
                      size: 38,
                      ring: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar rond : photo (URL ou fichier local) sinon initiales.
class MBAvatar extends StatelessWidget {
  final String initials;
  final String? photo;
  final double size;
  final bool ring;
  final Color? ringColor;
  final Color? background;

  const MBAvatar({
    super.key,
    required this.initials,
    this.photo,
    this.size = 44,
    this.ring = false,
    this.ringColor,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    Widget fallback() => Container(
          color: background ?? c.bgMuted,
          alignment: Alignment.center,
          child: Text(
            initials.isEmpty ? '?' : initials,
            style: MBText.title.copyWith(
              color: c.primaryDark,
              fontSize: size * 0.36,
            ),
          ),
        );

    Widget image;
    final p = photo;
    if (p == null || p.isEmpty) {
      image = fallback();
    } else if (p.startsWith('http')) {
      image = CachedNetworkImage(
        imageUrl: p,
        fit: BoxFit.cover,
        placeholder: (_, _) => fallback(),
        errorWidget: (_, _, _) => fallback(),
      );
    } else {
      image = Image.file(File(p), fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback());
    }

    return Container(
      width: size,
      height: size,
      padding: ring ? const EdgeInsets.all(2) : EdgeInsets.zero,
      decoration: ring
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ringColor ?? c.primaryLight, width: 2),
            )
          : null,
      child: ClipOval(child: image),
    );
  }
}

/// Carte blanche arrondie (16 px) à ombre légère, comme les cartes du web.
class MBCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final BorderRadius? radius;
  final Gradient? gradient;
  final Border? border;

  const MBCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(MBSpace.lg),
    this.onTap,
    this.color,
    this.radius,
    this.gradient,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final r = radius ?? BorderRadius.circular(MBRadius.card);
    return Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? MBColors.surface) : null,
        gradient: gradient,
        borderRadius: r,
        border: border,
        boxShadow: MBShadow.xs,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Titre de section avec lien optionnel à droite (« Voir tout »).
class MBSectionHeader extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  const MBSectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Padding(
      padding: const EdgeInsets.only(bottom: MBSpace.md),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: c.primary),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(title, style: MBText.h2)),
          if (trailing != null) trailing!,
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 36),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Tuile de statistique (icône, valeur, libellé) des cartes du haut.
class MBStatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? accent;
  final Color? background;
  final VoidCallback? onTap;

  const MBStatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.accent,
    this.background,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final a = accent ?? c.primary;
    return MBCard(
      onTap: onTap,
      color: background ?? Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: a.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: a),
          ),
          const SizedBox(height: 8),
          FittedBox(child: Text(value, style: MBText.stat.copyWith(color: a))),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MBText.bodySmall.copyWith(fontSize: 11)),
        ],
      ),
    );
  }
}

/// Pastille / badge (« Vivant(e) », « Admin », « Dans 3 jours »).
class MBPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final Color? background;
  final bool dense;

  const MBPill({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.background,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final fg = color ?? c.primaryDark;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: background ?? c.bgMuted,
        borderRadius: BorderRadius.circular(MBRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(label, style: MBText.label.copyWith(color: fg, fontSize: dense ? 10 : 11)),
        ],
      ),
    );
  }
}

/// Raccourci horizontal (« Ajouter un membre », « Partager un souvenir »).
class MBQuickAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? accent;
  final Color? background;

  const MBQuickAction({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.accent,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final a = accent ?? c.primary;
    return SizedBox(
      width: 212,
      child: MBCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: background ?? a.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(MBRadius.lg),
              ),
              child: Icon(icon, color: a, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: MBText.label),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MBText.bodySmall.copyWith(fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// État vide : icône, titre, texte et action principale.
class MBEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const MBEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Padding(
      padding: const EdgeInsets.all(MBSpace.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.bgMuted, shape: BoxShape.circle),
            child: Icon(icon, size: 34, color: c.primary),
          ),
          const SizedBox(height: MBSpace.lg),
          Text(title, textAlign: TextAlign.center, style: MBText.h3),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: MBText.bodySmall),
          if (actionLabel != null) ...[
            const SizedBox(height: MBSpace.lg),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bloc gris animé pour les chargements (squelettes du web).
class MBSkeleton extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;
  const MBSkeleton({super.key, required this.height, this.width, this.radius = MBRadius.card});

  @override
  State<MBSkeleton> createState() => _MBSkeletonState();
}

class _MBSkeletonState extends State<MBSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: context.mb.bgMuted,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Carte de section d'un formulaire : pastille d'icône, titre,
/// sous-titre facultatif, puis les champs.
class MBFormSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  const MBFormSection({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.bgMuted,
                  borderRadius: BorderRadius.circular(MBRadius.md),
                ),
                child: Icon(icon, color: c.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: MBText.h3),
                    if (subtitle != null) Text(subtitle!, style: MBText.bodySmall),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (children.isNotEmpty) ...[const SizedBox(height: MBSpace.lg), ...children],
        ],
      ),
    );
  }
}
