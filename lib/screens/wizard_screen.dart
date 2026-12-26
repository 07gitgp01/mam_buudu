import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/personne.dart';
import '../models/union.dart';
import '../database/personne_repository.dart';
import '../services/arbre_service.dart';
import '../utils/uuid_generator.dart';
import 'person_form_screen.dart';

class WizardScreen extends StatefulWidget {
  const WizardScreen({super.key});

  @override
  State<WizardScreen> createState() => _WizardScreenState();
}

class _WizardScreenState extends State<WizardScreen> {
  final PersonneRepository _personneRepo = PersonneRepository();
  
  int _currentStep = 0;
  bool _isLoading = false;
  
  // Données collectées
  Personne? _moi;
  Personne? _pere;
  Personne? _mere;
  Union? _unionParents;
  List<Personne> _freresSoeurs = [];
  Personne? _conjoint;
  Union? _unionConjoint;
  List<Personne> _enfants = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Assistant de création'),
            Text(
              'Étape ${_currentStep + 1}/5',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stepper(
              currentStep: _currentStep,
              onStepContinue: _nextStep,
              onStepCancel: _previousStep,
              onStepTapped: (step) => setState(() => _currentStep = step),
              controlsBuilder: (context, details) {
                return Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Row(
                    children: [
                      if (_currentStep > 0)
                        TextButton(
                          onPressed: details.onStepCancel,
                          child: const Text('Précédent'),
                        ),
                      const Spacer(),
                      if (_currentStep < 4)
                        ElevatedButton(
                          onPressed: details.onStepContinue,
                          child: const Text('Suivant'),
                        ),
                      if (_currentStep == 4)
                        ElevatedButton(
                          onPressed: _finishWizard,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Terminer'),
                        ),
                    ],
                  ),
                );
              },
              steps: [
                Step(
                  title: const Text('Qui es-tu ?'),
                  content: _buildMoiStep(),
                  isActive: _currentStep >= 0,
                  state: _getStepState(0),
                ),
                Step(
                  title: const Text('Tes parents'),
                  content: _buildParentsStep(),
                  isActive: _currentStep >= 1,
                  state: _getStepState(1),
                ),
                Step(
                  title: const Text('Tes frères et sœurs'),
                  content: _buildFreresSoeursStep(),
                  isActive: _currentStep >= 2,
                  state: _getStepState(2),
                ),
                Step(
                  title: const Text('Ton/Va conjoint(e)'),
                  content: _buildConjointStep(),
                  isActive: _currentStep >= 3,
                  state: _getStepState(3),
                ),
                Step(
                  title: const Text('Tes enfants'),
                  content: _buildEnfantsStep(),
                  isActive: _currentStep >= 4,
                  state: _getStepState(4),
                ),
              ],
            ),
    );
  }

  StepState _getStepState(int step) {
    if (_currentStep > step) return StepState.complete;
    if (_currentStep == step) return StepState.indexed;
    return StepState.disabled;
  }

  Widget _buildMoiStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Commençons par toi ! Qui es-tu ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        if (_moi == null)
          ElevatedButton.icon(
            onPressed: _addMoi,
            icon: const Icon(Icons.person_add),
            label: const Text('Ajouter mes informations'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
          )
        else
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(_moi!.nomComplet),
              subtitle: Text(_moi!.datesAffichage),
              trailing: IconButton(
                icon: const Icon(Icons.edit),
                onPressed: _editMoi,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildParentsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Qui sont tes parents ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Card(
                child: Column(
                  children: [
                    const Icon(Icons.man, size: 48),
                    const Text('Père'),
                    const SizedBox(height: 8),
                    if (_pere == null)
                      ElevatedButton(
                        onPressed: _addPere,
                        child: const Text('Ajouter'),
                      )
                    else
                      Column(
                        children: [
                          Text(_pere!.nomComplet),
                          TextButton(
                            onPressed: _editPere,
                            child: const Text('Modifier'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Card(
                child: Column(
                  children: [
                    const Icon(Icons.woman, size: 48),
                    const Text('Mère'),
                    const SizedBox(height: 8),
                    if (_mere == null)
                      ElevatedButton(
                        onPressed: _addMere,
                        child: const Text('Ajouter'),
                      )
                    else
                      Column(
                        children: [
                          Text(_mere!.nomComplet),
                          TextButton(
                            onPressed: _editMere,
                            child: const Text('Modifier'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFreresSoeursStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'As-tu des frères ou sœurs ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _addFrereSoeur,
          icon: const Icon(Icons.person_add),
          label: const Text('Ajouter un frère/une sœur'),
        ),
        const SizedBox(height: 16),
        ..._freresSoeurs.map((personne) => Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(personne.nomComplet),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => _editFrereSoeur(personne),
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () => _deleteFrereSoeur(personne),
                ),
              ],
            ),
          ),
        )),
      ],
    );
  }

  Widget _buildConjointStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Es-tu en couple ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        if (_conjoint == null)
          ElevatedButton.icon(
            onPressed: _addConjoint,
            icon: const Icon(Icons.favorite),
            label: const Text('Ajouter mon/ma conjoint(e)'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
          )
        else
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.favorite)),
              title: Text(_conjoint!.nomComplet),
              trailing: IconButton(
                icon: const Icon(Icons.edit),
                onPressed: _editConjoint,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEnfantsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'As-tu des enfants ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _addEnfant,
          icon: const Icon(Icons.child_care),
          label: const Text('Ajouter un enfant'),
        ),
        const SizedBox(height: 16),
        ..._enfants.map((personne) => Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.child_care)),
            title: Text(personne.nomComplet),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => _editEnfant(personne),
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () => _deleteEnfant(personne),
                ),
              ],
            ),
          ),
        )),
      ],
    );
  }

  void _nextStep() {
    if (_currentStep < 4) {
      setState(() => _currentStep++);
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  Future<void> _finishWizard() async {
    setState(() => _isLoading = true);
    
    try {
      // Sauvegarder toutes les données
      await _saveAllData();
      
      // Marquer le wizard comme terminé
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('wizard_completed', true);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Arbre généalogique créé avec succès !'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Rediriger vers FamilyNavigation
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// Le formulaire de personne enregistre déjà la personne sur le serveur
  /// et renvoie son id : on la relit depuis le cache.
  Future<Personne?> _lirePersonne(dynamic result) async {
    if (result is Personne) return result;
    if (result is String) return _personneRepo.getById(result);
    return null;
  }

  /// Les personnes sont déjà sur le serveur : il ne reste qu'à créer les unions
  /// (parents et couple) avec leurs enfants.
  Future<void> _saveAllData() async {
    final arbre = ArbreService();

    if (_pere != null && _mere != null) {
      _unionParents = await arbre.creerUnion(Union(
        id: generateUuid(),
        type: 'mariage',
        notes: _moi != null ? 'Parents de ${_moi!.nomComplet}' : null,
        parentIds: [_pere!.id, _mere!.id],
        enfantIds: [
          if (_moi != null) _moi!.id,
          ..._freresSoeurs.map((p) => p.id),
        ],
      ));
    }

    if (_conjoint != null && _moi != null) {
      _unionConjoint = await arbre.creerUnion(Union(
        id: generateUuid(),
        type: 'mariage',
        notes: 'Union de ${_moi!.nomComplet}',
        parentIds: [_moi!.id, _conjoint!.id],
        enfantIds: _enfants.map((p) => p.id).toList(),
      ));
    }
  }

  // Méthodes pour ajouter/modifier les personnes
  Future<void> _addMoi() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PersonFormScreen()),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _moi = p);
    }
  }

  Future<void> _editMoi() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: _moi)),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _moi = p);
    }
  }

  Future<void> _addPere() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PersonFormScreen()),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _pere = p);
    }
  }

  Future<void> _editPere() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: _pere)),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _pere = p);
    }
  }

  Future<void> _addMere() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PersonFormScreen()),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _mere = p);
    }
  }

  Future<void> _editMere() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: _mere)),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _mere = p);
    }
  }

  Future<void> _addFrereSoeur() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PersonFormScreen()),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _freresSoeurs.add(p));
    }
  }

  Future<void> _editFrereSoeur(Personne personne) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: personne)),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      final index = _freresSoeurs.indexOf(personne);
      if (index != -1) {
        setState(() => _freresSoeurs[index] = p);
      }
    }
  }

  void _deleteFrereSoeur(Personne personne) {
    setState(() => _freresSoeurs.remove(personne));
  }

  Future<void> _addConjoint() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PersonFormScreen()),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _conjoint = p);
    }
  }

  Future<void> _editConjoint() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: _conjoint)),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _conjoint = p);
    }
  }

  Future<void> _addEnfant() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PersonFormScreen()),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      setState(() => _enfants.add(p));
    }
  }

  Future<void> _editEnfant(Personne personne) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: personne)),
    );
    final p = await _lirePersonne(result);
    if (p != null) {
      final index = _enfants.indexOf(personne);
      if (index != -1) {
        setState(() => _enfants[index] = p);
      }
    }
  }

  void _deleteEnfant(Personne personne) {
    setState(() => _enfants.remove(personne));
  }
}
