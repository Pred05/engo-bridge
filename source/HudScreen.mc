import Toybox.Activity;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.UserProfile;

class HudScreen {
    const M_NONE = 0;
    const M_RUN = 1;
    const M_ANNOUNCE = 2;
    const M_STEP = 3;
    const M_REST = 4;
    const M_TARGET = 5;
    const M_COUNTDOWN = 6;
    const M_END = 7;

    const ANNOUNCE_MS = 4000;
    const END_MS = 10000;
    const COUNTDOWN_S = 5;
    const SMOOTHING = 0.3;

    const C_VALUE = 0xDB;
    const C_LABEL = 0x86;
    const C_OK = 0xC3;
    const C_SLOW = 0x19;
    const C_FAST = 0x20;
    const C_TRACK = 0x01;
    const ZONE_COLORS = [0x41, 0xC3, 0xDB, 0x19, 0x20];

    const F_SMALL = 1;
    const F_MED = 2;
    const F_BIG = 3;
    const CHAR_W = [12, 16, 26, 34];
    const BIG_H = 58;
    const MED_H = 42;

    const G_U = 152;
    const G_V = 140;
    const G_R = 110;
    const G_START = 195;
    const G_END = 345;
    const G_SPAN = 30;
    const G_SEG = 25;
    const TH_THIN = 6;
    const TH_THICK = 20;
    const TH_COUNT = 14;
    const CAP_SHIFT = 0;
    const P_SLOW_END = 221;
    const P_OK_START = 225;
    const P_OK_END = 315;
    const P_FAST_START = 319;
    const MARKER_R = 9;
    const MARKER_STEP = 3;
    const MIN_HALF = 0.075;

    const MARGIN = 6;
    const TOP_V = 6;
    const SUB_V = 34;
    const HEAD_V = 48;
    const MID_V = 72;
    const LABEL_V = 136;
    const VALUE_V = 160;
    const UNIT_DY = 30;
    const UNIT_DY_MED = 14;
    const SUB2_V = 200;
    const BAR_V = 224;
    const BAR_H = 8;
    const BAR_U0 = 10;
    const BAR_U1 = 294;
    const BAR_STEP = 4;
    const HALF = 152;

    const HEART = [21, 64, 8, 51, 8, 44, 12, 40, 17, 40, 21, 45, 25, 40, 30, 40, 34, 44, 34, 51, 21, 64];
    const FLAME = [152, 44, 160, 53, 166, 63, 166, 72, 161, 80, 152, 84, 143, 80, 138, 72, 140, 62,
                   145, 56, 147, 64, 151, 66, 150, 56, 152, 44];
    const RUN_ARMS = [144, 64, 152, 56, 162, 59, 168, 67];
    const RUN_BODY = [152, 56, 148, 70, 156, 78, 154, 88];
    const RUN_LEG = [148, 70, 140, 80];
    const FLAG = [140, 88, 140, 44, 166, 44, 160, 53, 166, 62, 140, 62];

    const S_CLOCK = 0;
    const S_BATT = 1;
    const S_SUB = 2;
    const S_MID = 3;
    const S_LEFT = 4;
    const S_RIGHT = 5;

    private var _zones as Array<Number> or Null;
    private var _mode as Number = M_NONE;
    private var _frameKey as String = "";
    private var _slots as Array<String> = ["", "", "", "", "", ""];
    private var _zone as Number = -1;
    private var _marker as Number = -1;
    private var _barX as Number = -1;
    private var _countdown as Number = -1;
    private var _speed as Float or Null = null;

    private var _step as Workout.Step or Null = null;
    private var _next as Workout.Step or Null = null;
    private var _stepStartMs as Number = 0;
    private var _stepStartM as Float = 0.0;
    private var _announceUntil as Number = 0;
    private var _endUntil as Number = 0;
    private var _endTimeMs as Number = 0;
    private var _endMeters as Float = 0.0;
    private var _lastTimerMs as Number = 0;
    private var _targetMs as Number = 0;
    private var _inTargetMs as Number = 0;

