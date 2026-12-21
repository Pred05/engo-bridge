import Toybox.Activity;
import Toybox.Lang;

module Workout {
    enum {
        WARMUP,
        ACTIVE,
        REST,
        COOLDOWN
    }

    enum {
        DUR_TIME,
        DUR_DISTANCE,
        DUR_OPEN
    }

    class Step {
        var kind as Number = ACTIVE;
        var durationType as Number = DUR_OPEN;
        var duration as Float = 0.0;
        var lo as Float or Null = null;
        var hi as Float or Null = null;
        var rep as Number or Null = null;
        var key as String = "";

        function initialize() {
        }

        function hasTarget() as Boolean {
            return lo != null && hi != null;
        }
    }

    function current() as Step or Null {
        if (!(Activity has :getCurrentWorkoutStep)) { return null; }
        return toStep(Activity.getCurrentWorkoutStep());
    }

    function next() as Step or Null {
        if (!(Activity has :getNextWorkoutStep)) { return null; }
        return toStep(Activity.getNextWorkoutStep());
    }

    function toStep(info as Activity.WorkoutStepInfo or Null) as Step or Null {
        if (info == null) { return null; }
        var s = new Step();

        var intensity = info.intensity;
        if (intensity == Activity.WORKOUT_INTENSITY_WARMUP) {
            s.kind = WARMUP;
        } else if (intensity == Activity.WORKOUT_INTENSITY_COOLDOWN) {
            s.kind = COOLDOWN;
        } else if (intensity == Activity.WORKOUT_INTENSITY_REST
                || intensity == Activity.WORKOUT_INTENSITY_RECOVERY) {
            s.kind = REST;
        }

        var raw = info.step;
        if (raw instanceof Activity.WorkoutIntervalStep) {
            var block = raw as Activity.WorkoutIntervalStep;
            s.rep = block.repetitionNumber;
            raw = (s.kind == REST) ? block.restStep : block.activeStep;
        }
        var ws = raw as Activity.WorkoutStep;

        if (ws.durationType == Activity.WORKOUT_STEP_DURATION_TIME) {
            s.durationType = DUR_TIME;
        } else if (ws.durationType == Activity.WORKOUT_STEP_DURATION_DISTANCE) {
            s.durationType = DUR_DISTANCE;
        }
        var value = ws.durationValue;
        if (value != null) {
            s.duration = value.toFloat();
        }

        if (ws.targetType == Activity.WORKOUT_STEP_TARGET_SPEED) {
            var a = toMetersPerSecond(ws.targetValueLow);
            var b = toMetersPerSecond(ws.targetValueHigh);
            if (a > 0.0 && b > 0.0) {
                s.lo = (a < b) ? a : b;
                s.hi = (a < b) ? b : a;
            }
        }

        s.key = Lang.format("$1$/$2$/$3$/$4$/$5$/$6$/$7$",
            [s.kind, s.durationType, s.duration, s.lo, s.hi, s.rep, info.name]);
        return s;
    }

    // Speed targets arrive in m/s or mm/s depending on the firmware.
    function toMetersPerSecond(value as Numeric or Null) as Float {
        if (value == null) { return 0.0; }
        var v = value.toFloat();
        return (v > 50.0) ? v / 1000.0 : v;
    }
}
