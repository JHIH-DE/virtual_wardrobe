import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/outfit.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../services/profile_service.dart';
import 'retry_policy.dart';

/// The user-saved (`general`) outfits a garment appears in.
/// `GET /outfit/by-garments` also returns trip outfits; they're dropped here
/// so every caller agrees on the count. Re-fetched on
/// [OutfitService.garmentLinkChanges] — lazily, unless something listens.
final garmentOutfitsProvider = FutureProvider.family<List<Outfit>, int>((
  ref,
  garmentId,
) async {
  List<Outfit>? loaded;
  bool holds(bool Function(Outfit) test) => loaded?.any(test) ?? true;
  final changes = OutfitService.garmentLinkChanges.listen(
    (_) => ref.invalidateSelf(),
  );
  // Their ranges, and so their temperature_bands, can change: a garment
  // they wear edited, one of them given a range, or the offset.
  final garments = GarmentService.garmentChanges.listen((id) {
    if (holds((o) => o.garmentIds.contains(id))) ref.invalidateSelf();
  });
  final temperatures = OutfitService.outfitTemperatureChanges.listen((id) {
    if (holds((o) => o.id == id)) ref.invalidateSelf();
  });
  final offsets = ProfileService.temperatureOffsetChanges.listen(
    (_) => ref.invalidateSelf(),
  );
  ref.onDispose(() {
    changes.cancel();
    garments.cancel();
    temperatures.cancel();
    offsets.cancel();
  });
  final outfits = await OutfitService().getOutfitsByGarments([garmentId]);
  return loaded = outfits
      .where((o) => o.groupType == OutfitGroupType.general)
      .toList();
}, retry: appRetryPolicy);
