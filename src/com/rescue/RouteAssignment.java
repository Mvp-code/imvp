package com.rescue;

/** Today's route code married to a transporter id (and optionally an employee). */
public class RouteAssignment {

	public String routeCode = "";
	public String transporterId = "";
	public String employeeId = "";

	public RouteAssignment() {
	}

	public RouteAssignment(String routeCode, String transporterId, String employeeId) {
		this.routeCode = routeCode == null ? "" : routeCode;
		this.transporterId = transporterId == null ? "" : transporterId;
		this.employeeId = employeeId == null ? "" : employeeId;
	}
}
