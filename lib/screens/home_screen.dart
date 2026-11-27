import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/event_model.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/pdf_receipt_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ask_ai_chat_sheet.dart';
import '../widgets/event_card.dart';
import '../widgets/realtime_ml_prediction_card.dart';
import 'create_event_screen.dart';
import 'profile_settings_screen.dart';
import 'security_settings_screen.dart';

enum _HomeMenuItem { profileSettings, securitySettings, signOut }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onNavigateTab});

  final void Function(int index)? onNavigateTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _eventPageSize = 3;
  static const _categories = [
    'FC Mobile',
    'EA Sports',
    'Cricket',
    'Football',
    'Badminton',
    'Chess',
    'Carrom',
  ];

  String _searchQuery = '';
  String _selectedCategory = 'All';
  final List<EventModel> _events = [];
  List<DocumentSnapshot?> _pageDocumentHistory = [null];
  int _currentPage = 1;
  bool _isLoadingEvents = false;
  Object? _eventLoadError;
  final EventService _eventService = EventService();

  @override
  void initState() {
    super.initState();
    _loadPage(pageNumber: 1, startAfterDocument: null);
  }

  Future<void> _loadPage({
    required int pageNumber,
    required DocumentSnapshot? startAfterDocument,
  }) async {
    if (_isLoadingEvents) return;
    setState(() {
      _isLoadingEvents = true;
      _eventLoadError = null;
    });

    try {
      final page = await _eventService.getPaginatedEvents(
        startAfterDocument: startAfterDocument,
        limit: _eventPageSize,
      );
      if (!mounted) return;
      setState(() {
        _events
          ..clear()
          ..addAll(page);
        _currentPage = pageNumber;

        _pageDocumentHistory = _pageDocumentHistory.take(pageNumber).toList();
        if (page.length == _eventPageSize) {
          final nextPageDocument = page.last.documentSnapshot;
          if (nextPageDocument != null) {
            _pageDocumentHistory.add(nextPageDocument);
          }
        }
      });
    } catch (error) {
      if (mounted) setState(() => _eventLoadError = error);
    } finally {
      if (mounted) setState(() => _isLoadingEvents = false);
    }
  }

  Future<void> _goToPreviousPage() async {
    if (_currentPage <= 1 || _isLoadingEvents) return;
    await _loadPage(
      pageNumber: _currentPage - 1,
      startAfterDocument: _pageDocumentHistory[_currentPage - 2],
    );
  }

  Future<void> _goToNextPage() async {
    if (_isLoadingEvents || _events.length < _eventPageSize) return;
    final nextPageNumber = _currentPage + 1;
    await _loadPage(
      pageNumber: nextPageNumber,
      startAfterDocument: _pageDocumentHistory[_currentPage],
    );
  }

  void _showCommentsBottomSheet(
    BuildContext context,
    String eventId,
    String currentStudentId,
  ) {
    final commentController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          top: 16,
          left: 16,
          right: 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Comments',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('events')
                    .doc(eventId)
                    .collection('comments')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = snapshot.data!.docs;
                  if (docs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No comments yet.'),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      var data = docs[index].data() as Map<String, dynamic>;
                      return ListTile(
                        dense: true,
                        title: Text(
                          data['studentId'] ?? 'Student',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(data['text'] ?? ''),
                        trailing: data['studentId'] == currentStudentId
                            ? IconButton(
                                tooltip: 'Delete comment',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => EventService().deleteComment(
                                  eventId,
                                  docs[index].id,
                                ),
                              )
                            : null,
                      );
                    },
                  );
                },
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: commentController,
                    decoration: const InputDecoration(
                      hintText: 'Add a comment...',
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () async {
                    if (commentController.text.trim().isNotEmpty) {
                      await EventService().addComment(
                        eventId: eventId,
                        studentId: currentStudentId,
                        text: commentController.text.trim(),
                      );
                      commentController.clear();
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showParticipantsBottomSheet(BuildContext context, String eventId) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('events')
              .doc(eventId)
              .collection('registrations')
              .snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const Center(
                child: Text('No participants registered yet.'),
              );
            }
            return ListView.builder(
              itemCount: docs.length,
              itemBuilder: (context, i) {
                var data = docs[i].data() as Map<String, dynamic>;
                return ListTile(
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: Text('Student ID: ${data['studentId']}'),
                  subtitle: Text('Dept: ${data['department']}'),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final authService = AuthService();
    final eventService = _eventService;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Sports'),
        actions: [
          PopupMenuButton<_HomeMenuItem>(
            tooltip: 'Account settings',
            onSelected: (item) {
              if (item == _HomeMenuItem.signOut) {
                authService.confirmAndSignOut(context);
                return;
              }
              if (widget.onNavigateTab != null) {
                switch (item) {
                  case _HomeMenuItem.profileSettings:
                    widget.onNavigateTab!(1);
                    return;
                  case _HomeMenuItem.securitySettings:
                    widget.onNavigateTab!(2);
                    return;
                  case _HomeMenuItem.signOut:
                    return;
                }
              }
              final screen = switch (item) {
                _HomeMenuItem.profileSettings => const ProfileSettingsScreen(),
                _HomeMenuItem.securitySettings =>
                  const SecuritySettingsScreen(),
                _HomeMenuItem.signOut => null,
              };
              if (screen != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => screen),
                );
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _HomeMenuItem.profileSettings,
                child: Row(
                  children: [
                    Icon(Icons.person_outline),
                    SizedBox(width: 12),
                    Text('Profile Settings'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _HomeMenuItem.securitySettings,
                child: Row(
                  children: [
                    Icon(Icons.lock_outline),
                    SizedBox(width: 12),
                    Text('Security Settings'),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: _HomeMenuItem.signOut,
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Log Out', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Ask AI',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AskAiChatSheet()),
              );
            },
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout),
            onPressed: () => authService.confirmAndSignOut(context),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 60),
        child: FloatingActionButton.extended(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreateEventScreen()),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Create Event'),
        ),
      ).animate().scale(delay: 250.ms, duration: 400.ms, curve: Curves.easeOutBack),
      body: user == null
          ? const Center(child: Text('No User Found'))
          : FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .get(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || !snapshot.data!.exists) {
                  return const Center(child: Text('User Profile Not Found'));
                }

                var userData = snapshot.data!.data() as Map<String, dynamic>;

                return Column(
                  children: [
                    Card(
                      margin: const EdgeInsets.fromLTRB(
                        AppSpacing.base,
                        AppSpacing.sm,
                        AppSpacing.base,
                        AppSpacing.md,
                      ),
                      color: AppColors.primaryContainer.withValues(alpha: 0.6),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.roundedLg,
                        side: BorderSide(
                          color: AppColors.primary.withValues(alpha: 0.15),
                          width: 1,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.base,
                          vertical: AppSpacing.xs,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                          foregroundColor: AppColors.primary,
                          backgroundImage: (userData['photoUrl'] != null &&
                                  (userData['photoUrl'] as String).isNotEmpty)
                              ? NetworkImage(userData['photoUrl'] as String)
                              : null,
                          child: (userData['photoUrl'] == null ||
                                  (userData['photoUrl'] as String).isEmpty)
                              ? Text(
                                  ((userData['name'] as String?)?.isNotEmpty == true
                                          ? (userData['name'] as String)[0]
                                          : (userData['studentId'] as String?)?.isNotEmpty == true
                                              ? (userData['studentId'] as String)[0]
                                              : 'U')
                                      .toUpperCase(),
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                )
                              : null,
                        ),
                        title: Text(
                          (userData['name'] as String?)?.trim().isNotEmpty == true
                              ? 'Welcome, ${userData['name']}'
                              : (userData['username'] as String?)?.trim().isNotEmpty == true
                                  ? 'Welcome, @${userData['username']}'
                                  : 'Welcome, ${userData['studentId']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          (userData['username'] as String?)?.trim().isNotEmpty == true &&
                                  (userData['name'] as String?)?.trim().isNotEmpty == true
                              ? '@${userData['username']} • Dept: ${userData['department']}'
                              : 'Dept: ${userData['department']}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                        trailing: widget.onNavigateTab != null
                            ? IconButton(
                                tooltip: 'View Profile',
                                icon: const Icon(Icons.arrow_forward_ios, size: 16),
                                onPressed: () => widget.onNavigateTab!(1),
                              )
                            : null,
                      ),
                    )
                        .animate()
                        .fadeIn(duration: 400.ms, curve: Curves.easeOutCubic)
                        .slideY(begin: -0.08, end: 0, curve: Curves.easeOutCubic),
                    const RealtimeMLPredictionCard(),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          if (_isLoadingEvents && _events.isEmpty) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final events = _events;
                          final query = _searchQuery.trim().toLowerCase();
                          final filteredEvents = events.where((event) {
                            final matchesCategory =
                                _selectedCategory == 'All' ||
                                event.category == _selectedCategory;
                            final matchesQuery =
                                query.isEmpty ||
                                event.title.toLowerCase().contains(query) ||
                                event.description.toLowerCase().contains(query);
                            return matchesCategory && matchesQuery;
                          }).toList();

                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.base,
                                  0,
                                  AppSpacing.base,
                                  AppSpacing.sm,
                                ),
                                child: TextField(
                                  onChanged: (value) =>
                                      setState(() => _searchQuery = value),
                                  decoration: InputDecoration(
                                    hintText: 'Search sports events...',
                                    prefixIcon: const Icon(Icons.search, size: 20),
                                    suffixIcon: _searchQuery.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'Clear search',
                                            onPressed: () => setState(
                                              () => _searchQuery = '',
                                            ),
                                            icon: const Icon(Icons.clear, size: 18),
                                          ),
                                    isDense: true,
                                  ),
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 100.ms, duration: 350.ms)
                                  .slideY(begin: 0.05, end: 0),
                              SizedBox(
                                height: 44,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.base,
                                  ),
                                  children: ['All', ..._categories].map((
                                    category,
                                  ) {
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(category),
                                        selected: _selectedCategory == category,
                                        onSelected: (_) => setState(
                                          () => _selectedCategory = category,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 150.ms, duration: 350.ms),
                              const SizedBox(height: AppSpacing.xs),
                              Expanded(
                                child: filteredEvents.isEmpty
                                    ? Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.sports_outlined,
                                              size: 56,
                                              color: AppColors.textMuted
                                                  .withValues(alpha: 0.6),
                                            ),
                                            const SizedBox(height: AppSpacing.md),
                                            Text(
                                              _eventLoadError != null
                                                  ? 'Could not load events.'
                                                  : events.isEmpty
                                                  ? 'No active sports events found.'
                                                  : 'No events match your search.',
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                            if (_eventLoadError != null) ...[
                                              const SizedBox(height: AppSpacing.sm),
                                              TextButton.icon(
                                                onPressed: () => _loadPage(
                                                  pageNumber: _currentPage,
                                                  startAfterDocument:
                                                      _pageDocumentHistory[_currentPage -
                                                          1],
                                                ),
                                                icon: const Icon(Icons.refresh),
                                                label: const Text('Retry'),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ).animate().fadeIn(duration: 350.ms)
                                    : ListView.builder(
                                        itemCount: filteredEvents.length,
                                        itemBuilder: (context, index) {
                                          final event = filteredEvents[index];
                                          return EventCard(
                                            event: event,
                                            userId: user.uid,
                                            eventService: eventService,
                                            onRegister: () async {
                                              final outcome = await eventService.registerForEvent(
                                                eventId: event.id,
                                                userId: user.uid,
                                                studentId: userData['studentId'] ?? '',
                                                department: userData['department'] ?? '',
                                                userName: (userData['name'] as String?)?.isNotEmpty == true
                                                    ? userData['name']
                                                    : (userData['username'] as String?)?.isNotEmpty == true
                                                        ? userData['username']
                                                        : null,
                                                userEmail: user.email ?? userData['emailOrPhone'],
                                                eventTitle: event.title,
                                                eventCategory: event.category,
                                                eventDate: event.eventDate,
                                              );
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(outcome.message),
                                                    action: SnackBarAction(
                                                      label: 'PDF Receipt',
                                                      onPressed: () {
                                                        PdfReceiptService().downloadAndOpenReceipt(
                                                          context: context,
                                                          receipt: outcome.receipt,
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                            onParticipants: () =>
                                                _showParticipantsBottomSheet(
                                                  context,
                                                  event.id,
                                                ),
                                            onComments: () =>
                                                _showCommentsBottomSheet(
                                                  context,
                                                  event.id,
                                                  userData['studentId'],
                                                ),
                                            onChanged: () => _loadPage(
                                              pageNumber: _currentPage,
                                              startAfterDocument:
                                                  _pageDocumentHistory[_currentPage -
                                                      1],
                                            ),
                                          )
                                              .animate(
                                                delay: (index * 75).ms,
                                              )
                                              .fadeIn(
                                                duration: 400.ms,
                                                curve: Curves.easeOutCubic,
                                              )
                                              .slideY(
                                                begin: 0.08,
                                                end: 0,
                                                duration: 400.ms,
                                                curve: Curves.easeOutCubic,
                                              );
                                        },
                                      ),
                              ),
                              if (_eventLoadError != null && events.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    'Could not load page: $_eventLoadError',
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.base,
                                  AppSpacing.xs,
                                  AppSpacing.base,
                                  AppSpacing.sm,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: AppSpacing.xs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: AppRadius.roundedMd,
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      OutlinedButton(
                                        onPressed:
                                            _currentPage == 1 || _isLoadingEvents
                                            ? null
                                            : _goToPreviousPage,
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.md,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.chevron_left, size: 18),
                                            SizedBox(width: 4),
                                            Text('Prev'),
                                          ],
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Page $_currentPage',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if (_isLoadingEvents) ...[
                                            const SizedBox(width: AppSpacing.sm),
                                            const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      OutlinedButton(
                                        onPressed:
                                            _events.length < _eventPageSize ||
                                                _isLoadingEvents
                                            ? null
                                            : _goToNextPage,
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.md,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text('Next'),
                                            SizedBox(width: 4),
                                            Icon(Icons.chevron_right, size: 18),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
