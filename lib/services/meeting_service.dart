import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:uuid/uuid.dart';
import '../firebase_options.dart';
import '../models/meeting_message.dart';
import '../models/participant.dart';
import 'settings_service.dart';
import 'speech_dubbing_service.dart';
import 'translation_service.dart';

class MeetingService extends ChangeNotifier {
  static const int maxParticipants = 5;

  final SettingsService settings;
  final TranslationService translationService = TranslationService();
  final SpeechDubbingService speechDubbing = SpeechDubbingService();
  final Uuid _uuid = const Uuid();

  String? _meetingCode;
  String? _localId;
  bool _isHost = false;
  bool _isInMeeting = false;
  bool _isDemoMode = !DefaultFirebaseOptions.isConfigured;
  bool _meetingEndedByHost = false;
  String? _errorMessage;

  bool _micEnabled = true;
  bool _camEnabled = true;
  bool _useFrontCamera = true;
  bool _screenSharing = false;
  bool _handRaised = false;
  bool _liveTranslationActive = true;

  MediaStream? _localStream;
  MediaStream? _screenStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  bool _localRendererInitialized = false;

  final Map<String, Participant> _participants = {};
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  final Map<String, List<RTCIceCandidate>> _pendingCandidates = {};
  final Set<String> _remoteDescriptionSet = {};

  final List<SubtitleEntry> _subtitles = [];
  SubtitleEntry? _activeSubtitle;
  Timer? _subtitleClearTimer;

  final List<ChatMessage> _messages = [];
  final List<ReactionEvent> _reactions = [];
  final Set<String> _processedSignalIds = {};
  final Set<String> _processedSubtitleIds = {};
  final Set<String> _processedMessageIds = {};
  final Set<String> _processedReactionIds = {};

  final List<StreamSubscription> _subscriptions = [];
  DateTime? _meetingStartedAt;
  Timer? _durationTimer;
  Duration _elapsed = Duration.zero;
  String _lastSentFinalTranscript = '';
  DateTime _lastPartialTranslateAt = DateTime.fromMillisecondsSinceEpoch(0);
  String _lastPartialTranslated = '';
  int _partialSeq = 0;

  static const String webBaseUrl = 'https://lingomeet-d111d.web.app';

  /// Paylaşılabilir doğrudan katılım linki üretir
  static String buildInviteLink(String code) {
    final normalized = code.trim().toUpperCase();
    return '$webBaseUrl/?code=$normalized';
  }

  MeetingService({required this.settings});

  // Getters
  String? get meetingCode => _meetingCode;
  String? get localId => _localId;
  bool get isHost => _isHost;
  bool get isInMeeting => _isInMeeting;
  bool get isDemoMode => _isDemoMode;
  bool get meetingEndedByHost => _meetingEndedByHost;
  String? get errorMessage => _errorMessage;
  bool get micEnabled => _micEnabled;
  bool get camEnabled => _camEnabled;
  bool get useFrontCamera => _useFrontCamera;
  bool get screenSharing => _screenSharing;
  bool get handRaised => _handRaised;
  bool get liveTranslationActive => _liveTranslationActive;
  bool get isListeningStt => speechDubbing.isListening;
  bool get isSpeakingTts => speechDubbing.isSpeakingTts;
  Duration get elapsed => _elapsed;

  List<Participant> get participants => _participants.values.toList();
  List<SubtitleEntry> get subtitles => List.unmodifiable(_subtitles);
  SubtitleEntry? get activeSubtitle => _activeSubtitle;
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<ReactionEvent> get reactions => List.unmodifiable(_reactions);

