import time, math, json, threading, signal, sys, queue
from flask import Flask, jsonify, request
import RPi.GPIO as GPIO

# ADS imports
try:
    import board, busio
    import adafruit_ads1x15.ads1115 as ADS
    from adafruit_ads1x15.analog_in import AnalogIn
    ADS_AVAILABLE = True
except Exception:
    ADS_AVAILABLE = False

app = Flask(__name__)

# ---------------------------
# GPIO mapping (BCM)
# ---------------------------

# TEA droppers (6 total) and their IR1 sensors
TEA_MOTORS = {
    "lemon_tea": 17,    # relay (active-LOW)
    "ginger_tea": 27,   # relay (active-LOW)
    "masala_tea": 22,   # relay (active-LOW)
    "elaichi_tea": 10,  # relay (active-LOW)
    "green_tea": 9,     # relay (active-LOW)
    "black_tea": 11,    # relay (active-LOW)
}

TEA_IR1 = {
    "lemon_tea": 12,
    "ginger_tea": 16,
    "masala_tea": 18,
    "elaichi_tea": 23,
    "green_tea": 7,
    "black_tea": 25,
}

# Side mapping
TEA_SIDE = {
    "lemon_tea": "left",
    "ginger_tea": "left",
    "masala_tea": "left",
    "elaichi_tea": "right",
    "green_tea": "right",
    "black_tea": "right",
}

# Conveyors (left and right)
CONVEYORS = {
    "left": 6,    # active-LOW relay
    "right": 5,   # active-LOW relay
}

# Pickup IR2 sensors (for arming)
PICKUP_IR2 = {
    "left": 13,   # pickup sensor on left side
    "right": 19,  # pickup sensor on right side
}

# Hot water nozzle sensors & actuators
CUP_PIN = 20
TIP_PIN = 21
TANK_PIN = 4
SOLENOID_PIN = 26
HEATER_PIN = 24

# Active-low relay flags
ACTIVE_LOW_RELAY = True
ACTIVE_LOW_CONVEYOR = True
SOLENOID_OPENS_HIGH = True
HEATER_ON_HIGH = True

# ---------------------------
# Timing & debounce
# ---------------------------
POLL_INTERVAL = 0.02
CUP_DEBOUNCE_MS = 60
TIP_DEBOUNCE_MS = 30
PICKUP_DEBOUNCE_MS = 60
POUR_TIMEOUT_S = 10.0
TANK_SPAM_INTERVAL = 2.0
LOG_INTERVAL_S = 5.0

# ---------------------------
# ADC & thermistor mapping defaults (2-point linear)
# ---------------------------
VREF = 3.3
DEFAULT_RAW_A = 9650
DEFAULT_TEMP_A = 70.0
DEFAULT_RAW_B = 21600
DEFAULT_TEMP_B = 38.0

CFG_PATH = "brew_full_six_cfg.json"
DEFAULT_CFG = {
    "temp_min": 50.0,
    "temp_max": 55.0,
    "raw_a": DEFAULT_RAW_A,
    "temp_a": DEFAULT_TEMP_A,
    "raw_b": DEFAULT_RAW_B,
    "temp_b": DEFAULT_TEMP_B,
}
cfg_lock = threading.Lock()
try:
    with open(CFG_PATH, "r") as f:
        cfg = json.load(f)
        for k, v in DEFAULT_CFG.items():
            if k not in cfg:
                cfg[k] = v
except Exception:
    cfg = DEFAULT_CFG.copy()
    with open(CFG_PATH, "w") as f:
        json.dump(cfg, f, indent=2)

def save_cfg():
    with cfg_lock:
        with open(CFG_PATH, "w") as f:
            json.dump(cfg, f, indent=2)

# ---------------------------
# GPIO setup
# ---------------------------
GPIO.setmode(GPIO.BCM)
GPIO.setwarnings(False)

def relay_on(pin, active_low=True):
    GPIO.output(pin, GPIO.LOW if active_low else GPIO.HIGH)

def relay_off(pin, active_low=True):
    GPIO.output(pin, GPIO.HIGH if active_low else GPIO.LOW)

# Outputs
for cpin in CONVEYORS.values():
    GPIO.setup(cpin, GPIO.OUT, initial=GPIO.HIGH if ACTIVE_LOW_CONVEYOR else GPIO.LOW)
for mpin in TEA_MOTORS.values():
    GPIO.setup(mpin, GPIO.OUT, initial=GPIO.HIGH if ACTIVE_LOW_RELAY else GPIO.LOW)
