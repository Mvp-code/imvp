package com.rescue;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Pace, idle, priority, and alert-fingerprint rules shared by the DAO and tests. */
public final class RescueRules {

	public static final int DEFAULT_INTERVAL = 12;
	public static final int DEFAULT_START_HOUR = 6;
	public static final int DEFAULT_END_HOUR = 22;
	public static final int DEFAULT_IDLE_MINUTES = 20;
	public static final String DEFAULT_TEST_SMS = "9082960064";

	public static final String[] ISSUE_TYPES = {
			"Phone Not Working",
			"Cables/Charger Not Working",
			"Van Stuck / Needs Tow",
			"Flat Tire",
			"Other"
	};

	public static final String STATUS_OPEN = "Open";
	public static final String STATUS_DISPATCHED = "Rescue Dispatched";
	public static final String STATUS_RESOLVED = "Resolved";

	private static final Pattern CLOCK = Pattern.compile("(?i)(\\d{1,2})\\s*:\\s*(\\d{2})\\s*(am|pm)?");
	private static final Pattern ISO_DATE = Pattern.compile("(\\d{4})-(\\d{2})-(\\d{2})");
	private static final Pattern US_DATE = Pattern.compile("(\\d{1,2})/(\\d{1,2})/(\\d{4})");

	private RescueRules() {
	}

	public static boolean knownIssue(String issue) {
		if (issue == null)
			return false;
		for (int i = 0; i < ISSUE_TYPES.length; i++) {
			if (ISSUE_TYPES[i].equals(issue.trim()))
				return true;
		}
		return false;
	}

	public static boolean knownStatus(String status) {
		return STATUS_OPEN.equals(status) || STATUS_DISPATCHED.equals(status)
				|| STATUS_RESOLVED.equals(status);
	}

	public static int clampInterval(int minutes) {
		if (minutes < 10)
			return 10;
		if (minutes > 60)
			return 60;
		return minutes;
	}

	public static int clampHour(int hour) {
		if (hour < 0)
			return 0;
		if (hour > 23)
			return 23;
		return hour;
	}

	public static int clampIdle(int minutes) {
		if (minutes < 5)
			return 5;
		if (minutes > 180)
			return 180;
		return minutes;
	}

	public static String normRisk(String raw) {
		String s = raw == null ? "" : raw.trim().toLowerCase(Locale.US);
		s = s.replace("_", " ").replace("-", " ");
		if (s.contains("behind") || s.equals("late"))
			return "Behind";
		if (s.contains("risk"))
			return "At Risk";
		if (s.contains("ahead"))
			return "Ahead";
		return raw == null ? "" : raw.trim();
	}

	public static String normActivity(String raw) {
		String s = raw == null ? "" : raw.trim().toLowerCase(Locale.US);
		s = s.replace("_", " ").replace("-", " ");
		if (s.contains("break"))
			return "On Break";
		if (s.contains("inactive") || s.contains("offline") || s.contains("no status"))
			return "Inactive";
		if (s.contains("progress") || s.equals("active") || s.contains("working") || s.contains("on road"))
			return "In Progress";
		return raw == null ? "" : raw.trim();
	}

	public static boolean urgent(String text) {
		String s = text == null ? "" : text.toLowerCase(Locale.US);
		return hasWord(s, "phone") || hasWord(s, "cable") || hasWord(s, "cables")
				|| hasWord(s, "charger") || hasWord(s, "stuck") || hasWord(s, "tow")
				|| hasWord(s, "towing") || hasWord(s, "flat") || hasWord(s, "tire")
				|| hasWord(s, "tires") || hasWord(s, "breakdown") || hasWord(s, "dead");
	}

	public static boolean needsHelp(String risk, String activity, int idleMinutes, int threshold) {
		String r = normRisk(risk);
		String a = normActivity(activity);
		if ("Behind".equals(r) || "At Risk".equals(r))
			return true;
		if ("Inactive".equals(a))
			return true;
		if ("On Break".equals(a))
			return false;
		return threshold > 0 && idleMinutes >= threshold;
	}

	/** Lower sorts first in the rescue queue. */
	public static int priority(boolean incident, String issue, String notes, String risk,
			String activity, int idleMinutes, int threshold) {
		if (incident && urgent((issue == null ? "" : issue) + " " + (notes == null ? "" : notes)))
			return 10;
		if ("Behind".equals(normRisk(risk)))
			return 20;
		if ("Inactive".equals(normActivity(activity)))
			return 30;
		if (incident)
			return 35;
		if ("At Risk".equals(normRisk(risk)))
			return 40;
		if (threshold > 0 && idleMinutes >= threshold)
			return 50;
		return 80;
	}

