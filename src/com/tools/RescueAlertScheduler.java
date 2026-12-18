package com.tools;

import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import com.dataobjects.RescueSupportDAO;

/** Checks the rescue queue on a fixed cadence during dispatch hours. */
public final class RescueAlertScheduler {

	private static final AtomicBoolean STARTED = new AtomicBoolean(false);

	private RescueAlertScheduler() {
	}

	public static void start() {
		if (!STARTED.compareAndSet(false, true))
			return;
		ScheduledExecutorService exec = Executors.newSingleThreadScheduledExecutor(new java.util.concurrent.ThreadFactory() {
			public Thread newThread(Runnable r) {
				Thread t = new Thread(r, "mvpx-rescue-alerts");
				t.setDaemon(true);
				return t;
			}
		});
		exec.scheduleWithFixedDelay(new Runnable() {
			public void run() {
				try {
					new RescueSupportDAO().runDueAlerts();
				} catch (Throwable t) {
					t.printStackTrace();
				}
			}
		}, 45, 60, TimeUnit.SECONDS);
		System.out.println("RescueAlertScheduler started (tick 60s, default every 12 min during dispatch hours)");
	}
}
