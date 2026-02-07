import 'package:flutter/material.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';

class JitsiCallPage extends StatefulWidget {
  final String roomName;
  final String displayName;

  const JitsiCallPage({
    super.key,
    required this.roomName,
    required this.displayName,
  });

  @override
  State<JitsiCallPage> createState() => _JitsiCallPageState();
}

class _JitsiCallPageState extends State<JitsiCallPage> {
  final _jitsi = JitsiMeet();

  @override
  void initState() {
    super.initState();
    _join();
  }

  Future<void> _join() async {
    final options = JitsiMeetConferenceOptions(
      room: widget.roomName,
      userInfo: JitsiMeetUserInfo(
        displayName: widget.displayName,
      ),
      configOverrides: {
        "startWithAudioMuted": false,
        "startWithVideoMuted": false,
      },
      featureFlags: {
        "welcomepage.enabled": false,
      },
    );

    await _jitsi.join(options);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Видео кездесу"),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            _jitsi.hangUp();
            Navigator.pop(context);
          },
        ),
      ),
      body: const Center(
        child: Text("Қосылуда..."),
      ),
    );
  }
}
