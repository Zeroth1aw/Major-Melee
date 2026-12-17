class_name Session
## Cross-scene holder for the connection mode chosen on the mode select page.

enum Mode { SAME_SCREEN, LAN_HOST, LAN_JOIN, CAMPUS }

static var mode: int = Mode.CAMPUS
