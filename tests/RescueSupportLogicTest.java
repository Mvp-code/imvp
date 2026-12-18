import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

import com.rescue.CortexDriver;
import com.rescue.CortexParser;
import com.rescue.CortexSnapshot;
import com.rescue.EmployeeMatcher;
import com.rescue.EmployeeRecord;
import com.rescue.MatchResult;
import com.rescue.NameNormalizer;
import com.rescue.PhoneNormalizer;
import com.rescue.RescueCandidate;
import com.rescue.RescueRanker;
import com.rescue.RescueRules;
import com.rescue.RouteAssignment;
import com.rescue.SampleDnk7;
import com.tools.RescueSmsSender;

/** Logic checks for rescue matching, ranking, parsing, and alert dedupe. No database. */
public class RescueSupportLogicTest {

	private static int fails = 0;

	public static void main(String[] args) {
		phoneAndName();
		matching();
		sampleAndRank();
		csvAndIdle();
		alertsAndRules();
		smsDryRun();
		if (fails > 0) {
			System.out.println("FAILED " + fails);
			System.exit(1);
		}
		System.out.println("PASSED rescue support logic");
	}

	private static void phoneAndName() {
		check("9082960064".equals(PhoneNormalizer.digits("(908) 296-0064")), "digits strip formatting");
		check("+19082960064".equals(PhoneNormalizer.e164("908-296-0064")), "e164 test line");
		check("marcus cole".equals(NameNormalizer.personKey("Cole, Marcus")), "comma name flips");
		check("marcus cole".equals(NameNormalizer.personKey("Marcus", "Cole", "")), "first last key");
		check(RescueRules.urgent("Flat Tire"), "flat tire is urgent");
		check(RescueRules.urgent("Van Stuck / Needs Tow"), "tow is urgent");
		check(RescueRules.urgent("Phone Not Working"), "phone is urgent");
		check(RescueRules.urgent("Cables/Charger Not Working"), "cables are urgent");
		check(!RescueRules.urgent("Other"), "other is not urgent");
		check(!RescueRules.urgent("retired route"), "retired is not a tire");
	}

	private static void matching() {
		List<EmployeeRecord> emps = new ArrayList<EmployeeRecord>();
		emps.add(emp("11", "Jordan", "Hale", "T-JORDAN", "7325550101"));
		emps.add(emp("22", "Priya", "Shah", "T-PRIYA", "9085550144"));
		emps.add(emp("33", "Marcus", "Cole", "T-MARCUS", "9085550177"));
		emps.add(emp("44", "Alex", "Rivera", "T-ALEX", "2015550100"));
		emps.add(emp("45", "Alex", "Rivera", "T-ALEX2", "2015550101"));

		CortexDriver byId = new CortexDriver();
		byId.transporterId = "t-jordan";
		byId.driverName = "Alex Rivera";
		byId.phone = "2015550100";
		MatchResult idMatch = EmployeeMatcher.match(byId, emps, Collections.<RouteAssignment>emptyList());
		check(idMatch.matched && "11".equals(idMatch.employeeId) && "transporter".equals(idMatch.method),
				"transporter id wins over name and phone");

		CortexDriver byPhone = new CortexDriver();
		byPhone.driverName = "Someone Else";
		byPhone.phone = "(908) 555-0144";
		MatchResult phoneMatch = EmployeeMatcher.match(byPhone, emps, Collections.<RouteAssignment>emptyList());
		check(phoneMatch.matched && "22".equals(phoneMatch.employeeId) && "phone".equals(phoneMatch.method),
				"phone matches contact mobile");

		CortexDriver byName = new CortexDriver();
		byName.driverName = "Cole, Marcus Jr";
		MatchResult nameMatch = EmployeeMatcher.match(byName, emps, Collections.<RouteAssignment>emptyList());
		check(nameMatch.matched && "33".equals(nameMatch.employeeId) && "name".equals(nameMatch.method),
				"normalized name matches");

		CortexDriver ambiguous = new CortexDriver();
		ambiguous.driverName = "Alex Rivera";
		MatchResult amb = EmployeeMatcher.match(ambiguous, emps, Collections.<RouteAssignment>emptyList());
		check(!amb.matched && "ambiguous name".equals(amb.note), "ambiguous name stays unmatched");

		List<RouteAssignment> routes = new ArrayList<RouteAssignment>();
		routes.add(new RouteAssignment("CX139", "T-MARCUS", ""));
		CortexDriver byRoute = new CortexDriver();
		byRoute.driverName = "Route Only";
		byRoute.routeIds = "cx139";
		byRoute.phone = "5550000000";
		MatchResult routeMatch = EmployeeMatcher.match(byRoute, emps, routes);
		check(routeMatch.matched && "33".equals(routeMatch.employeeId) && "route".equals(routeMatch.method),
				"route assignment matches transporter");
	}