GPIO.setup(SOLENOID_PIN, GPIO.OUT, initial=GPIO.LOW)
GPIO.setup(HEATER_PIN, GPIO.OUT, initial=GPIO.LOW)

# Inputs
for p in TEA_IR1.values():
    GPIO.setup(p, GPIO.IN, pull_up_down=GPIO.PUD_UP)
for p in PICKUP_IR2.values():
    GPIO.setup(p, GPIO.IN, pull_up_down=GPIO.PUD_UP)
GPIO.setup(CUP_PIN, GPIO.IN, pull_up_down=GPIO.PUD_UP)
GPIO.setup(TIP_PIN, GPIO.IN, pull_up_down=GPIO.PUD_UP)
GPIO.setup(TANK_PIN, GPIO.IN, pull_up_down=GPIO.PUD_DOWN)

# ---------------------------
# ADS init (robust across adafruit lib versions)
# ---------------------------
ads = None
analog = None
if ADS_AVAILABLE:
    try:
        i2c = busio.I2C(board.SCL, board.SDA)
        # create the ADS1115 object
        ads = ADS.ADS1115(i2c)
        ads.gain = 1

        # Determine channel constant in a robust way
        ch = None
        # Common: module-level constants (ADS.P0)
        if hasattr(ADS, "P0"):
            ch = ADS.P0
        # Some versions put constants on the ADS1115 class
        elif hasattr(ADS.ADS1115, "P0"):
            ch = getattr(ADS.ADS1115, "P0")
        # Fallback: use integer 0 (AnalogIn accepts 0..3 for single-ended channels)
        else:
            ch = 0

        analog = AnalogIn(ads, ch)
        print("ADS1115 initialized (channel -> {})".format(ch))
    except Exception as e:
        print("ADS init failed:", e)
        ads = None
        analog = None
else:
    print("ADS library not available; ADC disabled")
def read_adc():
    if analog is None:
        return None, None
    try:
        raw = getattr(analog, "value", None)
        volt = getattr(analog, "voltage", None)
        return (int(raw) if raw is not None else None, float(volt) if volt is not None else None)
    except Exception as e:
        print("ADC read error:", e)
        return None, None

def map_raw_to_temp_linear(raw):
    if raw is None:
        return None
    with cfg_lock:
        ra = float(cfg["raw_a"]); ta = float(cfg["temp_a"])
        rb = float(cfg["raw_b"]); tb = float(cfg["temp_b"])
    if rb == ra:
        return None
    m = (tb - ta) / (rb - ra)
    c = ta - m * ra
    return m * raw + c

# ---------------------------
# Hot-water core state & helpers
# ---------------------------
solenoid_state = False
heater_state = False
pouring = False
tank_ok = True

def solenoid_open():
    global solenoid_state
    GPIO.output(SOLENOID_PIN, GPIO.HIGH if SOLENOID_OPENS_HIGH else GPIO.LOW)
    solenoid_state = True

def solenoid_close():
    global solenoid_state
    GPIO.output(SOLENOID_PIN, GPIO.LOW if SOLENOID_OPENS_HIGH else GPIO.HIGH)
    solenoid_state = False

def heater_enable():
    global heater_state
    GPIO.output(HEATER_PIN, GPIO.HIGH if HEATER_ON_HIGH else GPIO.LOW)
    heater_state = True

def heater_disable():
    global heater_state
    GPIO.output(HEATER_PIN, GPIO.LOW if HEATER_ON_HIGH else GPIO.HIGH)
    heater_state = False

# ---------------------------
# Tank monitor (spams when empty and announces when refilled)
# ---------------------------
tank_lock = threading.Lock()
def tank_monitor():
    last_spam = 0.0
    last_present = None
    while True:
        raw = GPIO.input(TANK_PIN)  # HIGH = present, LOW = empty
        present = (raw == GPIO.HIGH)
        with tank_lock:
            global tank_ok
            tank_ok = present
        now = time.monotonic()
        if not present:
            if now - last_spam >= TANK_SPAM_INTERVAL:
                print(f"{time.strftime('%H:%M:%S')}  WATER EMPTY!! fill quickly!!")
                last_spam = now
        else:
            if last_present is False:
                # transition: empty -> filled
                print(f"{time.strftime('%H:%M:%S')}  WATER FILLED -> tank OK")
        last_present = present
        time.sleep(2.0)

threading.Thread(target=tank_monitor, daemon=True).start()

# ---------------------------
# Pour arming: pickup rising edge arms pour (one-shot)
# ---------------------------
pour_allowed = False
pour_allowed_lock = threading.Lock()

