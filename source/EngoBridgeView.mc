import Toybox.Activity;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

class EngoBridgeView extends WatchUi.SimpleDataField {
    private var _link as EngoLink;
    private var _hud as HudScreen;

    function initialize(link as EngoLink) {
        SimpleDataField.initialize();
        label = "Allure";
        _link = link;
        _hud = new HudScreen();
    }

    function compute(info as Activity.Info) as Numeric or Duration or String or Null {
        _link.tick();
        if (_link.isIdle()) {
            sendFrame(info);
        }
        return _link.isConnected() ? Fmt.pace(info.currentSpeed) : _link.status;
    }

    private function sendFrame(info as Activity.Info) as Void {
        if (_link.consumeFresh()) {
            _hud.invalidate();
        }
        var buf = new [0]b;
        ActiveLook.hold(buf);
        var empty = buf.size();
        _hud.draw(buf, info, _link.battery);
        if (buf.size() > empty) {
            ActiveLook.flush(buf);
            _link.send(buf);
        }
    }
}