  static const Map<String, dynamic> _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun2.l.google.com:19302'},
      {
        'urls': [
          'turn:openrelay.metered.ca:80',
          'turn:openrelay.metered.ca:443',
          'turn:openrelay.metered.ca:443?transport=tcp',
        ],
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
    ],
    'iceCandidatePoolSize': 10,
  };

  /// Benzersiz 9 karakterli toplantı kodu üretir (örn: LGM-482-KQX)
  static String generateMeetingCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random.secure();
    String part(int len) =>
        List.generate(len, (_) => chars[rand.nextInt(chars.length)]).join();
    return '${part(3)}-${part(3)}-${part(3)}';
  }

  Future<void> initPreview({bool mic = true, bool cam = true}) async {
    _micEnabled = mic;
    _camEnabled = cam;
    _errorMessage = null;

    if (!_localRendererInitialized) {
      await localRenderer.initialize();
      _localRendererInitialized = true;
    }

    await _openLocalMedia();
    notifyListeners();
  }

  Future<void> _openLocalMedia() async {
    try {
      await _stopAllLocalTracks();
      final constraints = <String, dynamic>{
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': _camEnabled
            ? {
                'facingMode': 'user',
                'width': {'ideal': 1280},
                'height': {'ideal': 720},
              }
            : false,
      };
      _localStream = await navigator.mediaDevices.getUserMedia(constraints);
      _applyAudioTrackState();
      localRenderer.srcObject = _camEnabled ? _localStream : null;
    } catch (e) {
      debugPrint('Media access error (video+audio): $e');
      // Kamera başka bir uygulama tarafından kullanılıyorsa veya yoksa sadece ses ile devam et
      try {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': false,
        });
        _camEnabled = false;
        _applyAudioTrackState();
        localRenderer.srcObject = null;
        _errorMessage =
            'Kamera başka bir pencere tarafından kullanılıyor olabilir; sesli olarak bağlanabilirsiniz.';
      } catch (e2) {
        debugPrint('Media access error (audio-only): $e2');
        _camEnabled = false;
        _micEnabled = false;
        localRenderer.srcObject = null;
        _errorMessage =
            'Kamera veya mikrofona erişilemedi. Tarayıcı/cihaz izinlerini kontrol edin.';
      }
    }
  }

  Future<void> _stopAllLocalTracks() async {
    if (_localStream == null) return;
    for (final track in _localStream!.getTracks()) {
      await track.stop();
    }
    await _localStream!.dispose();
    _localStream = null;
  }

  void _applyAudioTrackState() {
    if (_localStream == null) return;
    for (final track in _localStream!.getAudioTracks()) {
      track.enabled = _micEnabled;
    }
  }

  /// Yeni toplantı oluşturur (Toplantı Sahibi)
  Future<bool> createMeeting({String? customCode}) async {
    final code = (customCode ?? generateMeetingCode()).trim().toUpperCase();
    return _enterMeeting(code: code, asHost: true);
  }

  /// Mevcut toplantıya kod ile katılır (Max 5 kişi kontrolü)
  Future<bool> joinMeeting(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) {
      _errorMessage = 'Lütfen geçerli bir toplantı kodu girin.';
      notifyListeners();
      return false;
    }
    return _enterMeeting(code: code, asHost: false);
  }

  Future<bool> _enterMeeting({
    required String code,
    required bool asHost,
  }) async {
    _errorMessage = null;
    _meetingEndedByHost = false;
    _meetingCode = code;
    _localId = _uuid.v4();
    _isHost = asHost;
    _isDemoMode = !DefaultFirebaseOptions.isConfigured;

    if (!_localRendererInitialized) {
      await localRenderer.initialize();
      _localRendererInitialized = true;
    }
    if (_localStream == null) {
      await _openLocalMedia();
    }

    _participants.clear();
    _subtitles.clear();
    _messages.clear();
    _reactions.clear();
    _processedSignalIds.clear();
    _processedSubtitleIds.clear();
    _processedMessageIds.clear();
    _processedReactionIds.clear();

    // Yerel katılımcıyı ekle
    _participants[_localId!] = Participant(
      id: _localId!,
      name: settings.displayName,
      isHost: _isHost,
      isLocal: true,
      micEnabled: _micEnabled,
      camEnabled: _camEnabled,
      handRaised: false,
      spokenLang: settings.spokenLang,
      renderer: localRenderer,
    );

    if (!_isDemoMode) {
      try {
        final ok = await _connectFirebaseRoom(code: code, asHost: asHost);
        if (!ok) {
          _participants.clear();
          notifyListeners();
          return false;
        }
      } catch (e) {
        debugPrint('Room connection failed: $e');
        _isDemoMode = true;
      }
    }

    _isInMeeting = true;
    _meetingStartedAt = DateTime.now();
    _elapsed = Duration.zero;
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_meetingStartedAt != null) {
        _elapsed = DateTime.now().difference(_meetingStartedAt!);
        notifyListeners();
      }
    });

    await settings.addRecentCode(code);

    // Canlı konuşma tanıma & çeviri motorunu başlat
    await speechDubbing.initialize();
    await speechDubbing.unlockWebAudio();
    if (_liveTranslationActive && _micEnabled) {
      await _startSpeechRecognition();
    }

    notifyListeners();
    return true;
  }

  Future<bool> _connectFirebaseRoom({
    required String code,
    required bool asHost,
  }) async {
    final db = FirebaseFirestore.instance;
    final roomRef = db.collection('meetings').doc(code);

    if (asHost) {
      await roomRef.set({
        'code': code,
        'hostId': _localId,
        'status': 'active',
        'maxParticipants': maxParticipants,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      final roomSnap = await roomRef.get();
      if (!roomSnap.exists) {
        _errorMessage = 'Bu koda ait aktif bir toplantı bulunamadı.';
        return false;
      }
      final data = roomSnap.data();
      if (data?['status'] == 'ended') {
        _errorMessage = 'Bu toplantı toplantı sahibi tarafından sonlandırılmış.';
        return false;
      }
      final currentParticipants =
          await roomRef.collection('participants').get();
      if (currentParticipants.docs.length >= maxParticipants) {
        _errorMessage =
            'Toplantı kapasitesi dolu (Maksimum $maxParticipants katılımcı).';
        return false;
      }
    }

    // Kendimizi katılımcı olarak kaydet
    await roomRef.collection('participants').doc(_localId).set({
      'id': _localId,
      'name': settings.displayName,
      'isHost': _isHost,
      'micEnabled': _micEnabled,
      'camEnabled': _camEnabled,
      'handRaised': _handRaised,
      'spokenLang': settings.spokenLang,
      'joinedAt': FieldValue.serverTimestamp(),
    });

    // 1. Oda durumunu dinle (Toplantı sahibi sonlandırırsa herkesten kapat)
    _subscriptions.add(
      roomRef.snapshots().listen((snap) {
        if (!snap.exists || snap.data()?['status'] == 'ended') {
          if (_isInMeeting && !_isHost) {
            _meetingEndedByHost = true;
            leaveMeeting(endedByHost: true);
          }
        }
      }),
    );

    // 2. Katılımcıları dinle & WebRTC Mesh kur
    _subscriptions.add(
      roomRef.collection('participants').snapshots().listen((snapshot) {
        final activeIds = <String>{};
        for (final doc in snapshot.docs) {
          final id = doc.id;
          activeIds.add(id);
          final data = doc.data();
          if (id == _localId) continue;

          final existing = _participants[id];
          _participants[id] = Participant(
            id: id,
            name: data['name'] ?? 'Katılımcı',
            isHost: data['isHost'] == true,
            isLocal: false,
            micEnabled: data['micEnabled'] ?? true,
            camEnabled: data['camEnabled'] ?? true,
            handRaised: data['handRaised'] == true,
            spokenLang: data['spokenLang'] ?? 'en',
            renderer: existing?.renderer ?? _remoteRenderers[id],
          );

          // Deterministik olarak sadece ID'si büyük olan taraf offer başlatır
          if (!_peerConnections.containsKey(id) &&
              _localId!.compareTo(id) > 0) {
            _createPeerConnection(id, createOffer: true);
          }
        }

        // Ayrılan katılımcıları temizle
        final toRemove = _participants.keys
            .where((id) => id != _localId && !activeIds.contains(id))
            .toList();
        for (final id in toRemove) {
          _removeRemotePeer(id);
        }
        notifyListeners();
      }),
    );

    // 3. WebRTC Sinyallerini (Offer / Answer / ICE Candidate) dinle
    _subscriptions.add(
      roomRef
          .collection('signals')
          .where('to', isEqualTo: _localId)
          .snapshots()
          .listen((snapshot) async {
        for (final change in snapshot.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final docId = change.doc.id;
          if (_processedSignalIds.contains(docId)) continue;
          _processedSignalIds.add(docId);

          final data = change.doc.data();
          if (data == null) continue;
          await _handleSignal(data);
        }
      }),
    );

    // 4. Canlı altyazı / konuşma akışını dinle -> Çevir + İsteğe bağlı Seslendir (TTS)
    final joinedAt = DateTime.now().subtract(const Duration(seconds: 2));
    _subscriptions.add(
      roomRef
          .collection('subtitles')
          .orderBy('createdAt', descending: false)
          .snapshots()
          .listen((snapshot) async {
        for (final change in snapshot.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final docId = change.doc.id;
          if (_processedSubtitleIds.contains(docId)) continue;
          _processedSubtitleIds.add(docId);

          final data = change.doc.data();
          if (data == null) continue;

          final speakerId = data['speakerId']?.toString() ?? '';
          if (speakerId == _localId) continue;

          // Odaya katılmadan önceki eski altyazıları seslendirmemek için kontrol
          final ts = data['createdAt'];
          final isHistorical = ts is Timestamp && ts.toDate().isBefore(joinedAt);

          await _handleIncomingSpeech(
            id: docId,
            speakerId: speakerId,
            speakerName: data['speakerName']?.toString() ?? 'Katılımcı',
            originalText: data['originalText']?.toString() ?? '',
            originalLang: data['originalLang']?.toString() ?? 'en',
            preTranslatedText: data['translatedText']?.toString(),
            preTranslatedLang: data['translatedLang']?.toString(),
            skipDubbing: isHistorical,
          );
        }
      }),
    );

    // 5. Sohbet mesajlarını dinle
    _subscriptions.add(
      roomRef
          .collection('messages')
          .orderBy('createdAt', descending: false)
          .snapshots()
          .listen((snapshot) async {
        for (final change in snapshot.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final docId = change.doc.id;
          if (_processedMessageIds.contains(docId)) continue;
          _processedMessageIds.add(docId);

          final data = change.doc.data();
          if (data == null) continue;
          final senderId = data['senderId']?.toString() ?? '';
          final origText = data['text']?.toString() ?? '';
          final origLang = data['lang']?.toString() ?? 'tr';
          final isMe = senderId == _localId;

          String? translated;
          if (!isMe &&
              settings.autoTranslateChat &&
              origLang != settings.targetLang) {
            translated = await translationService.translate(
              text: origText,
              sourceLang: origLang,
              targetLang: settings.targetLang,
            );
          }

          _messages.add(ChatMessage(
            id: docId,
            senderId: senderId,
            senderName: data['senderName']?.toString() ?? 'Katılımcı',
            originalText: origText,
            originalLang: origLang,
            translatedText: translated,
            timestamp: DateTime.now(),
            isLocal: isMe,
          ));
          notifyListeners();
        }
      }),
    );

    // 6. Emoji reaksiyonlarını dinle
    _subscriptions.add(
      roomRef
          .collection('reactions')
          .orderBy('createdAt', descending: false)
          .snapshots()
          .listen((snapshot) {
        for (final change in snapshot.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final docId = change.doc.id;
          if (_processedReactionIds.contains(docId)) continue;
          _processedReactionIds.add(docId);

          final data = change.doc.data();
          if (data == null) continue;
          _pushReaction(
            id: docId,
            senderName: data['senderName']?.toString() ?? '',
            emoji: data['emoji']?.toString() ?? '👍',
          );
        }
      }),
    );

    return true;
  }

  Future<RTCPeerConnection> _createPeerConnection(
    String remoteId, {
    required bool createOffer,
  }) async {
    final pc = await createPeerConnection(_iceConfig);
    _peerConnections[remoteId] = pc;

    // Yerel akışı ekle
    final activeStream = _screenSharing ? _screenStream : _localStream;
    bool hasLocalVideo = false;
    bool hasLocalAudio = false;
    if (activeStream != null) {
      for (final track in activeStream.getTracks()) {
        if (track.kind == 'video') hasLocalVideo = true;
        if (track.kind == 'audio') hasLocalAudio = true;
        await pc.addTrack(track, activeStream);
      }
    }

    // Yerel kamera veya mikrofon yoksa bile karşı tarafın görüntüsünü/sesini alabilmek için transceiver ekle
    if (!hasLocalVideo) {
      await pc.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
      );
    }
    if (!hasLocalAudio) {
      await pc.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
      );
    }

    // Uzak medya akışını yakala (Safari iOS + Chrome uyumlu)
    pc.onTrack = (RTCTrackEvent event) async {
      final renderer = _remoteRenderers[remoteId] ?? RTCVideoRenderer();
      if (!_remoteRenderers.containsKey(remoteId)) {
        await renderer.initialize();
        _remoteRenderers[remoteId] = renderer;
      }

      if (event.streams.isNotEmpty) {
        renderer.srcObject = event.streams.first;
      } else {
        final stream = renderer.srcObject ??
            await createLocalMediaStream('remote_$remoteId');
        await stream.addTrack(event.track);
        renderer.srcObject = stream;
      }

      final p = _participants[remoteId];
      if (p != null) {
        _participants[remoteId] = p.copyWith(renderer: renderer);
        notifyListeners();
      }
    };

    pc.onIceConnectionState = (RTCIceConnectionState state) {
      debugPrint('ICE state ($remoteId): $state');
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        notifyListeners();
      }
    };

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null) return;
      _sendSignal(
        to: remoteId,
        type: 'candidate',
        payload: {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      );
    };

    if (createOffer) {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      await _sendSignal(
        to: remoteId,
        type: 'offer',
        payload: {'sdp': offer.sdp, 'type': offer.type},
      );
    }

    return pc;
  }

  Future<void> _flushPendingCandidates(String remoteId) async {
    final pc = _peerConnections[remoteId];
    final queued = _pendingCandidates.remove(remoteId);
    if (pc == null || queued == null) return;
    for (final c in queued) {
      try {
        await pc.addCandidate(c);
      } catch (e) {
        debugPrint('Queued ICE candidate error: $e');
      }
    }
  }

  Future<void> _handleSignal(Map<String, dynamic> data) async {
    final from = data['from']?.toString();
    final type = data['type']?.toString();
    if (from == null || type == null) return;

    try {
      if (type == 'offer') {
        final pc = _peerConnections[from] ??
            await _createPeerConnection(from, createOffer: false);
        await pc.setRemoteDescription(
          RTCSessionDescription(data['sdp'], data['sdpType'] ?? 'offer'),
        );
        _remoteDescriptionSet.add(from);
        await _flushPendingCandidates(from);

        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        await _sendSignal(
          to: from,
          type: 'answer',
          payload: {'sdp': answer.sdp, 'type': answer.type},
        );
      } else if (type == 'answer') {
        final pc = _peerConnections[from];
        if (pc != null) {
          await pc.setRemoteDescription(
            RTCSessionDescription(data['sdp'], data['sdpType'] ?? 'answer'),
          );
          _remoteDescriptionSet.add(from);
          await _flushPendingCandidates(from);
        }
      } else if (type == 'candidate') {
        if (data['candidate'] == null) return;
        final candidate = RTCIceCandidate(
          data['candidate'],
          data['sdpMid'],
          data['sdpMLineIndex'],
        );
        final pc = _peerConnections[from];
        if (pc != null && _remoteDescriptionSet.contains(from)) {
          await pc.addCandidate(candidate);
        } else {
          _pendingCandidates.putIfAbsent(from, () => []).add(candidate);
        }
      }
    } catch (e) {
      debugPrint('WebRTC signal error ($type): $e');
    }
  }

  Future<void> _sendSignal({
    required String to,
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    if (_isDemoMode || _meetingCode == null || _localId == null) return;
    await FirebaseFirestore.instance
        .collection('meetings')
        .doc(_meetingCode)
        .collection('signals')
        .add({
      'from': _localId,
      'to': to,
      'type': type,
      ...payload,
      if (payload.containsKey('type')) 'sdpType': payload['type'],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _removeRemotePeer(String remoteId) {
    _peerConnections.remove(remoteId)?.close();
    _remoteRenderers.remove(remoteId)?.dispose();
    _pendingCandidates.remove(remoteId);
    _remoteDescriptionSet.remove(remoteId);
    _participants.remove(remoteId);
  }

  // ==================== CANLI ÇEVİRİ & SESLENDİRME ====================

  Future<void> _startSpeechRecognition() async {
    await speechDubbing.startListening(
      langCode: settings.spokenLang,
      onStatusChanged: notifyListeners,
      onResult: (text, isFinal) async {
        if (!_isInMeeting || !_micEnabled) return;
        await _handleLocalSpeech(text, isFinal);
      },
    );
  }

  Future<void> _handleLocalSpeech(String text, bool isFinal) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    final target = settings.targetLang;
    final source = settings.spokenLang;

    if (!isFinal) {
      // Konuşurken anlık olarak her iki dilde de altyazı göster (550ms throttle)
      final seq = ++_partialSeq;
      final now = DateTime.now();
      if (source == target) {
        _setActiveSubtitle(
          SubtitleEntry(
            id: 'partial',
            speakerId: _localId ?? 'local',
            speakerName: '${settings.displayName} (Sen)',
            originalText: clean,
            originalLang: source,
            translatedText: clean,
            targetLang: target,
            timestamp: now,
            isFinal: false,
          ),
        );
        return;
      }

      // Önce son bilinen çeviriyle anında güncelle, ardından taze çeviriyi getir
      _setActiveSubtitle(
        SubtitleEntry(
          id: 'partial',
          speakerId: _localId ?? 'local',
          speakerName: '${settings.displayName} (Sen)',
          originalText: clean,
          originalLang: source,
          translatedText:
              _lastPartialTranslated.isNotEmpty ? _lastPartialTranslated : clean,
          targetLang: target,
          timestamp: now,
          isFinal: false,
        ),
      );

      if (now.difference(_lastPartialTranslateAt).inMilliseconds >= 550) {
        _lastPartialTranslateAt = now;
        final liveTranslated = await translationService.translate(
          text: clean,
          sourceLang: source,
          targetLang: target,
        );
        if (seq == _partialSeq && _isInMeeting) {
          _lastPartialTranslated = liveTranslated;
          _setActiveSubtitle(
            SubtitleEntry(
              id: 'partial',
              speakerId: _localId ?? 'local',
              speakerName: '${settings.displayName} (Sen)',
              originalText: clean,
              originalLang: source,
              translatedText: liveTranslated,
              targetLang: target,
              timestamp: DateTime.now(),
              isFinal: false,
            ),
          );
        }
      }
      return;
    }

    _lastPartialTranslated = '';
    if (clean == _lastSentFinalTranscript) return;
    _lastSentFinalTranscript = clean;

    final translated = await translationService.translate(
      text: clean,
      sourceLang: source,
      targetLang: target,
    );

    final entry = SubtitleEntry(
      id: _uuid.v4(),
      speakerId: _localId ?? 'local',
      speakerName: '${settings.displayName} (Sen)',
      originalText: clean,
      originalLang: source,
      translatedText: translated,
      targetLang: target,
      timestamp: DateTime.now(),
      isFinal: true,
    );

    _subtitles.add(entry);
    _setActiveSubtitle(entry);

    if (_isDemoMode && settings.dubbingEnabled && source != target) {
      unawaited(
        speechDubbing.speak(
          text: translated,
          langCode: target,
          rate: settings.ttsRate,
          gender: settings.voiceGender,
        ),
      );
    }

    if (!_isDemoMode && _meetingCode != null && _localId != null) {
      await FirebaseFirestore.instance
          .collection('meetings')
          .doc(_meetingCode)
          .collection('subtitles')
          .add({
        'speakerId': _localId,
        'speakerName': settings.displayName,
        'originalText': clean,
        'originalLang': source,
        'translatedText': translated,
        'translatedLang': target,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> _handleIncomingSpeech({
    required String id,
    required String speakerId,
    required String speakerName,
    required String originalText,
    required String originalLang,
    String? preTranslatedText,
    String? preTranslatedLang,
    bool skipDubbing = false,
  }) async {
    // Konuşmacı kendi seçtiği hedef dile (örn. Türkçe -> İngilizce) çevirmişse onu kullan;
    // aksi halde alıcının seçtiği hedef dile çevir.
    final String effectiveTargetLang;
    if (preTranslatedLang != null &&
        preTranslatedLang.isNotEmpty &&
        preTranslatedLang != originalLang) {
      effectiveTargetLang = preTranslatedLang;
    } else if (settings.targetLang != originalLang) {
      effectiveTargetLang = settings.targetLang;
    } else if (settings.spokenLang != originalLang) {
      effectiveTargetLang = settings.spokenLang;
    } else {
      effectiveTargetLang = originalLang;
    }

    final String translated;
    if (preTranslatedText != null &&
        preTranslatedText.isNotEmpty &&
        preTranslatedLang == effectiveTargetLang) {
      translated = preTranslatedText;
    } else {
      translated = await translationService.translate(
        text: originalText,
        sourceLang: originalLang,
        targetLang: effectiveTargetLang,
      );
    }

    final entry = SubtitleEntry(
      id: id,
      speakerId: speakerId,
      speakerName: speakerName,
      originalText: originalText,
      originalLang: originalLang,
      translatedText: translated,
      targetLang: effectiveTargetLang,
      timestamp: DateTime.now(),
      isFinal: true,
    );

    _subtitles.add(entry);
    if (settings.subtitlesEnabled && !skipDubbing) {
      _setActiveSubtitle(entry);
    }

    // Dublaj açıksa karşı tarafın konuşmasını hedef dilde gecikmesiz seslendir!
    if (!skipDubbing &&
        settings.dubbingEnabled &&
        effectiveTargetLang != originalLang) {
      unawaited(
        speechDubbing.speak(
          text: translated,
          langCode: effectiveTargetLang,
          rate: settings.ttsRate,
          gender: settings.voiceGender,
        ),
      );
    }

    notifyListeners();
  }

  /// Transkript ekranından herhangi bir cümleyi tekrar seslendirmek için
  Future<void> replaySubtitleAudio(SubtitleEntry entry) async {
    await speechDubbing.speak(
      text: entry.translatedText,
      langCode: entry.targetLang,
      rate: settings.ttsRate,
      gender: settings.voiceGender,
    );
  }

  Future<void> simulateTranslatedSpeech({
    required String text,
    String? fromLang,
    String? speakerName,
  }) async {
    final source = fromLang ?? settings.spokenLang;
    final target = settings.targetLang;
    final translated = await translationService.translate(
      text: text,
      sourceLang: source,
      targetLang: target,
    );

    final entry = SubtitleEntry(
      id: _uuid.v4(),
      speakerId: 'sim-${_uuid.v4()}',
      speakerName: speakerName ?? '${settings.displayName} (Test)',
      originalText: text,
      originalLang: source,
      translatedText: translated,
      targetLang: target,
      timestamp: DateTime.now(),
      isFinal: true,
    );

    _subtitles.add(entry);
    if (settings.subtitlesEnabled) {
      _setActiveSubtitle(entry);
    }
    if (settings.dubbingEnabled) {
      await speechDubbing.speak(
        text: translated,
        langCode: target,
        rate: settings.ttsRate,
        gender: settings.voiceGender,
      );
    }

    if (!_isDemoMode && _meetingCode != null && _localId != null) {
      await FirebaseFirestore.instance
          .collection('meetings')
          .doc(_meetingCode)
          .collection('subtitles')
          .add({
        'speakerId': _localId,
        'speakerName': settings.displayName,
        'originalText': text,
        'originalLang': source,
        'translatedText': translated,
        'translatedLang': target,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    notifyListeners();
  }

  void _setActiveSubtitle(SubtitleEntry entry) {
    _activeSubtitle = entry;
    _subtitleClearTimer?.cancel();
    _subtitleClearTimer = Timer(const Duration(seconds: 7), () {
      _activeSubtitle = null;
      notifyListeners();
    });
    notifyListeners();
  }

  // ==================== KONTROLLER ====================

  Future<void> toggleMic() async {
    _micEnabled = !_micEnabled;
    _applyAudioTrackState();
    _updateLocalParticipant();

    if (_isInMeeting) {
      if (_micEnabled && _liveTranslationActive) {
        await _startSpeechRecognition();
      } else {
        await speechDubbing.stopListening();
      }
      await _syncLocalParticipantToFirestore();
    }
    notifyListeners();
  }

  /// Kamerayı kapattığında donanım kamerasını tamamen durdurur (kamera ışığı söner),
  /// tekrar açtığında yeni video akışı başlatıp tüm katılımcılara gönderir.
  Future<void> toggleCamera() async {
    if (_camEnabled) {
      // Kamerayı GERÇEKTEN kapat -> bilgisayar kamera ışığı söner!
      _camEnabled = false;
      if (_localStream != null) {
        final videoTracks = _localStream!.getVideoTracks().toList();
        for (final track in videoTracks) {
          await track.stop();
          await _localStream!.removeTrack(track);
        }
      }
      if (!_screenSharing) {
        localRenderer.srcObject = null;
      }
      await _replaceOutgoingVideoTrack(null);
    } else {
      // Kamerayı yeniden aç
      try {
        final videoStream = await navigator.mediaDevices.getUserMedia({
          'audio': false,
          'video': {
            'facingMode': 'user',
            'width': {'ideal': 1280},
            'height': {'ideal': 720},
          },
        });
        final newVideoTrack = videoStream.getVideoTracks().first;
        _localStream ??= await createLocalMediaStream('local');
        await _localStream!.addTrack(newVideoTrack);
        _camEnabled = true;
        _errorMessage = null;
        if (!_screenSharing) {
          localRenderer.srcObject = _localStream;
          await _replaceOutgoingVideoTrack(newVideoTrack);
        }
      } catch (e) {
        debugPrint('Re-enable camera error: $e');
        _camEnabled = false;
        _errorMessage =
            'Kamera açılamadı. Başka bir uygulama kamerayı kullanıyor olabilir.';
      }
    }

    _updateLocalParticipant();
    if (_isInMeeting) {
      await _syncLocalParticipantToFirestore();
    }
    notifyListeners();
  }

  Future<void> switchCamera() async {
    if (!_camEnabled || _screenSharing) return;

    if (!kIsWeb) {
      final videoTracks = _localStream?.getVideoTracks() ?? [];
      if (videoTracks.isEmpty) return;
      try {
        await Helper.switchCamera(videoTracks.first);
        _useFrontCamera = !_useFrontCamera;
        notifyListeners();
      } catch (e) {
        debugPrint('Switch camera error (native): $e');
      }
      return;
    }

    // Web (iOS Safari & Android Chrome): mevcut kamerayı durdurup facingMode değiştirerek yeniden aç
    final nextFront = !_useFrontCamera;
    try {
      if (_localStream != null) {
        final oldTracks = _localStream!.getVideoTracks().toList();
        for (final t in oldTracks) {
          await t.stop();
          await _localStream!.removeTrack(t);
        }
      }

      final videoStream = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': {'ideal': nextFront ? 'user' : 'environment'},
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
        },
      });

      final newTrack = videoStream.getVideoTracks().first;
      _localStream ??= await createLocalMediaStream('local');
      await _localStream!.addTrack(newTrack);
      _useFrontCamera = nextFront;
      localRenderer.srcObject = _localStream;
      await _replaceOutgoingVideoTrack(newTrack);
      notifyListeners();
    } catch (e) {
      debugPrint('Switch camera error (web): $e');
    }
  }

  Future<void> toggleScreenShare() async {
    try {
      if (!_screenSharing) {
        _screenStream = await navigator.mediaDevices.getDisplayMedia({
          'video': true,
          'audio': false,
        });
        final screenTrack = _screenStream!.getVideoTracks().first;
        screenTrack.onEnded = () => toggleScreenShare();

        localRenderer.srcObject = _screenStream;
        await _replaceOutgoingVideoTrack(screenTrack);
        _screenSharing = true;
      } else {
        for (final t in _screenStream?.getTracks() ?? <MediaStreamTrack>[]) {
          await t.stop();
        }
        _screenStream = null;
        localRenderer.srcObject = _camEnabled ? _localStream : null;
        final camTracks = _localStream?.getVideoTracks() ?? [];
        await _replaceOutgoingVideoTrack(
          camTracks.isNotEmpty ? camTracks.first : null,
        );
        _screenSharing = false;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Screen share error: $e');
    }
  }

  Future<void> _replaceOutgoingVideoTrack(MediaStreamTrack? newTrack) async {
    for (final entry in _peerConnections.entries) {
      final pc = entry.value;
      final senders = await pc.getSenders();
      bool replaced = false;
      for (final sender in senders) {
        if (sender.track?.kind == 'video') {
          await sender.replaceTrack(newTrack);
          replaced = true;
        }
      }
      // Eğer başlangıçta video sender yoksa (kamera kapalı girildiyse) yeni track ekleyip yeniden müzakere et
      if (!replaced && newTrack != null && _localStream != null) {
        await pc.addTrack(newTrack, _localStream!);
        final offer = await pc.createOffer();
        await pc.setLocalDescription(offer);
        await _sendSignal(
          to: entry.key,
          type: 'offer',
          payload: {'sdp': offer.sdp, 'type': offer.type},
        );
      }
    }
  }

  Future<void> toggleLiveTranslation() async {
    _liveTranslationActive = !_liveTranslationActive;
    if (_liveTranslationActive && _micEnabled && _isInMeeting) {
      await _startSpeechRecognition();
    } else {
      await speechDubbing.stopListening();
    }
    notifyListeners();
  }

  Future<void> toggleDubbing() async {
    final next = !settings.dubbingEnabled;
    await settings.setDubbingEnabled(next);
    if (!next) {
      await speechDubbing.stopSpeaking();
    }
    notifyListeners();
  }

  Future<void> updateLanguagesInMeeting({
    String? spokenLang,
    String? targetLang,
  }) async {
    if (spokenLang != null) {
      await settings.setSpokenLang(spokenLang);
      await speechDubbing.updateLanguage(spokenLang);
      _updateLocalParticipant();
      await _syncLocalParticipantToFirestore();
    }
    if (targetLang != null) {
      await settings.setTargetLang(targetLang);
    }
    notifyListeners();
  }

  Future<void> toggleHandRaise() async {
    _handRaised = !_handRaised;
    _updateLocalParticipant();
    if (_isInMeeting) {
      await _syncLocalParticipantToFirestore();
    }
    notifyListeners();
  }

  Future<void> sendChatMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    if (_isDemoMode || _meetingCode == null) {
      String? translated;
      if (settings.autoTranslateChat &&
          settings.spokenLang != settings.targetLang) {
        translated = await translationService.translate(
          text: clean,
          sourceLang: settings.spokenLang,
          targetLang: settings.targetLang,
        );
      }
      _messages.add(ChatMessage(
        id: _uuid.v4(),
        senderId: _localId ?? 'local',
        senderName: settings.displayName,
        originalText: clean,
        originalLang: settings.spokenLang,
        translatedText: translated,
        timestamp: DateTime.now(),
        isLocal: true,
      ));
      notifyListeners();
      return;
    }

    await FirebaseFirestore.instance
        .collection('meetings')
        .doc(_meetingCode)
        .collection('messages')
        .add({
      'senderId': _localId,
      'senderName': settings.displayName,
      'text': clean,
      'lang': settings.spokenLang,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendReaction(String emoji) async {
    if (_isDemoMode || _meetingCode == null) {
      _pushReaction(
        id: _uuid.v4(),
        senderName: settings.displayName,
        emoji: emoji,
      );
      return;
    }

    await FirebaseFirestore.instance
        .collection('meetings')
        .doc(_meetingCode)
        .collection('reactions')
        .add({
      'senderId': _localId,
      'senderName': settings.displayName,
      'emoji': emoji,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _pushReaction({
    required String id,
    required String senderName,
    required String emoji,
  }) {
    final event = ReactionEvent(
      id: id,
      senderName: senderName,
      emoji: emoji,
      createdAt: DateTime.now(),
    );
    _reactions.add(event);
    notifyListeners();

    Timer(const Duration(seconds: 3), () {
      _reactions.removeWhere((r) => r.id == id);
      notifyListeners();
    });
  }

  void addDemoParticipant() {
    if (_participants.length >= maxParticipants) return;
    final demoNames = [
      ('Alex Miller', 'en'),
      ('Sophie Laurent', 'fr'),
      ('Lukas Weber', 'de'),
      ('Carlos Ruiz', 'es'),
    ];
    final idx = (_participants.length - 1).clamp(0, demoNames.length - 1);
    final (name, lang) = demoNames[idx];
    final id = 'demo-${_uuid.v4()}';
    _participants[id] = Participant(
      id: id,
      name: name,
      isHost: false,
      isLocal: false,
      micEnabled: true,
      camEnabled: false,
      spokenLang: lang,
    );
    notifyListeners();
  }

  void _updateLocalParticipant() {
    if (_localId == null || !_participants.containsKey(_localId)) return;
    _participants[_localId!] = _participants[_localId!]!.copyWith(
      name: settings.displayName,
      micEnabled: _micEnabled,
      camEnabled: _camEnabled,
      handRaised: _handRaised,
      spokenLang: settings.spokenLang,
    );
  }

  Future<void> _syncLocalParticipantToFirestore() async {
    if (_isDemoMode || _meetingCode == null || _localId == null) return;
    await FirebaseFirestore.instance
        .collection('meetings')
        .doc(_meetingCode)
        .collection('participants')
        .doc(_localId)
        .update({
      'name': settings.displayName,
      'micEnabled': _micEnabled,
      'camEnabled': _camEnabled,
      'handRaised': _handRaised,
      'spokenLang': settings.spokenLang,
    });
  }

  Future<void> endMeetingForAll() async {
    if (!_isDemoMode && _meetingCode != null && _isHost) {
      try {
        await FirebaseFirestore.instance
            .collection('meetings')
            .doc(_meetingCode)
            .update({'status': 'ended'});
      } catch (e) {
        debugPrint('End meeting error: $e');
      }
    }
    await leaveMeeting();
  }

  Future<void> leaveMeeting({bool endedByHost = false}) async {
    _meetingEndedByHost = endedByHost;
    _isInMeeting = false;
    _durationTimer?.cancel();
    _subtitleClearTimer?.cancel();
    await speechDubbing.stopListening();
    await speechDubbing.stopSpeaking();

    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();

    if (!_isDemoMode && _meetingCode != null && _localId != null) {
      try {
        await FirebaseFirestore.instance
            .collection('meetings')
            .doc(_meetingCode)
            .collection('participants')
            .doc(_localId)
            .delete();
      } catch (_) {}
    }

    for (final pc in _peerConnections.values) {
      await pc.close();
    }
    _peerConnections.clear();

    for (final r in _remoteRenderers.values) {
      await r.dispose();
    }
    _remoteRenderers.clear();
    _pendingCandidates.clear();
    _remoteDescriptionSet.clear();

    for (final t in _screenStream?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    _screenStream = null;
    await _stopAllLocalTracks();
    if (_localRendererInitialized) {
      localRenderer.srcObject = null;
    }

    _screenSharing = false;
    _handRaised = false;
    _participants.clear();
    _activeSubtitle = null;
    notifyListeners();
  }

  Future<void> stopPreview() async {
    if (_isInMeeting) return;
    await _stopAllLocalTracks();
    if (_localRendererInitialized) {
      localRenderer.srcObject = null;
    }
  }

  @override
  void dispose() {
    leaveMeeting();
    if (_localRendererInitialized) {
      localRenderer.dispose();
    }
    speechDubbing.dispose();
    super.dispose();
  }
}
