part of 'route.dart';

// Costing options of the travel modes, named as in the routing engine. A NaN number
// keeps the default of the routing engine; use values are between 0, avoid, and 1, favor.

/// Penalties and costs in seconds that the travel modes share.
class CostingOptionsPenalties {
  /// Added when the route moves to a road with another name; more gives fewer maneuvers. Default 5.
  double maneuverPenalty = double.nan;

  /// The time a gate takes. Default 30.
  double gateCost = double.nan;

  /// Added at a gate without access information. Default 300.
  double gatePenalty = double.nan;

  /// The time a border between countries takes. Default 600.
  double countryCrossingCost = double.nan;

  /// Added at a border between countries, to stay inside one. Default 0.
  double countryCrossingPenalty = double.nan;

  /// Added when the route moves to a service road. Default 0 for trucks, 15 for other motor vehicles.
  double servicePenalty = double.nan;

  void _toA(a.CostingOptions$Penalties to) => to
    ..maneuverPenalty = maneuverPenalty
    ..gateCost = gateCost
    ..gatePenalty = gatePenalty
    ..countryCrossingCost = countryCrossingCost
    ..countryCrossingPenalty = countryCrossingPenalty
    ..servicePenalty = servicePenalty
    ..release();

  void _toI(i.CostingOptionsPenalties to) => to
    ..maneuverPenalty = maneuverPenalty
    ..gateCost = gateCost
    ..gatePenalty = gatePenalty
    ..countryCrossingCost = countryCrossingCost
    ..countryCrossingPenalty = countryCrossingPenalty
    ..servicePenalty = servicePenalty;
}

/// Options of every mode that drives on roads.
class CostingOptionsRoad {
  CostingOptionsPenalties penalties = CostingOptionsPenalties();

  /// Seconds added at a gate or bollard with private access. Default 450.
  double privateAccessPenalty = double.nan;

  /// Seconds a toll booth takes. Default 15.
  double tollBoothCost = double.nan;

  /// Seconds added at a toll booth, to avoid toll roads. Default 0.
  double tollBoothPenalty = double.nan;

  /// Seconds boarding a ferry takes. Default 300.
  double ferryCost = double.nan;

  /// Use of ferries. Default 0.5.
  double useFerry = double.nan;

  /// Use of highways. Default 1.
  double useHighways = double.nan;

  /// Use of roads with tolls. Default 0.5.
  double useTolls = double.nan;

  /// Use of living streets. Default 0 for trucks, 0.1 for other motor vehicles.
  double useLivingStreets = double.nan;

  /// Use of tracks. Default 0 for cars, 0.5 for motor scooters and motorcycles.
  double useTracks = double.nan;

  /// Multiplies the cost of service roads. Default 1.
  double serviceFactor = double.nan;

  /// Takes the shortest route by distance alone, which switches the other costs and penalties off.
  bool shortest = false;

  /// The highest speed of the vehicle, 10 to 252 km/h; faster roads are avoided. Default 140.
  double topSpeed = double.nan;

  /// A speed of 1 to 252 km/h to assume on every road in place of the speed of the road.
  double fixedSpeed = double.nan;

  /// Ignores the roads closed by live traffic.
  bool ignoreClosures = false;

  /// Multiplies the cost of a closed road, 1 to 10. Default 9.
  double closureFactor = double.nan;

  void _toA(a.CostingOptions$Road to) {
    penalties._toA(to.penalties!);
    to
      ..privateAccessPenalty = privateAccessPenalty
      ..tollBoothCost = tollBoothCost
      ..tollBoothPenalty = tollBoothPenalty
      ..ferryCost = ferryCost
      ..useFerry = useFerry
      ..useHighways = useHighways
      ..useTolls = useTolls
      ..useLivingStreets = useLivingStreets
      ..useTracks = useTracks
      ..serviceFactor = serviceFactor
      ..shortest = shortest
      ..topSpeed = topSpeed
      ..fixedSpeed = fixedSpeed
      ..ignoreClosures = ignoreClosures
      ..closureFactor = closureFactor
      ..release();
  }

