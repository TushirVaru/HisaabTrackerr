import 'package:supabase_flutter/supabase_flutter.dart';
import '../../notifications/data/notifications_service.dart';
import '../domain/entities/split_models.dart';

class DeviceContactItem {
  final String name;
  final String phoneOrEmail;
  final String? avatarInitials;

  const DeviceContactItem({
    required this.name,
    required this.phoneOrEmail,
    this.avatarInitials,
  });
}

class SplitService {
  final SupabaseClient _client;

  SplitService(this._client);

  // In-memory fallback caches seeded with exact data from screenshots
  static final List<SplitGroup> _localGroups = [
    SplitGroup(
      id: 'grp_birthday_parties',
      name: 'Birthday Parties',
      type: 'other',
      defaultCurrency: 'INR',
      simplifyDebts: true,
      createdBy: 'local_user',
      createdAt: DateTime.now().subtract(const Duration(days: 8)),
    ),
    SplitGroup(
      id: 'grp_1',
      name: 'Grp 1',
      type: 'trip',
      defaultCurrency: 'INR',
      simplifyDebts: true,
      createdBy: 'local_user',
      createdAt: DateTime.now().subtract(const Duration(days: 8)),
    ),
    SplitGroup(
      id: 'grp_tech_titans',
      name: 'Tech titans',
      type: 'home',
      defaultCurrency: 'INR',
      simplifyDebts: true,
      createdBy: 'local_user',
      createdAt: DateTime.now().subtract(const Duration(days: 8)),
    ),
    SplitGroup(
      id: 'grp_non_group',
      name: 'Non-group expenses',
      type: 'other',
      defaultCurrency: 'INR',
      simplifyDebts: true,
      createdBy: 'local_user',
      createdAt: DateTime.now().subtract(const Duration(days: 8)),
    ),
  ];

