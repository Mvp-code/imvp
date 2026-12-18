package com.rescue;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Set;

/**
 * Recommends DAs who can take a rescue. Prefers Ahead of pace, a high
 * stops/hour, few stops left, and the same route prefix (CX, AV, ...).
 */
public final class RescueRanker {

	private RescueRanker() {
	}

	public static List<RescueCandidate> rank(CortexDriver subject, List<CortexDriver> fleet,
			Set<String> blockedEmployeeIds, int idleThreshold, int limit) {
		List<RescueCandidate> out = new ArrayList<RescueCandidate>();
		if (fleet == null)
			return out;
		String selfEmp = subject == null ? "" : nz(subject.employeeId);
		String selfName = subject == null ? "" : NameNormalizer.personKey(subject.driverName);
		String selfRoutes = subject == null ? "" : subject.routeIds;
		int cap = limit <= 0 ? 3 : limit;
		for (int i = 0; i < fleet.size(); i++) {
			CortexDriver d = fleet.get(i);
			if (d == null)
				continue;
			if (!"In Progress".equals(RescueRules.normActivity(d.activityState)))
				continue;
			if (!"Ahead".equals(RescueRules.normRisk(d.riskLevel)))
				continue;
			if (RescueRules.needsHelp(d.riskLevel, d.activityState, d.idleMinutes, idleThreshold))
				continue;
			String emp = nz(d.employeeId);
			if (selfEmp.length() > 0 && selfEmp.equals(emp))
				continue;
			String nameKey = NameNormalizer.personKey(d.driverName);
			if (selfName.length() > 0 && selfName.equals(nameKey))
				continue;
			if (emp.length() > 0 && blockedEmployeeIds != null && blockedEmployeeIds.contains(emp))
				continue;
			RescueCandidate c = new RescueCandidate();
			c.employeeId = emp;
			c.name = nz(d.driverName);
			c.routeIds = nz(d.routeIds);
			c.stopsPerHour = d.avgStopsPerHour;
			int remaining = 0;
			if (d.stopsTotal > 0)
				remaining = Math.max(0, d.stopsTotal - d.stopsDone);
			c.remainingStops = remaining;
			int sph = (int) Math.round(d.avgStopsPerHour);
			if (sph > 40)
				sph = 40;
			if (sph < 0)
				sph = 0;
			int remainPts = 0;
			if (d.stopsTotal > 0)
				remainPts = Math.max(0, 30 - Math.min(remaining, 30));
			boolean prefix = RescueRules.sameRoutePrefix(selfRoutes, d.routeIds);
			c.score = 50 + sph + remainPts + (prefix ? 25 : 0);
			StringBuilder why = new StringBuilder();
			why.append("Ahead");
			why.append(" · ").append(trimNum(d.avgStopsPerHour)).append(" stops/hr");
			if (d.stopsTotal > 0)
				why.append(" · ").append(remaining).append(" stops left");
			if (prefix)
				why.append(" · same route prefix");
			c.reason = why.toString();
			out.add(c);
		}
		Collections.sort(out, new Comparator<RescueCandidate>() {
			public int compare(RescueCandidate a, RescueCandidate b) {
				if (a.score != b.score)
					return b.score - a.score;
				return a.name.compareToIgnoreCase(b.name);
			}
		});
		if (out.size() > cap)
			return new ArrayList<RescueCandidate>(out.subList(0, cap));
		return out;
	}

	private static String nz(String s) {
		return s == null ? "" : s.trim();
	}

	private static String trimNum(double n) {
		if (Math.abs(n - Math.rint(n)) < 0.05)
			return Integer.toString((int) Math.rint(n));
		return String.format(java.util.Locale.US, "%.1f", n);
	}
}
