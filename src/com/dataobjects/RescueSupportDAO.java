package com.dataobjects;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

import com.beans.SearchBean;
import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.rescue.CortexDriver;
import com.rescue.CortexParser;
import com.rescue.CortexSnapshot;
import com.rescue.EmployeeMatcher;
import com.rescue.EmployeeRecord;
import com.rescue.MatchResult;
import com.rescue.NameNormalizer;
import com.rescue.RescueCandidate;
import com.rescue.RescueRanker;
import com.rescue.RescueRules;
import com.rescue.RouteAssignment;
import com.rescue.SampleDnk7;
import com.tools.RescueSmsSender;
import com.util.RecordStatus;

/**
 * Rescue Support board: Cortex snapshots, employee matching, the rescue
 * queue, and deduped dispatch alerts. Schema is created on first use and
 * mirrored by WEB-INF/db/rescue_support.sql.
 */
public class RescueSupportDAO extends MVPGDAO {

	private static final String ZONE = "America/New_York";

	@Override
	public SearchBean searchRecords(SearchBean searchBean, String recordID,
			String loginUser, String loginUserRoles, String loginUserID,
			String entityID) throws Exception {

		searchBean.setDisplayName("Rescue Support");
		searchBean.setController("RescueSupport");
		Map transMap = searchBean.getTransMap() == null ? new HashMap()
				: searchBean.getTransMap();
		try {
			ensureSchema();
			transMap.put("bootstrapJson", buildDashboard(ent(entityID), user(loginUser)));
		} catch (Exception ex) {
			ex.printStackTrace();
			transMap.put("bootstrapJson", errorJson(ex));
		}
		searchBean.setTransMap(transMap);
		return searchBean;
	}

	@Override
	public String getAjaxRequestTypeResp(String requestType,
			Map<String, String> requestMap, String loginUser,
			String loginUserRoles, String loginUserID, String entityID)
			throws Exception {

		String ent = ent(entityID);
		String user = user(loginUser);
		try {
			ensureSchema();
			if ("refresh".equalsIgnoreCase(requestType))
				return buildDashboard(ent, user);
			if ("loadSample".equalsIgnoreCase(requestType)) {
				ingest(SampleDnk7.json(), "json", "sample", user, ent);
				return buildDashboard(ent, user);
			}
			if ("ingest".equalsIgnoreCase(requestType)) {
				String payload = val(requestMap, "payload");
				String format = val(requestMap, "format");
				ingest(payload, format, "manual", user, ent);
				return buildDashboard(ent, user);
			}
			if ("quickIssue".equalsIgnoreCase(requestType)) {
				quickIssue(ent, user, val(requestMap, "who"), val(requestMap, "issueType"),
						val(requestMap, "notes"));
				return buildDashboard(ent, user);
			}
			if ("setStatus".equalsIgnoreCase(requestType)) {
				setStatus(ent, user, val(requestMap, "caseId"), val(requestMap, "rescueStatus"),
						val(requestMap, "rescueEmployeeId"), val(requestMap, "rescueDriverName"));
				return buildDashboard(ent, user);
			}
			if ("ackAlert".equalsIgnoreCase(requestType)) {
				touchAlert(ent, user, val(requestMap, "alertId"), false);
				return buildDashboard(ent, user);
			}
			if ("resolveAlert".equalsIgnoreCase(requestType)) {
				touchAlert(ent, user, val(requestMap, "alertId"), true);
				return buildDashboard(ent, user);
			}
			if ("sendTestSms".equalsIgnoreCase(requestType)) {
				sendTestSms(ent, user);
				return buildDashboard(ent, user);
			}
			if ("saveConfig".equalsIgnoreCase(requestType))
				return saveConfig(ent, user, requestMap);
			if ("runAlerts".equalsIgnoreCase(requestType)) {
				runAlertCycle(ent, user);
				return buildDashboard(ent, user);
			}
			return errorJson("Unknown request");
		} catch (Exception ex) {
			ex.printStackTrace();
			return errorJson(ex);
		}
	}

	/** Compact JSON for POST /api/ingest/cortex-snapshot. */
	public String ingestPayload(String body, String format, String source, String user,
			String entityID) {
		try {
			ensureSchema();
			String id = ingest(body, format, source, user(user), ent(entityID));
			JsonObject o = new JsonObject();
			o.addProperty("ok", true);
			o.addProperty("snapshotId", id);
			o.addProperty("source", source == null ? "" : source);
			return o.toString();
		} catch (Exception ex) {
			ex.printStackTrace();
			return errorJson(ex);
		}
	}

	/** Called by the background scheduler about once a minute. */
	public void runDueAlerts() {
		try {
			ensureSchema();
			List rows = db.selectAsList(
					"SELECT ENTITYID, INTERVAL_MINUTES, DISPATCH_START_HOUR, DISPATCH_END_HOUR, "
							+ "IFNULL(LAST_RUN_MS,0) FROM rescue_config",
					5);
			if (rows == null || rows.isEmpty()) {
				ensureConfig("1", "scheduler");
				rows = db.selectAsList(
						"SELECT ENTITYID, INTERVAL_MINUTES, DISPATCH_START_HOUR, DISPATCH_END_HOUR, "
								+ "IFNULL(LAST_RUN_MS,0) FROM rescue_config",
						5);
			}
			java.time.ZonedDateTime nowZ = java.time.ZonedDateTime.now(java.time.ZoneId.of(ZONE));
			int hour = nowZ.getHour();
			long now = System.currentTimeMillis();
			if (rows == null)
				return;
			for (int i = 0; i < rows.size(); i++) {
				List row = (List) rows.get(i);
				String entity = ent(cell(row, 0));
				int interval = RescueRules.clampInterval(asInt(cell(row, 1)));
				int start = asInt(cell(row, 2));
				int end = asInt(cell(row, 3));
				long last = asLong(cell(row, 4));
				if (hour < start || hour >= end)
					continue;
				if (last > 0 && now - last < interval * 60000L)
					continue;
				try {
					runAlertCycle(entity, "scheduler");
					exec("UPDATE rescue_config SET LAST_RUN_MS=" + now + ", UPDATE_DATE="
							+ q(nowNy(), 19) + " WHERE ENTITYID=" + entity);
				} catch (Exception ex) {
					ex.printStackTrace();
				}
			}
		} catch (Exception ex) {
			ex.printStackTrace();
		}
	}

	private String ingest(String body, String format, String source, String user, String entity)
			throws Exception {
		CortexSnapshot snap = CortexParser.parse(body, format);
		deriveCounts(snap);
		if (snap.date.length() == 0)
			snap.date = todayNy();
		List<EmployeeRecord> employees = loadEmployees(entity);
		List<RouteAssignment> routes = loadRoutes(entity, snap.date);
		int matched = 0;
		for (int i = 0; i < snap.drivers.size(); i++) {
			CortexDriver d = snap.drivers.get(i);
			MatchResult m = EmployeeMatcher.match(d, employees, routes);
			if (m.matched) {
				d.employeeId = m.employeeId;
				d.matchMethod = m.method;
				matched++;
			} else {
				d.matchMethod = m.note.length() > 0 ? m.note : "unmatched";
			}
		}
		String snapId = nextId("CORTEXSNAPSHOTID");
		String raw = body == null ? "" : body;
		if (raw.length() > 200000)
			raw = raw.substring(0, 200000);
		boolean ok = exec("INSERT INTO cortex_snapshot (CORTEXSNAPSHOTID, ENTITYID, SERVICE_AREA, "
				+ "SNAPSHOT_DATE, CAPTURED_AT, TOTAL_DAS, IN_PROGRESS, ON_BREAK, NO_BREAKS_TAKEN, "
				+ "INACTIVE, AHEAD_COUNT, AT_RISK_COUNT, BEHIND_COUNT, STOPS_PCT, PACKAGES_PCT, "
				+ "ATTEMPT_SUCCESS_PCT, REMAINING_PKGS, REATTEMPTABLE_PKGS, UNDELIVERABLE_PKGS, "
				+ "MISSING_PKGS, RTS_PKGS, SOURCE, RAW_JSON, CREATE_USER, CREATE_DATE, STATUS) VALUES ("
				+ snapId + ", " + entity + ", " + q(snap.serviceArea, 120) + ", " + qDate(snap.date)
				+ ", " + qDateTime(snap.capturedAt) + ", " + snap.totalDas + ", " + snap.inProgress
				+ ", " + snap.onBreak + ", " + snap.noBreaksTaken + ", " + snap.inactive + ", "
				+ snap.aheadCount + ", " + snap.atRiskCount + ", " + snap.behindCount + ", "
				+ dec(snap.stopsPct) + ", " + dec(snap.packagesPct) + ", " + dec(snap.attemptSuccessPct)
				+ ", " + snap.remainingPackages + ", " + snap.reattemptablePackages + ", "
				+ snap.undeliverablePackages + ", " + snap.missingPackages + ", " + snap.rtsPackages
				+ ", " + q(source, 20) + ", " + q(raw, 200000) + ", " + q(user, 80) + ", " + q(nowNy(), 19)
				+ ", 0)");
		if (!ok)
			throw new IllegalStateException("Could not store the Cortex snapshot");
		List<String> ins = new ArrayList<String>();
		for (int i = 0; i < snap.drivers.size(); i++) {
			CortexDriver d = snap.drivers.get(i);
			String id = nextId("CORTEXDRIVERID");
			ins.add("INSERT INTO cortex_driver (CORTEXDRIVERID, CORTEXSNAPSHOTID, ENTITYID, "
					+ "DRIVER_NAME, TRANSPORTER_ID, ROUTE_IDS, PHONE, TIME_LEFT, STOPS_DONE, STOPS_TOTAL, "
					+ "DELIVERIES_DONE, DELIVERIES_TOTAL, AVG_STOPS_PER_HOUR, STOPS_LAST_HOUR, LAST_EVENT, "
					+ "IDLE_SINCE, IDLE_MINUTES, PROJECTED_RTS, RISK_LEVEL, ACTIVITY_STATE, EMPLOYEEID, "
					+ "MATCH_METHOD, SNAPSHOT_DATE, CREATE_DATE, STATUS) VALUES (" + id + ", " + snapId
					+ ", " + entity + ", " + q(d.driverName, 120) + ", " + q(d.transporterId, 40) + ", "
					+ q(d.routeIds, 120) + ", " + q(d.phone, 30) + ", " + q(d.timeLeft, 40) + ", "
					+ d.stopsDone + ", " + d.stopsTotal + ", " + d.deliveriesDone + ", " + d.deliveriesTotal
					+ ", " + dec(d.avgStopsPerHour) + ", " + d.stopsLastHour + ", " + q(d.lastEvent, 160)
					+ ", " + q(d.idleSince, 60) + ", " + d.idleMinutes + ", " + q(d.projectedRts, 40) + ", "
					+ q(d.riskLevel, 20) + ", " + q(d.activityState, 30) + ", " + numOrNull(d.employeeId)
					+ ", " + q(d.matchMethod, 40) + ", " + qDate(snap.date) + ", " + q(nowNy(), 19) + ", 0)");
		}
		if (!ins.isEmpty() && !db.batchInsert(ins))
			throw new IllegalStateException("Could not store Cortex drivers");
		Cfg cfg = ensureConfig(entity, user);
		syncIncidents(entity, user, snap.date, cfg.idle);
		syncCortex(entity, user, snap.date, cfg.idle);
		System.out.println("RescueSupport ingest :: " + source + " :: drivers=" + snap.drivers.size()
				+ " matched=" + matched + " snapshot=" + snapId);
		return snapId;
	}

