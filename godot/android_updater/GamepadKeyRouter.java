package fk.update;

import android.util.Log;
import android.util.SparseIntArray;
import java.lang.reflect.Field;
import android.view.InputDevice;
import android.view.KeyEvent;
import org.godotengine.godot.Godot;
import org.godotengine.godot.GodotRenderView;
import org.godotengine.godot.input.GodotInputHandler;

/**
 * Native Android compatibility bridge for hybrid Bluetooth/USB controllers.
 * A device can correctly send JOYSTICK MotionEvents but mark its key events
 * KEYBOARD. The Godot Android input handler classifies by event source, so
 * those canonical controller buttons were otherwise dropped as keyboard keys.
 * Route the original registered Android device, exactly once, to Godot's
 * existing joystick-ID mapping. Ordinary keyboards and TV remotes are untouched.
 */
public final class GamepadKeyRouter {
    private GamepadKeyRouter() {}
    // The bundled Godot 4.6.3 InputHandler has no public device-ID lookup.
    // Read its exact map, never infer a slot from Android ID or device name.
    private static Field joystickIdsField;
    private static boolean triedJoystickIdsField;
    private static int godotId(GodotInputHandler handler, int androidId) {
        try {
            if (!triedJoystickIdsField) {
                triedJoystickIdsField = true;
                joystickIdsField = GodotInputHandler.class.getDeclaredField("mJoystickIds");
                joystickIdsField.setAccessible(true);
            }
            if (joystickIdsField == null) return -1;
            SparseIntArray ids = (SparseIntArray)joystickIdsField.get(handler);
            return ids.get(androidId, -1);
        } catch (ReflectiveOperationException | RuntimeException e) {
            Log.w("RNPadRoute", "Native joystick mapping unavailable; using standard engine route", e);
            return -1;
        }
    }
    private static int standardizedDirectionalOrTriggerButton(int key) {
        switch (key) {
            case KeyEvent.KEYCODE_DPAD_UP: return 11;
            case KeyEvent.KEYCODE_DPAD_DOWN: return 12;
            case KeyEvent.KEYCODE_DPAD_LEFT: return 13;
            case KeyEvent.KEYCODE_DPAD_RIGHT: return 14;
            case KeyEvent.KEYCODE_BUTTON_L2: return 15;
            case KeyEvent.KEYCODE_BUTTON_R2: return 16;
            default: return -1;
        }
    }

    private static boolean isPad(InputDevice device) {
        return device != null && (device.supportsSource(InputDevice.SOURCE_GAMEPAD)
            || device.supportsSource(InputDevice.SOURCE_JOYSTICK));
    }

    private static int canonicalKey(InputDevice device, int key) {
        switch (key) {
            case KeyEvent.KEYCODE_BUTTON_A: case KeyEvent.KEYCODE_BUTTON_B:
            case KeyEvent.KEYCODE_BUTTON_C: case KeyEvent.KEYCODE_BUTTON_X:
            case KeyEvent.KEYCODE_BUTTON_Y: case KeyEvent.KEYCODE_BUTTON_Z:
            case KeyEvent.KEYCODE_BUTTON_L1: case KeyEvent.KEYCODE_BUTTON_R1:
            case KeyEvent.KEYCODE_BUTTON_L2: case KeyEvent.KEYCODE_BUTTON_R2:
            case KeyEvent.KEYCODE_BUTTON_THUMBL: case KeyEvent.KEYCODE_BUTTON_THUMBR:
            case KeyEvent.KEYCODE_BUTTON_START: case KeyEvent.KEYCODE_BUTTON_SELECT:
            case KeyEvent.KEYCODE_BUTTON_MODE:
            case KeyEvent.KEYCODE_DPAD_UP: case KeyEvent.KEYCODE_DPAD_DOWN:
            case KeyEvent.KEYCODE_DPAD_LEFT: case KeyEvent.KEYCODE_DPAD_RIGHT:
                return key;
            case KeyEvent.KEYCODE_DPAD_CENTER:
                return KeyEvent.KEYCODE_BUTTON_A;
            case KeyEvent.KEYCODE_BACK:
                // A physical gamepad Back is not the Android system Back.
                return KeyEvent.KEYCODE_BUTTON_SELECT;
            case KeyEvent.KEYCODE_MENU:
                return KeyEvent.KEYCODE_BUTTON_START;
            case KeyEvent.KEYCODE_ENTER:
                return device.getKeyboardType() != InputDevice.KEYBOARD_TYPE_ALPHABETIC
                    ? KeyEvent.KEYCODE_BUTTON_A : -1;
            case KeyEvent.KEYCODE_ESCAPE:
                return device.getKeyboardType() != InputDevice.KEYBOARD_TYPE_ALPHABETIC
                    ? KeyEvent.KEYCODE_BUTTON_SELECT : -1;
            default:
                return -1;
        }
    }

    public static boolean route(Godot godot, KeyEvent event, boolean audit) {
        final InputDevice device = event.getDevice();
        if (!isPad(device) || godot == null) return false;
        if (event.getAction() != KeyEvent.ACTION_DOWN && event.getAction() != KeyEvent.ACTION_UP)
            return false;
        // Godot's raw Android digital L2 maps to button 15, also used by
        // the capture/share key. Keep Share from becoming an in-game attack.
        if (event.getKeyCode() == KeyEvent.KEYCODE_MEDIA_RECORD) return true;
        final int key = canonicalKey(device, event.getKeyCode());
        if (key < 0) return false;
        final GodotRenderView view = godot.getRenderView();
        if (view == null) return false;
        final GodotInputHandler handler = view.getInputHandler();
        if (handler == null) return false;

        final int deviceId = event.getDeviceId();
        // Idempotent in GodotInputHandler: a repeated call does not create
        // a new seat. It covers initial key delivery before the hotplug callback.
        handler.onInputDeviceAdded(deviceId);
        final KeyEvent routed = new KeyEvent(event.getDownTime(), event.getEventTime(),
            event.getAction(), key, event.getRepeatCount(), event.getMetaState(),
            deviceId, event.getScanCode(), event.getFlags(), InputDevice.SOURCE_GAMEPAD);
        if (audit) {
            Log.i("RNPadRoute", "device=" + deviceId + " key=" + event.getKeyCode()
                + " canonical=" + key + " originalSource=" + event.getSource()
                + " normalizedSource=" + routed.getSource() + " action=" + event.getAction());
        }
        // Some controller profiles declare HAT/trigger axes even though their
        // keys send actual directional/trigger buttons. Raw SDL remapping can
        // discard these Android keycodes. Deliver standardized key events
        // directly, with the real registered Godot ID; analog motions stay native.
        int canonicalButton = standardizedDirectionalOrTriggerButton(key);
        if (canonicalButton >= 0) {
            if (event.getAction() == KeyEvent.ACTION_DOWN && event.getRepeatCount() > 0) return true;
            int id = godotId(handler, deviceId);
            if (id >= 0 && ResetUpdater.emitCanonicalPadButton(id, canonicalButton, event.getAction() == KeyEvent.ACTION_DOWN)) {
                if (audit) Log.i("RNPadRoute", "canonicalDevice=" + id + " standardizedButton=" + canonicalButton);
                return true;
            }
        }
        if (event.getAction() == KeyEvent.ACTION_DOWN) handler.onKeyDown(key, routed);
        else handler.onKeyUp(key, routed);
        return true;
    }
}