  void _toI(i.CostingOptionsRoad to) {
    penalties._toI(to.penalties);
    to
      ..privateAccessPenalty = privateAccessPenalty
      ..tollBoothCost = tollBoothCost
      ..tollBoothPenalty = tollBoothPenalty
      ..ferryCost = ferryCost
      ..useFerry = useFerry
      ..useHighways = useHighways
      ..useTolls = useTolls
      ..useLivingStreets = useLivingStreets
      ..useTracks = useTracks
      ..serviceFactor = serviceFactor
      ..shortest = shortest
      ..topSpeed = topSpeed
      ..fixedSpeed = fixedSpeed
      ..ignoreClosures = ignoreClosures
      ..closureFactor = closureFactor;
  }
}

/// Size and permissions of a vehicle.
class CostingOptionsVehicle {
  /// Height in metres. Default 1.9, for a truck 4.11.
  double height = double.nan;

  /// Width in metres. Default 1.6, for a truck 2.6.
  double width = double.nan;

  /// Keeps unpaved roads out of the middle of the route; it may still start and end on them.
  bool excludeUnpaved = false;

  /// Avoids tolls that take cash only.
  bool excludeCashOnlyTolls = false;

  /// Uses lanes for vehicles with two occupants where that helps.
  bool includeHov2 = false;

  /// Uses lanes for vehicles with three occupants where that helps.
  bool includeHov3 = false;

  /// Uses tolled lanes for vehicles with several occupants where that helps.
  bool includeHot = false;

  void _toA(a.CostingOptions$Vehicle to) => to
    ..height = height
    ..width = width
    ..excludeUnpaved = excludeUnpaved
    ..excludeCashOnlyTolls = excludeCashOnlyTolls
    ..include_hov2 = includeHov2
    ..include_hov3 = includeHov3
    ..include_hot = includeHot
    ..release();

  void _toI(i.CostingOptionsVehicle to) => to
    ..height = height
    ..width = width
    ..excludeUnpaved = excludeUnpaved
    ..excludeCashOnlyTolls = excludeCashOnlyTolls
    ..include_hov2 = includeHov2
    ..include_hov3 = includeHov3
    ..include_hot = includeHot;
}

/// Options of the car, bus and taxi modes.
class CostingOptionsAuto {
  CostingOptionsRoad road = CostingOptionsRoad();
  CostingOptionsVehicle vehicle = CostingOptionsVehicle();

  /// A Java copy; the caller releases it.
  a.CostingOptions$Auto _toA() {
    final to = a.CostingOptions$Auto();
    road._toA(to.road!);
    vehicle._toA(to.vehicle!);
    return to;
  }

  i.CostingOptionsAuto _toI() {
    final to = ffi.Struct.create<i.CostingOptionsAuto>();
    road._toI(to.road);
    vehicle._toI(to.vehicle);
    return to;
  }
}

/// Options of the truck mode.
class CostingOptionsTruck {
  CostingOptionsRoad road = CostingOptionsRoad();
  CostingOptionsVehicle vehicle = CostingOptionsVehicle();

  /// Length in metres. Default 21.64.
  double length = double.nan;

  /// Weight in tonnes. Default 21.77.
  double weight = double.nan;

  /// Axle load in tonnes. Default 9.07.
  double axleLoad = double.nan;

  /// Number of axles. Default 5.
  double axleCount = double.nan;

  /// Whether the truck carries hazardous materials.
  bool hazmat = false;

  a.CostingOptions$Truck _toA() {
    final to = a.CostingOptions$Truck();
    road._toA(to.road!);
    vehicle._toA(to.vehicle!);
    return to
      ..length = length
      ..weight = weight
      ..axleLoad = axleLoad
      ..axleCount = axleCount
      ..hazmat = hazmat;
  }

  i.CostingOptionsTruck _toI() {
    final to = ffi.Struct.create<i.CostingOptionsTruck>();
    road._toI(to.road);
    vehicle._toI(to.vehicle);
    return to
      ..length = length
      ..weight = weight
      ..axleLoad = axleLoad
      ..axleCount = axleCount
      ..hazmat = hazmat;
  }
}

/// Options of the bicycle and bikeshare modes.
class CostingOptionsBicycle {
  CostingOptionsPenalties penalties = CostingOptionsPenalties();

  /// The bicycle, which sets the speed and the surfaces to prefer.
  GLRouteBikeType bicycleType = GLRouteBikeType.hybrid;

