class_name Cal
## Trading calendar. Day 1 is Monday 4 October 1999; only weekdays count as days.

const EPOCH := 938995200  # 1999-10-04 00:00 UTC
const DOW := ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
const MON := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]


static func _dict(day: int) -> Dictionary:
	var i := day - 1
	var week := floori(i / 5.0)
	return Time.get_datetime_dict_from_unix_time(EPOCH + (week * 7 + (i - week * 5)) * 86400)


## "MON 04 OCT"
static func short(day: int) -> String:
	var d := _dict(day)
	return "%s %02d %s" % [DOW[d.weekday], d.day, MON[d.month - 1]]


## "04 OCT 1999"
static func full(day: int) -> String:
	var d := _dict(day)
	return "%02d %s %d" % [d.day, MON[d.month - 1], d.year]


static func parts(day: int) -> Dictionary:
	return _dict(day)


## The Saturday (or Sunday) after the given trading day, as "SAT 09 OCT".
static func weekend(day: int, sunday := false) -> String:
	var fri := day + (4 - (day - 1) % 5)
	var d := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_dict(_dict(fri))) + 86400 * (2 if sunday else 1))
	return "%s %02d %s" % [DOW[d.weekday], d.day, MON[d.month - 1]]


## Minutes after midnight -> "09:30"
static func clock(m: float) -> String:
	var i := int(m)
	return "%02d:%02d" % [i / 60, i % 60]


static func money(v: float) -> String:
	var n := int(round(absf(v)))
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return ("-$" if v < -0.5 else "$") + t + out


## Compact money for tight spaces: $950, $25.0K, $1.95M
static func cash(v: float) -> String:
	var a := absf(v)
	var sg := "-$" if v < -0.5 else "$"
	if a >= 9_999_500.0: return "%s%.1fM" % [sg, a / 1e6]
	if a >= 999_500.0: return "%s%.2fM" % [sg, a / 1e6]
	if a >= 99_950.0: return "%s%.0fK" % [sg, a / 1e3]
	if a >= 9_995.0: return "%s%.1fK" % [sg, a / 1e3]
	return money(v)
