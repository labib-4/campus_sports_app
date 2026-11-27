import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/event_model.dart';
import '../screens/event_map_screen.dart';
import '../services/event_service.dart';
import '../services/pdf_receipt_service.dart';
import '../theme/app_theme.dart';
import 'event_card_interactions.dart';
import 'youtube_player_widget.dart';

class EventCard extends StatefulWidget {
  const EventCard({
    required this.event,
    required this.userId,
    required this.eventService,
    required this.onRegister,
    required this.onParticipants,
    required this.onComments,
    required this.onChanged,
    super.key,
  });

  final EventModel event;
  final String userId;
  final EventService eventService;
  final VoidCallback onRegister;
  final VoidCallback onParticipants;
  final VoidCallback onComments;
  final VoidCallback onChanged;

  @override
  State<EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<EventCard> {
  static const _categories = [
    'Cricket',
    'Football',
    'Badminton',
    'Chess',
    'Carrom',
    'FC Mobile',
    'EA Sports',
    'Table Tennis',
    'Volleyball',
    'Other',
  ];

  bool _isManagingEvent = false;

  bool get _isAuthor =>
      FirebaseAuth.instance.currentUser?.uid == widget.event.userId;

  String _formatDateTime(DateTime dateTime) {
    final localDate = dateTime.toLocal();
    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final hour = localDate.hour.toString().padLeft(2, '0');
    final minute = localDate.minute.toString().padLeft(2, '0');
    return '$day/$month/${localDate.year}  $hour:$minute';
  }

  Future<void> _editEvent() async {
    final titleController = TextEditingController(text: widget.event.title);
    final descriptionController = TextEditingController(
      text: widget.event.description,
    );
    var selectedCategory = widget.event.category;
    final formKey = GlobalKey<FormState>();

    final updates = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit event'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter an event title'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedCategory,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items:
                        {
                              ..._categories,
                              if (!_categories.contains(selectedCategory))
                                selectedCategory,
                            }
                            .map(
                              (category) => DropdownMenuItem(
                                value: category,
                                child: Text(category),
                              ),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedCategory = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      alignLabelWithHint: true,
                    ),
                    minLines: 3,
                    maxLines: 5,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter an event description'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'title': titleController.text.trim(),
                  'category': selectedCategory,
                  'description': descriptionController.text.trim(),
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    titleController.dispose();
    descriptionController.dispose();
    if (!mounted || updates == null) return;

    await _manageEvent(() async {
      await widget.eventService.updateEvent(
        eventId: widget.event.id,
        title: updates['title']!,
        category: updates['category']!,
        description: updates['description']!,
      );
    });
  }

  Future<void> _deleteEvent() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text('“${widget.event.title}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || shouldDelete != true) return;

    await _manageEvent(
      () => widget.eventService.deleteEvent(widget.event.id),
      isDelete: true,
    );
  }

  Future<void> _manageEvent(
    Future<void> Function() action, {
    bool isDelete = false,
  }) async {
    setState(() => _isManagingEvent = true);
    try {
      await action();
      if (!mounted) return;
      widget.onChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isDelete ? 'Event deleted.' : 'Event updated.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not manage event: $error')));
    } finally {
      if (mounted) setState(() => _isManagingEvent = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isExpired = DateTime.now().isAfter(widget.event.registrationDeadline);

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.roundedLg,
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.event.imageUrl?.trim().isNotEmpty == true)
            Image.network(
              widget.event.imageUrl!,
              height: 190,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => ColoredBox(
                color: colorScheme.surfaceContainerHighest,
                child: const SizedBox(
                  height: 190,
                  child: Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        widget.event.title,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (_isAuthor)
                      PopupMenuButton<String>(
                        tooltip: 'Manage event',
                        enabled: !_isManagingEvent,
                        onSelected: (action) {
                          if (action == 'edit') _editEvent();
                          if (action == 'delete') _deleteEvent();
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.edit_outlined),
                              title: Text('Edit'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.delete_outline),
                              title: Text('Delete'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        widget.event.category,
                        style: TextStyle(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.event.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                EventCardInteractions(
                  event: widget.event,
                  userId: widget.userId,
                  eventService: widget.eventService,
                ),
                const Divider(height: 24),
                _EventDetailRow(
                  icon: Icons.calendar_month_outlined,
                  label: 'Event',
                  value: _formatDateTime(widget.event.eventDate),
                ),
                const SizedBox(height: 8),
                _EventDetailRow(
                  icon: Icons.event_busy_outlined,
                  label: 'Registration deadline',
                  value: _formatDateTime(widget.event.registrationDeadline),
                  valueColor: isExpired ? colorScheme.error : null,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EventMapScreen(
                        title: widget.event.title,
                        latitude: widget.event.latitude,
                        longitude: widget.event.longitude,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('See Event Location'),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
                if (widget.event.videoUrl?.isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  YouTubePlayerWidget(videoUrl: widget.event.videoUrl!),
                ],
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: widget.onParticipants,
                      icon: const Icon(Icons.people_outline),
                      label: const Text('Participants'),
                    ),
                    TextButton.icon(
                      onPressed: widget.onComments,
                      icon: const Icon(Icons.comment_outlined),
                      label: const Text('Comments'),
                    ),
                    StreamBuilder<DocumentSnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('events')
                          .doc(widget.event.id)
                          .collection('registrations')
                          .doc(widget.userId)
                          .snapshots(),
                      builder: (context, regSnap) {
                        final isRegistered =
                            regSnap.hasData && regSnap.data!.exists;

                        if (isRegistered) {
                          return OutlinedButton.icon(
                            icon: const Icon(Icons.receipt_outlined, size: 16),
                            label: const Text('Receipt'),
                            onPressed: () async {
                              final receipt =
                                  await widget.eventService.getReceiptForEvent(
                                    widget.event.id,
                                    widget.userId,
                                  );
                              if (receipt != null && context.mounted) {
                                await PdfReceiptService()
                                    .downloadAndOpenReceipt(
                                      context: context,
                                      receipt: receipt,
                                    );
                              } else if (context.mounted) {
                                widget.onRegister();
                              }
                            },
                          );
                        }

                        return FilledButton(
                          onPressed: isExpired ? null : widget.onRegister,
                          child: Text(isExpired ? 'Expired' : 'Register'),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventDetailRow extends StatelessWidget {
  const _EventDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.secondary),
        const SizedBox(width: 8),
        SizedBox(
          width: 142,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: valueColor),
          ),
        ),
      ],
    );
  }
}
