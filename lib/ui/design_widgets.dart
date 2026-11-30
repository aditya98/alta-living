import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/models.dart';
import '../app/controller.dart';
import 'widgets.dart';
import 'homes_map.dart';

class DiscoverySearchBar extends StatelessWidget {
  const DiscoverySearchBar({
    super.key,
    required this.search,
    required this.onChanged,
    required this.onClear,
    required this.onDates,
    required this.onFilters,
    required this.start,
    required this.end,
    required this.filtersActive,
  });
  final TextEditingController search;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear, onDates, onFilters;
  final DateTime start, end;
  final bool filtersActive;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 650;
      final field = TextField(
        controller: search,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: compact
              ? 'Where in Bengaluru?'
              : 'Neighbourhood or home name',
          labelText: compact ? null : 'Where',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          labelStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AltaColors.ink,
          ),
          hintStyle: const TextStyle(fontSize: 12, color: AltaColors.muted),
          prefixIcon: compact ? const Icon(Icons.search, size: 22) : null,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 24,
            vertical: 18,
          ),
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: onClear,
                  icon: const Icon(Icons.close, size: 18),
                ),
        ),
      );
      final dateControl = InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onDates,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Your stay',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 5),
              Text(
                '${dateLabel(start)} — ${dateLabel(end)}',
                style: const TextStyle(fontSize: 12, color: AltaColors.muted),
              ),
            ],
          ),
        ),
      );
      final filter = IconButton.filled(
        tooltip: filtersActive ? 'Filters · active' : 'Filters',
        onPressed: onFilters,
        style: IconButton.styleFrom(
          backgroundColor: AltaColors.forest,
          padding: const EdgeInsets.all(16),
        ),
        icon: const Icon(Icons.tune, size: 21),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(40),
              border: Border.all(color: AltaColors.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A202D28),
                  blurRadius: 18,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: compact
                ? Row(
                    children: [
                      Expanded(child: field),
                      Padding(padding: const EdgeInsets.all(7), child: filter),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(flex: 5, child: field),
                      Container(width: 1, height: 34, color: AltaColors.line),
                      Expanded(flex: 4, child: dateControl),
                      Padding(padding: const EdgeInsets.all(8), child: filter),
                    ],
                  ),
          ),
          if (compact) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                label: Text('${dateLabel(start)} — ${dateLabel(end)}'),
                onPressed: onDates,
              ),
            ),
          ],
        ],
      );
    },
  );
}

class DiscoveryCategory extends StatelessWidget {
  const DiscoveryCategory({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      constraints: const BoxConstraints(minWidth: 84),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 11),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: selected ? AltaColors.forest : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 25,
            color: selected ? AltaColors.forest : AltaColors.muted,
          ),
          const SizedBox(height: 9),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AltaColors.forest : AltaColors.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class AltaIntroBanner extends StatelessWidget {
  const AltaIntroBanner({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AltaColors.yellow.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'A HOME, NOT A LOCK-IN',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Move in. Live on your terms.',
                    style: TextStyle(
                      fontSize: box.maxWidth < 600 ? 21 : 25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.7,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Furnished spaces. Flexible stays. A little less life admin.',
                    style: TextStyle(fontSize: 12, height: 1.6),
                  ),
                  TextButton.icon(
                    onPressed: () => context.go('/how-it-works'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: AltaColors.forest,
                    ),
                    icon: const Icon(Icons.arrow_forward, size: 16),
                    label: const Text(
                      'Meet a different way to live',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (box.maxWidth >= 700)
            SizedBox(
              width: 240,
              height: 165,
              child: Image.asset(
                'assets/images/lantern.jpg',
                fit: BoxFit.cover,
              ),
            ),
        ],
      ),
    ),
  );
}

class PropertyMosaic extends StatelessWidget {
  const PropertyMosaic({super.key, required this.home});
  final Home home;
  Widget photo(String path) => path.startsWith('assets/')
      ? Image.asset(
          path,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => const ColoredBox(
            color: AltaColors.pale,
            child: Center(child: Icon(Icons.home_outlined, size: 42)),
          ),
        )
      : Image.network(
          path,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => const ColoredBox(
            color: AltaColors.pale,
            child: Center(child: Icon(Icons.home_outlined, size: 42)),
          ),
        );
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final images = home.gallery;
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: AspectRatio(
          aspectRatio: box.maxWidth < 650 ? 1.25 : 2.12,
          child: InkWell(
            onTap: () => context.go('/homes/${home.id}/photos'),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (box.maxWidth < 650 || images.length == 1)
                  photo(images.first)
                else
                  Row(
                    children: [
                      Expanded(flex: 6, child: photo(images.first)),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 4,
                        child: images.length == 2
                            ? photo(images[1])
                            : Column(
                                children: [
                                  Expanded(child: photo(images[1])),
                                  const SizedBox(height: 8),
                                  Expanded(child: photo(images[2])),
                                ],
                              ),
                      ),
                    ],
                  ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AltaColors.ink,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => context.go('/homes/${home.id}/photos'),
                    icon: const Icon(Icons.grid_view, size: 17),
                    label: Text(
                      'Show all ${images.length} photos',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class ListingMapSplit extends StatelessWidget {
  const ListingMapSplit({
    super.key,
    required this.homes,
    required this.controller,
  });
  final List<Home> homes;
  final LivingController controller;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 980) {
        return HomesMap(homes: homes);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: SizedBox(
              height: 620,
              child: ListView.separated(
                itemCount: homes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (context, i) => Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.go('/homes/${homes[i].id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 100,
                            height: 110,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: HomePhoto(home: homes[i]),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  homes[i].name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  '${homes[i].area} · ${homes[i].unitType}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AltaColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '${money(homes[i].monthlyRent)} / month',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  homes[i].availableUnits > 0
                                      ? 'Available for dates'
                                      : 'Unavailable for dates',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AltaColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 26),
          Expanded(flex: 6, child: HomesMap(homes: homes, height: 620)),
        ],
      );
    },
  );
}
