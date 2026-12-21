class_name Fx
## Screen-wide feedback. Views set these; main.gd feeds them to the post shader and lets them decay.

static var hit := 0.0        # colour fringing and shake
static var glow := 0.0       # +1 won, -1 lost
static var crt := 0.0


static func impact(power: float) -> void:
	if not Opts.calm: hit = maxf(hit, power)


static func mood(v: float) -> void:
	glow = clampf(v, -1.0, 1.0) * (0.35 if Opts.calm else 1.0)