	private void quickIssue(String entity, String user, String who, String issue, String notes)
			throws Exception {
		if (!RescueRules.knownIssue(issue))
			throw new IllegalArgumentException("Choose a road issue type");
		String employeeId = "";
		String driverName = "";
		if (who != null && who.startsWith("e:"))
			employeeId = digits(who.substring(2));
		else if (who != null && who.startsWith("n:"))
			driverName = who.substring(2).trim();
		if (employeeId.length() > 0) {
			String named = db.selectById("SELECT IFNULL(NULLIF(FULLNAME,''), TRIM(CONCAT(IFNULL(FIRSTNAME,''),' ',"
					+ "IFNULL(LASTNAME,'')))) FROM EMPLOYEE WHERE EMPLOYEEID=" + employeeId
					+ " AND ENTITYID=" + entity + " AND STATUS!=" + RecordStatus.DELETE + " LIMIT 1");
			if (named.length() > 0)
				driverName = named;
		}
		if (driverName.length() == 0 && employeeId.length() == 0)
			throw new IllegalArgumentException("Choose the DA this issue is for");
		String cat = ensureCategory(entity, user);
		String type = ensureType(entity, user, issue);
		String boardDate = boardDate(entity);
		String incidentId = nextId("INCIDENTSID");
		String desc = notes == null || notes.trim().length() == 0 ? issue : notes.trim();
		boolean ok = exec("INSERT INTO INCIDENTS (INCIDENTSID, ENTITYID, INCIDENT_DATE, "
				+ "INCIDENTCATEGORYID, INCIDENTTYPEID, DESCRIPTION, EMPLOYEEID, VEHICLEID, "
				+ "CREATE_USER, CREATE_DATE, STATUS) VALUES (" + incidentId + ", " + entity + ", "
				+ q(boardDate + " " + clockNy(), 19) + ", " + cat + ", " + type + ", " + q(desc, 500)
				+ ", " + numOrNull(employeeId) + ", NULL, " + q(user, 80) + ", " + db.getInsertSysdate()
				+ ", " + RecordStatus.ACTIVE + ")");
		if (!ok)
			throw new IllegalStateException("Could not write the road incident");
		Cfg cfg = ensureConfig(entity, user);
		List<CortexDriver> drivers = loadDrivers(latestSnapId(entity));
		CortexDriver live = findDriver(drivers, employeeId, driverName);
		String routes = live == null ? "" : live.routeIds;
		String risk = live == null ? "" : live.riskLevel;
		String activity = live == null ? "" : live.activityState;
		int idle = live == null ? -1 : live.idleMinutes;
		int pri = RescueRules.priority(true, issue, desc, risk, activity, idle, cfg.idle);
		upsertCase(entity, user, boardDate, "incident", incidentId, employeeId, driverName, routes,
				issue, desc, pri, risk, activity, "incident|" + incidentId, true);
	}

	private void setStatus(String entity, String user, String caseId, String status, String rescueEmp,
			String rescueName) throws Exception {
		if (!digits(caseId).equals(caseId) || caseId.length() == 0)
			throw new IllegalArgumentException("Missing rescue case");
		if (!RescueRules.knownStatus(status))
			throw new IllegalArgumentException("Status must be Open, Rescue Dispatched, or Resolved");
		String rescueId = digits(rescueEmp);
		if (RescueRules.STATUS_DISPATCHED.equals(status) && rescueName.trim().length() == 0
				&& rescueId.length() == 0)
			throw new IllegalArgumentException("Choose a rescue DA to dispatch");
		if (rescueId.length() > 0 && rescueName.trim().length() == 0) {
			rescueName = db.selectById("SELECT IFNULL(NULLIF(FULLNAME,''), TRIM(CONCAT(IFNULL(FIRSTNAME,''),' ',"
					+ "IFNULL(LASTNAME,'')))) FROM EMPLOYEE WHERE EMPLOYEEID=" + rescueId + " LIMIT 1");
		}
		boolean ok = exec("UPDATE rescue_case SET RESCUE_STATUS=" + q(status, 40) + ", RESCUE_EMPLOYEEID="
				+ numOrNull(rescueId) + ", RESCUE_DRIVER_NAME=" + q(rescueName, 120) + ", UPDATE_USER="
				+ q(user, 80) + ", UPDATE_DATE=" + q(nowNy(), 19) + " WHERE RESCUECASEID=" + caseId
				+ " AND ENTITYID=" + entity);
		if (!ok)
			throw new IllegalStateException("Rescue case was not updated");
		if (RescueRules.STATUS_RESOLVED.equals(status)) {
			String incidentId = db.selectById("SELECT IFNULL(INCIDENTSID,'') FROM rescue_case WHERE RESCUECASEID="
					+ caseId + " AND ENTITYID=" + entity + " LIMIT 1");
			if (digits(incidentId).length() > 0)
				exec("UPDATE INCIDENTS SET STATUS=" + RecordStatus.POST + ", UPDATE_USER=" + q(user, 80)
						+ ", UPDATE_DATE=" + db.getInsertSysdate() + " WHERE INCIDENTSID=" + digits(incidentId)
						+ " AND ENTITYID=" + entity + " AND STATUS!=" + RecordStatus.DELETE);
		}
	}

	private void touchAlert(String entity, String user, String alertId, boolean resolve) throws Exception {
		if (!digits(alertId).equals(alertId) || alertId.length() == 0)
			throw new IllegalArgumentException("Missing alert");
		String state = resolve ? "Resolved" : "Acknowledged";
		String whoCol = resolve ? "RESOLVE_USER" : "ACK_USER";
		String whenCol = resolve ? "RESOLVE_DATE" : "ACK_DATE";
		exec("UPDATE rescue_alert SET ALERT_STATE=" + q(state, 20) + ", " + whoCol + "=" + q(user, 80)
				+ ", " + whenCol + "=" + q(nowNy(), 19) + " WHERE RESCUEALERTID=" + alertId + " AND ENTITYID="
				+ entity);
	}