  /// The speed on smooth flat roads in km/h. Default 25 road, 20 cross, 18 hybrid, 16 mountain.
  double cyclingSpeed = double.nan;

  /// Use of roads shared with other vehicles; 0 stays on cycleways and paths. Default 0.5.
  double useRoads = double.nan;

  /// Use of hills. Default 0.5.
  double useHills = double.nan;

  /// Use of ferries. Default 0.5.
  double useFerry = double.nan;

  /// Use of living streets. Default 0.5.
  double useLivingStreets = double.nan;

  /// How much to avoid surfaces that are bad for the bicycle; 1 forbids them. Default 0.25.
  double avoidBadSurfaces = double.nan;

  /// Seconds returning a rented bicycle takes, for the bikeshare mode. Default 120.
  double bssReturnCost = double.nan;

  /// Seconds added for returning a rented bicycle, for the bikeshare mode.
  double bssReturnPenalty = double.nan;

  /// Takes the shortest route by distance alone, which switches the other costs and penalties off.
  bool shortest = false;

  a.CostingOptions$Bicycle _toA() {
    final to = a.CostingOptions$Bicycle();
    penalties._toA(to.penalties!);
    return to
      ..bicycleType = bicycleType.index
      ..cyclingSpeed = cyclingSpeed
      ..useRoads = useRoads
      ..useHills = useHills
      ..useFerry = useFerry
      ..useLivingStreets = useLivingStreets
      ..avoidBadSurfaces = avoidBadSurfaces
      ..bssReturnCost = bssReturnCost
      ..bssReturnPenalty = bssReturnPenalty
      ..shortest = shortest;
  }

  i.CostingOptionsBicycle _toI() {
    final to = ffi.Struct.create<i.CostingOptionsBicycle>();
    penalties._toI(to.penalties);
    return to
      ..bicycleTypeAsInt = bicycleType.index
      ..cyclingSpeed = cyclingSpeed
      ..useRoads = useRoads
      ..useHills = useHills
      ..useFerry = useFerry
      ..useLivingStreets = useLivingStreets
      ..avoidBadSurfaces = avoidBadSurfaces
      ..bssReturnCost = bssReturnCost
      ..bssReturnPenalty = bssReturnPenalty
      ..shortest = shortest;
  }
}

/// Options of the motor scooter mode.
class CostingOptionsMotorScooter {
  /// The highest speed of the scooter, 20 to 120 km/h; faster roads are avoided. Default 45.
  double topSpeed = double.nan;

  /// Use of primary roads. Default 0.5.
  double usePrimary = double.nan;

  /// Use of hills. Default 0.5.
  double useHills = double.nan;

  /// Takes the shortest route by distance alone, which switches the other costs and penalties off.
  bool shortest = false;

  a.CostingOptions$MotorScooter _toA() => a.CostingOptions$MotorScooter()
    ..topSpeed = topSpeed
    ..usePrimary = usePrimary
    ..useHills = useHills
    ..shortest = shortest;

  i.CostingOptionsMotorScooter _toI() {
    final to = ffi.Struct.create<i.CostingOptionsMotorScooter>();
    // The Android SDK keeps the road options of this mode to itself, so they stay at their defaults.
    CostingOptionsRoad()._toI(to.road);
    return to
      ..topSpeed = topSpeed
      ..usePrimary = usePrimary
      ..useHills = useHills
      ..shortest = shortest;
  }
}

/// Options of the motorcycle mode.
class CostingOptionsMotorcycle {
  CostingOptionsRoad road = CostingOptionsRoad();

  /// Use of trails, tracks and bad surfaces; 1 avoids major roads. Default 0.
  double useTrails = double.nan;

  /// Takes the shortest route by distance alone, which switches the other costs and penalties off.
  bool shortest = false;

  a.CostingOptions$Motorcycle _toA() {
    final to = a.CostingOptions$Motorcycle();
    road._toA(to.road!);
    return to
      ..useTrails = useTrails
      ..shortest = shortest;
  }

  i.CostingOptionsMotorcycle _toI() {
    final to = ffi.Struct.create<i.CostingOptionsMotorcycle>();
    road._toI(to.road);
    return to
      ..useTrails = useTrails
      ..shortest = shortest;
  }
}

