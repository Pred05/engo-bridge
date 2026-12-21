import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.WatchUi;

class EngoBridgeApp extends Application.AppBase {
    private var _link as EngoLink;

    function initialize() {
        AppBase.initialize();
        _link = new EngoLink();
    }

    function onStart(state) {
        BluetoothLowEnergy.setDelegate(_link);
        _link.start();
    }

    function onStop(state) {
        _link.stop();
    }

    function getInitialView() {
        return [ new EngoBridgeView(_link) ];
    }
}