	private void sendTestSms(String entity, String user) throws Exception {
		Cfg cfg = ensureConfig(entity, user);
		RescueSmsSender.Result result = new RescueSmsSender().send(cfg.testSms, RescueSmsSender.testBody(),
				entity);
		String id = nextId("RESCUEALERTID");
		exec("INSERT INTO rescue_alert (RESCUEALERTID, ENTITYID, RESCUECASEID, ALERT_KEY, ALERT_TYPE, "
				+ "MESSAGE, SEVERITY, SMS_STATUS, SMS_TO, ALERT_STATE, CREATE_DATE, STATUS) VALUES (" + id
				+ ", " + entity + ", NULL, " + q("test|" + id, 200) + ", 'Test', " + q(result.detail, 500)
				+ ", 'test', " + q(result.mode, 20) + ", " + q(PhoneNormalizerSafe(cfg.testSms), 20)
				+ ", 'Resolved', " + q(nowNy(), 19) + ", 0)");
		if ("failed".equals(result.mode))
			throw new IllegalStateException(result.detail);
	}

	private String saveConfig(String entity, String user, Map<String, String> requestMap) throws Exception {
		int interval = RescueRules.clampInterval(asInt(val(requestMap, "intervalMinutes")));
		int start = RescueRules.clampHour(asInt(val(requestMap, "startHour")));
		int end = RescueRules.clampHour(asInt(val(requestMap, "endHour")));
		int idle = RescueRules.clampIdle(asInt(val(requestMap, "idleMinutes")));
		if (end <= start)
			return errorJson("Dispatch end hour must be after the start hour (America/New_York).");
		String test = phoneOrDefault(val(requestMap, "testSms"));
		String alert = phoneOrDefault(val(requestMap, "alertSms"));
		boolean enabled = !"0".equals(val(requestMap, "smsEnabled"))
				&& !"false".equalsIgnoreCase(val(requestMap, "smsEnabled"));
		ensureConfig(entity, user);
		exec("UPDATE rescue_config SET INTERVAL_MINUTES=" + interval + ", DISPATCH_START_HOUR=" + start
				+ ", DISPATCH_END_HOUR=" + end + ", IDLE_THRESHOLD_MINUTES=" + idle + ", TEST_SMS_NUMBER="
				+ q(test, 20) + ", ALERT_SMS_NUMBER=" + q(alert, 20) + ", SMS_ENABLED=" + (enabled ? 1 : 0)
				+ ", UPDATE_USER=" + q(user, 80) + ", UPDATE_DATE=" + q(nowNy(), 19) + " WHERE ENTITYID="
				+ entity);
		return buildDashboard(entity, user);
	}

	private void runAlertCycle(String entity, String user) throws Exception {
		Cfg cfg = ensureConfig(entity, user);
		String date = todayNy();
		syncIncidents(entity, user, date, cfg.idle);
		syncCortex(entity, user, date, cfg.idle);
		String area = db.selectById("SELECT IFNULL(SERVICE_AREA,'DNK7') FROM cortex_snapshot WHERE ENTITYID="
				+ entity + " AND STATUS=0 ORDER BY CORTEXSNAPSHOTID DESC LIMIT 1");
		if (area.length() == 0)
			area = "DNK7";
		List rows = db.selectAsList("SELECT RESCUECASEID, SOURCE_TYPE, IFNULL(INCIDENTSID,''), "
				+ "IFNULL(EMPLOYEEID,''), IFNULL(DRIVER_NAME,''), IFNULL(ROUTE_IDS,''), IFNULL(ISSUE_TYPE,''), "
				+ "IFNULL(ISSUE_NOTES,''), IFNULL(RISK_LEVEL,''), IFNULL(ACTIVITY_STATE,''), IFNULL(DEDUPE_KEY,'') "
				+ "FROM rescue_case WHERE ENTITYID=" + entity + " AND CASE_DATE=" + qDate(date)
				+ " AND RESCUE_STATUS='Open' AND STATUS=0", 11);
		if (rows == null)
			return;
		List<CortexDriver> drivers = loadDrivers(latestSnapIdForDate(entity, date));
		int sent = 0;
		for (int i = 0; i < rows.size(); i++) {
			if (sent >= 20)
				break;
			List row = (List) rows.get(i);
			String source = cell(row, 1);
			String incidentId = digits(cell(row, 2));
			String employeeId = digits(cell(row, 3));
			String name = cell(row, 4);
			String routes = cell(row, 5);
			String issue = cell(row, 6);
			String notes = cell(row, 7);
			String risk = cell(row, 8);
			String activity = cell(row, 9);
			CortexDriver live = findDriver(drivers, employeeId, name);
			int idle = live == null ? -1 : live.idleMinutes;
			boolean incident = "incident".equalsIgnoreCase(source);
			if (!incident && !RescueRules.needsHelp(risk, activity, idle, cfg.idle))
				continue;
			boolean idleFlag = !incident && idle >= cfg.idle && cfg.idle > 0;
			String identity = incident ? "i:" + incidentId
					: (employeeId.length() > 0 ? "e:" + employeeId : "n:" + NameNormalizer.personKey(name));
			String key = RescueRules.alertKey(date, identity, incident ? "incident" : "cortex",
					incident ? issue : "pace", risk, activity, idleFlag);
			String existing = db.selectById("SELECT RESCUEALERTID FROM rescue_alert WHERE ENTITYID=" + entity
					+ " AND ALERT_KEY=" + q(key, 200) + " LIMIT 1");
			if (existing.length() > 0)
				continue;
			boolean urgent = incident && RescueRules.urgent(issue + " " + notes);
			String severity = urgent ? "urgent" : ("Behind".equals(RescueRules.normRisk(risk)) ? "behind" : "watch");
			String message = trim("MVPx Rescue " + area + ": " + severity + " " + name
					+ (routes.length() > 0 ? " (" + routes + ")" : "") + " " + issue + ". " + risk + " / "
					+ activity + ".", 500);
			String smsStatus = "skipped";
			String smsTo = "";
			if (cfg.smsEnabled && cfg.alertSms.length() > 0) {
				RescueSmsSender.Result result = new RescueSmsSender().send(cfg.alertSms, message, entity);
				smsStatus = result.mode;
				smsTo = com.rescue.PhoneNormalizer.digits(cfg.alertSms);
			}
			String id = nextId("RESCUEALERTID");
			exec("INSERT INTO rescue_alert (RESCUEALERTID, ENTITYID, RESCUECASEID, ALERT_KEY, ALERT_TYPE, "
					+ "MESSAGE, SEVERITY, SMS_STATUS, SMS_TO, ALERT_STATE, CREATE_DATE, STATUS) VALUES ("
					+ id + ", " + entity + ", " + digits(cell(row, 0)) + ", " + q(key, 200) + ", "
					+ q(incident ? "Road incident" : "Cortex", 40) + ", " + q(message, 500) + ", "
					+ q(severity, 20) + ", " + q(smsStatus, 20) + ", " + q(smsTo, 20) + ", 'Active', "
					+ q(nowNy(), 19) + ", 0)");
			sent++;
		}
	}

