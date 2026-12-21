import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

const ENGO_SERV = BluetoothLowEnergy.longToUuid(0x0783B03E8535B5A0l, 0x7140A304D2495CB7l);
const ENGO_RX   = BluetoothLowEnergy.longToUuid(0x0783B03E8535B5A0l, 0x7140A304D2495CBAl);
const BATT_SERV  = BluetoothLowEnergy.longToUuid(0x0000180F00001000l, 0x800000805F9B34FBl);
const BATT_LEVEL = BluetoothLowEnergy.longToUuid(0x00002A1900001000l, 0x800000805F9B34FBl);

class EngoLink extends BluetoothLowEnergy.BleDelegate {
    const MICROOLED_ID = 0x08F2;
    const CHUNK = 20;
    const BATTERY_PERIOD = 60;
    const PROFILE_TIMEOUT = 5;

    var status as String = "Init";
    var battery as Number = -1;

    private var _device as BluetoothLowEnergy.Device or Null = null;
    private var _rx as BluetoothLowEnergy.Characteristic or Null = null;
    private var _queue as ByteArray = []b;
    private var _sent as Number = 0;
    private var _busy as Boolean = false;
    private var _readPending as Boolean = false;
    private var _fresh as Boolean = false;
    private var _ticks as Number = 0;
    private var _seen as Number = 0;
    private var _started as Boolean = false;
    private var _waitTicks as Number = 0;

    function initialize() {
        BleDelegate.initialize();
    }

    function start() as Void {
        status = "Profil";
        if (!registerProfile(ENGO_SERV, ENGO_RX)) {
            registerBattery();
        }
    }

    function stop() as Void {
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        if (_device != null) {
            BluetoothLowEnergy.unpairDevice(_device as BluetoothLowEnergy.Device);
            _device = null;
        }
    }

    function isConnected() as Boolean {
        return _rx != null;
    }

    function isIdle() as Boolean {
        return _rx != null && _sent >= _queue.size();
    }

    function consumeFresh() as Boolean {
        var f = _fresh;
        _fresh = false;
        return f;
    }

    function tick() as Void {
        if (_rx == null) {
            if (!_started) {
                _waitTicks++;
                if (_waitTicks >= PROFILE_TIMEOUT) { scan(); }
            }
            return;
        }
        if (_ticks % BATTERY_PERIOD == 0) {
            _readPending = true;
            pump();
        }
        _ticks++;
    }

    function send(frame as ByteArray) as Void {
        if (!isIdle()) { return; }
        _queue = frame;
        _sent = 0;
        pump();
    }

    private function pump() as Void {
        if (_busy || _rx == null) { return; }
        if (_readPending) {
            _readPending = false;
            var level = batteryLevel();
            if (level != null) {
                try {
                    level.requestRead();
                    _busy = true;
                    return;
                } catch (e) {
                }
            }
        }
        var remaining = _queue.size() - _sent;
        if (remaining <= 0) { return; }
        var n = (remaining < CHUNK) ? remaining : CHUNK;
        try {
            (_rx as BluetoothLowEnergy.Characteristic).requestWrite(_queue.slice(_sent, _sent + n),
                { :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE });
            _sent += n;
            _busy = true;
        } catch (e) {
            abortFrame();
        }
    }

    private function dropQueue() as Void {
        _queue = []b;
        _sent = 0;
    }

    private function abortFrame() as Void {
        dropQueue();
        _fresh = true;
    }

    private function registerProfile(service as BluetoothLowEnergy.Uuid, characteristic as BluetoothLowEnergy.Uuid) as Boolean {
        try {
            BluetoothLowEnergy.registerProfile({
                :uuid => service,
                :characteristics => [ { :uuid => characteristic } ]
            });
            return true;
        } catch (e) {
            return false;
        }
    }

    private function registerBattery() as Void {
        if (!registerProfile(BATT_SERV, BATT_LEVEL)) {
            scan();
        }
    }

    private function scan() as Void {
        if (_device != null) { return; }
        _started = true;
        _seen = 0;
        status = "Rech 0";
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
    }

    private function resetIo() as Void {
        _rx = null;
        _busy = false;
        _readPending = false;
        _ticks = 0;
        dropQueue();
    }

    private function batteryLevel() as BluetoothLowEnergy.Characteristic or Null {
        if (_device == null) { return null; }
        var s = (_device as BluetoothLowEnergy.Device).getService(BATT_SERV);
        return (s != null) ? s.getCharacteristic(BATT_LEVEL) : null;
    }

    private function isEngo(r as BluetoothLowEnergy.ScanResult) as Boolean {
        var name = r.getDeviceName();
        if (name != null && name.toUpper().find("ENGO") != null) { return true; }

        var uuids = r.getServiceUuids();
        for (var u = uuids.next() as BluetoothLowEnergy.Uuid or Null; u != null;
             u = uuids.next() as BluetoothLowEnergy.Uuid or Null) {
            if (u.equals(ENGO_SERV)) { return true; }
        }
        if (r.getManufacturerSpecificData(MICROOLED_ID) != null) { return true; }

        var it = r.getManufacturerSpecificDataIterator();
        for (var m = it.next() as Dictionary or Null; m != null; m = it.next() as Dictionary or Null) {
            var d = m[:data] as ByteArray or Null;
            if (d != null && d.size() >= 2 && d[0] == 0x08 && d[1] == 0xF2) { return true; }
        }
        return false;
    }

    function onProfileRegister(uuid as BluetoothLowEnergy.Uuid, st as BluetoothLowEnergy.Status) as Void {
        if (uuid.equals(ENGO_SERV)) {
            if (st != BluetoothLowEnergy.STATUS_SUCCESS) {
                status = "Err profil";
                return;
            }
            registerBattery();
        } else {
            scan();
        }
    }

    function onScanResults(results as BluetoothLowEnergy.Iterator) as Void {
        for (var r = results.next() as BluetoothLowEnergy.ScanResult or Null; r != null;
             r = results.next() as BluetoothLowEnergy.ScanResult or Null) {
            _seen++;
            if (isEngo(r)) {
                BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
                try {
                    _device = BluetoothLowEnergy.pairDevice(r);
                    status = "Connexion";
                } catch (e) {
                    status = "Err pair";
                    scan();
                }
                return;
            }
        }
        status = "Rech " + _seen;
    }

    function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        resetIo();
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            _device = device;
            var s = device.getService(ENGO_SERV);
            _rx = (s != null) ? s.getCharacteristic(ENGO_RX) : null;
            if (_rx != null) {
                _fresh = true;
                status = "OK";
            } else {
                status = "Err service";
                BluetoothLowEnergy.unpairDevice(device);
                _device = null;
                scan();
            }
        } else {
            status = "Reconnexion";
        }
    }

    function onCharacteristicWrite(ch as BluetoothLowEnergy.Characteristic, st as BluetoothLowEnergy.Status) as Void {
        _busy = false;
        if (st != BluetoothLowEnergy.STATUS_SUCCESS) {
            abortFrame();
        }
        pump();
    }

    function onCharacteristicRead(ch as BluetoothLowEnergy.Characteristic, st as BluetoothLowEnergy.Status, value as ByteArray or Null) as Void {
        _busy = false;
        if (st == BluetoothLowEnergy.STATUS_SUCCESS && value != null && value.size() > 0) {
            battery = value[0];
        }
        pump();
    }
}
