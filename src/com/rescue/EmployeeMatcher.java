package com.rescue;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;

/**
 * Marries a Cortex driver to EMPLOYEE.
 * Order: transporter / DA id, phone, today's route assignment, then
 * normalized first+last. A tie at the winning step stays unmatched so
 * dispatch does not attach the wrong DA.
 */
public final class EmployeeMatcher {

	private EmployeeMatcher() {
	}

	public static MatchResult match(CortexDriver driver, List<EmployeeRecord> employees,
			List<RouteAssignment> routes) {
		if (driver == null)
			return MatchResult.none("no driver");
		List<EmployeeRecord> emps = employees == null ? new ArrayList<EmployeeRecord>() : employees;
		List<RouteAssignment> rts = routes == null ? new ArrayList<RouteAssignment>() : routes;

		String tid = normId(driver.transporterId);
		if (tid.length() > 0) {
			List<EmployeeRecord> hits = new ArrayList<EmployeeRecord>();
			for (int i = 0; i < emps.size(); i++) {
				if (tid.equals(normId(emps.get(i).transporterId)))
					hits.add(emps.get(i));
			}
			if (hits.size() == 1)
				return MatchResult.ok(hits.get(0).employeeId, "transporter");
			if (hits.size() > 1)
				return MatchResult.none("ambiguous transporter");
		}

		String phone = PhoneNormalizer.digits(driver.phone);
		if (phone.length() == 10) {
			List<EmployeeRecord> hits = new ArrayList<EmployeeRecord>();
			for (int i = 0; i < emps.size(); i++) {
				EmployeeRecord e = emps.get(i);
				if (phone.equals(PhoneNormalizer.digits(e.mobile))
						|| phone.equals(PhoneNormalizer.digits(e.phone)))
					hits.add(e);
			}
			if (hits.size() == 1)
				return MatchResult.ok(hits.get(0).employeeId, "phone");
			if (hits.size() > 1)
				return MatchResult.none("ambiguous phone");
		}

		MatchResult viaRoute = matchRoute(driver, emps, rts);
		if (viaRoute != null)
			return viaRoute;

		String key = NameNormalizer.personKey(driver.driverName);
		if (key.length() > 0) {
			List<EmployeeRecord> hits = new ArrayList<EmployeeRecord>();
			for (int i = 0; i < emps.size(); i++) {
				if (key.equals(emps.get(i).nameKey()))
					hits.add(emps.get(i));
			}
			if (hits.size() == 1)
				return MatchResult.ok(hits.get(0).employeeId, "name");
			if (hits.size() > 1)
				return MatchResult.none("ambiguous name");
		}
		return MatchResult.none("unmatched");
	}

	private static MatchResult matchRoute(CortexDriver driver, List<EmployeeRecord> emps,
			List<RouteAssignment> routes) {
		List<String> codes = RescueRules.routeCodes(driver.routeIds);
		if (codes.isEmpty() || routes.isEmpty())
			return null;
		LinkedHashSet<String> empIds = new LinkedHashSet<String>();
		LinkedHashSet<String> tids = new LinkedHashSet<String>();
		for (int i = 0; i < routes.size(); i++) {
			RouteAssignment r = routes.get(i);
			String code = r.routeCode == null ? "" : r.routeCode.trim().toUpperCase(Locale.US);
			if (!codes.contains(code))
				continue;
			String eid = digitsOnly(r.employeeId);
			if (eid.length() > 0)
				empIds.add(eid);
			String tid = normId(r.transporterId);
			if (tid.length() > 0)
				tids.add(tid);
		}
		if (empIds.size() == 1)
			return MatchResult.ok(empIds.iterator().next(), "route");
		if (empIds.size() > 1)
			return MatchResult.none("ambiguous route");
		if (tids.isEmpty())
			return null;
		LinkedHashSet<String> via = new LinkedHashSet<String>();
		for (int i = 0; i < emps.size(); i++) {
			EmployeeRecord e = emps.get(i);
			if (tids.contains(normId(e.transporterId)) && digitsOnly(e.employeeId).length() > 0)
				via.add(digitsOnly(e.employeeId));
		}
		if (via.size() == 1)
			return MatchResult.ok(via.iterator().next(), "route");
		if (via.size() > 1)
			return MatchResult.none("ambiguous route");
		return null;
	}

	static String normId(String raw) {
		if (raw == null)
			return "";
		StringBuilder b = new StringBuilder();
		String s = raw.trim().toUpperCase(Locale.US);
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'))
				b.append(c);
		}
		return b.toString();
	}

	private static String digitsOnly(String raw) {
		if (raw == null)
			return "";
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < raw.length(); i++) {
			char c = raw.charAt(i);
			if (c >= '0' && c <= '9')
				b.append(c);
		}
		return b.toString();
	}
}
