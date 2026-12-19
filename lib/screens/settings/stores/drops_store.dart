import 'package:mobx/mobx.dart';
import 'package:onset/apis/twitch_community_service.dart';
import 'package:onset/apis/twitch_viewer_actions_service.dart';
import 'package:onset/models/drop_campaign.dart';

part 'drops_store.g.dart';

class DropsStore = DropsStoreBase with _$DropsStore;

abstract class DropsStoreBase with Store {
  DropsStoreBase({
    required TwitchCommunityService community,
    required TwitchViewerActionsService? actions,
    required String? Function() token,
    required String? Function() viewerId,
  }) : _community = community,
       _actions = actions,
       _token = token,
       _viewerId = viewerId;

  final TwitchCommunityService _community;
  final TwitchViewerActionsService? _actions;
  final String? Function() _token;
  final String? Function() _viewerId;

  @readonly
  var _sessionKnown = false;

  @readonly
  DropSession? _session;

  @readonly
  DropsInventory? _inventory;

  @readonly
  List<DropCampaign>? _campaigns;

  @readonly
  var _loading = false;

  @readonly
  var _loaded = false;

  @readonly
  String? _claimingDropId;

  bool get signedOut => _token()?.isNotEmpty != true;

  @action
  Future<void> refresh() async {
    final token = _token();
    if (token == null || token.isEmpty || _loading) return;
    _loading = true;
    try {
      final (inventory, campaigns, (known, session)) = await (
        _community.getDropsInventory(authToken: token),
        _community.getAvailableDropCampaigns(authToken: token),
        _community.getCurrentDropSession(
          userId: _viewerId() ?? '',
          authToken: token,
        ),
      ).wait;
      runInAction(() {
        _inventory = inventory;
        _campaigns = campaigns;
        _sessionKnown = known;
        _session = session;
      });
    } catch (_) {
      runInAction(() {
        _inventory = null;
        _campaigns = null;
        _sessionKnown = false;
        _session = null;
      });
    } finally {
      runInAction(() {
        _loading = false;
        _loaded = true;
      });
    }
  }

  @action
  Future<DropClaimResult?> claim(TimedDrop drop) async {
    final actions = _actions;
    final instance = drop.progress?.dropInstanceId;
    if (actions == null || instance == null || _claimingDropId != null) {
      return null;
    }
    final token = _token();
    if (token == null || token.isEmpty) return DropClaimResult.signedOut;
    _claimingDropId = drop.id;
    try {
      final result = await actions.claimDrop(
        dropInstanceId: instance,
        authToken: token,
      );
      if (result.isClaimed) await refresh();
      return result;
    } finally {
      runInAction(() => _claimingDropId = null);
    }
  }
}
