import Toybox.Lang;
import Toybox.System;

module Fmt {
    function pace(speed as Float or Null) as String {
        if (speed == null || speed < 0.5) { return "-:--"; }
        var secs = (1000.0 / speed).toNumber();
        return (secs / 60).toString() + ":" + (secs % 60).format("%02d");
    }

    function paceRange(lo as Float, hi as Float) as String {
        return pace(hi) + "-" + pace(lo);
    }

    function distance(meters as Float or Null) as String {
        if (meters == null) { return "0.00"; }
        var km = meters / 1000.0;
        return km.format(km < 10.0 ? "%.2f" : "%.1f");
    }

    function stepDistance(meters as Float) as Array<String> {
        if (meters < 1000.0) {
            return [meters.toNumber().toString(), "m"];
        }
        return [(meters / 1000.0).format("%.2f"), "km"];
    }

    function duration(secs as Number) as String {
        if (secs < 0) { secs = 0; }
        var h = secs / 3600;
        var mm = ((secs % 3600) / 60).format("%02d");
        var ss = (secs % 60).format("%02d");
        return (h > 0) ? h.toString() + ":" + mm + ":" + ss : mm + ":" + ss;
    }

    function clock() as String {
        var t = System.getClockTime();
        return t.hour.format("%02d") + ":" + t.min.format("%02d");
    }
}