	public static String alertKey(String date, String identity, String kind, String issue,
			String risk, String activity, boolean idle) {
		return nz(date) + "|" + nz(identity) + "|" + nz(kind) + "|"
				+ nz(issue).toLowerCase(Locale.US).trim() + "|" + normRisk(risk) + "|"
				+ normActivity(activity) + "|" + (idle ? "idle" : "live");
	}

	public static int idleMinutes(String idleSince, String capturedAt) {
		if (idleSince == null || idleSince.trim().length() == 0)
			return -1;
		Matcher m = CLOCK.matcher(idleSince);
		if (!m.find())
			return -1;
		int hour = Integer.parseInt(m.group(1));
		int minute = Integer.parseInt(m.group(2));
		String ap = m.group(3);
		if (minute > 59 || hour > 23)
			return -1;
		if (ap != null) {
			boolean pm = ap.equalsIgnoreCase("pm");
			if (hour == 12)
				hour = pm ? 12 : 0;
			else if (pm)
				hour += 12;
		} else if (hour > 23) {
			return -1;
		}
		int idle = hour * 60 + minute;
		int cap = capturedMinutes(capturedAt);
		if (cap < 0)
			return -1;
		int diff = cap - idle;
		if (diff < 0)
			diff += 24 * 60;
		if (diff > 12 * 60)
			return -1;
		return diff;
	}

	public static String normalizeDate(String raw) {
		if (raw == null)
			return "";
		String s = raw.trim();
		Matcher iso = ISO_DATE.matcher(s);
		if (iso.find() && s.indexOf('-') >= 0 && (s.length() < 10 || s.charAt(4) == '-'))
			return iso.group(1) + "-" + iso.group(2) + "-" + iso.group(3);
		if (s.length() >= 10 && s.charAt(4) == '-' && s.substring(0, 10).matches("\\d{4}-\\d{2}-\\d{2}"))
			return s.substring(0, 10);
		Matcher us = US_DATE.matcher(s);
		if (us.find()) {
			int month = Integer.parseInt(us.group(1));
			int day = Integer.parseInt(us.group(2));
			return us.group(3) + "-" + two(month) + "-" + two(day);
		}
		return "";
	}

	public static List<String> routeCodes(String raw) {
		List<String> out = new ArrayList<String>();
		if (raw == null)
			return out;
		String[] parts = raw.split("[,|/;&]+");
		for (int i = 0; i < parts.length; i++) {
			String t = parts[i].trim().toUpperCase(Locale.US);
			if (t.length() == 0 || "AND".equals(t))
				continue;
			out.add(t);
		}
		return out;
	}

	public static boolean sameRoutePrefix(String a, String b) {
		Set<String> pa = prefixes(a);
		pa.retainAll(prefixes(b));
		return !pa.isEmpty();
	}

	public static void finalizeSnapshot(CortexSnapshot snap) {
		if (snap == null)
			return;
		snap.date = normalizeDate(snap.date);
		if (snap.drivers == null)
			snap.drivers = new ArrayList<CortexDriver>();
		for (int i = 0; i < snap.drivers.size(); i++) {
			CortexDriver d = snap.drivers.get(i);
			d.riskLevel = normRisk(d.riskLevel);
			d.activityState = normActivity(d.activityState);
			d.idleMinutes = idleMinutes(d.idleSince, snap.capturedAt);
		}
	}

	private static Set<String> prefixes(String routes) {
		Set<String> s = new HashSet<String>();
		List<String> codes = routeCodes(routes);
		for (int i = 0; i < codes.size(); i++) {
			String code = codes.get(i);
			StringBuilder b = new StringBuilder();
			for (int j = 0; j < code.length(); j++) {
				char c = code.charAt(j);
				if (c >= 'A' && c <= 'Z')
					b.append(c);
				else
					break;
			}
			if (b.length() > 0)
				s.add(b.toString());
		}
		return s;
	}

	private static int capturedMinutes(String capturedAt) {
		if (capturedAt == null)
			return -1;
		Matcher m = CLOCK.matcher(capturedAt);
		if (!m.find())
			return -1;
		int hour = Integer.parseInt(m.group(1));
		int minute = Integer.parseInt(m.group(2));
		String ap = m.group(3);
		if (ap != null) {
			boolean pm = ap.equalsIgnoreCase("pm");
			if (hour == 12)
				hour = pm ? 12 : 0;
			else if (pm && hour < 12)
				hour += 12;
		}
		if (hour > 23 || minute > 59)
			return -1;
		return hour * 60 + minute;
	}

	private static boolean hasWord(String hay, String word) {
		return Pattern.compile("\\b" + word + "\\b").matcher(hay).find();
	}

	private static String nz(String s) {
		return s == null ? "" : s.trim();
	}

	private static String two(int n) {
		return (n < 10 ? "0" : "") + n;
	}
}
