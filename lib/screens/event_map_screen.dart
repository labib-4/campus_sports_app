import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class EventMapScreen extends StatefulWidget {
  const EventMapScreen({
    required this.title,
    required this.latitude,
    required this.longitude,
    super.key,
  });

  final String title;
  final double? latitude;
  final double? longitude;

  @override
  State<EventMapScreen> createState() => _EventMapScreenState();
}

class _EventMapScreenState extends State<EventMapScreen> {
  static const _campusLocation = LatLng(22.4716, 91.7877);
  bool _isMapReady = false;

  LatLng get _eventLocation {
    final latitude = widget.latitude;
    final longitude = widget.longitude;
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude == 0 ||
        longitude == 0 ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return _campusLocation;
    }
    return LatLng(latitude, longitude);
  }

  @override
  Widget build(BuildContext context) {
    final location = _eventLocation;
    return Scaffold(
      appBar: AppBar(title: const Text('Event Location')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: location, zoom: 16),
            markers: {
              Marker(
                markerId: const MarkerId('event-location'),
                position: location,
                infoWindow: InfoWindow(title: widget.title),
              ),
            },
            mapToolbarEnabled: true,
            myLocationButtonEnabled: false,
            onMapCreated: (_) {
              if (mounted) setState(() => _isMapReady = true);
            },
          ),
          if (!_isMapReady)
            const ColoredBox(
              color: Colors.white,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
