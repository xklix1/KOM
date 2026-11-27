import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/application/chat_controller.dart';
import 'package:kom/features/chat/data/chat_repository.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/chat/domain/chat_profanity_filter.dart';
import 'package:kom/features/chat/presentation/chat_screen.dart';
import 'package:kom/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:kom/features/chat/presentation/widgets/chat_moderation_sheets.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-chat-test';
}

class _StubEnvService implements AppEnvironmentService {
  @override
  Future<AppEnvironmentInfo> load() async =>
      const AppEnvironmentInfo(version: '1.0.0', isIos: false);
}

class _StubConfigCache implements ConfigCacheService {
  @override
  Future<String?> readActiveConfigVersion() async => '1.0.0';

  @override
  Future<void> writeActiveConfigVersion(String version) async {}
}

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => 'me-user-1';

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      _meProfile;

  @override
  Future<DateTime> fetchServerNowUtc() async => DateTime.now().toUtc();

  @override
  Future<SystemSettings> fetchSystemSettings() async => const SystemSettings(
        isMaintenance: false,
        whitelistedDevices: <String>[],
        androidMinVersion: '1.0.0',
        androidLatestVersion: '1.0.0',
        iosMinVersion: '1.0.0',
        iosLatestVersion: '1.0.0',
        activeConfigVersion: '1.0.0',
      );

  @override
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  }) =>
      const Stream<PlayerSanction>.empty();

  @override
  Stream<SystemSettings> watchSystemSettings() =>
      const Stream<SystemSettings>.empty();
}

const PlayerProfile _meProfile = PlayerProfile(
  id: 'me-user-1',
  accountCode: 'KOM-ME00001',
  displayName: 'شركة النور القابضة',
  hqLevel: 3,
  cash: 15000,
  bullion: 50,
  powerScore: 900,
);

class _FakeChatRepository implements ChatRepository {
  _FakeChatRepository({
    required List<ChatMessage> initialMessages,
    List<BlockedChatUser> initialBlocked = const <BlockedChatUser>[],
  })  : messages = List<ChatMessage>.from(initialMessages),
        blocked = List<BlockedChatUser>.from(initialBlocked);

  final List<ChatMessage> messages;
  final List<BlockedChatUser> blocked;
  final StreamController<ChatMessage> incomingStream =
      StreamController<ChatMessage>.broadcast();

  int sendCalls = 0;
  ChatChannel? lastSentChannel;
  String? lastRecipientAccountCode;
  ChatReportReason? lastReportReason;
  String? lastReportedMessageId;
  Completer<ChatMessage>? pendingSendCompleter;

  @override
  Future<List<ChatMessage>> fetchRecentMessages({
    required ChatChannel channel,
    int limit = 50,
  }) async {
    return messages
        .where((ChatMessage m) => m.channel == channel)
        .toList();
  }

  @override
  Future<List<BlockedChatUser>> fetchBlockedUsers(String userId) async {
    return List<BlockedChatUser>.from(blocked);
  }

  @override
  Future<ChatMessage> sendMessage({
    required ChatChannel channel,
    required String body,
    String? recipientId,
    String? recipientAccountCode,
  }) async {
    sendCalls++;
    lastSentChannel = channel;
    lastRecipientAccountCode = recipientAccountCode;
    final Completer<ChatMessage>? completer = pendingSendCompleter;
    if (completer != null) {
      return completer.future;
    }
    final ChatMessage created = ChatMessage(
      id: 'sent-$sendCalls',
      channel: channel,
      senderId: _meProfile.id,
      senderName: _meProfile.displayName,
      senderAccountCode: _meProfile.accountCode,
      recipientId: recipientId,
      body: body,
      createdAtUtc: DateTime.utc(2026, 11, 22, 19, 30, sendCalls),
    );
    messages.add(created);
    return created;
  }

  @override
  Future<void> blockUser(String blockedUserId) async {
    blocked.add(
      BlockedChatUser(
        blockedUserId: blockedUserId,
        displayName: 'منافس السوق',
        accountCode: 'KOM-RIVAL01',
      ),
    );
  }

  @override
  Future<void> unblockUser(String blockedUserId) async {
    blocked.removeWhere(
      (BlockedChatUser u) => u.blockedUserId == blockedUserId,
    );
  }

