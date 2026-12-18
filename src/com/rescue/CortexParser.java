package com.rescue;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

/** JSON and CSV intake for a Cortex Delivery Execution snapshot. */
public final class CortexParser {

	private CortexParser() {
	}

	public static CortexSnapshot parse(String raw, String format) {
		String body = raw == null ? "" : raw.trim();
		if (body.length() == 0)
			throw new IllegalArgumentException("Snapshot is empty");
		String fmt = format == null ? "" : format.trim().toLowerCase(Locale.US);
		if ("csv".equals(fmt) || (!"json".equals(fmt) && !body.startsWith("{") && !body.startsWith("[")))
			return parseCsv(body);
		return parseJson(body);
	}

	public static CortexSnapshot parseJson(String raw) {
		if (raw == null || raw.trim().length() == 0)
			throw new IllegalArgumentException("JSON snapshot is empty");
		JsonElement rootEl;
		try {
			rootEl = JsonParser.parseString(raw);
		} catch (Exception ex) {
			throw new IllegalArgumentException("JSON could not be parsed");
		}
		if (!rootEl.isJsonObject())
			throw new IllegalArgumentException("JSON snapshot must be an object");
		JsonObject root = rootEl.getAsJsonObject();
		if (!hasDrivers(root) && root.has("data") && root.get("data").isJsonObject())
			root = root.getAsJsonObject("data");
		JsonObject summary = root;
		if (root.has("summary") && root.get("summary").isJsonObject())
			summary = root.getAsJsonObject("summary");

		CortexSnapshot snap = new CortexSnapshot();
		snap.serviceArea = text(root, summary, "serviceArea", "service_area", "station", "serviceAreaName");
		snap.date = text(root, summary, "date", "snapshotDate", "snapshot_date", "serviceDate");
		snap.capturedAt = text(root, summary, "capturedAt", "captured_at", "asOf", "timestamp");
		snap.totalDas = integer(root, summary, "totalDas", "total_das", "totalDAs", "daCount");
		snap.inProgress = integer(root, summary, "inProgress", "in_progress", "inProgressDas");
		snap.onBreak = integer(root, summary, "onBreak", "on_break", "onBreakDas");
		snap.noBreaksTaken = integer(root, summary, "noBreaksTaken", "no_breaks_taken", "noBreaks");
		snap.inactive = integer(root, summary, "inactive", "inactiveDas");
		snap.aheadCount = integer(root, summary, "ahead", "aheadCount", "ahead_count");
		snap.atRiskCount = integer(root, summary, "atRisk", "atRiskCount", "at_risk", "at_risk_count");
		snap.behindCount = integer(root, summary, "behind", "behindCount", "behind_count");
		snap.stopsPct = decimal(root, summary, "stopsPct", "stops_pct", "stopsPercent");
		snap.packagesPct = decimal(root, summary, "packagesPct", "packages_pct", "packagesPercent");
		snap.attemptSuccessPct = decimal(root, summary, "attemptSuccessPct", "attempt_success_pct",
				"attemptSuccess");
		snap.remainingPackages = integer(root, summary, "remainingPackages", "remaining_packages", "remaining");
		snap.reattemptablePackages = integer(root, summary, "reattemptablePackages", "reattemptable",
				"reattemptable_packages");
		snap.undeliverablePackages = integer(root, summary, "undeliverablePackages", "undeliverable",
				"undeliverable_packages");
		snap.missingPackages = integer(root, summary, "missingPackages", "missing", "missing_packages");
		snap.rtsPackages = integer(root, summary, "rtsPackages", "rts", "rts_packages");

		JsonArray arr = null;
		if (root.has("drivers") && root.get("drivers").isJsonArray())
			arr = root.getAsJsonArray("drivers");
		else if (root.has("associates") && root.get("associates").isJsonArray())
			arr = root.getAsJsonArray("associates");
		else if (root.has("das") && root.get("das").isJsonArray())
			arr = root.getAsJsonArray("das");
		if (arr != null) {
			for (int i = 0; i < arr.size(); i++) {
				if (!arr.get(i).isJsonObject())
					continue;
				snap.drivers.add(driverFromJson(arr.get(i).getAsJsonObject()));
			}
		}
		if (snap.drivers.isEmpty() && snap.serviceArea.length() == 0 && snap.totalDas == 0)
			throw new IllegalArgumentException("JSON snapshot has no summary and no drivers");
		RescueRules.finalizeSnapshot(snap);
		return snap;
	}