	private String buildDashboard(String entity, String user) throws Exception {
		Cfg cfg = ensureConfig(entity, user);
		String snapId = latestSnapId(entity);
		List<CortexDriver> drivers = loadDrivers(snapId);
		SnapMeta meta = loadMeta(snapId);
		String date = meta.date.length() > 0 ? meta.date : todayNy();
		syncIncidents(entity, user, date, cfg.idle);
		syncCortex(entity, user, date, cfg.idle);
		List caseRows = db.selectAsList("SELECT RESCUECASEID, SOURCE_TYPE, IFNULL(INCIDENTSID,''), "
				+ "IFNULL(EMPLOYEEID,''), IFNULL(DRIVER_NAME,''), IFNULL(ROUTE_IDS,''), IFNULL(ISSUE_TYPE,''), "
				+ "IFNULL(ISSUE_NOTES,''), IFNULL(PRIORITY,80), IFNULL(RISK_LEVEL,''), IFNULL(ACTIVITY_STATE,''), "
				+ "RESCUE_STATUS, IFNULL(RESCUE_EMPLOYEEID,''), IFNULL(RESCUE_DRIVER_NAME,'') "
				+ "FROM rescue_case WHERE ENTITYID=" + entity + " AND CASE_DATE=" + qDate(date)
				+ " AND STATUS=0 ORDER BY CASE WHEN RESCUE_STATUS='Resolved' THEN 1 ELSE 0 END, PRIORITY, RESCUECASEID",
				14);
		Set<String> blocked = new HashSet<String>();
		if (caseRows != null) {
			for (int i = 0; i < caseRows.size(); i++) {
				List row = (List) caseRows.get(i);
				if ("incident".equalsIgnoreCase(cell(row, 1))
						&& !RescueRules.STATUS_RESOLVED.equals(cell(row, 11))
						&& RescueRules.urgent(cell(row, 6) + " " + cell(row, 7))) {
					String emp = digits(cell(row, 3));
					if (emp.length() > 0)
						blocked.add(emp);
				}
			}
		}
		JsonObject root = new JsonObject();
		root.addProperty("ok", true);
		JsonObject summary = new JsonObject();
		summary.addProperty("serviceArea", meta.serviceArea);
		summary.addProperty("date", date);
		summary.addProperty("capturedAt", meta.capturedAt);
		summary.addProperty("source", meta.source);
		summary.addProperty("totalDas", meta.totalDas);
		summary.addProperty("inProgress", meta.inProgress);
		summary.addProperty("onBreak", meta.onBreak);
		summary.addProperty("noBreaksTaken", meta.noBreaksTaken);
		summary.addProperty("inactive", meta.inactive);
		summary.addProperty("ahead", meta.ahead);
		summary.addProperty("atRisk", meta.atRisk);
		summary.addProperty("behind", meta.behind);
		summary.addProperty("stopsPct", meta.stopsPct);
		summary.addProperty("packagesPct", meta.packagesPct);
		summary.addProperty("attemptSuccessPct", meta.attemptSuccessPct);
		summary.addProperty("remainingPackages", meta.remaining);
		summary.addProperty("reattemptablePackages", meta.reattemptable);
		summary.addProperty("undeliverablePackages", meta.undeliverable);
		summary.addProperty("missingPackages", meta.missing);
		summary.addProperty("rtsPackages", meta.rts);
		int openIncidents = 0;
		JsonArray queue = new JsonArray();
		if (caseRows != null) {
			for (int i = 0; i < caseRows.size(); i++) {
				List row = (List) caseRows.get(i);
				boolean incident = "incident".equalsIgnoreCase(cell(row, 1));
				boolean resolved = RescueRules.STATUS_RESOLVED.equals(cell(row, 11));
				if (incident && !resolved)
					openIncidents++;
				CortexDriver live = findDriver(drivers, digits(cell(row, 3)), cell(row, 4));
				JsonObject item = new JsonObject();
				item.addProperty("id", cell(row, 0));
				item.addProperty("source", cell(row, 1));
				item.addProperty("incidentId", digits(cell(row, 2)));
				item.addProperty("employeeId", digits(cell(row, 3)));
				item.addProperty("driverName", cell(row, 4));
				item.addProperty("routeIds", cell(row, 5));
				item.addProperty("issueType", cell(row, 6));
				item.addProperty("notes", cell(row, 7));
				item.addProperty("priority", asInt(cell(row, 8)));
				item.addProperty("risk", cell(row, 9));
				item.addProperty("activity", cell(row, 10));
				item.addProperty("status", cell(row, 11));
				item.addProperty("rescueEmployeeId", digits(cell(row, 12)));
				item.addProperty("rescueDriver", cell(row, 13));
				item.addProperty("matchMethod", live == null ? "" : live.matchMethod);
				item.addProperty("phone", live == null ? "" : live.phone);
				item.addProperty("timeLeft", live == null ? "" : live.timeLeft);
				item.addProperty("stopsDone", live == null ? 0 : live.stopsDone);
				item.addProperty("stopsTotal", live == null ? 0 : live.stopsTotal);
				item.addProperty("deliveriesDone", live == null ? 0 : live.deliveriesDone);
				item.addProperty("deliveriesTotal", live == null ? 0 : live.deliveriesTotal);
				item.addProperty("avgStopsPerHour", live == null ? 0 : live.avgStopsPerHour);
				item.addProperty("stopsLastHour", live == null ? 0 : live.stopsLastHour);
				item.addProperty("lastEvent", live == null ? "" : live.lastEvent);
				item.addProperty("idleSince", live == null ? "" : live.idleSince);
				item.addProperty("idleMinutes", live == null ? -1 : live.idleMinutes);
				item.addProperty("projectedRts", live == null ? "" : live.projectedRts);
				JsonArray cands = new JsonArray();
				if (!resolved) {
					CortexDriver subject = new CortexDriver();
					subject.driverName = cell(row, 4);
					subject.employeeId = digits(cell(row, 3));
					subject.routeIds = cell(row, 5);
					List<RescueCandidate> ranked = RescueRanker.rank(subject, drivers, blocked, cfg.idle, 3);
					for (int c = 0; c < ranked.size(); c++) {
						RescueCandidate rc = ranked.get(c);
						JsonObject jo = new JsonObject();
						jo.addProperty("employeeId", rc.employeeId);
						jo.addProperty("name", rc.name);
						jo.addProperty("routeIds", rc.routeIds);
						jo.addProperty("score", rc.score);
						jo.addProperty("reason", rc.reason);
						cands.add(jo);
					}
				}
				item.add("candidates", cands);
				queue.add(item);
			}
		}
		summary.addProperty("openIncidents", openIncidents);
		int unacked = asInt(db.selectById("SELECT COUNT(*) FROM rescue_alert WHERE ENTITYID=" + entity
				+ " AND ALERT_STATE='Active' AND STATUS=0"));
		summary.addProperty("unacknowledged", unacked);
		summary.addProperty("activeDas", meta.inProgress);
		root.add("summary", summary);
		root.add("queue", queue);
		JsonArray driverJson = new JsonArray();
		for (int i = 0; i < drivers.size(); i++)
			driverJson.add(driverJson(drivers.get(i)));
		root.add("drivers", driverJson);
		JsonArray emps = new JsonArray();
		List empRows = db.selectAsList("SELECT EMPLOYEEID, IFNULL(FULLNAME,''), IFNULL(FIRSTNAME,''), "
				+ "IFNULL(LASTNAME,'') FROM EMPLOYEE WHERE ENTITYID=" + entity + " AND STATUS!="
				+ RecordStatus.DELETE + " ORDER BY FIRSTNAME, LASTNAME LIMIT 400", 4);
		if (empRows != null) {
			for (int i = 0; i < empRows.size(); i++) {
				List row = (List) empRows.get(i);
				JsonObject e = new JsonObject();
				e.addProperty("id", cell(row, 0));
				String name = cell(row, 1);
				if (name.length() == 0)
					name = (cell(row, 2) + " " + cell(row, 3)).trim();
				e.addProperty("name", name);
				emps.add(e);
			}
		}
		root.add("employees", emps);
		JsonArray alerts = new JsonArray();
		List alertRows = db.selectAsList("SELECT RESCUEALERTID, IFNULL(ALERT_TYPE,''), IFNULL(MESSAGE,''), "
				+ "IFNULL(SEVERITY,''), IFNULL(SMS_STATUS,''), IFNULL(SMS_TO,''), IFNULL(ALERT_STATE,''), "
				+ "IFNULL(DATE_FORMAT(CREATE_DATE,'%m/%d %H:%i'),'') FROM rescue_alert WHERE ENTITYID=" + entity
				+ " AND STATUS=0 ORDER BY RESCUEALERTID DESC LIMIT 40", 8);
		if (alertRows != null) {
			for (int i = 0; i < alertRows.size(); i++) {
				List row = (List) alertRows.get(i);
				JsonObject a = new JsonObject();
				a.addProperty("id", cell(row, 0));
				a.addProperty("type", cell(row, 1));
				a.addProperty("message", cell(row, 2));
				a.addProperty("severity", cell(row, 3));
				a.addProperty("smsStatus", cell(row, 4));
				a.addProperty("smsTo", cell(row, 5));
				a.addProperty("state", cell(row, 6));
				a.addProperty("at", cell(row, 7));
				alerts.add(a);
			}
		}
		root.add("alerts", alerts);
		JsonObject config = new JsonObject();
		config.addProperty("intervalMinutes", cfg.interval);
		config.addProperty("startHour", cfg.start);
		config.addProperty("endHour", cfg.end);
		config.addProperty("idleMinutes", cfg.idle);
		config.addProperty("testSms", cfg.testSms);
		config.addProperty("alertSms", cfg.alertSms);
		config.addProperty("smsEnabled", cfg.smsEnabled);
		root.add("config", config);
		return root.toString();
	}

	private void syncIncidents(String entity, String user, String date, int idleThreshold) throws Exception {
		List rows = db.selectAsList("SELECT I.INCIDENTSID, IFNULL(T.TYPE,''), IFNULL(I.DESCRIPTION,''), "
				+ "IFNULL(I.EMPLOYEEID,''), IFNULL(E.FULLNAME,''), IFNULL(E.FIRSTNAME,''), IFNULL(E.LASTNAME,'') "
				+ "FROM INCIDENTS I LEFT JOIN INCIDENTTYPE T ON I.INCIDENTTYPEID=T.INCIDENTTYPEID "
				+ "LEFT JOIN EMPLOYEE E ON I.EMPLOYEEID=E.EMPLOYEEID WHERE I.ENTITYID=" + entity
				+ " AND I.STATUS=" + RecordStatus.ACTIVE + " AND DATE(I.INCIDENT_DATE)=" + qDate(date), 7);
		List<CortexDriver> drivers = loadDrivers(latestSnapIdForDate(entity, date));
		Set<String> liveIds = new HashSet<String>();
		if (rows != null) {
			for (int i = 0; i < rows.size(); i++) {
				List row = (List) rows.get(i);
				String incidentId = digits(cell(row, 0));
				if (incidentId.length() == 0)
					continue;
				liveIds.add(incidentId);
				String issue = cell(row, 1);
				String notes = cell(row, 2);
				String employeeId = digits(cell(row, 3));
				String name = cell(row, 4);
				if (name.length() == 0)
					name = (cell(row, 5) + " " + cell(row, 6)).trim();
				CortexDriver live = findDriver(drivers, employeeId, name);
				int pri = RescueRules.priority(true, issue, notes, live == null ? "" : live.riskLevel,
						live == null ? "" : live.activityState, live == null ? -1 : live.idleMinutes,
						idleThreshold);
				upsertCase(entity, user, date, "incident", incidentId, employeeId, name,
						live == null ? "" : live.routeIds, issue.length() > 0 ? issue : "Road incident", notes,
						pri, live == null ? "" : live.riskLevel, live == null ? "" : live.activityState,
						"incident|" + incidentId, false);
			}
		}
		List open = db.selectAsList("SELECT RESCUECASEID, IFNULL(INCIDENTSID,'') FROM rescue_case WHERE ENTITYID="
				+ entity + " AND CASE_DATE=" + qDate(date) + " AND SOURCE_TYPE='incident' AND RESCUE_STATUS!='Resolved' "
				+ "AND STATUS=0", 2);
		if (open == null)
			return;
		for (int i = 0; i < open.size(); i++) {
			List row = (List) open.get(i);
			String incidentId = digits(cell(row, 1));
			if (liveIds.contains(incidentId))
				continue;
			exec("UPDATE rescue_case SET RESCUE_STATUS='Resolved', UPDATE_USER=" + q(user, 80)
					+ ", UPDATE_DATE=" + q(nowNy(), 19) + " WHERE RESCUECASEID=" + digits(cell(row, 0)));
		}
	}