def set_pour_allowed(val, reason=None):
    global pour_allowed
    with pour_allowed_lock:
        if val and not pour_allowed:
            print(f"{time.strftime('%H:%M:%S')} POUR ARMED (reason: {reason})")
        elif not val and pour_allowed:
            print(f"{time.strftime('%H:%M:%S')} POUR DISARMED (reason: {reason})")
        pour_allowed = bool(val)

def pickup_monitor():
    last_vals = {side: GPIO.input(pin) for side, pin in PICKUP_IR2.items()}
    last_times = {side: None for side in PICKUP_IR2.keys()}
    while True:
        for side, pin in PICKUP_IR2.items():
            cur = GPIO.input(pin)
            if cur != last_vals[side]:
                last_times[side] = time.monotonic()
                last_vals[side] = cur
            else:
                if last_times[side] is not None and (time.monotonic() - last_times[side]) * 1000.0 >= PICKUP_DEBOUNCE_MS:
                    # stable state reached: detect rising (LOW -> HIGH)
                    if cur == GPIO.HIGH:
                        # arm pour (one-shot)
                        set_pour_allowed(True, reason=f"pickup_{side}_rising")
                    last_times[side] = None
        time.sleep(0.01)

threading.Thread(target=pickup_monitor, daemon=True).start()

# ---------------------------
# Pour cycle & nozzle monitor
# ---------------------------
pour_lock = threading.Lock()

def pour_cycle(timeout=POUR_TIMEOUT_S):
    global pouring
    global pour_allowed
    with pour_lock:
        if pouring:
            return False
        pouring = True
    try:
        with tank_lock:
            if not tank_ok:
                print("pour_cycle: tank empty, abort")
                return False
        # consume one-shot allowed flag
        with pour_allowed_lock:
            if not pour_allowed:
                print("pour_cycle: not allowed/armed, abort")
                return False
            pour_allowed = False

        solenoid_open()
        start = time.monotonic()
        print(f"{time.strftime('%H:%M:%S')} Pour started (armed consumed)")
        while True:
            with tank_lock:
                if not tank_ok:
                    print("Tank empty during pour -> stopping")
                    break
            # stop when TIP pin LOW (immediate)
            if GPIO.input(TIP_PIN) == 0:
                print("TIP LOW -> stopping pour")
                break
            # stop if cup removed (CUP not LOW)
            if GPIO.input(CUP_PIN) != 0:
                print("CUP removed -> stopping pour")
                break
            if time.monotonic() - start >= timeout:
                print("Pour timeout reached -> stopping")
                break
            time.sleep(POLL_INTERVAL)
    finally:
        solenoid_close()
        with pour_lock:
            pouring = False
        print(f"{time.strftime('%H:%M:%S')} Pour stopped")
    return True

# nozzle monitor: detect stable CUP_PIN LOW -> attempt pour if allowed
def nozzle_monitor():
    last = None
    t0 = None
    while True:
        cur = GPIO.input(CUP_PIN)
        if cur != last:
            t0 = time.monotonic()
            last = cur
        else:
            if t0 is not None and (time.monotonic() - t0) * 1000.0 >= CUP_DEBOUNCE_MS:
                if cur == 0:
                    with pour_allowed_lock:
                        allowed = pour_allowed
                    with tank_lock:
                        tk = tank_ok
                    if allowed and tk and GPIO.input(TIP_PIN) != 0:
                        if not pouring:
                            threading.Thread(target=pour_cycle, daemon=True).start()
                    elif not tk:
                        print("nozzle_monitor: tank empty, cannot pour")
                t0 = None
        time.sleep(0.01)

threading.Thread(target=nozzle_monitor, daemon=True).start()

# ---------------------------
# Heater loop: uses mapped ADC -> temp linear mapping (2-point)
# ---------------------------
def heater_loop():
    global heater_state
    while True:
        raw, volt = read_adc()
        t = map_raw_to_temp_linear(raw)
        if t is not None:
            with cfg_lock:
                tmin = float(cfg["temp_min"])
                tmax = float(cfg["temp_max"])
            if t < tmin and not heater_state:
                heater_enable()
                print(f"{time.strftime('%H:%M:%S')} Heater ON (temp {t:.2f} < {tmin})")
            elif t > tmax and heater_state:
                heater_disable()
                print(f"{time.strftime('%H:%M:%S')} Heater OFF (temp {t:.2f} > {tmax})")
        time.sleep(1.0)

threading.Thread(target=heater_loop, daemon=True).start()

