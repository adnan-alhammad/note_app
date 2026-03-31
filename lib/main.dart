import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const NotesApp());
}

class NotesApp extends StatelessWidget {
  const NotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Simple Notes',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3D6DCC)),
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        useMaterial3: true,
      ),
      home: const NotesPage(),
    );
  }
}

class Note {
  final String title;
  final String content;
  final bool isPinned;

  Note({required this.title, required this.content, this.isPinned = false});

  Map<String, dynamic> toMap() {
    return {'title': title, 'content': content, 'isPinned': isPinned};
  }

  factory Note.fromMap(Map<String, dynamic> map) {
    return Note(
      title: map['title'] ?? '',
      content: map['content'] ?? '',
      isPinned: map['isPinned'] == true,
    );
  }
}

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  final List<Note> _notes = [];
  int? _editingIndex;
  bool _isLoading = true;

  static const String _storageKey = 'my_notes';

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = prefs.getStringList(_storageKey) ?? [];

    final loadedNotes = savedData
        .map((item) => Note.fromMap(jsonDecode(item) as Map<String, dynamic>))
        .toList();

    bool foundPinned = false;
    bool hadExtraPinned = false;
    final fixedNotes = <Note>[];
    for (final note in loadedNotes) {
      if (note.isPinned && !foundPinned) {
        foundPinned = true;
        fixedNotes.add(note);
      } else {
        if (note.isPinned) {
          hadExtraPinned = true;
        }
        fixedNotes.add(Note(title: note.title, content: note.content));
      }
    }

    setState(() {
      _notes.clear();
      _notes.addAll(fixedNotes);
      _isLoading = false;
    });

    if (hadExtraPinned) {
      await _saveNotesToStorage();
    }
  }

  Future<void> _saveNotesToStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final data = _notes.map((note) => jsonEncode(note.toMap())).toList();
    await prefs.setStringList(_storageKey, data);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _clearForm() {
    setState(() {
      _titleController.clear();
      _contentController.clear();
      _editingIndex = null;
    });
  }

  Future<void> _saveNote() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty || content.isEmpty) {
      _showMessage('Please enter both title and content.');
      return;
    }

    final bool isEditing = _editingIndex != null;

    setState(() {
      final bool pinValue = isEditing ? _notes[_editingIndex!].isPinned : false;
      final newNote = Note(title: title, content: content, isPinned: pinValue);

      if (isEditing) {
        _notes[_editingIndex!] = newNote;
      } else {
        _notes.insert(0, newNote);
      }
    });

    await _saveNotesToStorage();
    _clearForm();

    if (isEditing) {
      _showMessage('Note updated.');
    } else {
      _showMessage('Note added.');
    }
  }

  void _startEditing(int index) {
    final note = _notes[index];
    setState(() {
      _editingIndex = index;
      _titleController.text = note.title;
      _contentController.text = note.content;
    });
  }

  Future<void> _togglePin(int index) async {
    final wasPinned = _notes[index].isPinned;

    setState(() {
      for (int i = 0; i < _notes.length; i++) {
        final note = _notes[i];

        final bool shouldPinThis = i == index ? !wasPinned : false;
        _notes[i] = Note(
          title: note.title,
          content: note.content,
          isPinned: shouldPinThis,
        );
      }
    });

    await _saveNotesToStorage();
    _showMessage(wasPinned ? 'Note unpinned.' : 'Note pinned.');
  }

  Future<void> _deleteNote(int index) async {
    setState(() {
      _notes.removeAt(index);

      if (_editingIndex == index) {
        _editingIndex = null;
        _titleController.clear();
        _contentController.clear();
      } else if (_editingIndex != null && index < _editingIndex!) {
        _editingIndex = _editingIndex! - 1;
      }
    });

    await _saveNotesToStorage();
    _showMessage('Note deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final noteEntries = _notes.asMap().entries.toList()
      ..sort((a, b) {
        if (a.value.isPinned == b.value.isPinned) {
          return a.key.compareTo(b.key);
        }
        return a.value.isPinned ? -1 : 1;
      });

    return Scaffold(
      appBar: AppBar(title: const Text('My Notes'), centerTitle: false),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFormCard(),
                  const SizedBox(height: 20),
                  Text(
                    'All Notes (${_notes.length})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_notes.isEmpty)
                    _buildEmptyState()
                  else
                    ListView.separated(
                      itemCount: noteEntries.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final entry = noteEntries[index];
                        return _buildNoteCard(entry.value, entry.key);
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: 'Title',
              hintText: 'Write note title',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _contentController,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Content',
              hintText: 'Write your note here',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _saveNote,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _editingIndex == null ? 'Add Note' : 'Update Note',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (_editingIndex != null)
                OutlinedButton(
                  onPressed: _clearForm,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Text(
        'No notes yet. Add your first note above.',
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildNoteCard(Note note, int index) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  note.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: note.isPinned ? 'Unpin' : 'Pin',
                onPressed: () => _togglePin(index),
                icon: Icon(
                  note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  color: note.isPinned ? const Color(0xFFCC9A06) : null,
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: () => _startEditing(index),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => _deleteNote(index),
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ],
          ),
          if (note.isPinned)
            const Text(
              'Pinned',
              style: TextStyle(
                color: Color(0xFFB28400),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          if (note.isPinned) const SizedBox(height: 6),
          const SizedBox(height: 6),
          Text(
            note.content,
            style: const TextStyle(fontSize: 14, color: Color(0xFF474B57)),
          ),
        ],
      ),
    );
  }
}