	private void syncCortex(String entity, String user, String date, int idleThreshold) throws Exception {
		String snapId = latestSnapIdForDate(entity, date);
		List<CortexDriver> drivers = loadDrivers(snapId);
		Set<String> active = new HashSet<String>();
		for (int i = 0; i < drivers.size(); i++) {
			CortexDriver d = drivers.get(i);
			if (!RescueRules.needsHelp(d.riskLevel, d.activityState, d.idleMinutes, idleThreshold))
				continue;
			String identity = d.employeeId.length() > 0 ? "e:" + d.employeeId
					: "n:" + NameNormalizer.personKey(d.driverName);
			if ("n:".equals(identity))
				identity = "n:" + d.driverName;
			String key = "cortex|" + date + "|" + identity;
			active.add(key);
			String issue = cortexIssue(d, idleThreshold);
			int pri = RescueRules.priority(false, issue, "", d.riskLevel, d.activityState, d.idleMinutes,
					idleThreshold);
			upsertCase(entity, user, date, "cortex", "", d.employeeId, d.driverName, d.routeIds, issue,
					"", pri, d.riskLevel, d.activityState, key, false);
		}
		List open = db.selectAsList("SELECT RESCUECASEID, IFNULL(DEDUPE_KEY,'') FROM rescue_case WHERE ENTITYID="
				+ entity + " AND CASE_DATE=" + qDate(date)
				+ " AND SOURCE_TYPE='cortex' AND RESCUE_STATUS='Open' AND STATUS=0", 2);
		if (open == null)
			return;
		for (int i = 0; i < open.size(); i++) {
			List row = (List) open.get(i);
			if (active.contains(cell(row, 1)))
				continue;
			exec("UPDATE rescue_case SET RESCUE_STATUS='Resolved', UPDATE_USER=" + q(user, 80)
					+ ", UPDATE_DATE=" + q(nowNy(), 19)
					+ ", ISSUE_NOTES=CONCAT(IFNULL(ISSUE_NOTES,''), ' Cleared on latest Cortex snapshot') "
					+ "WHERE RESCUECASEID=" + digits(cell(row, 0)) + " AND RESCUE_STATUS='Open'");
		}
	}

	private void upsertCase(String entity, String user, String date, String source, String incidentId,
			String employeeId, String name, String routes, String issue, String notes,
			int priority, String risk, String activity, String dedupe, boolean writeNotes) throws Exception {
		String id = caseIdByKey(entity, dedupe);
		if (id.length() == 0 && employeeId.length() > 0 && dedupe.startsWith("cortex|")) {
			String nameKey = "cortex|" + date + "|n:" + NameNormalizer.personKey(name);
			String old = caseIdByKey(entity, nameKey);
			if (old.length() > 0) {
				exec("UPDATE rescue_case SET DEDUPE_KEY=" + q(dedupe, 180) + ", UPDATE_DATE=" + q(nowNy(), 19)
						+ " WHERE RESCUECASEID=" + old);
				id = old;
			}
		}
		if (id.length() == 0) {
			id = nextId("RESCUECASEID");
			exec("INSERT INTO rescue_case (RESCUECASEID, ENTITYID, CASE_DATE, SOURCE_TYPE, INCIDENTSID, "
					+ "EMPLOYEEID, DRIVER_NAME, ROUTE_IDS, ISSUE_TYPE, ISSUE_NOTES, PRIORITY, RISK_LEVEL, "
					+ "ACTIVITY_STATE, RESCUE_STATUS, DEDUPE_KEY, CREATE_USER, CREATE_DATE, STATUS) VALUES ("
					+ id + ", " + entity + ", " + qDate(date) + ", " + q(source, 20) + ", "
					+ numOrNull(incidentId) + ", " + numOrNull(employeeId) + ", " + q(name, 120) + ", "
					+ q(routes, 120) + ", " + q(issue, 80) + ", " + q(notes, 500) + ", " + priority + ", "
					+ q(risk, 20) + ", " + q(activity, 30) + ", 'Open', " + q(dedupe, 180) + ", " + q(user, 80)
					+ ", " + q(nowNy(), 19) + ", 0)");
			return;
		}
		String status = db.selectById("SELECT RESCUE_STATUS FROM rescue_case WHERE RESCUECASEID=" + id
				+ " LIMIT 1");
		if (RescueRules.STATUS_RESOLVED.equals(status))
			return;
		String noteSql = writeNotes ? ", ISSUE_NOTES=" + q(notes, 500) : "";
		exec("UPDATE rescue_case SET EMPLOYEEID=" + numOrNull(employeeId) + ", DRIVER_NAME=" + q(name, 120)
				+ ", ROUTE_IDS=" + q(routes, 120) + ", ISSUE_TYPE=" + q(issue, 80) + noteSql + ", PRIORITY="
				+ priority + ", RISK_LEVEL=" + q(risk, 20) + ", ACTIVITY_STATE=" + q(activity, 30)
				+ ", INCIDENTSID=" + numOrNull(incidentId) + ", UPDATE_USER=" + q(user, 80) + ", UPDATE_DATE="
				+ q(nowNy(), 19) + " WHERE RESCUECASEID=" + id);
	}

	private String caseIdByKey(String entity, String key) throws Exception {
		return db.selectById("SELECT RESCUECASEID FROM rescue_case WHERE ENTITYID=" + entity
				+ " AND DEDUPE_KEY=" + q(key, 180) + " AND STATUS=0 LIMIT 1");
	}