# ---------------------------
# Periodic logging
# ---------------------------
def periodic_log():
    while True:
        raw, volt = read_adc()
        t = map_raw_to_temp_linear(raw)
        with pour_allowed_lock:
            pa = pour_allowed
        with tank_lock:
            tk = tank_ok
        print(f"{time.strftime('%H:%M:%S')} LOG -> ADC_RAW={raw} ADC_V={None if volt is None else round(volt,6)} "
              f"MAPPED_TEMP={None if t is None else round(t,2)} (range {cfg['temp_min']}..{cfg['temp_max']}) "
              f"tank_ok={tk} pouring={pouring} pour_allowed={pa} heater={heater_state}")
        time.sleep(LOG_INTERVAL_S)

threading.Thread(target=periodic_log, daemon=True).start()

# ---------------------------
# Conveyor helper (right side used)
# ---------------------------
def conveyor_on(pin):
    relay_on(pin, active_low=ACTIVE_LOW_CONVEYOR)

def conveyor_off(pin):
    relay_off(pin, active_low=ACTIVE_LOW_CONVEYOR)

# Conveyor phase: run conveyor then wait for pickup IR2 arrival (toggle away from baseline) then stop,
# then wait for clear to baseline (user pickup)
def conveyor_phase_with_ir2(ir2_pin, conveyor_pin, stable_ms=60, arrival_timeout=120.0, clear_timeout=600.0):
    baseline = GPIO.input(ir2_pin)
    target = 1 - baseline
    print(f"IR2 baseline={baseline} -> waiting ARRIVAL={target}")
    print("Conveyor ON")
    conveyor_on(conveyor_pin)
    # wait for arrival = target
    t0 = time.monotonic()
    stable_start = None
    while True:
        if GPIO.input(ir2_pin) == target:
            if stable_start is None:
                stable_start = time.monotonic()
            elif (time.monotonic() - stable_start) * 1000 >= stable_ms:
                print("IR2 arrival detected -> stopping conveyor")
                conveyor_off(conveyor_pin)
                break
        else:
            stable_start = None
        if time.monotonic() - t0 > arrival_timeout:
            raise TimeoutError("IR2 arrival timeout")
        time.sleep(POLL_INTERVAL)
    # wait for clear to baseline
    print(f"Waiting IR2 clear to baseline={baseline} (user picked up)")
    _t0 = time.monotonic()
    stable_start = None
    while True:
        if GPIO.input(ir2_pin) == baseline:
            if stable_start is None:
                stable_start = time.monotonic()
            elif (time.monotonic() - stable_start) * 1000 >= stable_ms:
                print("IR2 clear detected (user picked up)")
                return
        else:
            stable_start = None
        if time.monotonic() - _t0 > clear_timeout:
            raise TimeoutError("IR2 clear timeout")
        time.sleep(POLL_INTERVAL)

# ---------------------------
# Tea cycle worker (queue)
# ---------------------------
tea_queue = queue.Queue()
queue_lock = threading.Lock()

def motor_on(pin):
    relay_on(pin, active_low=ACTIVE_LOW_RELAY)

def motor_off(pin):
    relay_off(pin, active_low=ACTIVE_LOW_RELAY)

def wait_first_low(pin, description, timeout=30.0, stable_ms=50):
    print(f"Waiting for {description}: first LOW (timeout {timeout}s)")
    t0 = time.monotonic()
    # if already low, confirm stable
    if GPIO.input(pin) == GPIO.LOW:
        st = time.monotonic()
        while (time.monotonic() - st) * 1000.0 < stable_ms:
            if GPIO.input(pin) != GPIO.LOW:
                st = time.monotonic()  # ignore instability; restart stability timer
            time.sleep(0.005)
        print(f"{description} detected (LOW initial)")
        return
    # wait until first LOW
    while True:
        if GPIO.input(pin) == GPIO.LOW:
            st = time.monotonic()
            while (time.monotonic() - st) * 1000.0 < stable_ms:
                if GPIO.input(pin) != GPIO.LOW:
                    st = time.monotonic()  # ignore flickers
                time.sleep(0.005)
            print(f"{description} detected (LOW)")
            return
        if time.monotonic() - t0 > timeout:
            raise TimeoutError(f"{description} never went LOW")
        time.sleep(POLL_INTERVAL)

