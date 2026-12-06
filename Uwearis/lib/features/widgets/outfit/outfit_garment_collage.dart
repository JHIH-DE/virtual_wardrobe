import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/garments_provider.dart';
import '../../../core/utils/outfit_garments.dart';
import '../garment/garment_collage.dart';

/// [GarmentCollage] for an outfit with no try-on photo (made in Create
/// Outfit's Manual mode), resolved from the closet.
class OutfitGarmentCollage extends ConsumerWidget {
  final List<int> garmentIds;

  const OutfitGarmentCollage({super.key, required this.garmentIds});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closet = ref.watch(garmentsProvider).value ?? const [];
    final byId = {
      for (final g in closet)
        if (g.id != null) g.id!: g,
    };
    final garments = sortGarmentsByCategory([
      for (final id in garmentIds)
        if (byId[id] != null) byId[id]!,
    ]);
    return GarmentCollage(garments: garments);
  }
}
