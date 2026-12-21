import Toybox.Lang;

// Coordinates as seen by the wearer: origin top-left, u to the right, v downwards.
module ActiveLook {
    const MAX_U = 303;
    const MAX_V = 255;
    const TEXT_ROTATION = 4;
    const BLACK = 0x00;

    enum {
        CMD_CLEAR      = 0x01,
        CMD_RECT       = 0x33,
        CMD_RECTF      = 0x34,
        CMD_CIRC       = 0x35,
        CMD_CIRCF      = 0x36,
        CMD_POLYLINE   = 0x38,
        CMD_HOLD_FLUSH = 0x39,
        CMD_ARC        = 0x3C,
        CMD_COLOR      = 0x3D,
        CMD_TXT_COLOR  = 0x3E
    }

    function hold(buf as ByteArray) as Void {
        header(buf, CMD_HOLD_FLUSH, 1);
        buf.add(0);
        footer(buf);
    }

    function flush(buf as ByteArray) as Void {
        header(buf, CMD_HOLD_FLUSH, 1);
        buf.add(1);
        footer(buf);
    }

    function clear(buf as ByteArray) as Void {
        header(buf, CMD_CLEAR, 0);
        footer(buf);
    }

    function color(buf as ByteArray, c as Number) as Void {
        header(buf, CMD_COLOR, 1);
        buf.add(c);
        footer(buf);
    }

    function rect(buf as ByteArray, filled as Boolean, u0 as Number, v0 as Number, u1 as Number, v1 as Number) as Void {
        header(buf, filled ? CMD_RECTF : CMD_RECT, 8);
        putU(buf, u1);
        putV(buf, v1);
        putU(buf, u0);
        putV(buf, v0);
        footer(buf);
    }

    function erase(buf as ByteArray, u0 as Number, v0 as Number, u1 as Number, v1 as Number) as Void {
        color(buf, BLACK);
        rect(buf, true, u0, v0, u1, v1);
    }

    function circle(buf as ByteArray, filled as Boolean, u as Number, v as Number, r as Number) as Void {
        header(buf, filled ? CMD_CIRCF : CMD_CIRC, 5);
        putU(buf, u);
        putV(buf, v);
        buf.add(r);
        footer(buf);
    }

    function arc(buf as ByteArray, u as Number, v as Number, r as Number, a0 as Number, a1 as Number, th as Number) as Void {
        header(buf, CMD_ARC, 10);
        putU(buf, u);
        putV(buf, v);
        buf.add(r);
        put16(buf, a0);
        put16(buf, a1);
        buf.add(th);
        footer(buf);
    }

    function polyline(buf as ByteArray, th as Number, pts as Array<Number>) as Void {
        header(buf, CMD_POLYLINE, 3 + pts.size() * 2);
        buf.add(th);
        buf.add(0);
        buf.add(0);
        for (var i = 0; i < pts.size(); i += 2) {
            putU(buf, pts[i]);
            putV(buf, pts[i + 1]);
        }
        footer(buf);
    }

    function text(buf as ByteArray, u as Number, v as Number, font as Number, c as Number, s as String) as Void {
        var chars = s.toUtf8Array();
        header(buf, CMD_TXT_COLOR, 8 + chars.size());
        putU(buf, u);
        putV(buf, v);
        buf.add(TEXT_ROTATION);
        buf.add(font);
        buf.add(c);
        for (var i = 0; i < chars.size(); i++) {
            buf.add(chars[i]);
        }
        buf.add(0);
        footer(buf);
    }

    function header(buf as ByteArray, id as Number, dataLength as Number) as Void {
        buf.add(0xFF);
        buf.add(id);
        buf.add(0x00);
        buf.add(dataLength + 5);
    }

    function footer(buf as ByteArray) as Void {
        buf.add(0xAA);
    }

    function put16(buf as ByteArray, n as Number) as Void {
        buf.add((n >> 8) & 0xFF);
        buf.add(n & 0xFF);
    }

    function putU(buf as ByteArray, u as Number) as Void {
        put16(buf, MAX_U - u);
    }

    function putV(buf as ByteArray, v as Number) as Void {
        put16(buf, MAX_V - v);
    }
}
