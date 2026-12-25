/// A place of the demo, and how its seats are split.
class const DemoVenue({
  required final String name,
  required final String city,
  required final String address,

  /// The best ones first.
  required final List<DemoSector> sectors,
});

class const DemoSector(
  final String name, {
  required final int rows,
  required final int seatsPerRow,
});
