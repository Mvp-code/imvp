package com.rescue;

/** Built-in DNK7 - Middlesex snapshot so dispatch can exercise the board before live sync. */
public final class SampleDnk7 {

	private SampleDnk7() {
	}

	public static String json() {
		return "{"
				+ "\"serviceArea\":\"DNK7 - Middlesex\","
				+ "\"date\":\"2026-12-18\","
				+ "\"capturedAt\":\"2026-12-18T19:40:00\","
				+ "\"summary\":{"
				+ "\"totalDas\":42,\"inProgress\":30,\"onBreak\":4,\"noBreaksTaken\":6,\"inactive\":2,"
				+ "\"ahead\":18,\"atRisk\":5,\"behind\":3,"
				+ "\"stopsPct\":78.4,\"packagesPct\":81.2,\"attemptSuccessPct\":96.1,"
				+ "\"remainingPackages\":420,\"reattemptablePackages\":18,\"undeliverablePackages\":7,"
				+ "\"missingPackages\":2,\"rtsPackages\":11"
				+ "},"
				+ "\"drivers\":["
				+ driver("Jordan Hale", "T-JORDAN", "CX150", "7325550101", "2h 10m", 128, 150, 150, 176, 22.0, 18,
						"Delivery at 7:28pm", "", "8:40pm", "Ahead", "In Progress")
				+ ","
				+ driver("Elena Voss", "T-ELENA", "CX150, CX151", "7325550102", "1h 40m", 140, 160, 162, 184, 24.0, 20,
						"Delivery at 7:36pm", "", "8:25pm", "Ahead", "In Progress")
				+ ","
				+ driver("Casey Ng", "T-CASEY", "AV9", "7325550103", "2h 30m", 90, 150, 100, 170, 16.0, 14,
						"Delivery at 7:33pm", "", "8:55pm", "Ahead", "In Progress")
				+ ","
				+ driver("Priya Shah", "T-PRIYA", "AV5", "9085550144", "1h 20m", 70, 160, 80, 180, 12.0, 6,
						"Delivery at 7:05pm", "since 7:10pm", "9:10pm", "At Risk", "In Progress")
				+ ","
				+ driver("Marcus Cole", "T-MARCUS", "CX139", "9085550177", "1h 5m", 60, 170, 70, 190, 9.0, 2,
						"Delivery at 7:30pm", "since 7:17pm", "9:20pm", "Behind", "In Progress")
				+ ","
				+ driver("Sam Ortiz", "T-SAM", "CX88", "9085550199", "3h 00m", 40, 150, 44, 160, 8.0, 0,
						"Sign in at 11:12am", "since 4:05pm", "9:40pm", "Behind", "Inactive")
				+ ","
				+ driver("Riley Chen", "T-RILEY", "CX12", "9085550110", "2h 00m", 100, 140, 110, 150, 18.0, 0,
						"Break started at 7:15pm", "since 7:15pm", "8:50pm", "Ahead", "On Break")
				+ ","
				+ driver("Noah Brooks", "T-NOAH", "CX20", "9085550120", "1h 50m", 110, 155, 120, 170, 17.0, 4,
						"Delivery at 6:38pm", "since 6:40pm", "8:45pm", "Ahead", "In Progress")
				+ "]}";
	}

	public static CortexSnapshot snapshot() {
		return CortexParser.parseJson(json());
	}

	private static String driver(String name, String tid, String routes, String phone, String timeLeft,
			int stopsDone, int stopsTotal, int delDone, int delTotal, double sph, int lastHour, String lastEvent,
			String idle, String rts, String risk, String activity) {
		return "{\"driverName\":\"" + name + "\",\"transporterId\":\"" + tid + "\",\"routeIds\":\"" + routes
				+ "\",\"phone\":\"" + phone + "\",\"timeLeft\":\"" + timeLeft + "\",\"stopsDone\":" + stopsDone
				+ ",\"stopsTotal\":" + stopsTotal + ",\"deliveriesDone\":" + delDone + ",\"deliveriesTotal\":"
				+ delTotal + ",\"avgStopsPerHour\":" + sph + ",\"stopsLastHour\":" + lastHour + ",\"lastEvent\":\""
				+ lastEvent + "\",\"idleSince\":\"" + idle + "\",\"projectedRts\":\"" + rts + "\",\"riskLevel\":\""
				+ risk + "\",\"activityState\":\"" + activity + "\"}";
	}
}
