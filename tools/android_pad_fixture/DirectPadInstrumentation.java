package com.rn.padfixture.direct;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.KeyEvent;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;

/**
 * Android InputDispatcher deliberately rewrites injected event device IDs to
 * VIRTUAL_KEYBOARD_ID. Our physical uinput test already verifies that real OS
 * path. This separate, same-test-signed fixture exercises the actual game's
 * Activity.dispatchKeyEvent and native router on the main UI thread using
 * the real registered uinput controller's device ID and a KEYBOARD source.
 * It is never packaged into the game or distributed as an APK.
 */
public final class DirectPadInstrumentation extends Instrumentation {
    private Bundle args;
    @Override public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        args = arguments;
        start();
    }
    static void write(File f, String value) throws Exception {
        try (FileOutputStream out = new FileOutputStream(f)) {
            out.write(value.getBytes(StandardCharsets.UTF_8));
        }
    }
    static String read(File f) throws Exception {
        try (FileInputStream in = new FileInputStream(f)) {
            byte[] buffer = new byte[(int)f.length()];
            int n = in.read(buffer);
            return new String(buffer, 0, Math.max(n, 0), StandardCharsets.UTF_8);
        }
    }
    @Override public void onStart() {
        Bundle result = new Bundle();
        try {
            InputDevice device = null;
            for (int id : InputDevice.getDeviceIds()) {
                InputDevice candidate = InputDevice.getDevice(id);
                if (candidate != null && candidate.getName().contains("RN QA USB Controller")) {
                    device = candidate; break;
                }
            }
            if (device == null || (!device.supportsSource(InputDevice.SOURCE_GAMEPAD)
                && !device.supportsSource(InputDevice.SOURCE_JOYSTICK)))
                throw new IllegalStateException("real registered Android HID missing");
            final int id = device.getId();
            final File root = getTargetContext().getFilesDir();
            File ready = new File(root, "rn_direct_ready.txt");
            File command = new File(root, "rn_direct_command.txt");
            File ack = new File(root, "rn_direct_ack.txt");
            ready.delete(); command.delete(); ack.delete();
            String activityClass = args.getString("activity", "com.godot.game.GodotApp");
            Intent launch = new Intent(Intent.ACTION_MAIN)
                .setClassName(getTargetContext().getPackageName(), activityClass)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            final Activity activity = startActivitySync(launch);
            write(ready, "device=" + id + " source=" + InputDevice.SOURCE_KEYBOARD);
            long deadline = SystemClock.uptimeMillis() + 18 * 60_000L;
            while (SystemClock.uptimeMillis() < deadline) {
                if (!command.exists()) {
                    SystemClock.sleep(120);
                    continue;
                }
                String request = read(command).trim();
                command.delete();
                if ("quit".equals(request)) {
                    result.putString("stream", "PASS direct Android Activity dispatch fixture finished\n");
                    finish(Activity.RESULT_OK, result); return;
                }
                String[] split = request.split(":",2);
                StringBuilder response = new StringBuilder(split[0]);
                for (String p : split[1].split(",")) {
                    int key = Integer.parseInt(p);
                    final long downTime = SystemClock.uptimeMillis();
                    final KeyEvent down = new KeyEvent(downTime, downTime, KeyEvent.ACTION_DOWN, key, 0, 0,
                        id, 0, 0, InputDevice.SOURCE_KEYBOARD);
                    final boolean[] accepted = new boolean[2];
                    runOnMainSync(() -> accepted[0] = activity.dispatchKeyEvent(down));
                    SystemClock.sleep(450);
                    final KeyEvent up = new KeyEvent(downTime, SystemClock.uptimeMillis(), KeyEvent.ACTION_UP, key, 0, 0,
                        id, 0, 0, InputDevice.SOURCE_KEYBOARD);
                    runOnMainSync(() -> accepted[1] = activity.dispatchKeyEvent(up));
                    response.append(" key=").append(key).append(" down=").append(accepted[0]).append(" up=").append(accepted[1]);
                    SystemClock.sleep(500);
                }
                write(ack, response.toString());
            }
            throw new IllegalStateException("direct fixture command timeout");
        } catch (Throwable t) {
            result.putString("stream","FAIL direct Android dispatch: " + t + "\n");
            finish(Activity.RESULT_CANCELED, result);
        }
    }
}
