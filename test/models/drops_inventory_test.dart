import 'package:flutter_test/flutter_test.dart';
import 'package:onset/models/drop_campaign.dart';

import '../fixtures/drops_gql_payloads.dart';

void main() {
  group('DropsInventory.tryParse', () {
    test('reads campaigns in progress and the rewards, newest first', () {
      final inventory = DropsInventory.tryParse(inventoryResponse())!;

      final campaign = inventory.inProgress.single;
      expect(campaign.name, 'Season Rewards');
      expect(campaign.gameName, 'World of Warcraft');
      expect(campaign.startAt, DateTime.utc(2026, 12, 1, 18));
      expect(campaign.boxArtUrl!.path, '/ttv-boxart/18122-285x380.jpg');
      final drop = campaign.drops.single;
      expect(drop.fraction, 0.5);
      expect(drop.state, DropState.inProgress);

      expect(inventory.obtained.map((r) => r.id), ['new', 'old']);
      final pet = inventory.obtained.first;
      expect(pet.isConnected, isFalse);
      expect(pet.gameName, 'World of Warcraft');
      expect(pet.accountLinkUrl, Uri.parse('https://example.com/link'));
      expect(pet.lastAwardedAt, DateTime.utc(2026, 12, 10, 10));
      expect(inventory.obtained.last.accountLinkUrl, isNull);
    });

    test('a complete drop is claimable', () {
      final inventory = DropsInventory.tryParse(
        inventoryResponse(
          campaigns: [inventoryCampaign(watched: 120, instance: 'inst-1')],
        ),
      )!;
      expect(
        inventory.inProgress.single.drops.single.state,
        DropState.claimable,
      );
    });

    test('missing lists are empty, broken entries are skipped', () {
      final inventory = DropsInventory.tryParse({
        'data': {
          'currentUser': {
            'inventory': {
              'gameEventDrops': [
                'junk',
                {'benefit': null},
                {
                  'benefit': {'id': 'x'},
                },
              ],
            },
          },
        },
      })!;
      expect(inventory.inProgress, isEmpty);
      expect(inventory.obtained.single.name, '');
      expect(inventory.obtained.single.isConnected, isTrue);
    });

    test('no inventory or an error is unreadable', () {
      expect(DropsInventory.tryParse(null), isNull);
      expect(
        DropsInventory.tryParse({
          'data': {'currentUser': null},
        }),
        isNull,
      );
      expect(
        DropsInventory.tryParse({
          'errors': [
            {'message': 'failed'},
          ],
        }),
        isNull,
      );
    });
  });

  group('DropCampaign.listFromCurrentUser', () {
    test('reads the open campaigns', () {
      final campaigns = DropCampaign.listFromCurrentUser(
        availableCampaignsResponse(),
      )!;
      expect(campaigns.map((c) => c.id), ['campaign-1', 'c2']);
      expect(campaigns.last.isAccountConnected, isFalse);
      expect(campaigns.first.detailsUrl!.host, 'www.twitch.tv');
    });

    test('null list is empty, a missing user is unreadable', () {
      expect(
        DropCampaign.listFromCurrentUser({
          'data': {
            'currentUser': {'dropCampaigns': null},
          },
        }),
        isEmpty,
      );
      expect(DropCampaign.listFromCurrentUser({'data': {}}), isNull);
      expect(
        DropCampaign.listFromCurrentUser({
          'data': {
            'currentUser': {'dropCampaigns': 'x'},
          },
        }),
        isNull,
      );
    });
  });

  group('DropSession.tryParse', () {
    test('reads the channel and game counted', () {
      final (known, session) = DropSession.tryParse(dropSessionResponse());
      expect(known, isTrue);
      expect(session!.channelId, '123');
      expect(session.channelLogin, 'shroud');
      expect(session.gameName, 'World of Warcraft');
    });

    test('no session is known and empty', () {
      final (known, session) = DropSession.tryParse(
        dropSessionResponse(active: false),
      );
      expect(known, isTrue);
      expect(session, isNull);
    });

    test('an unreadable answer is unknown', () {
      expect(DropSession.tryParse(null), (false, null));
      expect(
        DropSession.tryParse({
          'data': {'user': null},
        }),
        (false, null),
      );
      expect(
        DropSession.tryParse({
          'data': {
            'user': {'id': '1'},
          },
        }),
        (false, null),
      );
    });
  });
}