/// Options of the pedestrian mode.
class CostingOptionsPedestrian {
  GLRoutePedestrianType type = GLRoutePedestrianType.defaultType;

  /// Walking speed, 0.5 to 25 km/h. Default 5.1.
  double walkingSpeed = double.nan;

  /// Multiplies the cost of footways. Default 1.
  double walkwayFactor = double.nan;

  /// Multiplies the cost of roads with sidewalks. Default 1.
  double sidewalkFactor = double.nan;

  /// Multiplies the cost of alleys. Default 2.
  double alleyFactor = double.nan;

  /// Multiplies the cost of driveways. Default 5.
  double drivewayFactor = double.nan;

  /// Seconds added at steps and stairs.
  double stepPenalty = double.nan;

  /// Use of ferries. Default 0.5.
  double useFerry = double.nan;

  /// Use of living streets. Default 0.6.
  double useLivingStreets = double.nan;

  /// Use of tracks. Default 0.5.
  double useTracks = double.nan;

  /// Use of hills. Default 0.5.
  double useHills = double.nan;

  /// How much to prefer lit streets; 1 avoids unlit ones. Default 0.
  double useLit = double.nan;

  /// Seconds added when the route moves to a service road. Default 0.
  double servicePenalty = double.nan;

  /// Multiplies the cost of service roads. Default 1.
  double serviceFactor = double.nan;

  /// The hardest hiking trail to allow, 0 to 6 on the SAC scale of OpenStreetMap. Default 1.
  double maxHikingDifficulty = double.nan;

  /// Seconds renting a bicycle takes, for the bikeshare mode. Default 120.
  double bssRentCost = double.nan;

  /// Seconds added for renting a bicycle, for the bikeshare mode.
  double bssRentPenalty = double.nan;

  /// Takes the shortest route by distance alone, which switches the other costs and penalties off.
  bool shortest = false;

  /// The longest walk in metres at the start and end of a route with transit. Default 2145.
  double transitStartEndMaxDistance = double.nan;

  /// The longest walk in metres between transfers. Default 800.
  double transitTransferMaxDistance = double.nan;

  a.CostingOptions$Pedestrian _toA() => a.CostingOptions$Pedestrian()
    ..type$1 = type.index
    ..walkingSpeed = walkingSpeed
    ..walkwayFactor = walkwayFactor
    ..sidewalkFactor = sidewalkFactor
    ..alleyFactor = alleyFactor
    ..drivewayFactor = drivewayFactor
    ..stepPenalty = stepPenalty
    ..useFerry = useFerry
    ..useLivingStreets = useLivingStreets
    ..useTracks = useTracks
    ..useHills = useHills
    ..useLit = useLit
    ..servicePenalty = servicePenalty
    ..serviceFactor = serviceFactor
    ..maxHikingDifficulty = maxHikingDifficulty
    ..bssRentCost = bssRentCost
    ..bssRentPenalty = bssRentPenalty
    ..shortest = shortest
    ..transitStartEndMaxDistance = transitStartEndMaxDistance
    ..transitTransferMaxDistance = transitTransferMaxDistance;

  i.CostingOptionsPedestrian _toI() =>
      ffi.Struct.create<i.CostingOptionsPedestrian>()
        ..typeAsInt = type.index
        ..walkingSpeed = walkingSpeed
        ..walkwayFactor = walkwayFactor
        ..sidewalkFactor = sidewalkFactor
        ..alleyFactor = alleyFactor
        ..drivewayFactor = drivewayFactor
        ..stepPenalty = stepPenalty
        ..useFerry = useFerry
        ..useLivingStreets = useLivingStreets
        ..useTracks = useTracks
        ..useHills = useHills
        ..useLit = useLit
        ..servicePenalty = servicePenalty
        ..serviceFactor = serviceFactor
        ..maxHikingDifficulty = maxHikingDifficulty
        ..bssRentCost = bssRentCost
        ..bssRentPenalty = bssRentPenalty
        ..shortest = shortest
        ..transitStartEndMaxDistance = transitStartEndMaxDistance
        ..transitTransferMaxDistance = transitTransferMaxDistance;
}

/// Options of the straight mode; it has none that both platforms share.
class CostingOptionsStraight {}