	private void ensureSchema() {
		String[] ddl = new String[] {
				"CREATE TABLE IF NOT EXISTS cortex_snapshot ("
						+ "CORTEXSNAPSHOTID INT NOT NULL PRIMARY KEY, ENTITYID INT NOT NULL, "
						+ "SERVICE_AREA VARCHAR(120) NULL, SNAPSHOT_DATE DATE NULL, CAPTURED_AT DATETIME NULL, "
						+ "TOTAL_DAS INT NULL, IN_PROGRESS INT NULL, ON_BREAK INT NULL, NO_BREAKS_TAKEN INT NULL, "
						+ "INACTIVE INT NULL, AHEAD_COUNT INT NULL, AT_RISK_COUNT INT NULL, BEHIND_COUNT INT NULL, "
						+ "STOPS_PCT DECIMAL(6,2) NULL, PACKAGES_PCT DECIMAL(6,2) NULL, "
						+ "ATTEMPT_SUCCESS_PCT DECIMAL(6,2) NULL, REMAINING_PKGS INT NULL, "
						+ "REATTEMPTABLE_PKGS INT NULL, UNDELIVERABLE_PKGS INT NULL, MISSING_PKGS INT NULL, "
						+ "RTS_PKGS INT NULL, SOURCE VARCHAR(20) NULL, RAW_JSON MEDIUMTEXT NULL, "
						+ "CREATE_USER VARCHAR(80) NULL, CREATE_DATE DATETIME NULL, STATUS INT DEFAULT 0, "
						+ "KEY idx_cortex_snap_entity (ENTITYID, SNAPSHOT_DATE))",
				"CREATE TABLE IF NOT EXISTS cortex_driver ("
						+ "CORTEXDRIVERID INT NOT NULL PRIMARY KEY, CORTEXSNAPSHOTID INT NOT NULL, ENTITYID INT NOT NULL, "
						+ "DRIVER_NAME VARCHAR(120) NULL, TRANSPORTER_ID VARCHAR(40) NULL, ROUTE_IDS VARCHAR(120) NULL, "
						+ "PHONE VARCHAR(30) NULL, TIME_LEFT VARCHAR(40) NULL, STOPS_DONE INT NULL, STOPS_TOTAL INT NULL, "
						+ "DELIVERIES_DONE INT NULL, DELIVERIES_TOTAL INT NULL, AVG_STOPS_PER_HOUR DECIMAL(6,2) NULL, "
						+ "STOPS_LAST_HOUR INT NULL, LAST_EVENT VARCHAR(160) NULL, IDLE_SINCE VARCHAR(60) NULL, "
						+ "IDLE_MINUTES INT NULL, PROJECTED_RTS VARCHAR(40) NULL, RISK_LEVEL VARCHAR(20) NULL, "
						+ "ACTIVITY_STATE VARCHAR(30) NULL, EMPLOYEEID INT NULL, MATCH_METHOD VARCHAR(40) NULL, "
						+ "SNAPSHOT_DATE DATE NULL, CREATE_DATE DATETIME NULL, STATUS INT DEFAULT 0, "
						+ "KEY idx_cortex_driver_snap (CORTEXSNAPSHOTID))",
				"CREATE TABLE IF NOT EXISTS rescue_case ("
						+ "RESCUECASEID INT NOT NULL PRIMARY KEY, ENTITYID INT NOT NULL, CASE_DATE DATE NULL, "
						+ "SOURCE_TYPE VARCHAR(20) NOT NULL, INCIDENTSID INT NULL, EMPLOYEEID INT NULL, "
						+ "DRIVER_NAME VARCHAR(120) NULL, ROUTE_IDS VARCHAR(120) NULL, ISSUE_TYPE VARCHAR(80) NULL, "
						+ "ISSUE_NOTES VARCHAR(500) NULL, PRIORITY INT NULL, RISK_LEVEL VARCHAR(20) NULL, "
						+ "ACTIVITY_STATE VARCHAR(30) NULL, RESCUE_STATUS VARCHAR(40) NOT NULL, "
						+ "RESCUE_EMPLOYEEID INT NULL, RESCUE_DRIVER_NAME VARCHAR(120) NULL, "
						+ "DEDUPE_KEY VARCHAR(180) NOT NULL, CREATE_USER VARCHAR(80) NULL, CREATE_DATE DATETIME NULL, "
						+ "UPDATE_USER VARCHAR(80) NULL, UPDATE_DATE DATETIME NULL, STATUS INT DEFAULT 0, "
						+ "UNIQUE KEY uq_rescue_case (ENTITYID, DEDUPE_KEY))",
				"CREATE TABLE IF NOT EXISTS rescue_alert ("
						+ "RESCUEALERTID INT NOT NULL PRIMARY KEY, ENTITYID INT NOT NULL, RESCUECASEID INT NULL, "
						+ "ALERT_KEY VARCHAR(200) NOT NULL, ALERT_TYPE VARCHAR(40) NULL, MESSAGE VARCHAR(500) NULL, "
						+ "SEVERITY VARCHAR(20) NULL, SMS_STATUS VARCHAR(20) NULL, SMS_TO VARCHAR(20) NULL, "
						+ "ALERT_STATE VARCHAR(20) NOT NULL, ACK_USER VARCHAR(80) NULL, ACK_DATE DATETIME NULL, "
						+ "RESOLVE_USER VARCHAR(80) NULL, RESOLVE_DATE DATETIME NULL, CREATE_DATE DATETIME NULL, "
						+ "STATUS INT DEFAULT 0, UNIQUE KEY uq_rescue_alert (ENTITYID, ALERT_KEY))",
				"CREATE TABLE IF NOT EXISTS rescue_config ("
						+ "RESCUECONFIGID INT NOT NULL PRIMARY KEY, ENTITYID INT NOT NULL, "
						+ "INTERVAL_MINUTES INT NOT NULL, DISPATCH_START_HOUR INT NOT NULL, "
						+ "DISPATCH_END_HOUR INT NOT NULL, IDLE_THRESHOLD_MINUTES INT NOT NULL, "
						+ "TEST_SMS_NUMBER VARCHAR(20) NULL, ALERT_SMS_NUMBER VARCHAR(20) NULL, "
						+ "SMS_ENABLED INT NOT NULL, UPDATE_USER VARCHAR(80) NULL, UPDATE_DATE DATETIME NULL, "
						+ "LAST_RUN_MS BIGINT NULL, UNIQUE KEY uq_rescue_config (ENTITYID))"
		};
		for (int i = 0; i < ddl.length; i++) {
			try {
				db.create(ddl[i]);
			} catch (Exception ex) {
				ex.printStackTrace();
			}
		}
		String[] seqs = { "CORTEXSNAPSHOTID", "CORTEXDRIVERID", "RESCUECASEID", "RESCUEALERTID",
				"RESCUECONFIGID" };
		for (int i = 0; i < seqs.length; i++) {
			try {
				exec("INSERT INTO seq (name, val) VALUES ('" + seqs[i]
						+ "', 0) ON DUPLICATE KEY UPDATE name = name");
			} catch (Exception ignore) {
			}
		}
	}

	private Cfg ensureConfig(String entity, String user) throws Exception {
		String id = db.selectById("SELECT RESCUECONFIGID FROM rescue_config WHERE ENTITYID=" + entity
				+ " LIMIT 1");
		if (id.length() == 0) {
			id = nextId("RESCUECONFIGID");
			exec("INSERT INTO rescue_config (RESCUECONFIGID, ENTITYID, INTERVAL_MINUTES, DISPATCH_START_HOUR, "
					+ "DISPATCH_END_HOUR, IDLE_THRESHOLD_MINUTES, TEST_SMS_NUMBER, ALERT_SMS_NUMBER, "
					+ "SMS_ENABLED, UPDATE_USER, UPDATE_DATE, LAST_RUN_MS) VALUES (" + id + ", " + entity
					+ ", " + RescueRules.DEFAULT_INTERVAL + ", " + RescueRules.DEFAULT_START_HOUR + ", "
					+ RescueRules.DEFAULT_END_HOUR + ", " + RescueRules.DEFAULT_IDLE_MINUTES + ", "
					+ q(RescueRules.DEFAULT_TEST_SMS, 20) + ", " + q(RescueRules.DEFAULT_TEST_SMS, 20)
					+ ", 1, " + q(user, 80) + ", " + q(nowNy(), 19) + ", NULL)");
		}
		return readConfig(entity);
	}

	private Cfg readConfig(String entity) throws Exception {
		Cfg cfg = new Cfg();
		List rows = db.selectAsList("SELECT INTERVAL_MINUTES, DISPATCH_START_HOUR, DISPATCH_END_HOUR, "
				+ "IDLE_THRESHOLD_MINUTES, IFNULL(TEST_SMS_NUMBER,''), IFNULL(ALERT_SMS_NUMBER,''), "
				+ "IFNULL(SMS_ENABLED,1), IFNULL(LAST_RUN_MS,0) FROM rescue_config WHERE ENTITYID=" + entity
				+ " LIMIT 1", 8);
		if (rows == null || rows.isEmpty())
			return cfg;
		List row = (List) rows.get(0);
		cfg.interval = RescueRules.clampInterval(asInt(cell(row, 0)));
		cfg.start = RescueRules.clampHour(asInt(cell(row, 1)));
		cfg.end = RescueRules.clampHour(asInt(cell(row, 2)));
		cfg.idle = RescueRules.clampIdle(asInt(cell(row, 3)));
		cfg.testSms = phoneOrDefault(cell(row, 4));
		cfg.alertSms = phoneOrDefault(cell(row, 5));
		cfg.smsEnabled = asInt(cell(row, 6)) != 0;
		cfg.lastRunMs = asLong(cell(row, 7));
		return cfg;
	}

	private String ensureCategory(String entity, String user) throws Exception {
		String id = db.selectById("SELECT INCIDENTCATEGORYID FROM INCIDENTCATEGORY WHERE ENTITYID=" + entity
				+ " AND STATUS!=" + RecordStatus.DELETE + " AND UPPER(DESCRIPTION)='ROAD' LIMIT 1");
		if (id.length() > 0)
			return id;
		id = nextId("INCIDENTCATEGORYID");
		exec("INSERT INTO INCIDENTCATEGORY (INCIDENTCATEGORYID, ENTITYID, DESCRIPTION, CREATE_USER, "
				+ "CREATE_DATE, STATUS) VALUES (" + id + ", " + entity + ", 'Road', " + q(user, 80) + ", "
				+ db.getInsertSysdate() + ", " + RecordStatus.ACTIVE + ")");
		return id;
	}

	private String ensureType(String entity, String user, String type) throws Exception {
		String id = db.selectById("SELECT INCIDENTTYPEID FROM INCIDENTTYPE WHERE ENTITYID=" + entity
				+ " AND STATUS!=" + RecordStatus.DELETE + " AND UPPER(TYPE)=UPPER(" + q(type, 80)
				+ ") LIMIT 1");
		if (id.length() > 0)
			return id;
		id = nextId("INCIDENTTYPEID");
		exec("INSERT INTO INCIDENTTYPE (INCIDENTTYPEID, ENTITYID, TYPE, CREATE_USER, CREATE_DATE, STATUS) VALUES ("
				+ id + ", " + entity + ", " + q(type, 80) + ", " + q(user, 80) + ", " + db.getInsertSysdate()
				+ ", " + RecordStatus.ACTIVE + ")");
		return id;
	}

