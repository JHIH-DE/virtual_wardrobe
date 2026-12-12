import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/core/providers/trips_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';
import 'package:uwearis/data/profile_data.dart';
import 'package:uwearis/data/trip.dart';
import 'package:uwearis/data/user_profile.dart';

// Provider fakes whose build() serves a fixed list instead of fetching:
// `garmentsProvider.overrideWith(() => SeededGarmentsNotifier(closet))`.
// Everything else — mutations, refreshIfNeeded — is the real notifier's.
// A fake that delays, fails, counts calls or stubs another method stays in
// its own test file.

/// [refreshReseeds]: `refresh()` puts [seed] back without fetching. Off,
/// `refresh()` is the real one, which fetches.
class SeededGarmentsNotifier extends GarmentsNotifier {
  SeededGarmentsNotifier(this.seed, {this.refreshReseeds = false});

  final List<Garment> seed;
  final bool refreshReseeds;

  @override
  Future<List<Garment>> build() async => seed;

  @override
  Future<void> refresh() => refreshReseeds ? _reseed() : super.refresh();

  Future<void> _reseed() async => state = AsyncData(seed);
}

/// See [SeededGarmentsNotifier] for [refreshReseeds].
class SeededOutfitsNotifier extends OutfitsNotifier {
  /// Each outfit in [outfits] becomes its own one-version group.
  SeededOutfitsNotifier(List<Outfit> outfits, {bool refreshReseeds = false})
    : this.groups(
        outfits.map(singleVersionGroup).toList(),
        refreshReseeds: refreshReseeds,
      );

  SeededOutfitsNotifier.groups(this.seed, {this.refreshReseeds = false});

  final List<OutfitGroup> seed;
  final bool refreshReseeds;

  @override
  Future<List<OutfitGroup>> build() async => seed;

  @override
  Future<void> refresh() => refreshReseeds ? _reseed() : super.refresh();

  Future<void> _reseed() async => state = AsyncData(seed);
}

/// [outfit] as the only version of an unnamed group.
OutfitGroup singleVersionGroup(Outfit outfit) =>
    OutfitGroup(groupId: outfit.groupId, versions: [outfit]);

class SeededDailyOutfitNotifier extends DailyOutfitNotifier {
  SeededDailyOutfitNotifier(this.seed);

  final List<Outfit> seed;

  @override
  Future<DailyOutfitPlan> build() async => dailyPlanOf(seed);
}

/// [outfits] as a plan; one already a plan is kept as is.
DailyOutfitPlan dailyPlanOf(List<Outfit> outfits) =>
    outfits is DailyOutfitPlan ? outfits : DailyOutfitPlan(outfits);

class SeededTripsNotifier extends TripsNotifier {
  SeededTripsNotifier(this.seed);

  final List<Trip> seed;

  @override
  Future<List<Trip>> build() async => seed;
}

/// A profile that already has a virtual model, so a flow behind
/// `ensureVirtualModelReady` (anything that ends in a try-on) goes on.
class SeededProfileNotifier extends ProfileNotifier {
  SeededProfileNotifier([this.data = withVirtualModel]);

  static const withVirtualModel = ProfileData(
    profile: UserProfile(name: 'Test User'),
    bodyRefUrl: 'https://example.com/body.jpg',
    baseModelUrl: 'https://example.com/base-model.jpg',
  );

  final ProfileData data;

  @override
  Future<ProfileData> build() async => data;
}
