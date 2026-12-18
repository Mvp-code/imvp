package com.rescue;

public class MatchResult {

	public final boolean matched;
	public final String employeeId;
	public final String method;
	public final String note;

	private MatchResult(boolean matched, String employeeId, String method, String note) {
		this.matched = matched;
		this.employeeId = employeeId == null ? "" : employeeId;
		this.method = method == null ? "" : method;
		this.note = note == null ? "" : note;
	}

	public static MatchResult ok(String employeeId, String method) {
		return new MatchResult(true, employeeId, method, "");
	}

	public static MatchResult none(String note) {
		return new MatchResult(false, "", "", note);
	}
}