	private List<EmployeeRecord> loadEmployees(String entity) {
		List<EmployeeRecord> out = new ArrayList<EmployeeRecord>();
		try {
			List rows = db.selectAsList("SELECT A.EMPLOYEEID, IFNULL(A.FIRSTNAME,''), IFNULL(A.LASTNAME,''), "
					+ "IFNULL(A.FULLNAME,''), IFNULL(A.TRANSPORTERID,''), IFNULL(B.MOBILE,''), IFNULL(B.PHONE,'') "
					+ "FROM EMPLOYEE A LEFT JOIN CONTACT B ON A.CONTACTID=B.CONTACTID WHERE A.ENTITYID="
					+ entity + " AND A.STATUS!=" + RecordStatus.DELETE, 7);
			if (rows == null)
				return out;
			for (int i = 0; i < rows.size(); i++) {
				List row = (List) rows.get(i);
				EmployeeRecord e = new EmployeeRecord();
				e.employeeId = digits(cell(row, 0));
				e.firstName = cell(row, 1);
				e.lastName = cell(row, 2);
				e.fullName = cell(row, 3);
				e.transporterId = cell(row, 4);
				e.mobile = cell(row, 5);
				e.phone = cell(row, 6);
				out.add(e);
			}
		} catch (Exception ex) {
			ex.printStackTrace();
		}
		return out;
	}

	private List<RouteAssignment> loadRoutes(String entity, String date) {
		List<RouteAssignment> out = new ArrayList<RouteAssignment>();
		String[] sql = new String[] {
				"SELECT IFNULL(ROUTECODE,''), IFNULL(TRANSPORTERID,'') FROM DAILY_ITINERARIES WHERE ENTITYID="
						+ entity + " AND STATUS=" + RecordStatus.ACTIVE + " AND DATE(ITINARARYDATE)="
						+ qDate(date),
				"SELECT IFNULL(ROUTECODE,''), IFNULL(TRANSPORTERID,'') FROM DAILYROUTES WHERE ENTITYID="
						+ entity + " AND STATUS!=" + RecordStatus.DELETE + " AND DATE(ROUTEDATE)=" + qDate(date)
		};
		for (int s = 0; s < sql.length; s++) {
			try {
				List rows = db.selectAsList(sql[s], 2);
				if (rows == null)
					continue;
				for (int i = 0; i < rows.size(); i++) {
					List row = (List) rows.get(i);
					List<String> codes = RescueRules.routeCodes(cell(row, 0));
					for (int c = 0; c < codes.size(); c++)
						out.add(new RouteAssignment(codes.get(c), cell(row, 1), ""));
				}
			} catch (Exception ex) {
				System.out.println("RescueSupport route lookup skipped: " + ex.getClass().getSimpleName());
			}
		}
		return out;
	}

	private List<CortexDriver> loadDrivers(String snapId) throws Exception {
		List<CortexDriver> out = new ArrayList<CortexDriver>();
		if (snapId == null || !snapId.matches("[0-9]+"))
			return out;
		List rows = db.selectAsList("SELECT IFNULL(DRIVER_NAME,''), IFNULL(TRANSPORTER_ID,''), "
				+ "IFNULL(ROUTE_IDS,''), IFNULL(PHONE,''), IFNULL(TIME_LEFT,''), IFNULL(STOPS_DONE,0), "
				+ "IFNULL(STOPS_TOTAL,0), IFNULL(DELIVERIES_DONE,0), IFNULL(DELIVERIES_TOTAL,0), "
				+ "IFNULL(AVG_STOPS_PER_HOUR,0), IFNULL(STOPS_LAST_HOUR,0), IFNULL(LAST_EVENT,''), "
				+ "IFNULL(IDLE_SINCE,''), IFNULL(IDLE_MINUTES,-1), IFNULL(PROJECTED_RTS,''), "
				+ "IFNULL(RISK_LEVEL,''), IFNULL(ACTIVITY_STATE,''), IFNULL(EMPLOYEEID,''), IFNULL(MATCH_METHOD,'') "
				+ "FROM cortex_driver WHERE CORTEXSNAPSHOTID=" + snapId + " AND STATUS=0 ORDER BY "
				+ "CASE RISK_LEVEL WHEN 'Behind' THEN 0 WHEN 'At Risk' THEN 1 ELSE 2 END, DRIVER_NAME", 19);
		if (rows == null)
			return out;
		for (int i = 0; i < rows.size(); i++) {
			List row = (List) rows.get(i);
			CortexDriver d = new CortexDriver();
			d.driverName = cell(row, 0);
			d.transporterId = cell(row, 1);
			d.routeIds = cell(row, 2);
			d.phone = cell(row, 3);
			d.timeLeft = cell(row, 4);
			d.stopsDone = asInt(cell(row, 5));
			d.stopsTotal = asInt(cell(row, 6));
			d.deliveriesDone = asInt(cell(row, 7));
			d.deliveriesTotal = asInt(cell(row, 8));
			d.avgStopsPerHour = asDouble(cell(row, 9));
			d.stopsLastHour = asInt(cell(row, 10));
			d.lastEvent = cell(row, 11);
			d.idleSince = cell(row, 12);
			d.idleMinutes = asInt(cell(row, 13));
			d.projectedRts = cell(row, 14);
			d.riskLevel = cell(row, 15);
			d.activityState = cell(row, 16);
			d.employeeId = digits(cell(row, 17));
			d.matchMethod = cell(row, 18);
			out.add(d);
		}
		return out;
	}

	private SnapMeta loadMeta(String snapId) throws Exception {
		SnapMeta meta = new SnapMeta();
		if (snapId == null || !snapId.matches("[0-9]+"))
			return meta;
		List rows = db.selectAsList("SELECT IFNULL(SERVICE_AREA,''), IFNULL(DATE_FORMAT(SNAPSHOT_DATE,'%Y-%m-%d'),''), "
				+ "IFNULL(DATE_FORMAT(CAPTURED_AT,'%Y-%m-%d %H:%i'),''), IFNULL(TOTAL_DAS,0), IFNULL(IN_PROGRESS,0), "
				+ "IFNULL(ON_BREAK,0), IFNULL(NO_BREAKS_TAKEN,0), IFNULL(INACTIVE,0), IFNULL(AHEAD_COUNT,0), "
				+ "IFNULL(AT_RISK_COUNT,0), IFNULL(BEHIND_COUNT,0), IFNULL(STOPS_PCT,0), IFNULL(PACKAGES_PCT,0), "
				+ "IFNULL(ATTEMPT_SUCCESS_PCT,0), IFNULL(REMAINING_PKGS,0), IFNULL(REATTEMPTABLE_PKGS,0), "
				+ "IFNULL(UNDELIVERABLE_PKGS,0), IFNULL(MISSING_PKGS,0), IFNULL(RTS_PKGS,0), IFNULL(SOURCE,'') "
				+ "FROM cortex_snapshot WHERE CORTEXSNAPSHOTID=" + snapId + " LIMIT 1", 20);
		if (rows == null || rows.isEmpty())
			return meta;
		List row = (List) rows.get(0);
		meta.serviceArea = cell(row, 0);
		meta.date = cell(row, 1);
		meta.capturedAt = cell(row, 2);
		meta.totalDas = asInt(cell(row, 3));
		meta.inProgress = asInt(cell(row, 4));
		meta.onBreak = asInt(cell(row, 5));
		meta.noBreaksTaken = asInt(cell(row, 6));
		meta.inactive = asInt(cell(row, 7));
		meta.ahead = asInt(cell(row, 8));
		meta.atRisk = asInt(cell(row, 9));
		meta.behind = asInt(cell(row, 10));
		meta.stopsPct = asDouble(cell(row, 11));
		meta.packagesPct = asDouble(cell(row, 12));
		meta.attemptSuccessPct = asDouble(cell(row, 13));
		meta.remaining = asInt(cell(row, 14));
		meta.reattemptable = asInt(cell(row, 15));
		meta.undeliverable = asInt(cell(row, 16));
		meta.missing = asInt(cell(row, 17));
		meta.rts = asInt(cell(row, 18));
		meta.source = cell(row, 19);
		return meta;
	}

	private String latestSnapId(String entity) throws Exception {
		return db.selectById("SELECT CORTEXSNAPSHOTID FROM cortex_snapshot WHERE ENTITYID=" + entity
				+ " AND STATUS=0 ORDER BY CORTEXSNAPSHOTID DESC LIMIT 1");
	}

	private String latestSnapIdForDate(String entity, String date) throws Exception {
		String id = db.selectById("SELECT CORTEXSNAPSHOTID FROM cortex_snapshot WHERE ENTITYID=" + entity
				+ " AND STATUS=0 AND SNAPSHOT_DATE=" + qDate(date) + " ORDER BY CORTEXSNAPSHOTID DESC LIMIT 1");
		return id;
	}