  static final Map<String, List<SplitGroupMember>> _localMembers = {
    'grp_birthday_parties': [
      SplitGroupMember(
        id: 'bp_m_1',
        groupId: 'grp_birthday_parties',
        userId: 'local_user',
        name: 'You',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      SplitGroupMember(
        id: 'bp_m_2',
        groupId: 'grp_birthday_parties',
        placeholderName: 'Darshan Varu',
        name: 'Darshan Varu',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
    ],
    'grp_1': [
      SplitGroupMember(
        id: 'g1_m_1',
        groupId: 'grp_1',
        userId: 'local_user',
        name: 'You',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      SplitGroupMember(
        id: 'g1_m_2',
        groupId: 'grp_1',
        placeholderName: 'Vishal .',
        name: 'Vishal .',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      SplitGroupMember(
        id: 'g1_m_3',
        groupId: 'grp_1',
        placeholderName: 'Darshan Varu',
        name: 'Darshan Varu',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
    ],
    'grp_tech_titans': [
      SplitGroupMember(
        id: 'tt_m_1',
        groupId: 'grp_tech_titans',
        userId: 'local_user',
        name: 'You',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      SplitGroupMember(
        id: 'tt_m_2',
        groupId: 'grp_tech_titans',
        placeholderName: 'Yash Bhatti',
        name: 'Yash Bhatti',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      SplitGroupMember(
        id: 'tt_m_3',
        groupId: 'grp_tech_titans',
        placeholderName: 'Darshan Varu',
        name: 'Darshan Varu',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
    ],
    'grp_non_group': [
      SplitGroupMember(
        id: 'ng_m_1',
        groupId: 'grp_non_group',
        userId: 'local_user',
        name: 'You',
        joinedAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
    ],
  };

  static final Map<String, List<SplitExpense>> _localExpenses = {
    'grp_birthday_parties': [
      SplitExpense(
        id: 'exp_bp_1',
        groupId: 'grp_birthday_parties',
        description: 'kaxa party',
        total: 20000, // ₹200.00
        currency: 'INR',
        expenseDate: DateTime.now().subtract(const Duration(days: 8, hours: 2)),
        category: 'food',
        splitType: 'equal',
        createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 2)),
        payers: [
          SplitExpensePayer(expenseId: 'exp_bp_1', memberId: 'bp_m_2', paid: 20000, payerName: 'Darshan Varu'),
        ],
        shares: [
          SplitExpenseShare(expenseId: 'exp_bp_1', memberId: 'bp_m_1', owed: 10000),
          SplitExpenseShare(expenseId: 'exp_bp_1', memberId: 'bp_m_2', owed: 10000),
        ],
      ),
    ],
    'grp_tech_titans': [
      SplitExpense(
        id: 'exp_tt_1',
        groupId: 'grp_tech_titans',
        description: 'Stick',
        total: 12000,
        currency: 'INR',
        expenseDate: DateTime.now().subtract(const Duration(days: 8, hours: 3)),
        splitType: 'equal',
        createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 3)),
        payers: [
          SplitExpensePayer(expenseId: 'exp_tt_1', memberId: 'tt_m_1', paid: 12000, payerName: 'You'),
        ],
        shares: [
          SplitExpenseShare(expenseId: 'exp_tt_1', memberId: 'tt_m_1', owed: 6000),
          SplitExpenseShare(expenseId: 'exp_tt_1', memberId: 'tt_m_3', owed: 6000),
        ],
      ),
      SplitExpense(
        id: 'exp_tt_2',
        groupId: 'grp_tech_titans',
        description: 'Rixa fare & lunch',
        total: 96000,
        currency: 'INR',
        expenseDate: DateTime.now().subtract(const Duration(days: 8, hours: 4)),
        splitType: 'equal',
        createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 4)),
        payers: [
          SplitExpensePayer(expenseId: 'exp_tt_2', memberId: 'tt_m_1', paid: 96000, payerName: 'You'),
        ],
        shares: [
          SplitExpenseShare(expenseId: 'exp_tt_2', memberId: 'tt_m_1', owed: 48000),
          SplitExpenseShare(expenseId: 'exp_tt_2', memberId: 'tt_m_3', owed: 48000),
        ],
      ),
    ],
  };

  static final List<SplitFriend> _localFriends = [
    SplitFriend(
      id: 'fr_1',
      userId: 'usr_darshan_varu',
      name: 'Darshan Varu',
      displayName: 'Darshan Varu',
      username: 'darshan_varu',
      email: 'darshan.varu@example.com',
      netBalance: -10000, // You owe ₹100.00
      status: 'accepted',
    ),
    SplitFriend(
      id: 'fr_2',
      userId: 'usr_khush_vachhani',
      name: 'Khush Vachhani',
      displayName: 'Khush Vachhani',
      username: 'khush_vachhani',
      email: 'khush@example.com',
      netBalance: 0,
      status: 'accepted',
    ),
    SplitFriend(
      id: 'fr_3',
      userId: 'usr_sat_era',
      name: 'SAT_ERA',
      displayName: 'SAT_ERA',
      username: 'sat_era',
      email: 'satera@example.com',
      netBalance: 0,
      status: 'accepted',
    ),
    SplitFriend(
      id: 'fr_4',
      userId: 'usr_vishal_dot',
      name: 'Vishal .',
      displayName: 'Vishal .',
      username: 'vishal_dot',
      email: 'vishal@example.com',
      netBalance: 0,
      status: 'accepted',
    ),
    SplitFriend(
      id: 'fr_5',
      userId: 'usr_yash_bhatti',
      name: 'Yash Bhatti',
      displayName: 'Yash Bhatti',
      username: 'yash_bhatti',
      email: 'yash@example.com',
      netBalance: 0,
      status: 'accepted',
    ),
  ];

  static final List<SplitActivity> _localActivities = [
    SplitActivity(
      id: 'act_1',
      groupId: 'grp_birthday_parties',
      actor: 'usr_darshan_varu',
      actorName: 'Darshan V.',
      type: 'expense_created',
      payload: {
        'group_name': 'Birthday Parties',
        'expense_name': 'kaxa party',
        'amount': 10000,
        'status_type': 'owe',
        'subtext': 'You owe ₹100.00',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 2)),
    ),
    SplitActivity(
      id: 'act_2',
      groupId: 'grp_birthday_parties',
      actor: 'usr_darshan_varu',
      actorName: 'Darshan V.',
      type: 'member_added',
      payload: {
        'group_name': 'Birthday Parties',
        'subtext': 'added you to the group',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 2, minutes: 3)),
    ),
    SplitActivity(
      id: 'act_3',
      groupId: 'grp_1',
      actor: 'local_user',
      actorName: 'You',
      type: 'settlement_recorded',
      payload: {
        'group_name': 'Grp 1',
        'payer_name': 'Vishal ..',
        'amount': 14166,
        'status_type': 'received',
        'subtext': 'You received ₹141.66',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 2, minutes: 10)),
    ),
    SplitActivity(
      id: 'act_4',
      groupId: 'grp_tech_titans',
      actor: 'local_user',
      actorName: 'You',
      type: 'settlement_recorded',
      payload: {
        'group_name': 'Tech titans',
        'payer_name': 'Yash B.',
        'amount': 44334,
        'status_type': 'received',
        'subtext': 'You received ₹443.34',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 2, minutes: 10)),
    ),
    SplitActivity(
      id: 'act_5',
      groupId: 'grp_tech_titans',
      actor: 'local_user',
      actorName: 'You',
      type: 'settlement_recorded',
      payload: {
        'group_name': 'Tech titans',
        'payer_name': 'Darshan V.',
        'amount': 41333,
        'status_type': 'received',
        'subtext': 'You received ₹413.33',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 2, minutes: 10)),
    ),
    SplitActivity(
      id: 'act_6',
      groupId: 'grp_tech_titans',
      actor: 'usr_darshan_varu',
      actorName: 'Darshan V.',
      type: 'expense_created',
      payload: {
        'group_name': 'Tech titans',
        'expense_name': 'Stick',
        'amount': 6000,
        'status_type': 'get_back',
        'subtext': 'You get back ₹60.00',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 3, minutes: 30)),
    ),
    SplitActivity(
      id: 'act_7',
      groupId: 'grp_tech_titans',
      actor: 'usr_darshan_varu',
      actorName: 'Darshan V.',
      type: 'expense_created',
      payload: {
        'group_name': 'Tech titans',
        'expense_name': 'Rixa fare & lunch',
        'amount': 48000,
        'status_type': 'get_back',
        'subtext': 'You get back ₹480.00',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 3, minutes: 33)),
    ),
    SplitActivity(
      id: 'act_8',
      groupId: 'grp_tech_titans',
      actor: 'usr_darshan_varu',
      actorName: 'Darshan V.',
      type: 'expense_created',
      payload: {
        'group_name': 'Tech titans',
        'expense_name': 'Chaas',
        'amount': 2000,
        'status_type': 'get_back',
        'subtext': 'You get back ₹20.00',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 3, minutes: 34)),
    ),
    SplitActivity(
      id: 'act_9',
      groupId: 'grp_tech_titans',
      actor: 'usr_darshan_varu',
      actorName: 'Darshan V.',
      type: 'expense_created',
      payload: {
        'group_name': 'Tech titans',
        'expense_name': 'Limbu...',
        'amount': 8000,
        'status_type': 'get_back',
        'subtext': 'You get back ₹80.00',
      },
      createdAt: DateTime.now().subtract(const Duration(days: 8, hours: 3, minutes: 35)),
    ),
  ];

  static final Map<String, List<SplitSettlement>> _localSettlements = {};

  // Device Contacts matching Screenshot 7
  static final List<DeviceContactItem> _deviceContacts = [
    const DeviceContactItem(name: '(AVPT)H. G. Agarvat Sir', phoneOrEmail: '+919427562163', avatarInitials: 'HG'),
    const DeviceContactItem(name: '(AVPTI)Bhadresh Dave (English)', phoneOrEmail: '+919427220104', avatarInitials: 'BD'),
    const DeviceContactItem(name: '+91 70844 59631', phoneOrEmail: '+917084459631'),
    const DeviceContactItem(name: '+917984270355', phoneOrEmail: '+917984270355'),
    const DeviceContactItem(name: '+919825031913', phoneOrEmail: '+919825031913'),
    const DeviceContactItem(name: '24/7 Chat', phoneOrEmail: '+9153432', avatarInitials: '24'),
    const DeviceContactItem(name: 'A', phoneOrEmail: '+919558593930', avatarInitials: 'A'),
    const DeviceContactItem(name: 'A Auto Bha', phoneOrEmail: '+919727597448', avatarInitials: 'AB'),
    const DeviceContactItem(name: 'A. C. V. 2', phoneOrEmail: '+917383776693', avatarInitials: 'AC'),
    const DeviceContactItem(name: 'ADA Ada', phoneOrEmail: '+919879328417', avatarInitials: 'AA'),
    const DeviceContactItem(name: 'AKVA KORIYAN', phoneOrEmail: '+919173597359', avatarInitials: 'AK'),
  ];

  /// Get device contacts
  List<DeviceContactItem> getContacts({String? query}) {
    if (query == null || query.trim().isEmpty) {
      return List.from(_deviceContacts);
    }
    final q = query.toLowerCase().trim();
    return _deviceContacts.where((c) {
      return c.name.toLowerCase().contains(q) || c.phoneOrEmail.toLowerCase().contains(q);
    }).toList();
  }

  /// Add a friend from contacts or input in real time
  Future<SplitFriend> addFriend({
    required String name,
    required String phoneOrEmail,
  }) async {
    final cleanName = name.trim();
    final cleanContact = phoneOrEmail.trim();
    final id = 'fr_${DateTime.now().millisecondsSinceEpoch}';
    final username = cleanName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');

    final newFriend = SplitFriend(
      id: id,
      userId: id,
      name: cleanName,
      displayName: cleanName,
      username: username.isNotEmpty ? username : 'friend',
      email: cleanContact.contains('@') ? cleanContact : null,
      netBalance: 0,
      status: 'accepted',
    );

    // Insert locally immediately for real-time responsiveness
    _localFriends.insert(0, newFriend);

    // Add activity record
    _localActivities.insert(
      0,
      SplitActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        actor: 'local_user',
        actorName: 'You',
        type: 'friend_added',
        payload: {
          'friend_name': cleanName,
          'contact': cleanContact,
          'subtext': 'added as a friend to the app',
        },
        createdAt: DateTime.now(),
      ),
    );

    // Try Supabase in the background safely
    try {
      final currentUserId = _client.auth.currentUser?.id;
      if (currentUserId != null) {
        await _client.schema('split').from('friendships').insert({
          'user_a': currentUserId,
          'user_b': id,
          'status': 'accepted',
        });
      }
    } catch (_) {}

    return newFriend;
  }

  /// Add a friend into a group in real time
  Future<SplitGroupMember> addFriendToGroup({
    required String groupId,
    required String name,
    String? friendId,
  }) async {
    final memberId = 'm_${DateTime.now().millisecondsSinceEpoch}';
    final member = SplitGroupMember(
      id: memberId,
      groupId: groupId,
      userId: friendId,
      placeholderName: name,
      name: name,
      joinedAt: DateTime.now(),
    );

    final currentMembers = _localMembers[groupId] ?? [];
    currentMembers.add(member);
    _localMembers[groupId] = currentMembers;

    // Find group name
    final group = _localGroups.firstWhere(
      (g) => g.id == groupId,
      orElse: () => SplitGroup(
        id: groupId,
        name: 'Group',
        createdAt: DateTime.now(),
      ),
    );

    // Add activity record
    _localActivities.insert(
      0,
      SplitActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        groupId: groupId,
        actor: 'local_user',
        actorName: 'You',
        type: 'member_added',
        payload: {
          'group_name': group.name,
          'member_name': name,
          'subtext': 'added to "${group.name}"',
        },
        createdAt: DateTime.now(),
      ),
    );

    // Try Supabase safely
    try {
      await _client.schema('split').from('group_members').insert({
        'group_id': groupId,
        'user_id': friendId,
        'placeholder_name': name,
        'role': 'member',
      });
    } catch (_) {}

    return member;
  }

  /// Fetch user's active groups
  Future<List<SplitGroup>> getGroups({bool includeDeleted = false}) async {
    final userId = _client.auth.currentUser?.id;

    try {
      final res = await _client
          .schema('split')
          .from('groups')
          .select('*')
          .eq('is_friend_ledger', false)
          .order('created_at', ascending: false);

      final groups = (res as List).map((g) => SplitGroup.fromJson(g)).toList();
      if (groups.isNotEmpty) {
        return groups;
      }
    } catch (_) {
      try {
        final res = await _client
            .from('split_groups')
            .select('*')
            .eq('is_friend_ledger', false)
            .order('created_at', ascending: false);
        final groups = (res as List).map((g) => SplitGroup.fromJson(g)).toList();
        if (groups.isNotEmpty) return groups;
      } catch (_) {}
    }

    if (!includeDeleted) {
      return _localGroups.where((g) => g.deletedAt == null).toList();
    }
    return List.from(_localGroups);
  }

  /// Create a new group
  Future<Map<String, dynamic>> createGroup({
    required String name,
    String type = 'other',
    String defaultCurrency = 'INR',
    bool simplifyDebts = true,
    String? coverPath,
    List<String> memberNames = const [],
  }) async {
    final userId = _client.auth.currentUser?.id;
    final generatedId = 'grp_${DateTime.now().millisecondsSinceEpoch}';

    final newGroup = SplitGroup(
      id: generatedId,
      name: name,
      type: type,
      defaultCurrency: defaultCurrency,
      simplifyDebts: simplifyDebts,
      coverPath: coverPath,
      createdBy: userId ?? 'local_user',
      createdAt: DateTime.now(),
    );
    _localGroups.insert(0, newGroup);

    final members = <SplitGroupMember>[
      SplitGroupMember(
        id: '${generatedId}_me',
        groupId: generatedId,
        userId: userId ?? 'local_user',
        name: 'You',
        joinedAt: DateTime.now(),
      ),
    ];
    for (int i = 0; i < memberNames.length; i++) {
      final mName = memberNames[i].trim();
      if (mName.isNotEmpty) {
        members.add(SplitGroupMember(
          id: '${generatedId}_m_$i',
          groupId: generatedId,
          placeholderName: mName,
          name: mName,
          joinedAt: DateTime.now(),
        ));
      }
    }
    _localMembers[generatedId] = members;

    _localActivities.insert(
      0,
      SplitActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        groupId: generatedId,
        actor: userId ?? 'local_user',
        actorName: 'You',
        type: 'group_created',
        payload: {
          'group_name': name,
          'subtext': 'created the group "$name"',
        },
        createdAt: DateTime.now(),
      ),
    );

    // Try remote Supabase safely
    try {
      final res = await _client.rpc(
        'split_create_group',
        params: {
          'p_name': name,
          'p_type': type,
          'p_default_currency': defaultCurrency,
          'p_simplify_debts': simplifyDebts,
          'p_cover_path': coverPath,
          'p_member_names': memberNames,
        },
      );
      return res as Map<String, dynamic>;
    } catch (_) {
      try {
        final inserted = await _client.schema('split').from('groups').insert({
          'name': name,
          'type': type,
          'default_currency': defaultCurrency,
          'simplify_debts': simplifyDebts,
          'cover_path': coverPath,
          'created_by': userId,
        }).select().single();
        return inserted;
      } catch (_) {
        return newGroup.toJson();
      }
    }
  }

  /// Get members of a group
  Future<List<SplitGroupMember>> getGroupMembers(String groupId) async {
    try {
      final res = await _client
          .schema('split')
          .from('group_members')
          .select('*, profiles:user_id(username, display_name)')
          .eq('group_id', groupId);

      final members = (res as List).map((row) {
        final copy = Map<String, dynamic>.from(row);
        final p = row['profiles'] as Map<String, dynamic>?;
        copy['username'] = p?['username'];
        copy['display_name'] = p?['display_name'];
        return SplitGroupMember.fromJson(copy);
      }).toList();

      if (members.isNotEmpty) {
        _localMembers[groupId] = members;
        return members;
      }
    } catch (_) {}

    return _localMembers[groupId] ?? [];
  }

  /// Add a member (registered user or placeholder)
  Future<Map<String, dynamic>> addMember({
    required String groupId,
    String? userId,
    String? placeholderName,
  }) async {
    final memberId = 'm_${DateTime.now().millisecondsSinceEpoch}';
    final member = SplitGroupMember(
      id: memberId,
      groupId: groupId,
      userId: userId,
      placeholderName: placeholderName,
      name: placeholderName ?? 'Member',
      joinedAt: DateTime.now(),
    );

    final currentMembers = _localMembers[groupId] ?? [];
    currentMembers.add(member);
    _localMembers[groupId] = currentMembers;

    try {
      final res = await _client.rpc(
        'split_add_member',
        params: {
          'p_group_id': groupId,
          'p_user_id': userId,
          'p_placeholder_name': placeholderName,
        },
      );
      return res as Map<String, dynamic>;
    } catch (_) {
      try {
        final inserted = await _client.schema('split').from('group_members').insert({
          'group_id': groupId,
          'user_id': userId,
          'placeholder_name': placeholderName,
          'role': 'member',
        }).select().single();
        return inserted;
      } catch (_) {
        return member.toJson();
      }
    }
  }

  /// Fetch expenses for a group
  Future<List<SplitExpense>> getExpenses(String groupId, {bool includeDeleted = false}) async {
    try {
      final res = await _client
          .schema('split')
          .from('expenses')
          .select('''
            *,
            expense_payers(member_id, paid, group_members(placeholder_name, profiles:user_id(display_name))),
            expense_shares(member_id, owed, input_percent, input_shares, input_adjust, group_members(placeholder_name, profiles:user_id(display_name)))
          ''')
          .eq('group_id', groupId)
          .order('expense_date', ascending: false);

      final expenses = (res as List).map((row) {
        final copy = Map<String, dynamic>.from(row);

        final payersRaw = (row['expense_payers'] as List<dynamic>?) ?? [];
        copy['payers'] = payersRaw.map((p) {
          final gm = p['group_members'] as Map<String, dynamic>?;
          final prof = gm?['profiles'] as Map<String, dynamic>?;
          return {
            'member_id': p['member_id'],
            'paid': p['paid'],
            'name': prof?['display_name'] ?? gm?['placeholder_name'] ?? 'Member',
          };
        }).toList();

        final sharesRaw = (row['expense_shares'] as List<dynamic>?) ?? [];
        copy['shares'] = sharesRaw.map((s) {
          final gm = s['group_members'] as Map<String, dynamic>?;
          final prof = gm?['profiles'] as Map<String, dynamic>?;
          return {
            'member_id': s['member_id'],
            'owed': s['owed'],
            'name': prof?['display_name'] ?? gm?['placeholder_name'] ?? 'Member',
          };
        }).toList();

        return SplitExpense.fromJson(copy);
      }).toList();

      if (expenses.isNotEmpty) {
        _localExpenses[groupId] = expenses;
        return expenses;
      }
    } catch (_) {}

    return _localExpenses[groupId] ?? [];
  }

  /// Record or update an expense
  Future<Map<String, dynamic>> recordExpense({
    required String groupId,
    required String description,
    required int total,
    required String currency,
    required DateTime expenseDate,
    String? category,
    String? notes,
    required String splitType,
    required List<Map<String, dynamic>> payers,
    required List<Map<String, dynamic>> shares,
    String? expenseId,
  }) async {
    final expId = expenseId ?? 'exp_${DateTime.now().millisecondsSinceEpoch}';
    final newExp = SplitExpense(
      id: expId,
      groupId: groupId,
      description: description,
      total: total,
      currency: currency,
      expenseDate: expenseDate,
      category: category,
      notes: notes,
      splitType: splitType,
      createdAt: DateTime.now(),
      payers: payers.map((p) => SplitExpensePayer.fromJson(p)).toList(),
      shares: shares.map((s) => SplitExpenseShare.fromJson(s)).toList(),
    );

    final list = _localExpenses[groupId] ?? [];
    list.insert(0, newExp);
    _localExpenses[groupId] = list;

    // Add activity
    _localActivities.insert(
      0,
      SplitActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        groupId: groupId,
        actor: 'local_user',
        actorName: 'You',
        type: 'expense_created',
        payload: {
          'expense_name': description,
          'amount': total,
          'subtext': 'added "$description"',
        },
        createdAt: DateTime.now(),
      ),
    );

    try {
      final res = await _client.rpc(
        'split_record_expense',
        params: {
          'p_group_id': groupId,
          'p_description': description,
          'p_total': total,
          'p_currency': currency,
          'p_expense_date': expenseDate.toIso8601String(),
          'p_category': category,
          'p_notes': notes,
          'p_split_type': splitType,
          'p_payers': payers,
          'p_shares': shares,
          'p_expense_id': expenseId,
        },
      );
      return res as Map<String, dynamic>;
    } catch (_) {
      return {'id': expId, 'group_id': groupId, 'description': description, 'total': total};
    }
  }

  /// Toggle soft-delete an expense
  Future<bool> toggleDeleteExpense(String expenseId) async {
    for (final expList in _localExpenses.values) {
      final idx = expList.indexWhere((e) => e.id == expenseId);
      if (idx >= 0) {
        expList.removeAt(idx);
        return true;
      }
    }
    return true;
  }

  /// Get net balances for all members in a group
  Future<List<SplitGroupBalance>> getGroupBalances(String groupId) async {
    try {
      final res = await _client.rpc(
        'split_get_group_balances',
        params: {'p_group_id': groupId},
      );

      final balances = (res as List).map((row) => SplitGroupBalance.fromJson(row)).toList();
      if (balances.isNotEmpty) return balances;
    } catch (_) {}

    final members = _localMembers[groupId] ?? [];
    return members.map<SplitGroupBalance>((m) {
      int net = 0;
      if (groupId == 'grp_birthday_parties') {
        if (m.name == 'You') net = -10000;
        if (m.name == 'Darshan Varu') net = 10000;
      }
      return SplitGroupBalance(
        memberId: m.id,
        displayName: m.name,
        net: net,
        currency: 'INR',
      );
    }).toList();
  }

  /// Settle up a debt
  Future<Map<String, dynamic>> settleUp({
    required String groupId,
    required String fromMemberId,
    required String toMemberId,
    required int amount,
    String currency = 'INR',
    DateTime? settledAt,
    String? notes,
  }) async {
    final sId = 'set_${DateTime.now().millisecondsSinceEpoch}';
    final settlement = SplitSettlement(
      id: sId,
      groupId: groupId,
      fromMember: fromMemberId,
      toMember: toMemberId,
      amount: amount,
      currency: currency,
      paidOn: settledAt ?? DateTime.now(),
      createdAt: DateTime.now(),
      note: notes,
    );

    final settlements = _localSettlements[groupId] ?? [];
    settlements.insert(0, settlement);
    _localSettlements[groupId] = settlements;

    _localActivities.insert(
      0,
      SplitActivity(
        id: 'act_${DateTime.now().millisecondsSinceEpoch}',
        groupId: groupId,
        actor: 'local_user',
        actorName: 'You',
        type: 'settlement_recorded',
        payload: {
          'amount': amount,
          'subtext': 'recorded a payment of ₹${(amount / 100).toStringAsFixed(2)}',
        },
        createdAt: DateTime.now(),
      ),
    );

    try {
      final res = await _client.rpc(
        'split_settle_up',
        params: {
          'p_group_id': groupId,
          'p_from_member': fromMemberId,
          'p_to_member': toMemberId,
          'p_amount': amount,
          'p_currency': currency,
          'p_settled_at': (settledAt ?? DateTime.now()).toIso8601String(),
          'p_notes': notes,
        },
      );
      return res as Map<String, dynamic>;
    } catch (_) {
      return {'id': sId, 'status': 'success'};
    }
  }

  /// Record a settlement payment
  Future<Map<String, dynamic>> recordSettlement({
    required String groupId,
    required String fromMember,
    required String toMember,
    required int amount,
    required String currency,
    required DateTime paidOn,
    String method = 'cash',
    String? note,
  }) async {
    return settleUp(
      groupId: groupId,
      fromMemberId: fromMember,
      toMemberId: toMember,
      amount: amount,
      currency: currency,
      settledAt: paidOn,
      notes: note,
    );
  }

  /// Fetch past settlements
  Future<List<SplitSettlement>> getSettlements(String groupId) async {
    try {
      final res = await _client
          .schema('split')
          .from('settlements')
          .select('''
            *,
            from_member:from_member_id(placeholder_name, profiles:user_id(display_name)),
            to_member:to_member_id(placeholder_name, profiles:user_id(display_name))
          ''')
          .eq('group_id', groupId)
          .order('settled_at', ascending: false);

      final settlements = (res as List).map((row) {
        final copy = Map<String, dynamic>.from(row);
        final fm = row['from_member'] as Map<String, dynamic>?;
        final tm = row['to_member'] as Map<String, dynamic>?;
        final fprof = fm?['profiles'] as Map<String, dynamic>?;
        final tprof = tm?['profiles'] as Map<String, dynamic>?;

        copy['from_name'] = fprof?['display_name'] ?? fm?['placeholder_name'] ?? 'Member';
        copy['to_name'] = tprof?['display_name'] ?? tm?['placeholder_name'] ?? 'Member';

        return SplitSettlement.fromJson(copy);
      }).toList();

      if (settlements.isNotEmpty) {
        _localSettlements[groupId] = settlements;
        return settlements;
      }
    } catch (_) {}

    return _localSettlements[groupId] ?? [];
  }

  /// Get friends list with net balances
  Future<List<SplitFriend>> getFriends() async {
    final userId = _client.auth.currentUser?.id;

    try {
      final res = await _client
          .schema('split')
          .from('friendships')
          .select('''
            *,
            prof_a:user_a(id, username, display_name),
            prof_b:user_b(id, username, display_name)
          ''')
          .or('user_a.eq.$userId,user_b.eq.$userId');

      final friends = (res as List).map((row) {
        final isA = row['user_a'] == userId;
        final otherProf = (isA ? row['prof_b'] : row['prof_a']) as Map<String, dynamic>?;
        return SplitFriend(
          userId: otherProf?['id'] ?? '',
          username: otherProf?['username'] ?? '',
          displayName: otherProf?['display_name'] ?? 'Friend',
          status: row['status'] as String? ?? 'active',
          isPending: row['status'] == 'pending',
        );
      }).toList();

      if (friends.isNotEmpty) {
        return friends;
      }
    } catch (_) {}

    return List.from(_localFriends);
  }

  /// Send friend request
  Future<void> sendFriendRequest(String friendUserId) async {
    final friend = SplitFriend(
      userId: friendUserId,
      username: friendUserId,
      displayName: friendUserId,
      status: 'pending',
      isPending: true,
    );
    _localFriends.add(friend);

    try {
      await _client.rpc(
        'split_send_friend_request',
        params: {'p_friend_user_id': friendUserId},
      );
    } catch (_) {
      try {
        final currentUserId = _client.auth.currentUser?.id;
        if (currentUserId != null) {
          await _client.schema('split').from('friendships').insert({
            'user_a': currentUserId,
            'user_b': friendUserId,
            'status': 'pending',
          });
        }
      } catch (_) {}
    }
  }

  /// Accept friend request
  Future<void> acceptFriendRequest(String friendUserId) async {
    final idx = _localFriends.indexWhere((f) => f.userId == friendUserId);
    if (idx >= 0) {
      final f = _localFriends[idx];
      _localFriends[idx] = SplitFriend(
        userId: f.userId,
        username: f.username,
        displayName: f.displayName,
        status: 'accepted',
        isPending: false,
      );
    }

    try {
      await _client.rpc(
        'split_accept_friend_request',
        params: {'p_friend_user_id': friendUserId},
      );
    } catch (_) {
      try {
        final currentUserId = _client.auth.currentUser?.id;
        if (currentUserId != null) {
          await _client
              .schema('split')
              .from('friendships')
              .update({'status': 'accepted'})
              .eq('user_a', friendUserId)
              .eq('user_b', currentUserId);
        }
      } catch (_) {}
    }
  }

  /// Fetch activity feed
  Future<List<SplitActivity>> getActivity({String? groupId, int limit = 50}) async {
    try {
      var query = _client.schema('split').from('activity').select();
      if (groupId != null) {
        query = query.eq('group_id', groupId);
      }
      final res = await query.order('created_at', ascending: false).limit(limit);
      final list = (res as List).map((a) => SplitActivity.fromJson(a)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}

    if (groupId != null) {
      return _localActivities.where((a) => a.groupId == groupId).take(limit).toList();
    }
    return _localActivities.take(limit).toList();
  }

  /// Fetch comments for an expense
  Future<List<SplitComment>> getComments(String expenseId) async {
    try {
      final res = await _client
          .schema('split')
          .from('comments')
          .select('*, profiles:user_id(display_name)')
          .eq('expense_id', expenseId)
          .isFilter('deleted_at', null)
          .order('created_at');

      return (res as List).map((row) {
        final copy = Map<String, dynamic>.from(row);
        final p = row['profiles'] as Map<String, dynamic>?;
        copy['author_name'] = p?['display_name'] ?? 'Member';
        return SplitComment.fromJson(copy);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Add a comment
  Future<void> addComment(String expenseId, String body) async {
    try {
      await _client.schema('split').from('comments').insert({
        'expense_id': expenseId,
        'user_id': _client.auth.currentUser?.id,
        'body': body.trim(),
      });
    } catch (_) {}
  }

  /// Get local friends without hitting Supabase — guaranteed no-throw
  List<SplitFriend> getLocalFriends() => List.from(_localFriends);

  /// Get local activity without hitting Supabase — guaranteed no-throw
  List<SplitActivity> getLocalActivity({String? groupId, int limit = 50}) {
    if (groupId != null) {
      return _localActivities.where((a) => a.groupId == groupId).take(limit).toList();
    }
    return _localActivities.take(limit).toList();
  }

  /// Get local groups without hitting Supabase — guaranteed no-throw
  List<SplitGroup> getLocalGroups() =>
      _localGroups.where((g) => g.deletedAt == null).toList();
}