	public static CortexSnapshot parseCsv(String raw) {
		if (raw == null || raw.trim().length() == 0)
			throw new IllegalArgumentException("CSV snapshot is empty");
		String[] lines = raw.replace("\r\n", "\n").replace('\r', '\n').split("\n");
		CortexSnapshot snap = new CortexSnapshot();
		int headerAt = -1;
		List<String> header = null;
		for (int i = 0; i < lines.length; i++) {
			String line = lines[i].trim();
			if (line.length() == 0 || line.startsWith("#")) {
				if (line.startsWith("#")) {
					String rest = line.substring(1).trim();
					int c = rest.indexOf(',');
					if (c > 0) {
						applySummary(snap, rest.substring(0, c).trim(), rest.substring(c + 1).trim());
					}
				}
				continue;
			}
			List<String> cells = splitCsv(line);
			if (header == null && looksLikeHeader(cells)) {
				header = cells;
				headerAt = i;
				break;
			}
		}
		if (header == null)
			throw new IllegalArgumentException("CSV needs a header row with a driver name column");
		for (int i = headerAt + 1; i < lines.length; i++) {
			String line = lines[i].trim();
			if (line.length() == 0 || line.startsWith("#"))
				continue;
			List<String> cells = splitCsv(line);
			if (cells.isEmpty())
				continue;
			snap.drivers.add(driverFromCells(header, cells));
		}
		if (snap.drivers.isEmpty() && snap.serviceArea.length() == 0)
			throw new IllegalArgumentException("CSV snapshot has no drivers");
		RescueRules.finalizeSnapshot(snap);
		return snap;
	}

	private static boolean hasDrivers(JsonObject root) {
		return (root.has("drivers") && root.get("drivers").isJsonArray())
				|| (root.has("associates") && root.get("associates").isJsonArray())
				|| (root.has("das") && root.get("das").isJsonArray());
	}

	private static CortexDriver driverFromJson(JsonObject o) {
		CortexDriver d = new CortexDriver();
		d.driverName = str(o, "driverName", "driver_name", "name", "driver", "associate");
		d.transporterId = str(o, "transporterId", "transporterID", "transporter_id", "daId", "daID");
		d.routeIds = routes(o);
		d.phone = str(o, "phone", "phoneNumber", "phone_number", "mobile");
		d.timeLeft = str(o, "timeLeft", "time_left", "timeLeftOnShift");
		int[] stops = fraction(o, "stopsDone", "stopsTotal", "stops", "stops_done", "stops_total");
		d.stopsDone = stops[0];
		d.stopsTotal = stops[1];
		if (d.stopsDone == 0)
			d.stopsDone = num(o, "stopsDone", "stops_done", "completedStops");
		if (d.stopsTotal == 0)
			d.stopsTotal = num(o, "stopsTotal", "stops_total", "allStops");
		int[] dels = fraction(o, "deliveriesDone", "deliveriesTotal", "deliveries", "deliveries_done",
				"deliveries_total");
		d.deliveriesDone = dels[0];
		d.deliveriesTotal = dels[1];
		if (d.deliveriesDone == 0)
			d.deliveriesDone = num(o, "deliveriesDone", "deliveries_done");
		if (d.deliveriesTotal == 0)
			d.deliveriesTotal = num(o, "deliveriesTotal", "deliveries_total", "packages");
		d.avgStopsPerHour = dec(o, "avgStopsPerHour", "avg_stops_per_hour", "stopsPerHour", "sph");
		d.stopsLastHour = num(o, "stopsLastHour", "stops_last_hour", "lastHour");
		d.lastEvent = str(o, "lastEvent", "last_event");
		d.idleSince = str(o, "idleSince", "idle_since", "idle");
		d.projectedRts = str(o, "projectedRts", "projected_rts", "projectedReturn", "rts");
		d.riskLevel = str(o, "riskLevel", "risk_level", "risk", "pace");
		d.activityState = str(o, "activityState", "activity_state", "activity", "state");
		return d;
	}

	private static String routes(JsonObject o) {
		String[] keys = { "routeIds", "route_ids", "routes", "route", "routeId", "route_id" };
		for (int i = 0; i < keys.length; i++) {
			if (!o.has(keys[i]) || o.get(keys[i]).isJsonNull())
				continue;
			JsonElement el = o.get(keys[i]);
			if (el.isJsonArray()) {
				StringBuilder b = new StringBuilder();
				JsonArray arr = el.getAsJsonArray();
				for (int j = 0; j < arr.size(); j++) {
					if (b.length() > 0)
						b.append(", ");
					b.append(arr.get(j).getAsString());
				}
				return b.toString();
			}
			if (el.isJsonPrimitive())
				return el.getAsString().trim();
		}
		return "";
	}

