package com.limanustasi;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.util.Log;
import org.json.JSONArray;
import org.json.JSONObject;

/** Zamanli yerel bildirimler. src/bildirimler.gd cagirir. */
public class Bildirim extends BroadcastReceiver {
    private static final String KANAL = "liman";
    private static final int AZAMI = 8;

    private static NotificationManager yonetici(Context c) {
        return (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
    }

    private static PendingIntent alarm(Context c, int no, String baslik, String metin) {
        Intent i = new Intent(c, Bildirim.class).putExtra("no", no).putExtra("baslik", baslik).putExtra("metin", metin);
        return PendingIntent.getBroadcast(c, no, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    public static boolean izinVar(Context c) {
        return yonetici(c).areNotificationsEnabled();
    }

    public static void planla(Context c, String json) {
        temizle(c);
        try {
            JSONObject d = new JSONObject(json);
            JSONArray l = d.getJSONArray("liste");
            AlarmManager a = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
            for (int i = 0; i < Math.min(l.length(), AZAMI); i++) {
                JSONObject q = l.getJSONObject(i);
                a.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + (long) (q.getDouble("sn") * 1000),
                        alarm(c, i + 1, d.getString("baslik"), q.getString("metin")));
            }
        } catch (Exception e) {
            Log.w("Liman", "bildirim plani kurulamadi", e);
        }
    }

    public static void temizle(Context c) {
        AlarmManager a = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        for (int i = 1; i <= AZAMI; i++) {
            a.cancel(alarm(c, i, "", ""));
        }
        yonetici(c).cancelAll();
    }

    @Override
    public void onReceive(Context c, Intent i) {
        NotificationManager y = yonetici(c);
        Notification.Builder b;
        if (Build.VERSION.SDK_INT >= 26) {
            y.createNotificationChannel(new NotificationChannel(KANAL, "Liman haberleri", NotificationManager.IMPORTANCE_DEFAULT));
            b = new Notification.Builder(c, KANAL);
        } else {
            b = new Notification.Builder(c);
        }
        Intent ac = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        String metin = i.getStringExtra("metin");
        b.setContentTitle(i.getStringExtra("baslik")).setContentText(metin)
                .setStyle(new Notification.BigTextStyle().bigText(metin))
                .setSmallIcon(c.getResources().getIdentifier("bildirim_simge", "drawable", c.getPackageName()))
                .setColor(0xff1f74c0).setAutoCancel(true);
        if (ac != null) {
            b.setContentIntent(PendingIntent.getActivity(c, 0, ac, PendingIntent.FLAG_IMMUTABLE));
        }
        y.notify(i.getIntExtra("no", 1), b.build());
    }
}