    function initialize() {
        _zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_RUNNING);
    }

    function invalidate() as Void {
        _mode = M_NONE;
        _frameKey = "";
    }

    function draw(buf as ByteArray, info as Activity.Info, battery as Number) as Void {
        smooth(info.currentSpeed);
        var mode = update(info);
        var key = mode.toString() + ((_step == null) ? "" : (_step as Workout.Step).key);
        if (!key.equals(_frameKey)) {
            _mode = mode;
            _frameKey = key;
            drawFrame(buf);
        }
        drawClock(buf);
        drawBattery(buf, battery);
        if (mode == M_RUN) {
            drawRun(buf, info);
        } else if (mode == M_STEP) {
            drawStep(buf, info);
        } else if (mode == M_REST) {
            drawRest(buf, info);
        } else if (mode == M_TARGET) {
            drawTarget(buf, info);
        } else if (mode == M_COUNTDOWN) {
            drawCountdown(buf, info);
        }
    }

    private function update(info as Activity.Info) as Number {
        var now = System.getTimer();
        var timer = timerMs(info);
        var step = Workout.current();

        if (step == null) {
            if (_step != null) {
                _step = null;
                _endUntil = now + END_MS;
                _endTimeMs = timer;
                _endMeters = meters(info);
            }
            _lastTimerMs = timer;
            return (now < _endUntil) ? M_END : M_RUN;
        }

        if (_step == null) {
            _targetMs = 0;
            _inTargetMs = 0;
            _lastTimerMs = timer;
        }
        if (_step == null || !step.key.equals((_step as Workout.Step).key)) {
            _stepStartMs = timer;
            _stepStartM = meters(info);
            _announceUntil = now + ANNOUNCE_MS;
            _next = Workout.next();
        }
        _step = step;
        countTargetTime(step, timer);

        if (now < _announceUntil) { return M_ANNOUNCE; }
        if (step.durationType == Workout.DUR_TIME && _next != null) {
            var left = remaining(info);
            if (left > 0.0 && left <= COUNTDOWN_S) { return M_COUNTDOWN; }
        }
        if (step.kind == Workout.REST) { return M_REST; }
        return step.hasTarget() ? M_TARGET : M_STEP;
    }

    private function countTargetTime(step as Workout.Step, timer as Number) as Void {
        var dt = timer - _lastTimerMs;
        _lastTimerMs = timer;
        if (dt <= 0 || dt > 5000 || !step.hasTarget() || _speed == null) { return; }
        _targetMs += dt;
        var s = _speed as Float;
        if (s >= (step.lo as Float) && s <= (step.hi as Float)) {
            _inTargetMs += dt;
        }
    }

    private function elapsed(info as Activity.Info) as Float {
        var s = _step as Workout.Step;
        if (s.durationType == Workout.DUR_DISTANCE) {
            return meters(info) - _stepStartM;
        }
        return (timerMs(info) - _stepStartMs) / 1000.0;
    }

    private function remaining(info as Activity.Info) as Float {
        var left = (_step as Workout.Step).duration - elapsed(info);
        return (left > 0.0) ? left : 0.0;
    }

    private function progress(info as Activity.Info) as Float {
        var s = _step as Workout.Step;
        if (s.durationType == Workout.DUR_OPEN || s.duration <= 0.0) { return -1.0; }
        var p = elapsed(info) / s.duration;
        if (p < 0.0) { return 0.0; }
        return (p > 1.0) ? 1.0 : p;
    }

    private function leftAmount(info as Activity.Info) as Array<String or Null> {
        var s = _step as Workout.Step;
        if (s.durationType == Workout.DUR_DISTANCE) {
            var d = Fmt.stepDistance(remaining(info));
            return [d[0], d[1]] as Array<String or Null>;
        }
        if (s.durationType == Workout.DUR_TIME) {
            return [Fmt.duration(Math.ceil(remaining(info)).toNumber()), null] as Array<String or Null>;
        }
        return [Fmt.duration(elapsed(info).toNumber()), null] as Array<String or Null>;
    }

    private function isOpen() as Boolean {
        return (_step as Workout.Step).durationType == Workout.DUR_OPEN;
    }

    private function drawFrame(buf as ByteArray) as Void {
        _slots = ["", "", "", "", "", ""];
        _zone = -1;
        _marker = -1;
        _barX = -1;
        _countdown = -1;

        ActiveLook.clear(buf);
        ActiveLook.color(buf, C_LABEL);
        ActiveLook.rect(buf, false, 6, 8, 30, 24);
        ActiveLook.rect(buf, true, 30, 12, 33, 20);

        if (_mode == M_RUN) {
            ActiveLook.polyline(buf, 2, HEART);
            centered(buf, 0, 304, HEAD_V, F_SMALL, C_LABEL, "bpm");
            halfLabel(buf, 0, "DISTANCE");
            halfLabel(buf, 1, "ALLURE");
        } else if (_mode == M_END) {
            drawEnd(buf);
        } else {
            var s = _step as Workout.Step;
            if (_mode == M_ANNOUNCE) {
                drawAnnounce(buf, s);
            } else if (_mode == M_COUNTDOWN) {
                var n = _next as Workout.Step;
                centered(buf, 0, 304, 46, F_SMALL, C_LABEL, "ENSUITE");
                centered(buf, 0, 304, 70, F_MED, C_VALUE, title(n));
                centered(buf, 0, 304, 184, F_SMALL, C_LABEL, amount(n) + " - " + targetText(n, "cible libre"));
            } else if (_mode == M_REST) {
                centered(buf, 0, 304, HEAD_V, F_SMALL, C_LABEL, "RECUP");
                halfLabel(buf, 0, "FC");
                halfLabel(buf, 1, "ENSUITE");
                drawNextStep(buf);
                drawBarTrack(buf, s);
            } else if (_mode == M_TARGET) {
                drawPaceSegments(buf, G_START, G_END);
                drawTargetRange(buf, s);
                halfLabel(buf, 0, isOpen() ? "TEMPS" : "RESTE");
                halfLabel(buf, 1, "FC");
                drawBarTrack(buf, s);
            } else {
                centered(buf, 0, 304, HEAD_V, F_SMALL, C_LABEL, isOpen() ? "TEMPS" : "RESTE");
                halfLabel(buf, 0, "ALLURE");
                halfLabel(buf, 1, "FC");
                drawBarTrack(buf, s);
            }
        }
    }

    private function drawAnnounce(buf as ByteArray, s as Workout.Step) as Void {
        drawIcon(buf, s.kind);
        centered(buf, 0, 304, 94, F_MED, C_VALUE, title(s));
        centered(buf, 0, 304, 138, F_BIG, C_VALUE, amount(s));
        centered(buf, 0, 304, 200, F_SMALL, C_LABEL, targetText(s, "Cible libre"));
    }

    private function drawEnd(buf as ByteArray) as Void {
        ActiveLook.polyline(buf, 2, FLAG);
        centered(buf, 0, 304, 96, F_MED, C_VALUE, "TERMINE");
        var pct = (_targetMs > 0) ? (100 * _inTargetMs / _targetMs).toString() + " %" : "--";
        stat(buf, 0, "TEMPS", Fmt.duration(_endTimeMs / 1000), C_VALUE);
        stat(buf, 1, "KM", Fmt.distance(_endMeters), C_VALUE);
        stat(buf, 2, "CIBLE", pct, C_OK);
    }

    private function drawNextStep(buf as ByteArray) as Void {
        if (_next == null) {
            centered(buf, HALF, HALF, VALUE_V, F_MED, C_VALUE, "FIN");
            return;
        }
        var n = _next as Workout.Step;
        centered(buf, HALF, HALF, VALUE_V, F_MED, C_VALUE, amount(n));
        centered(buf, HALF, HALF, SUB2_V, F_SMALL, C_LABEL, targetText(n, "libre"));
    }

    private function drawTargetRange(buf as ByteArray, s as Workout.Step) as Void {
        ActiveLook.erase(buf, 90, HEAD_V - 2, 214, HEAD_V + 23);
        centered(buf, 0, 304, HEAD_V, F_SMALL, C_LABEL, Fmt.paceRange(s.lo as Float, s.hi as Float));
        repairGauge(buf, 230, 310);
    }

    private function drawIcon(buf as ByteArray, kind as Number) as Void {
        ActiveLook.color(buf, C_LABEL);
        if (kind == Workout.REST) {
            ActiveLook.rect(buf, false, 142, 48, 148, 78);
            ActiveLook.rect(buf, false, 156, 48, 162, 78);
        } else if (kind == Workout.ACTIVE) {
            ActiveLook.circle(buf, false, 158, 46, 5);
            ActiveLook.polyline(buf, 2, RUN_ARMS);
            ActiveLook.polyline(buf, 2, RUN_BODY);
            ActiveLook.polyline(buf, 2, RUN_LEG);
        } else {
            ActiveLook.polyline(buf, 2, FLAME);
        }
    }

    private function drawRun(buf as ByteArray, info as Activity.Info) as Void {
        var bpm = info.currentHeartRate;
        var z = zoneOf(bpm);
        var hr = (bpm == null) ? "--" : bpm.toString();
        if (slot(S_MID, hr + z)) {
            midGroup(buf, hr, C_VALUE, zoneText(z), zoneColor(z), 0);
        }
        drawZoneGauge(buf, z);
        halfValue(buf, 0, S_LEFT, Fmt.distance(info.elapsedDistance), null, C_LABEL);
        halfValue(buf, 1, S_RIGHT, Fmt.pace(info.averageSpeed), null, C_LABEL);
    }

    private function drawStep(buf as ByteArray, info as Activity.Info) as Void {
        var bpm = info.currentHeartRate;
        drawRep(buf);
        var left = leftAmount(info);
        var key = left[0] as String;
        if (slot(S_MID, key)) {
            midGroup(buf, key, C_VALUE, left[1], C_LABEL, 0);
        }
        drawZoneGauge(buf, zoneOf(bpm));
        halfValue(buf, 0, S_LEFT, Fmt.pace(_speed), null, C_LABEL);
        hrHalf(buf, 1, S_RIGHT, bpm);
        drawBar(buf, info);
    }

    private function drawRest(buf as ByteArray, info as Activity.Info) as Void {
        var bpm = info.currentHeartRate;
        drawRep(buf);
        var left = leftAmount(info);
        var key = left[0] as String;
        if (slot(S_MID, key)) {
            midGroup(buf, key, C_VALUE, left[1], C_LABEL, 0);
        }
        drawZoneGauge(buf, zoneOf(bpm));
        hrHalf(buf, 0, S_LEFT, bpm);
        drawBar(buf, info);
    }

    private function drawTarget(buf as ByteArray, info as Activity.Info) as Void {
        var s = _step as Workout.Step;
        var lo = s.lo as Float;
        var hi = s.hi as Float;
        drawRep(buf);

        if (moveMarker(buf, markerAngle(lo, hi))) {
            drawTargetRange(buf, s);
        }

        var p = Fmt.pace(_speed);
        var c = C_VALUE;
        var dir = 0;
        if (_speed != null) {
            var v = _speed as Float;
            if (v < lo) {
                c = C_SLOW;
                dir = 1;
            } else if (v > hi) {
                c = C_FAST;
                dir = -1;
            } else {
                c = C_OK;
            }
        }
        if (slot(S_MID, p + c)) {
            midGroup(buf, p, c, null, C_LABEL, dir);
        }

        var left = leftAmount(info);
        halfValue(buf, 0, S_LEFT, left[0] as String, left[1], C_LABEL);
        hrHalf(buf, 1, S_RIGHT, info.currentHeartRate);
        drawBar(buf, info);
    }

    private function drawCountdown(buf as ByteArray, info as Activity.Info) as Void {
        drawRep(buf);
        var left = Math.ceil(remaining(info)).toNumber();
        if (left < 1) { left = 1; }
        if (left > COUNTDOWN_S) { left = COUNTDOWN_S; }
        if (left == _countdown) { return; }
        for (var i = 0; i < COUNTDOWN_S; i++) {
            var lit = i < left;
            if (_countdown < 0 || lit != (i < _countdown)) {
                var a0 = G_START + i * G_SPAN;
                roundArc(buf, a0, a0 + G_SEG, lit ? C_VALUE : C_TRACK, TH_COUNT);
            }
        }
        _countdown = left;
        ActiveLook.erase(buf, 100, 114, 204, 116 + BIG_H + 2);
        centered(buf, 0, 304, 116, F_BIG, C_VALUE, left.toString());
    }

    private function drawClock(buf as ByteArray) as Void {
        var c = Fmt.clock();
        if (!slot(S_CLOCK, c)) { return; }
        ActiveLook.erase(buf, 190, 4, ActiveLook.MAX_U - 3, 30);
        ActiveLook.text(buf, ActiveLook.MAX_U - MARGIN - textWidth(c, F_SMALL), TOP_V, F_SMALL, C_VALUE, c);
        repairGauge(buf, 280, 300);
    }

    private function drawBattery(buf as ByteArray, pct as Number) as Void {
        if (!slot(S_BATT, pct.toString())) { return; }
        ActiveLook.erase(buf, 8, 10, 28, 22);
        if (pct >= 0) {
            ActiveLook.color(buf, C_VALUE);
            ActiveLook.rect(buf, true, 8, 10, 8 + (20 * pct) / 100, 22);
        }
        ActiveLook.erase(buf, 38, 4, 110, 30);
        ActiveLook.text(buf, 38, TOP_V, F_SMALL, C_VALUE, (pct >= 0) ? pct.toString() + "%" : "--%");
        repairGauge(buf, 240, 258);
    }

    private function drawRep(buf as ByteArray) as Void {
        var rep = (_step as Workout.Step).rep;
        var t = (rep == null) ? "" : "#" + (rep as Number).toString();
        if (!slot(S_SUB, t)) { return; }
        ActiveLook.erase(buf, 230, SUB_V - 2, ActiveLook.MAX_U - 3, SUB_V + 24);
        ActiveLook.text(buf, ActiveLook.MAX_U - MARGIN - textWidth(t, F_SMALL), SUB_V, F_SMALL, C_LABEL, t);
        repairGauge(buf, 300, 325);
    }

    private function midGroup(buf as ByteArray, value as String, color as Number,
                              unit as String or Null, unitColor as Number, dir as Number) as Void {
        ActiveLook.erase(buf, 72, MID_V - 2, 232, MID_V + BIG_H);
        var w = textWidth(value, F_BIG);
        var total = w;
        if (unit != null) { total += 4 + textWidth(unit, F_SMALL); }
        if (dir != 0) { total += 28; }
        var u = G_U - total / 2;
        if (dir != 0) {
            drawChevrons(buf, u, MID_V + 16, dir, color);
            u += 28;
        }
        ActiveLook.text(buf, u, MID_V, F_BIG, color, value);
        if (unit != null) {
            ActiveLook.text(buf, u + w + 4, MID_V + UNIT_DY, F_SMALL, unitColor, unit);
        }
        if (_mode == M_TARGET) {
            redrawMarker(buf, G_START, 235);
            redrawMarker(buf, 305, G_END);
        } else {
            repairGauge(buf, G_START, 235);
            repairGauge(buf, 305, G_END);
        }
    }

    private function drawChevrons(buf as ByteArray, u as Number, v as Number, dir as Number, color as Number) as Void {
        ActiveLook.color(buf, color);
        if (dir > 0) {
            ActiveLook.polyline(buf, 3, [u + 3, v + 13, u + 11, v + 5, u + 19, v + 13]);
            ActiveLook.polyline(buf, 3, [u + 3, v + 21, u + 11, v + 13, u + 19, v + 21]);
        } else {
            ActiveLook.polyline(buf, 3, [u + 3, v + 5, u + 11, v + 13, u + 19, v + 5]);
            ActiveLook.polyline(buf, 3, [u + 3, v + 13, u + 11, v + 21, u + 19, v + 13]);
        }
    }

    private function halfValue(buf as ByteArray, half as Number, slotId as Number, value as String,
                               unit as String or Null, unitColor as Number) as Void {
        if (!slot(slotId, (unit == null) ? value : value + unit)) { return; }
        var u0 = half * HALF;
        ActiveLook.erase(buf, u0 + 2, VALUE_V - 2, u0 + HALF - 2, VALUE_V + MED_H + 2);
        var w = textWidth(value, F_MED);
        var total = (unit == null) ? w : w + 4 + textWidth(unit, F_SMALL);
        var u = u0 + (HALF - total) / 2;
        ActiveLook.text(buf, u, VALUE_V, F_MED, C_VALUE, value);
        if (unit != null) {
            ActiveLook.text(buf, u + w + 4, VALUE_V + UNIT_DY_MED, F_SMALL, unitColor, unit);
        }
    }

    private function hrHalf(buf as ByteArray, half as Number, slotId as Number, bpm as Number or Null) as Void {
        var z = zoneOf(bpm);
        halfValue(buf, half, slotId, (bpm == null) ? "--" : bpm.toString(), zoneText(z), zoneColor(z));
    }

    private function halfLabel(buf as ByteArray, half as Number, s as String) as Void {
        centered(buf, half * HALF, HALF, LABEL_V, F_SMALL, C_LABEL, s);
    }

    private function stat(buf as ByteArray, col as Number, label as String, value as String, color as Number) as Void {
        centered(buf, col * 101, 101, 140, F_SMALL, C_LABEL, label);
        centered(buf, col * 101, 101, 166, F_MED, color, value);
    }

    private function centered(buf as ByteArray, u0 as Number, width as Number, v as Number,
                              font as Number, color as Number, s as String) as Void {
        ActiveLook.text(buf, u0 + (width - textWidth(s, font)) / 2, v, font, color, s);
    }

    private function drawBarTrack(buf as ByteArray, s as Workout.Step) as Void {
        if (s.durationType == Workout.DUR_OPEN || s.duration <= 0.0) { return; }
        ActiveLook.color(buf, C_TRACK);
        roundBar(buf, BAR_U1);
    }

    private function drawBar(buf as ByteArray, info as Activity.Info) as Void {
        var p = progress(info);
        if (p < 0.0) { return; }
        var x = BAR_U0 + BAR_H + (p * (BAR_U1 - BAR_U0 - BAR_H)).toNumber();
        x = (x / BAR_STEP) * BAR_STEP;
        if (x <= _barX) { return; }
        _barX = x;
        ActiveLook.color(buf, C_OK);
        roundBar(buf, x);
    }

    private function roundBar(buf as ByteArray, x as Number) as Void {
        var r = BAR_H / 2;
        ActiveLook.rect(buf, true, BAR_U0 + r, BAR_V, x - r, BAR_V + BAR_H - 1);
        ActiveLook.circle(buf, true, BAR_U0 + r, BAR_V + r, r);
        ActiveLook.circle(buf, true, x - r, BAR_V + r, r);
    }

    private function repairGauge(buf as ByteArray, a0 as Number, a1 as Number) as Void {
        if (_mode == M_TARGET) {
            drawPaceSegments(buf, a0, a1);
            redrawMarker(buf, a0, a1);
            return;
        }
        var count = (_mode == M_COUNTDOWN) ? _countdown : _zone;
        if (count < 0 || _mode == M_ANNOUNCE || _mode == M_END) { return; }
        for (var i = 0; i < 5; i++) {
            var s0 = G_START + i * G_SPAN;
            var s1 = s0 + G_SEG;
            if (a1 < s0 || a0 > s1) { continue; }
            if (_mode != M_COUNTDOWN && i + 1 != _zone) { continue; }
            if (_mode == M_COUNTDOWN) {
                roundArc(buf, s0, s1, (i < _countdown) ? C_VALUE : C_TRACK, TH_COUNT);
            } else {
                roundArc(buf, s0, s1, ZONE_COLORS[i] as Number, (i + 1 == _zone) ? TH_THICK : TH_THIN);
            }
        }
    }

    private function redrawMarker(buf as ByteArray, a0 as Number, a1 as Number) as Void {
        if (_marker < a0 - 8 || _marker > a1 + 8) { return; }
        var pos = arcPoint(_marker, G_R);
        ActiveLook.color(buf, C_VALUE);
        ActiveLook.circle(buf, true, pos[0], pos[1], MARKER_R);
    }

    private function drawZoneGauge(buf as ByteArray, zone as Number) as Void {
        if (zone == _zone) { return; }
        _zone = zone;
        ActiveLook.color(buf, ActiveLook.BLACK);
        ActiveLook.arc(buf, G_U, G_V, G_R, G_START - 8, G_END + 8, TH_THICK + 6);
        for (var i = 0; i < 5; i++) {
            var a0 = G_START + i * G_SPAN;
            roundArc(buf, a0, a0 + G_SEG, ZONE_COLORS[i] as Number, (i + 1 == zone) ? TH_THICK : TH_THIN);
        }
    }

    private function drawPaceSegments(buf as ByteArray, a0 as Number, a1 as Number) as Void {
        paceSegment(buf, a0, a1, G_START, P_SLOW_END, C_SLOW, TH_THIN);
        paceSegment(buf, a0, a1, P_OK_START, P_OK_END, C_OK, TH_THICK);
        paceSegment(buf, a0, a1, P_FAST_START, G_END, C_FAST, TH_THIN);
    }

    private function paceSegment(buf as ByteArray, a0 as Number, a1 as Number,
                                 s0 as Number, s1 as Number, color as Number, th as Number) as Void {
        if (a1 < s0 || a0 > s1) { return; }
        roundArc(buf, s0, s1, color, th);
    }

    private function markerAngle(lo as Float, hi as Float) as Number {
        if (_speed == null || (_speed as Float) <= 0.0) { return -1; }
        var v = _speed as Float;
        var margin = hi - lo;
        if (margin < 2.0 * MIN_HALF) { margin = 2.0 * MIN_HALF; }
        var angle = 0;
        if (v < lo) {
            angle = G_START + (clamp01((v - (lo - margin)) / margin) * (P_SLOW_END - G_START)).toNumber();
        } else if (v > hi) {
            angle = P_FAST_START + (clamp01((v - hi) / margin) * (G_END - P_FAST_START)).toNumber();
        } else {
            var ratio = (hi > lo) ? (v - lo) / (hi - lo) : 0.5;
            angle = P_OK_START + (ratio * (P_OK_END - P_OK_START)).toNumber();
        }
        return (angle / MARKER_STEP) * MARKER_STEP;
    }

    private function clamp01(x as Float) as Float {
        if (x < 0.0) { return 0.0; }
        return (x > 1.0) ? 1.0 : x;
    }

    private function moveMarker(buf as ByteArray, angle as Number) as Boolean {
        if (angle == _marker) { return false; }
        var touched = false;
        if (_marker >= 0) {
            var old = arcPoint(_marker, G_R);
            ActiveLook.color(buf, ActiveLook.BLACK);
            ActiveLook.circle(buf, true, old[0], old[1], MARKER_R + 2);
            drawPaceSegments(buf, _marker - 8, _marker + 8);
            touched = _marker > P_OK_START - 25 && _marker < P_OK_END + 25;
        }
        if (angle >= 0) {
            var pos = arcPoint(angle, G_R);
            ActiveLook.color(buf, C_VALUE);
            ActiveLook.circle(buf, true, pos[0], pos[1], MARKER_R);
        }
        _marker = angle;
        return touched;
    }

    private function roundArc(buf as ByteArray, a0 as Number, a1 as Number, color as Number, th as Number) as Void {
        var cap = Math.toDegrees(th / 2.0 / G_R).toNumber();
        var b0 = a0 + cap;
        var b1 = a1 - cap;
        var r = th / 2;
        ActiveLook.color(buf, color);
        ActiveLook.arc(buf, G_U, G_V, G_R, b0, b1, th);
        var p = arcPoint(b0, G_R + CAP_SHIFT);
        ActiveLook.circle(buf, true, p[0], p[1], r);
        var q = arcPoint(b1, G_R + CAP_SHIFT);
        ActiveLook.circle(buf, true, q[0], q[1], r);
    }

    private function arcPoint(angle as Number, radius as Number) as Array<Number> {
        var rad = Math.toRadians(angle);
        return [G_U + (radius * Math.cos(rad)).toNumber(), G_V + (radius * Math.sin(rad)).toNumber()];
    }

    private function smooth(speed as Float or Null) as Void {
        if (speed == null) {
            _speed = null;
        } else if (_speed == null) {
            _speed = speed;
        } else {
            var prev = _speed as Float;
            _speed = prev + SMOOTHING * (speed - prev);
        }
    }

    private function zoneOf(bpm as Number or Null) as Number {
        if (bpm == null || _zones == null) { return 0; }
        var zs = _zones as Array<Number>;
        for (var i = 4; i >= 1; i--) {
            if (bpm > zs[i]) { return i + 1; }
        }
        return 1;
    }

    private function zoneText(zone as Number) as String or Null {
        return (zone > 0) ? "Z" + zone.toString() : null;
    }

    private function zoneColor(zone as Number) as Number {
        return (zone > 0) ? (ZONE_COLORS[zone - 1] as Number) : C_LABEL;
    }

    private function title(s as Workout.Step) as String {
        if (s.kind == Workout.WARMUP) { return "ECHAUFFEMENT"; }
        if (s.kind == Workout.REST) { return "RECUP"; }
        if (s.kind == Workout.COOLDOWN) { return "RETOUR CALME"; }
        return (s.rep == null) ? "FRACTION" : "FRACTION #" + (s.rep as Number).toString();
    }

    private function amount(s as Workout.Step) as String {
        if (s.durationType == Workout.DUR_TIME) {
            return Fmt.duration(s.duration.toNumber());
        }
        if (s.durationType == Workout.DUR_DISTANCE) {
            var d = Fmt.stepDistance(s.duration);
            return d[0] + " " + d[1];
        }
        return "LIBRE";
    }

    private function targetText(s as Workout.Step, none as String) as String {
        return s.hasTarget() ? Fmt.paceRange(s.lo as Float, s.hi as Float) : none;
    }

    private function slot(id as Number, s as String) as Boolean {
        if (s.equals(_slots[id])) { return false; }
        _slots[id] = s;
        return true;
    }

    private function timerMs(info as Activity.Info) as Number {
        var t = info.timerTime;
        return (t == null) ? 0 : t;
    }

    private function meters(info as Activity.Info) as Float {
        var d = info.elapsedDistance;
        return (d == null) ? 0.0 : d;
    }

    private function textWidth(s as String, font as Number) as Number {
        var full = CHAR_W[font] as Number;
        var w = 0;
        var chars = s.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i];
            w += (ch == '.' || ch == ':' || ch == '-' || ch == ' ') ? full / 2 : full;
        }
        return w;
    }
}