	private static void applySummary(CortexSnapshot snap, String key, String value) {
		String k = key.toLowerCase(Locale.US).replace(" ", "").replace("_", "");
		if (k.contains("service") || k.equals("station"))
			snap.serviceArea = value;
		else if (k.equals("date"))
			snap.date = value;
		else if (k.contains("captured"))
			snap.capturedAt = value;
		else if (k.contains("totalda"))
			snap.totalDas = parseInt(value);
		else if (k.contains("inprogress"))
			snap.inProgress = parseInt(value);
		else if (k.contains("onbreak"))
			snap.onBreak = parseInt(value);
		else if (k.contains("nobreak"))
			snap.noBreaksTaken = parseInt(value);
		else if (k.equals("inactive"))
			snap.inactive = parseInt(value);
		else if (k.contains("ahead"))
			snap.aheadCount = parseInt(value);
		else if (k.contains("risk"))
			snap.atRiskCount = parseInt(value);
		else if (k.contains("behind"))
			snap.behindCount = parseInt(value);
		else if (k.contains("stopspct") || k.contains("stopspercent"))
			snap.stopsPct = parseDouble(value);
		else if (k.contains("packagespct") || k.contains("packagespercent"))
			snap.packagesPct = parseDouble(value);
		else if (k.contains("attempt"))
			snap.attemptSuccessPct = parseDouble(value);
		else if (k.contains("remaining"))
			snap.remainingPackages = parseInt(value);
		else if (k.contains("reattempt"))
			snap.reattemptablePackages = parseInt(value);
		else if (k.contains("undeliver"))
			snap.undeliverablePackages = parseInt(value);
		else if (k.contains("missing"))
			snap.missingPackages = parseInt(value);
		else if (k.equals("rts") || k.contains("rtspackage"))
			snap.rtsPackages = parseInt(value);
	}

	private static boolean looksLikeHeader(List<String> cells) {
		for (int i = 0; i < cells.size(); i++) {
			String h = canon(cells.get(i));
			if ("drivername".equals(h) || "driver".equals(h) || "name".equals(h) || "associate".equals(h))
				return true;
		}
		return false;
	}

	private static CortexDriver driverFromCells(List<String> header, List<String> cells) {
		Map<String, String> map = new HashMap<String, String>();
		for (int i = 0; i < header.size() && i < cells.size(); i++)
			map.put(canon(header.get(i)), cells.get(i));
		CortexDriver d = new CortexDriver();
		d.driverName = pick(map, "drivername", "driver", "name", "associate");
		d.transporterId = pick(map, "transporterid", "transporter", "daid");
		d.routeIds = pick(map, "routeids", "routes", "route", "routeid");
		d.phone = pick(map, "phone", "phonenumber", "mobile");
		d.timeLeft = pick(map, "timeleft", "timeleftonshift");
		String stops = pick(map, "stops", "stopsdone");
		int[] sf = splitFraction(stops);
		d.stopsDone = sf[0] > 0 ? sf[0] : parseInt(pick(map, "stopsdone", "completedstops"));
		d.stopsTotal = sf[1] > 0 ? sf[1] : parseInt(pick(map, "stopstotal", "allstops"));
		String dels = pick(map, "deliveries", "deliveriesdone");
		int[] df = splitFraction(dels);
		d.deliveriesDone = df[0] > 0 ? df[0] : parseInt(pick(map, "deliveriesdone"));
		d.deliveriesTotal = df[1] > 0 ? df[1] : parseInt(pick(map, "deliveriestotal", "packages"));
		d.avgStopsPerHour = parseDouble(pick(map, "avgstopsperhour", "stopsperhour", "sph", "stopshr"));
		d.stopsLastHour = parseInt(pick(map, "stopslasthour", "lasthour"));
		d.lastEvent = pick(map, "lastevent");
		d.idleSince = pick(map, "idlesince", "idle");
		d.projectedRts = pick(map, "projectedrts", "projectedreturn", "rts");
		d.riskLevel = pick(map, "risklevel", "risk", "pace");
		d.activityState = pick(map, "activitystate", "activity", "state");
		return d;
	}

	private static String pick(Map<String, String> map, String... keys) {
		for (int i = 0; i < keys.length; i++) {
			if (map.containsKey(keys[i]) && map.get(keys[i]) != null && map.get(keys[i]).trim().length() > 0)
				return map.get(keys[i]).trim();
		}
		return "";
	}