def run_cycle(tea_name):
    with queue_lock:
        tea_pin = TEA_MOTORS.get(tea_name)
        dropper_pin = TEA_IR1.get(tea_name)
        side = TEA_SIDE.get(tea_name)
        conveyor_pin = CONVEYORS.get(side) if side else None
        pickup_pin = PICKUP_IR2.get(side) if side else None

        if None in (tea_pin, dropper_pin, side, conveyor_pin, pickup_pin):
            print(f"Config error for tea '{tea_name}'")
            return

        try:
            print(f"\nStarting cycle for: {tea_name} (side={side})")
            # A) start dropper motor
            print("Tea motor ON")
            motor_on(tea_pin)
            # B) stop when IR1 first LOW
            try:
                wait_first_low(dropper_pin, f"{tea_name} dropper IR1", timeout=30.0, stable_ms=50)
            finally:
                print("Tea motor OFF")
                motor_off(tea_pin)
            # C) stabilize
            print("Stabilizing 3s...")
            time.sleep(3.0)
            # D) conveyor phase on that side to pickup
            conveyor_phase_with_ir2(pickup_pin, conveyor_pin)
            # After conveyor_phase the pickup sensor will go back to baseline (user picks up)
            # When user picks up, pickup rising edge (LOW->HIGH) will arm the pour automatically (pickup_monitor)
            print("Cycle complete for", tea_name)
        except Exception as e:
            print("Error during cycle:", e)
            # ensure safe
            for c in CONVEYORS.values():
                conveyor_off(c)
            for m in TEA_MOTORS.values():
                motor_off(m)
            solenoid_close()

def tea_worker():
    while True:
        tea = tea_queue.get()
        try:
            run_cycle(tea)
        finally:
            tea_queue.task_done()

threading.Thread(target=tea_worker, daemon=True).start()

# ---------------------------
# Flask endpoints
# ---------------------------
@app.route("/")
def home():
    return "brew_full_three_teas running"

@app.route("/start_cycle", methods=["POST"])
def start_cycle():
    data = request.get_json(silent=True) or {}
    tea = data.get("tea")
    if not tea or tea not in TEA_MOTORS:
        return jsonify({"error":"invalid or missing tea"}), 400
    tea_queue.put(tea)
    print(f"Queued tea: {tea}")
    return jsonify({"message":f"{tea} queued"}), 200

@app.route("/status", methods=["GET"])
def status():
    raw, volt = read_adc()
    t = map_raw_to_temp_linear(raw)
    with cfg_lock:
        cfgcopy = dict(cfg)
    with pour_allowed_lock:
        pa = pour_allowed
    with tank_lock:
        tk = tank_ok
    return jsonify({
        "adc_raw": raw,
        "adc_v": None if volt is None else round(volt,6),
        "temp_c": None if t is None else round(t,2),
        "temp_min": cfgcopy["temp_min"],
        "temp_max": cfgcopy["temp_max"],
        "pouring": pouring,
        "pour_allowed": pa,
        "heater_on": heater_state,
        "tank_ok": tk,
        "cup_raw": int(GPIO.input(CUP_PIN)),
        "tip_raw": int(GPIO.input(TIP_PIN)),
        "pickup_right_raw": int(GPIO.input(PICKUP_IR2["right"])),
    }), 200

@app.route("/temp_range", methods=["POST"])
def set_temp_range():
    data = request.get_json(silent=True) or {}
    try:
        mn = float(data["min"]); mx = float(data["max"])
        if mn >= mx:
            raise ValueError("min < max required")
        with cfg_lock:
            cfg["temp_min"] = mn; cfg["temp_max"] = mx
            save_cfg()
        return jsonify({"min":mn,"max":mx}), 200
    except Exception as e:
        return jsonify({"error":str(e)}), 400

@app.route("/calibrate_points", methods=["POST"])
def calibrate_points():
    data = request.get_json(silent=True) or {}
    try:
        ra = int(data["raw_a"]); ta = float(data["temp_a"])
        rb = int(data["raw_b"]); tb = float(data["temp_b"])
        with cfg_lock:
            cfg["raw_a"] = ra; cfg["temp_a"] = ta; cfg["raw_b"] = rb; cfg["temp_b"] = tb
            save_cfg()
        return jsonify({"raw_a":ra,"temp_a":ta,"raw_b":rb,"temp_b":tb}), 200
    except Exception as e:
        return jsonify({"error":str(e)}), 400

# ---------------------------
# Shutdown safety
# ---------------------------
def safe_shutdown():
    try:
        # stop relays
        for c in CONVEYORS.values():
            conveyor_off(c)
        for m in TEA_MOTORS.values():
            motor_off(m)
        solenoid_close()
        heater_disable()
    finally:
        GPIO.cleanup()

def _sig(sig, frame):
    print("shutting down")
    safe_shutdown()
    sys.exit(0)

signal.signal(signal.SIGINT, _sig)
signal.signal(signal.SIGTERM, _sig)

# ---------------------------
# Start server
# ---------------------------
if __name__ == "__main__":
    print("Starting brew_full_three_teas. Config:", cfg)
    app.run(host="0.0.0.0", port=5000)