	private static void sampleAndRank() {
		CortexSnapshot snap = SampleDnk7.snapshot();
		check("DNK7 - Middlesex".equals(snap.serviceArea), "sample service area");
		check("2026-12-18".equals(snap.date), "sample date");
		check(snap.totalDas == 42 && snap.inProgress == 30 && snap.onBreak == 4, "sample DA counts");
		check(snap.noBreaksTaken == 6 && snap.inactive == 2, "sample break and inactive");
		check(snap.aheadCount == 18 && snap.atRiskCount == 5 && snap.behindCount == 3, "sample pace counts");
		check(Math.abs(snap.stopsPct - 78.4) < 0.01 && Math.abs(snap.packagesPct - 81.2) < 0.01, "sample percents");
		check(Math.abs(snap.attemptSuccessPct - 96.1) < 0.01, "sample attempt success");
		check(snap.remainingPackages == 420 && snap.reattemptablePackages == 18
				&& snap.undeliverablePackages == 7 && snap.missingPackages == 2 && snap.rtsPackages == 11,
				"sample package buckets");
		check(snap.drivers.size() == 8, "sample driver count");
		CortexDriver marcus = find(snap, "Marcus Cole");
		check(marcus != null && marcus.idleMinutes == 23, "idle since 7:17pm is 23 minutes");
		check("Behind".equals(marcus.riskLevel) && "In Progress".equals(marcus.activityState), "marcus pace");
		check("Delivery at 7:30pm".equals(marcus.lastEvent), "last event kept");
		List<RescueCandidate> cands = RescueRanker.rank(marcus, snap.drivers, Collections.<String>emptySet(), 20, 3);
		check(cands.size() == 3, "three rescue candidates");
		check("Elena Voss".equals(cands.get(0).name), "highest score is Elena");
		check("Jordan Hale".equals(cands.get(1).name), "Jordan is second");
		check("Casey Ng".equals(cands.get(2).name), "Casey is third");
		check(cands.get(0).reason.indexOf("same route prefix") >= 0, "CX prefix noted");
		for (int i = 0; i < cands.size(); i++) {
			check(!"Noah Brooks".equals(cands.get(i).name) && !"Riley Chen".equals(cands.get(i).name)
					&& !"Sam Ortiz".equals(cands.get(i).name), "idle, break, and inactive are not candidates");
		}
	}

	private static void csvAndIdle() {
		String csv = "# serviceArea,DNK7 - Middlesex\n# date,12/18/2026\n# capturedAt,2026-12-18T19:40:00\n"
				+ "Driver Name,Route,Phone,Stops,Deliveries,Stops/hr,Last hour,Last event,Idle,RTS,Risk,Activity\n"
				+ "\"Cole, Marcus\",CX139,908-555-0177,60/170,70/190,9,2,Delivery at 7:30pm,since 7:17pm,9:20pm,Behind,In Progress\n";
		CortexSnapshot snap = CortexParser.parse(csv, "csv");
		check("DNK7 - Middlesex".equals(snap.serviceArea), "csv summary");
		check("2026-12-18".equals(snap.date), "csv us date");
		check(snap.drivers.size() == 1, "csv one driver");
		CortexDriver d = snap.drivers.get(0);
		check(d.stopsDone == 60 && d.stopsTotal == 170, "csv stops fraction");
		check(d.deliveriesDone == 70 && d.deliveriesTotal == 190, "csv deliveries fraction");
		check(d.idleMinutes == 23, "csv idle");
		check("Behind".equals(d.riskLevel) && "In Progress".equals(d.activityState), "csv risk and activity");
	}

	private static void alertsAndRules() {
		String a = RescueRules.alertKey("2026-12-18", "e:33", "cortex", "pace", "Behind", "In Progress", true);
		String b = RescueRules.alertKey("2026-12-18", "e:33", "cortex", "pace", "Behind", "In Progress", true);
		String c = RescueRules.alertKey("2026-12-18", "e:33", "cortex", "pace", "At Risk", "In Progress", true);
		check(a.equals(b), "unchanged alert key matches");
		check(!a.equals(c), "pace change makes a new alert key");
		check(RescueRules.clampInterval(3) == 10 && RescueRules.clampInterval(90) == 60, "interval clamp");
		check(RescueRules.DEFAULT_INTERVAL == 12, "default interval is 12 minutes");
		check(RescueRules.DEFAULT_TEST_SMS.equals("9082960064"), "default test sms");
		check(RescueRules.needsHelp("Ahead", "In Progress", 23, 20), "idle past threshold needs help");
		check(!RescueRules.needsHelp("Ahead", "On Break", 40, 20), "on break is not a rescue signal");
		check(RescueRules.knownIssue("Phone Not Working") && RescueRules.knownStatus("Rescue Dispatched"),
				"issue and status vocabulary");
	}

	private static void smsDryRun() {
		RescueSmsSender.Result result = new RescueSmsSender().send("9082960064", RescueSmsSender.testBody(), "1");
		check(result != null && ("dry-run".equals(result.mode) || "sent".equals(result.mode) || "failed".equals(result.mode)),
				"sms sender returns a mode");
		check(result.detail == null || result.detail.indexOf("AC") < 0 || result.detail.indexOf("auth") < 0,
				"sms detail does not echo a token");
		String scrub = RescueSmsSender.safeDetail("auth token=supersecretvalue");
		check(scrub.indexOf("supersecretvalue") < 0, "token scrubbed");
	}

	private static EmployeeRecord emp(String id, String first, String last, String tid, String mobile) {
		EmployeeRecord e = new EmployeeRecord();
		e.employeeId = id;
		e.firstName = first;
		e.lastName = last;
		e.fullName = first + " " + last;
		e.transporterId = tid;
		e.mobile = mobile;
		return e;
	}

	private static CortexDriver find(CortexSnapshot snap, String name) {
		for (int i = 0; i < snap.drivers.size(); i++) {
			if (name.equals(snap.drivers.get(i).driverName))
				return snap.drivers.get(i);
		}
		return null;
	}

	private static void check(boolean cond, String msg) {
		if (!cond) {
			fails++;
			System.out.println("FAIL " + msg);
		} else {
			System.out.println("PASS " + msg);
		}
	}
}