  @override
  Future<void> reportMessage({
    required String messageId,
    required ChatReportReason reason,
    String? details,
  }) async {
    lastReportedMessageId = messageId;
    lastReportReason = reason;
  }

  @override
  Stream<ChatMessage> watchIncomingMessages() => incomingStream.stream;

  @override
  Future<void> disposeRealtime() async {}

  Future<void> close() async {
    await incomingStream.close();
  }
}

Widget _buildChatHarness({
  required _FakeChatRepository chatRepo,
  required ServerTimeSync serverTimeSync,
}) {
  final BootController bootController = BootController(
    repository: _StubBootRepo(),
    isBackendConfigured: true,
    deviceIdentityService: _StubDeviceService(),
    appEnvironmentService: _StubEnvService(),
    configCacheService: _StubConfigCache(),
    serverTimeSync: serverTimeSync,
  );
  bootController.state = const BootState(
    progress: 1.0,
    stage: BootStage.ready,
    gateStatus: BootGateStatus.ready,
    playerProfile: _meProfile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => serverTimeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      chatRepositoryProvider.overrideWithValue(chatRepo),
      chatControllerProvider.overrideWith(
        (Ref _) => ChatController(
          repository: chatRepo,
          serverTimeSync: serverTimeSync,
        ),
      ),
    ],
    child: Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) {
        final Locale locale = ref.watch(localeProvider);
        return MaterialApp(
          theme: AppTheme.darkTheme,
          locale: locale,
          supportedLocales: AppConstants.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const ChatScreen(),
        );
      },
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('ChatProfanityFilter detects Arabic/English profanity and emojis', () {
    final ProfanityCheckResult clean = ChatProfanityFilter.evaluate(
      'عرض شراكة لتوريد المواد الخام اليوم',
    );
    expect(clean.isClean, isTrue);

    final ProfanityCheckResult arabicAbuse = ChatProfanityFilter.evaluate(
      'انت نَصَّاب ولا تستحق الصفقة',
    );
    expect(arabicAbuse.isClean, isFalse);
    expect(arabicAbuse.hasProfanity, isTrue);

    final ProfanityCheckResult englishAbuse = ChatProfanityFilter.evaluate(
      'Do not trust this scammer',
    );
    expect(englishAbuse.isClean, isFalse);
    expect(englishAbuse.hasProfanity, isTrue);

    final String emojiSample = String.fromCharCode(0x1F600);
    final ProfanityCheckResult emojiResult = ChatProfanityFilter.evaluate(
      'اهلا $emojiSample',
    );
    expect(emojiResult.isClean, isFalse);
    expect(emojiResult.hasDisallowedEmoji, isTrue);
  });

  testWidgets('ChatScreen renders 4 channels, receives Realtime messages, and enforces zero optimistic send + cooldown', (
    WidgetTester tester,
  ) async {
    DateTime fakeUtc = DateTime.utc(2026, 11, 22, 19, 30, 0);
    final ServerTimeSync timeSync = ServerTimeSync(clock: () => fakeUtc);
    final _FakeChatRepository repo = _FakeChatRepository(
      initialMessages: <ChatMessage>[
        ChatMessage(
          id: 'm-1',
          channel: ChatChannel.global,
          senderId: 'rival-1',
          senderName: 'منافس السوق',
          senderAccountCode: 'KOM-RIVAL01',
          body: 'نبحث عن شريك تجاري في الشحن.',
          createdAtUtc: fakeUtc.subtract(const Duration(minutes: 2)),
        ),
      ],
    );

    await tester.pumpWidget(
      _buildChatHarness(chatRepo: repo, serverTimeSync: timeSync),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('عام'), findsOneWidget);
    expect(find.text('الصفقات'), findsOneWidget);
    expect(find.text('التحالف'), findsOneWidget);
    expect(find.text('خاص'), findsOneWidget);
    expect(find.text('نبحث عن شريك تجاري في الشحن.'), findsOneWidget);

    repo.incomingStream.add(
      ChatMessage(
        id: 'm-rt-1',
        channel: ChatChannel.global,
        senderId: 'ally-2',
        senderName: 'حليف الأعمال',
        senderAccountCode: 'KOM-ALLY002',
        body: 'تم فتح خطوط التوريد الآن.',
        createdAtUtc: fakeUtc,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('تم فتح خطوط التوريد الآن.'), findsOneWidget);

    final Completer<ChatMessage> sendCompleter = Completer<ChatMessage>();
    repo.pendingSendCompleter = sendCompleter;

    await tester.enterText(
      find.byKey(const Key('chat_message_input')),
      'صفقة توريد جاهزة للتنفيذ',
    );
    await tester.tap(find.byKey(const Key('chat_send_button')));
    await tester.pump();

    expect(find.byType(ChatMessageBubble), findsNWidgets(2));
    expect(repo.sendCalls, 1);

    sendCompleter.complete(
      ChatMessage(
        id: 'm-confirmed-1',
        channel: ChatChannel.global,
        senderId: _meProfile.id,
        senderName: _meProfile.displayName,
        senderAccountCode: _meProfile.accountCode,
        body: 'صفقة توريد جاهزة للتنفيذ',
        createdAtUtc: fakeUtc,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ChatMessageBubble), findsNWidgets(3));
    expect(find.text('صفقة توريد جاهزة للتنفيذ'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    fakeUtc = fakeUtc.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('5'), findsNothing);

    await repo.close();
  });

  testWidgets('Profanity filter blocks bad message locally without RPC and supports report, block, unblock, and DM', (
    WidgetTester tester,
  ) async {
    final DateTime fakeUtc = DateTime.utc(2026, 11, 22, 19, 30, 0);
    final ServerTimeSync timeSync = ServerTimeSync(clock: () => fakeUtc);
    final _FakeChatRepository repo = _FakeChatRepository(
      initialMessages: <ChatMessage>[
        ChatMessage(
          id: 'm-rival',
          channel: ChatChannel.global,
          senderId: 'rival-1',
          senderName: 'منافس السوق',
          senderAccountCode: 'KOM-RIVAL01',
          body: 'رسالة تجريبية للمراقبة.',
          createdAtUtc: fakeUtc,
        ),
      ],
    );

    await tester.pumpWidget(
      _buildChatHarness(chatRepo: repo, serverTimeSync: timeSync),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.enterText(
      find.byKey(const Key('chat_message_input')),
      'هذا اللاعب نصاب',
    );
    await tester.tap(find.byKey(const Key('chat_send_button')));
    await tester.pump();

    expect(repo.sendCalls, 0);
    expect(
      find.text('تم منع الرسالة لاحتوائها على كلمات مخالفة لقواعد اللعب.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('message_actions_m-rival')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('action_report_message')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ReportMessageSheet), findsOneWidget);
    await tester.tap(find.byKey(const Key('report_reason_scam')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('submit_report_button')));
    await tester.tap(find.byKey(const Key('submit_report_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repo.lastReportedMessageId, 'm-rival');
    expect(repo.lastReportReason, ChatReportReason.scam);

    await tester.tap(find.byKey(const Key('message_actions_m-rival')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('action_block_user')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('رسالة تجريبية للمراقبة.'), findsNothing);

    repo.incomingStream.add(
      ChatMessage(
        id: 'm-rival-2',
        channel: ChatChannel.global,
        senderId: 'rival-1',
        senderName: 'منافس السوق',
        senderAccountCode: 'KOM-RIVAL01',
        body: 'رسالة بعد الحظر يجب أن تختفي.',
        createdAtUtc: fakeUtc,
      ),
    );
    await tester.pump();
    expect(find.text('رسالة بعد الحظر يجب أن تختفي.'), findsNothing);

    await tester.tap(find.byKey(const Key('open_blocked_users_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BlockedUsersSheet), findsOneWidget);
    await tester.tap(find.byKey(const Key('unblock_user_rival-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.blocked, isEmpty);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('chat_tab_dm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.enterText(
      find.byKey(const Key('dm_recipient_code_field')),
      'KOM-PARTNER1',
    );
    await tester.enterText(
      find.byKey(const Key('chat_message_input')),
      'اتفاقية خاصة جاهزة',
    );
    await tester.tap(find.byKey(const Key('chat_send_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repo.lastSentChannel, ChatChannel.dm);
    expect(repo.lastRecipientAccountCode, 'KOM-PARTNER1');
    expect(find.text('اتفاقية خاصة جاهزة'), findsOneWidget);

    await repo.close();
  });
}