	private String boardDate(String entity) throws Exception {
		SnapMeta meta = loadMeta(latestSnapId(entity));
		return meta.date.length() > 0 ? meta.date : todayNy();
	}

	private static CortexDriver findDriver(List<CortexDriver> drivers, String employeeId, String name) {
		if (drivers == null)
			return null;
		if (employeeId != null && employeeId.length() > 0) {
			for (int i = 0; i < drivers.size(); i++) {
				if (employeeId.equals(drivers.get(i).employeeId))
					return drivers.get(i);
			}
		}
		String key = NameNormalizer.personKey(name);
		if (key.length() == 0)
			return null;
		for (int i = 0; i < drivers.size(); i++) {
			if (key.equals(NameNormalizer.personKey(drivers.get(i).driverName)))
				return drivers.get(i);
		}
		return null;
	}

	private static String cortexIssue(CortexDriver d, int threshold) {
		if ("Behind".equals(d.riskLevel))
			return "Behind pace";
		if ("Inactive".equals(d.activityState))
			return "Inactive";
		if ("At Risk".equals(d.riskLevel))
			return "At Risk";
		if (threshold > 0 && d.idleMinutes >= threshold)
			return "Idle";
		return "Cortex risk";
	}

	private static void deriveCounts(CortexSnapshot snap) {
		if (snap.drivers.isEmpty())
			return;
		if (snap.totalDas + snap.inProgress + snap.onBreak + snap.inactive + snap.aheadCount
				+ snap.atRiskCount + snap.behindCount > 0)
			return;
		snap.totalDas = snap.drivers.size();
		for (int i = 0; i < snap.drivers.size(); i++) {
			CortexDriver d = snap.drivers.get(i);
			if ("In Progress".equals(d.activityState))
				snap.inProgress++;
			else if ("On Break".equals(d.activityState))
				snap.onBreak++;
			else if ("Inactive".equals(d.activityState))
				snap.inactive++;
			if ("Ahead".equals(d.riskLevel))
				snap.aheadCount++;
			else if ("At Risk".equals(d.riskLevel))
				snap.atRiskCount++;
			else if ("Behind".equals(d.riskLevel))
				snap.behindCount++;
		}
	}

	private static JsonObject driverJson(CortexDriver d) {
		JsonObject o = new JsonObject();
		o.addProperty("driverName", d.driverName);
		o.addProperty("transporterId", d.transporterId);
		o.addProperty("routeIds", d.routeIds);
		o.addProperty("phone", d.phone);
		o.addProperty("timeLeft", d.timeLeft);
		o.addProperty("stopsDone", d.stopsDone);
		o.addProperty("stopsTotal", d.stopsTotal);
		o.addProperty("deliveriesDone", d.deliveriesDone);
		o.addProperty("deliveriesTotal", d.deliveriesTotal);
		o.addProperty("avgStopsPerHour", d.avgStopsPerHour);
		o.addProperty("stopsLastHour", d.stopsLastHour);
		o.addProperty("lastEvent", d.lastEvent);
		o.addProperty("idleSince", d.idleSince);
		o.addProperty("idleMinutes", d.idleMinutes);
		o.addProperty("projectedRts", d.projectedRts);
		o.addProperty("risk", d.riskLevel);
		o.addProperty("activity", d.activityState);
		o.addProperty("employeeId", d.employeeId);
		o.addProperty("matchMethod", d.matchMethod);
		return o;
	}

	private boolean exec(String sql) throws Exception {
		List<String> list = new ArrayList<String>();
		list.add(sql);
		return db.batchInsert(list);
	}

	private String nextId(String name) throws Exception {
		String id = db.getNextIDValue(name);
		if (id == null || !id.matches("[0-9]+") || "0".equals(id))
			throw new IllegalStateException("Sequence " + name
					+ " is not available. Run WEB-INF/db/rescue_support.sql on MVPGDB.");
		return id;
	}

	private static String ent(String entityID) {
		if (entityID != null && entityID.trim().matches("[0-9]{1,8}"))
			return entityID.trim();
		return "1";
	}

	private static String user(String loginUser) {
		if (loginUser == null || loginUser.trim().length() == 0)
			return "rescue";
		String u = loginUser.trim();
		return u.length() > 80 ? u.substring(0, 80) : u;
	}

	private static String val(Map<String, String> map, String key) {
		if (map == null || map.get(key) == null)
			return "";
		return map.get(key).trim();
	}

	private static String q(String value, int max) {
		if (value == null)
			return "NULL";
		String v = value.trim();
		if (v.length() == 0)
			return "NULL";
		if (v.length() > max)
			v = v.substring(0, max);
		return "'" + v.replace("\\", "\\\\").replace("'", "''") + "'";
	}

	private static String qDate(String iso) {
		if (iso == null || !iso.matches("\\d{4}-\\d{2}-\\d{2}"))
			return "NULL";
		return "'" + iso + "'";
	}

	private static String qDateTime(String raw) {
		if (raw == null)
			return "NULL";
		String s = raw.trim().replace('T', ' ');
		if (s.length() >= 19)
			s = s.substring(0, 19);
		else if (s.matches("\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}"))
			s = s + ":00";
		if (!s.matches("\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}:\\d{2}"))
			return "NULL";
		return "'" + s + "'";
	}

	private static String numOrNull(String id) {
		String d = digits(id);
		return d.length() == 0 ? "NULL" : d;
	}

	private static String digits(String raw) {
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

	private static String dec(double v) {
		if (Double.isNaN(v) || Double.isInfinite(v))
			return "NULL";
		return String.format(Locale.US, "%.2f", v);
	}

	private static String phoneOrDefault(String raw) {
		String d = com.rescue.PhoneNormalizer.digits(raw);
		if (d.length() == 10)
			return d;
		return RescueRules.DEFAULT_TEST_SMS;
	}

	private static String PhoneNormalizerSafe(String raw) {
		return com.rescue.PhoneNormalizer.digits(raw);
	}

	private static String cell(List row, int index) {
		if (row == null || index >= row.size() || row.get(index) == null)
			return "";
		return row.get(index).toString().trim();
	}

	private static int asInt(String s) {
		if (s == null || s.length() == 0)
			return 0;
		try {
			if (s.indexOf('.') >= 0)
				return (int) Math.round(Double.parseDouble(s));
			return Integer.parseInt(s);
		} catch (Exception ex) {
			return 0;
		}
	}

	private static long asLong(String s) {
		try {
			if (s == null || s.length() == 0)
				return 0;
			if (s.indexOf('.') >= 0)
				return (long) Double.parseDouble(s);
			return Long.parseLong(s);
		} catch (Exception ex) {
			return 0;
		}
	}

	private static double asDouble(String s) {
		try {
			return s == null || s.length() == 0 ? 0 : Double.parseDouble(s);
		} catch (Exception ex) {
			return 0;
		}
	}

	private static String todayNy() {
		return java.time.LocalDate.now(java.time.ZoneId.of(ZONE)).toString();
	}

	private static String nowNy() {
		return java.time.ZonedDateTime.now(java.time.ZoneId.of(ZONE))
				.format(java.time.format.DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"));
	}

	private static String clockNy() {
		return java.time.ZonedDateTime.now(java.time.ZoneId.of(ZONE))
				.format(java.time.format.DateTimeFormatter.ofPattern("HH:mm:ss"));
	}

	private static String trim(String s, int max) {
		if (s == null)
			return "";
		return s.length() <= max ? s : s.substring(0, max);
	}

	private static String errorJson(Exception ex) {
		String msg = ex.getMessage();
		if (msg == null || msg.trim().length() == 0)
			msg = ex.getClass().getSimpleName();
		return errorJson(msg);
	}

	private static String errorJson(String message) {
		JsonObject o = new JsonObject();
		o.addProperty("ok", false);
		o.addProperty("error", message == null ? "Request failed" : message);
		return o.toString();
	}

	private static class Cfg {
		int interval = RescueRules.DEFAULT_INTERVAL;
		int start = RescueRules.DEFAULT_START_HOUR;
		int end = RescueRules.DEFAULT_END_HOUR;
		int idle = RescueRules.DEFAULT_IDLE_MINUTES;
		String testSms = RescueRules.DEFAULT_TEST_SMS;
		String alertSms = RescueRules.DEFAULT_TEST_SMS;
		boolean smsEnabled = true;
		long lastRunMs;
	}

	private static class SnapMeta {
		String serviceArea = "";
		String date = "";
		String capturedAt = "";
		String source = "";
		int totalDas;
		int inProgress;
		int onBreak;
		int noBreaksTaken;
		int inactive;
		int ahead;
		int atRisk;
		int behind;
		double stopsPct;
		double packagesPct;
		double attemptSuccessPct;
		int remaining;
		int reattemptable;
		int undeliverable;
		int missing;
		int rts;
	}
}
