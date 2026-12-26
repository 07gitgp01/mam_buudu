import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/date_partielle.dart';
import '../theme/mb_theme.dart';

/// Saisie d'une date facultative et partielle, en un seul coup d'œil :
/// Jour · Mois · Année, chacun pouvant rester vide.
///
/// Tous les cas sont acceptés : aucune date, année seule, mois et année,
/// ou date complète. Seule l'année est indispensable dès qu'on précise un
/// mois ou un jour (l'API enregistre YYYY, YYYY-MM ou YYYY-MM-DD).
class DatePartiellePicker extends StatefulWidget {
  final DatePartielle? initialValue;
  final ValueChanged<DatePartielle?> onChanged;

  /// Libellé affiché au-dessus des champs (« Date de naissance »).
  final String? hintText;

  /// Vrai quand l'année est obligatoire (un événement, par exemple).
  final bool requis;

  const DatePartiellePicker({
    super.key,
    this.initialValue,
    required this.onChanged,
    this.hintText,
    this.requis = false,
  });

  @override
  State<DatePartiellePicker> createState() => _DatePartiellePickerState();
}

class _DatePartiellePickerState extends State<DatePartiellePicker> {
  static const _mois = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  // Abréviations usuelles, pour le champ fermé.
  static const _moisCourt = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

  late final TextEditingController _annee = TextEditingController(
    text: widget.initialValue?.annee.toString() ?? '',
  );
  int? _moisChoisi;
  int? _jour;

  @override
  void initState() {
    super.initState();
    _moisChoisi = widget.initialValue?.mois;
    _jour = widget.initialValue?.jour;
  }

  @override
  void dispose() {
    _annee.dispose();
    super.dispose();
  }

  int? get _anneeValide {
    final a = int.tryParse(_annee.text.trim());
    if (a == null || a < 1000 || a > DateTime.now().year + 1) return null;
    return a;
  }

  int _joursDansMois(int mois, int? annee) =>
      DateTime(annee ?? 2000, mois + 1, 0).day; // 2000 : bissextile, 29 février permis

  void _emit() {
    final a = _anneeValide;
    if (_moisChoisi == null) _jour = null;
    if (_jour != null && _moisChoisi != null && _jour! > _joursDansMois(_moisChoisi!, a)) {
      _jour = null;
    }
    widget.onChanged(a == null ? null : DatePartielle(annee: a, mois: _moisChoisi, jour: _jour));
  }

  void _effacer() {
    setState(() {
      _annee.clear();
      _moisChoisi = null;
      _jour = null;
    });
    widget.onChanged(null);
  }

  String? get _aide {
    final texte = _annee.text.trim();
    if (texte.isNotEmpty && _anneeValide == null) {
      return 'Année invalide (ex. 1955)';
    }
    if (texte.isEmpty && (_moisChoisi != null || _jour != null)) {
      return "Ajoutez l'année pour enregistrer le jour et le mois";
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final vide = _annee.text.isEmpty && _moisChoisi == null && _jour == null;
    final nbJours = _moisChoisi == null ? 31 : _joursDansMois(_moisChoisi!, _anneeValide);
    final aide = _aide;

    InputDecoration deco(String label) => InputDecoration(
      labelText: label,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.hintText ?? 'Date', style: MBText.title)),
            Text(widget.requis ? 'Au moins l\'année' : 'Facultatif', style: MBText.bodySmall),
            if (!vide)
              TextButton(
                onPressed: _effacer,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.only(left: 8),
                ),
                child: const Text('Effacer'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int?>(
                initialValue: _jour,
                key: ValueKey('jour-$_jour-$_moisChoisi'),
                isExpanded: true,
                decoration: deco('Jour'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  for (var j = 1; j <= nbJours; j++) DropdownMenuItem(value: j, child: Text('$j')),
                ],
                onChanged: _moisChoisi == null
                    ? null
                    : (v) {
                        setState(() => _jour = v);
                        _emit();
                      },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 5,
              child: DropdownButtonFormField<int?>(
                initialValue: _moisChoisi,
                key: ValueKey('mois-$_moisChoisi'),
                isExpanded: true,
                decoration: deco('Mois'),
                selectedItemBuilder: (_) => [
                  const Text('—'),
                  for (var m = 1; m <= 12; m++) Text(_moisCourt[m - 1]),
                ],
                items: [
                  const DropdownMenuItem(value: null, child: Text('—')),
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(value: m, child: Text(_mois[m - 1])),
                ],
                onChanged: (v) {
                  setState(() => _moisChoisi = v);
                  _emit();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: TextField(
                controller: _annee,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: deco('Année').copyWith(hintText: 'ex. 1955'),
                onChanged: (_) {
                  setState(() {});
                  _emit();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          aide ??
              (widget.requis
                  ? 'Le jour et le mois sont facultatifs.'
                  : 'Laissez vide si elle est inconnue, ou indiquez seulement l\'année.'),
          style: MBText.bodySmall.copyWith(
            fontSize: 11,
            color: aide != null ? MBColors.terre : MBColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
