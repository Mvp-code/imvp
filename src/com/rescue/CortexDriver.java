package com.rescue;

/** One driver row from the Amazon Cortex Delivery Execution page. */
public class CortexDriver {

	public String driverName = "";
	public String transporterId = "";
	public String routeIds = "";
	public String phone = "";
	public String timeLeft = "";
	public int stopsDone;
	public int stopsTotal;
	public int deliveriesDone;
	public int deliveriesTotal;
	public double avgStopsPerHour;
	public int stopsLastHour;
	public String lastEvent = "";
	public String idleSince = "";
	public int idleMinutes = -1;
	public String projectedRts = "";
	public String riskLevel = "";
	public String activityState = "";
	public String employeeId = "";
	public String matchMethod = "";
	public String matchNote = "";
}