	static List<String> splitCsv(String line) {
		List<String> out = new ArrayList<String>();
		StringBuilder cur = new StringBuilder();
		boolean q = false;
		for (int i = 0; i < line.length(); i++) {
			char c = line.charAt(i);
			if (q) {
				if (c == '"') {
					if (i + 1 < line.length() && line.charAt(i + 1) == '"') {
						cur.append('"');
						i++;
					} else {
						q = false;
					}
				} else {
					cur.append(c);
				}
			} else if (c == '"') {
				q = true;
			} else if (c == ',') {
				out.add(cur.toString().trim());
				cur.setLength(0);
			} else {
				cur.append(c);
			}
		}
		out.add(cur.toString().trim());
		return out;
	}

	private static String canon(String h) {
		if (h == null)
			return "";
		StringBuilder b = new StringBuilder();
		String s = h.toLowerCase(Locale.US);
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9'))
				b.append(c);
		}
		return b.toString();
	}

	private static String text(JsonObject a, JsonObject b, String... keys) {
		String v = str(a, keys);
		if (v.length() > 0)
			return v;
		return str(b, keys);
	}

	private static int integer(JsonObject a, JsonObject b, String... keys) {
		int v = num(a, keys);
		if (v != 0 || present(a, keys))
			return v;
		return num(b, keys);
	}

	private static double decimal(JsonObject a, JsonObject b, String... keys) {
		double v = dec(a, keys);
		if (v != 0 || present(a, keys))
			return v;
		return dec(b, keys);
	}

	private static boolean present(JsonObject o, String... keys) {
		if (o == null)
			return false;
		for (int i = 0; i < keys.length; i++) {
			if (o.has(keys[i]) && !o.get(keys[i]).isJsonNull())
				return true;
		}
		return false;
	}

	private static String str(JsonObject o, String... keys) {
		if (o == null)
			return "";
		for (int i = 0; i < keys.length; i++) {
			if (!o.has(keys[i]) || o.get(keys[i]).isJsonNull())
				continue;
			JsonElement el = o.get(keys[i]);
			if (el.isJsonPrimitive())
				return el.getAsString().trim();
		}
		return "";
	}

	private static int num(JsonObject o, String... keys) {
		if (o == null)
			return 0;
		for (int i = 0; i < keys.length; i++) {
			if (!o.has(keys[i]) || o.get(keys[i]).isJsonNull())
				continue;
			JsonElement el = o.get(keys[i]);
			if (!el.isJsonPrimitive())
				continue;
			try {
				if (el.getAsJsonPrimitive().isNumber())
					return el.getAsInt();
				return parseInt(el.getAsString());
			} catch (Exception ignore) {
			}
		}
		return 0;
	}

	private static double dec(JsonObject o, String... keys) {
		if (o == null)
			return 0;
		for (int i = 0; i < keys.length; i++) {
			if (!o.has(keys[i]) || o.get(keys[i]).isJsonNull())
				continue;
			JsonElement el = o.get(keys[i]);
			if (!el.isJsonPrimitive())
				continue;
			try {
				if (el.getAsJsonPrimitive().isNumber())
					return el.getAsDouble();
				return parseDouble(el.getAsString());
			} catch (Exception ignore) {
			}
		}
		return 0;
	}

	/** Returns done/total when a field looks like "92/140"; otherwise zeros. */
	private static int[] fraction(JsonObject o, String doneKey, String totalKey, String combined, String doneAlt,
			String totalAlt) {
		String raw = str(o, combined);
		int[] split = splitFraction(raw);
		if (split[1] > 0)
			return split;
		return new int[] { 0, 0 };
	}

	static int[] splitFraction(String raw) {
		if (raw == null)
			return new int[] { 0, 0 };
		String s = raw.trim().toLowerCase(Locale.US).replace(" of ", "/");
		int slash = s.indexOf('/');
		if (slash <= 0)
			return new int[] { 0, 0 };
		return new int[] { parseInt(s.substring(0, slash)), parseInt(s.substring(slash + 1)) };
	}

	private static int parseInt(String raw) {
		if (raw == null)
			return 0;
		StringBuilder b = new StringBuilder();
		String s = raw.trim();
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if (c >= '0' && c <= '9')
				b.append(c);
			else if (b.length() > 0)
				break;
		}
		if (b.length() == 0)
			return 0;
		try {
			return Integer.parseInt(b.toString());
		} catch (Exception ex) {
			return 0;
		}
	}

	private static double parseDouble(String raw) {
		if (raw == null)
			return 0;
		String s = raw.trim().replace("%", "");
		StringBuilder b = new StringBuilder();
		boolean dot = false;
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if (c >= '0' && c <= '9')
				b.append(c);
			else if (c == '.' && !dot) {
				b.append('.');
				dot = true;
			} else if (b.length() > 0)
				break;
		}
		if (b.length() == 0)
			return 0;
		try {
			return Double.parseDouble(b.toString());
		} catch (Exception ex) {
			return 0;
		}
	}
}
