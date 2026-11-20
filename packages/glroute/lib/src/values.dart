part of 'route.dart';

/// How a route is travelled.
enum GLRouteMode {
  auto,
  bicycle,
  pedestrian,

  /// Straight lines between the points; needs no service and no navigation data.
  straight,
  bus,
  bikeshare,
  truck,
  taxi,
  motorScooter,
  motorcycle,
}

/// What a route may do at one of its points.
enum GLRoutePointType {
  /// A stop: U-turns are allowed, a leg ends and arrival and departure maneuvers are made.
  breakPoint,

  /// The route passes without a U-turn, a leg end or maneuvers.
  through,

  /// U-turns are allowed, but no leg ends and no maneuvers are made.
  via,

  /// A stop without U-turns: a leg ends and arrival and departure maneuvers are made.
  breakThrough,
}

/// The bicycle of [CostingOptionsBicycle].
enum GLRouteBikeType { road, hybrid, cross, mountain }

/// The pedestrian of [CostingOptionsPedestrian].
enum GLRoutePedestrianType {
  /// Not given: the routing engine uses its own default, which is [foot].
  defaultType,
  foot,

  /// Instructions with crossings and stairs for people who see little.
  blind,
  wheelchair,

  /// Better durations on trails; a type of the GLMap routing engine.
  hiking,
}

/// What a [GLRouteManeuver] asks the traveller to do.
enum GLManeuverType {
  none,
  start,
  startRight,
  startLeft,
  destination,
  destinationRight,
  destinationLeft,

  /// The road takes another name.
  becomes,

  /// Continue on the road.
  continueManeuver,
  slightRight,
  right,
  sharpRight,
  uturnRight,
  uturnLeft,
  sharpLeft,
  left,
  slightLeft,
  rampStraight,
  rampRight,
  rampLeft,
  exitRight,
  exitLeft,
  stayStraight,
  stayRight,
  stayLeft,
  merge,
  roundaboutEnter,
  roundaboutExit,
  ferryEnter,
  ferryExit,
  transit,
  transitTransfer,
  transitRemainOn,
  transitConnectionStart,
  transitConnectionTransfer,
  transitConnectionDestination,
  postTransitConnectionDestination,
  mergeRight,
  mergeLeft,
  elevatorEnter,
  stepsEnter,
  escalatorEnter,
  buildingEnter,
  buildingExit,
  levelChange,

  /// Park the vehicle and go on on foot.
  parkVehicle,
}

GLManeuverType _maneuverType(int value) =>
    value > 0 && value < GLManeuverType.values.length
    ? GLManeuverType.values[value]
    : GLManeuverType.none;

/// A direction a lane of a road allows; lanes carry sets of them.
enum GLRouteTurnLane {
  /// The lane has no arrow.
  none,
  through,
  sharpLeft,
  left,
  slightLeft,
  slightRight,
  right,
  sharpRight,

  /// A U-turn.
  reverse,
  mergeToLeft,
  mergeToRight,
}

int _laneMask(Set<GLRouteTurnLane> lanes) =>
    lanes.fold(0, (mask, lane) => mask | 1 << lane.index);

Set<GLRouteTurnLane> _lanes(int mask) => {
  for (final lane in GLRouteTurnLane.values)
    if (mask & 1 << lane.index != 0) lane,
};

/// A place a route goes through.
@immutable
class GLRoutePoint {
  const GLRoutePoint(
    this.point, {
    this.heading = double.nan,
    this.type = GLRoutePointType.breakPoint,
  }) : originalIndex = -1;

  const GLRoutePoint._(this.point, this.heading, this.type, this.originalIndex);

  final GLMapGeoPoint point;

  /// The direction of travel at the point in degrees clockwise from north; NaN for any.
  final double heading;
  final GLRoutePointType type;

  /// The position the point had in its request, which an optimized route may have changed; -1 when unknown.
  final int originalIndex;

  @override
  bool operator ==(Object other) =>
      other is GLRoutePoint &&
      other.point == point &&
      (other.heading == heading || other.heading.isNaN && heading.isNaN) &&
      other.type == type;

  @override
  int get hashCode => Object.hash(point, type);

  @override
  String toString() => 'GLRoutePoint($point, $heading, ${type.name})';
}
