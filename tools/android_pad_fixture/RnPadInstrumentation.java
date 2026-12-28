package com.rn.padfixture;
import android.app.Activity;
import android.app.Instrumentation;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.KeyEvent;

/** Native Android InputManager test with the same real uinput controller
 * identity, but keyboard-stamped canonical BUTTON codes as hybrid devices do. */
public final class RnPadInstrumentation extends Instrumentation {
    private Bundle args;
    @Override public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        args = arguments;
        start();
    }
    @Override public void onStart() {
        Bundle result = new Bundle();
        InputDevice device = null;
        for (int id : InputDevice.getDeviceIds()) {
            InputDevice candidate = InputDevice.getDevice(id);
            if (candidate != null && candidate.getName().contains("RN QA USB Controller")) {
                device = candidate; break;
            }
        }
        if (device == null || (!device.supportsSource(InputDevice.SOURCE_GAMEPAD)
            && !device.supportsSource(InputDevice.SOURCE_JOYSTICK))) {
            result.putString("stream", "FAIL missing real Android HID device\n");
            finish(Activity.RESULT_CANCELED, result); return;
        }
        int src = "gamepad".equals(args.getString("source")) ? InputDevice.SOURCE_GAMEPAD : InputDevice.SOURCE_KEYBOARD;
        String raw = args.getString("keys");
        boolean success = true;
        StringBuilder out = new StringBuilder("device=").append(device.getId()).append(" injectedSource=").append(src).append("\n");
        for (String p : raw.split(",")) {
            int key = Integer.parseInt(p);
            long down = SystemClock.uptimeMillis();
            KeyEvent pressed = new KeyEvent(down, down, KeyEvent.ACTION_DOWN, key, 0, 0,
                device.getId(), 0, 0, src);
            boolean pd = getUiAutomation().injectInputEvent(pressed, true);
            SystemClock.sleep(140);
            KeyEvent released = new KeyEvent(down, SystemClock.uptimeMillis(), KeyEvent.ACTION_UP, key, 0, 0,
                device.getId(), 0, 0, src);
            boolean pu = getUiAutomation().injectInputEvent(released, true);
            out.append("key=").append(key).append(" down=").append(pd).append(" up=").append(pu).append("\n");
            success &= pd && pu;
            SystemClock.sleep(250);
        }
        result.putString("stream", out.toString());
        finish(success ? Activity.RESULT_OK : Activity.RESULT_CANCELED, result);
    }
}
