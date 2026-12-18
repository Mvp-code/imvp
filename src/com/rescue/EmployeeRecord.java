package com.rescue;

/** One row from EMPLOYEE joined to CONTACT, used only for matching. */
public class EmployeeRecord {

	public String employeeId = "";
	public String firstName = "";
	public String lastName = "";
	public String fullName = "";
	public String transporterId = "";
	public String mobile = "";
	public String phone = "";

	public String nameKey() {
		return NameNormalizer.personKey(firstName, lastName, fullName);
	}

	public String displayName() {
		String full = fullName == null ? "" : fullName.trim();
		if (full.length() > 0)
			return full;
		String f = firstName == null ? "" : firstName.trim();
		String l = lastName == null ? "" : lastName.trim();
		return (f + " " + l).trim();
	}
}
