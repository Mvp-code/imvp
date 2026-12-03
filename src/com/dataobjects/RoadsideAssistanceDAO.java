package com.dataobjects;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Properties;

import com.beans.AdminConfiguration;
import com.tools.SMS;
import com.util.RecordStatus;

public class RoadsideAssistanceDAO extends MVPGDAO {

	@Override
	public String getAjaxRequestTypeResp(String requestType,
			Map<String, String> requestMap, String loginUser,
			String loginUserRoles, String loginUserID, String entityID)
			throws Exception {

		if ("daPhones".equalsIgnoreCase(requestType))
			return daPhones(entityID);
		if ("sendLocationSMS".equalsIgnoreCase(requestType))
			return sendLocationSMS(requestMap, loginUser, entityID);
		if ("locationSmsLog".equalsIgnoreCase(requestType))
			return locationSmsLog(entityID);
		return "";
	}

	private String daPhones(String entityID) throws Exception {
		String selQry = "SELECT B.EMPLOYEEID, B.FULLNAME, C.MOBILE "
				+ "FROM EMPLOYEE B JOIN CONTACT C ON B.CONTACTID=C.CONTACTID "
				+ "WHERE B.ENTITYID=" + entityID + " AND C.STATUS="
				+ RecordStatus.ACTIVE + " AND B.STATUS=" + RecordStatus.ACTIVE
				+ " AND IFNULL(B.REVIEW_STATUS,0)=" + RecordStatus.ACTIVE
				+ " AND C.MOBILE IS NOT NULL AND C.MOBILE<>'' "
				+ "ORDER BY B.FULLNAME";
		List resultList = db.selectAsList(selQry, 3);
		StringBuilder json = new StringBuilder("[");
		for (int i = 0; i < resultList.size(); i++) {
			List row = (ArrayList) resultList.get(i);
			String id = row.get(0) == null ? "" : row.get(0).toString().trim();
			String name = row.get(1) == null ? "" : row.get(1).toString().trim();
			String phone = digits(row.get(2) == null ? "" : row.get(2).toString());
			if (!id.matches("\\d+") || phone.length() < 10)
				continue;
			if (phone.length() == 11 && phone.startsWith("1"))
				phone = phone.substring(1);
			if (phone.length() != 10)
				continue;
			if (json.length() > 1)
				json.append(',');
			json.append("{\"id\":\"").append(id).append("\",\"name\":\"")
					.append(jsonEsc(name)).append("\",\"phone\":\"")
					.append(phone).append("\"}");
		}
		json.append(']');
		return json.toString();
	}

	private String sendLocationSMS(Map<String, String> requestMap,
			String loginUser, String entityID) throws Exception {

		String employeeID = requestMap.get("employeeID") == null ? ""
				: requestMap.get("employeeID").trim();
		String typedPhone = digits(requestMap.get("mobile"));
		String message = requestMap.get("message") == null ? ""
				: requestMap.get("message").replace('\u0000', ' ').trim();
		if (!employeeID.matches("\\d+"))
			employeeID = "";
		if (message.length() == 0)
			return statusXml("failed", "Write the location message first");
		if (message.length() > 1500)
			return statusXml("failed", "Message is too long");

		String mobile = typedPhone;
		String empName = "";
		if (employeeID.length() > 0) {
			String selQry = "SELECT B.FULLNAME, C.MOBILE FROM EMPLOYEE B "
					+ "JOIN CONTACT C ON B.CONTACTID=C.CONTACTID "
					+ "WHERE B.EMPLOYEEID=" + employeeID + " AND B.ENTITYID="
					+ entityID + " AND B.STATUS=" + RecordStatus.ACTIVE
					+ " AND C.STATUS=" + RecordStatus.ACTIVE;
			List resultList = db.selectAsList(selQry, 2);
			if (resultList.size() == 0)
				return statusXml("failed", "DA was not found");
			List row = (ArrayList) resultList.get(0);
			empName = row.get(0) == null ? "" : row.get(0).toString().trim();
			String onFile = digits(row.get(1) == null ? "" : row.get(1).toString());
			if (onFile.length() == 11 && onFile.startsWith("1"))
				onFile = onFile.substring(1);
			if (mobile.length() != 10)
				mobile = onFile;
		}
		if (mobile.length() == 11 && mobile.startsWith("1"))
			mobile = mobile.substring(1);
		if (mobile.length() != 10)
			return statusXml("failed", "Enter a 10-digit mobile number");

		SMS sms = new SMS();
		AdminConfigurationDAO configDAO = new AdminConfigurationDAO();
		Properties prop = configDAO.getProperties(
				AdminConfiguration.enumCategorys.SMS.toString(), null, entityID);
		String smsArray[] = sms.getSMSGatewayDetailsArray(prop);
		Object returnObj[] = sms.sendSMS(0, "", "+1" + mobile, message, "",
				prop, entityID);
		boolean sent = returnObj.length > 0 && Boolean.TRUE.equals(returnObj[0]);
		String messageID = "";
		String messageStatus = sent ? "Sent" : "failed";
		String comments = "";
		String messageServiceSID = "";
		if (returnObj.length > 7) {
			messageID = returnObj[2] == null ? "" : returnObj[2].toString();
			if (returnObj[4] != null && returnObj[4].toString().length() > 0)
				messageStatus = returnObj[4].toString();
			comments = returnObj[5] == null ? "" : returnObj[5].toString();
			messageServiceSID = returnObj[7] == null ? ""
					: returnObj[7].toString();
		}
		List<String> insList = new ArrayList<String>();
		buildSMSQry("", "RoadsideAssistance",
				employeeID.length() == 0 ? "0" : employeeID,
				smsArray.length > 3 ? smsArray[3] : "", "+1" + mobile,
				employeeID, smsArray.length > 1 ? smsArray[1] : "", messageID,
				db.getCurrentDate(), message.replace("'", "''"), messageStatus,
				comments, messageServiceSID, loginUser, entityID, insList);
		if (insList.size() > 0)
			db.batchInsert(insList);

		if (!sent)
			return statusXml("failed", "SMS was not sent. Check the SMS configuration.");
		String who = empName.length() > 0 ? empName : mobile;
		return statusXml("success", "Sent to " + who);
	}

	private String locationSmsLog(String entityID) throws Exception {
		if (entityID == null || !entityID.matches("\\d+"))
			return "{\"count\":0,\"sent\":0,\"failed\":0,\"rows\":[]}";
		String selQry = "SELECT A.SMSTRANSACTIONID, "
				+ db.getSelectDateTime("A.CREATE_DATE")
				+ ", IFNULL(B.FULLNAME,''), A.TONUMBER, A.MESSAGESTATUS, "
				+ "A.MESSAGE, IFNULL(A.CREATE_USER,'') FROM SMSTRANSACTION A "
				+ "LEFT JOIN EMPLOYEE B ON A.EMPLOYEEID=B.EMPLOYEEID "
				+ "WHERE A.ENTITYID=" + entityID
				+ " AND A.MODULE='RoadsideAssistance' AND A.STATUS="
				+ RecordStatus.ACTIVE
				+ " ORDER BY A.SMSTRANSACTIONID DESC LIMIT 200";
		List resultList = db.selectAsList(selQry, 7);
		int sent = 0, failed = 0;
		StringBuilder rows = new StringBuilder();
		for (int i = 0; i < resultList.size(); i++) {
			List row = (ArrayList) resultList.get(i);
			String when = text(row, 1);
			String name = text(row, 2);
			String phone = text(row, 3);
			String status = text(row, 4);
			String message = text(row, 5);
			String by = text(row, 6);
			if (isFailedSms(status))
				failed++;
			else
				sent++;
			if (rows.length() > 0)
				rows.append(',');
			rows.append("{\"when\":\"").append(jsonEsc(when))
					.append("\",\"name\":\"").append(jsonEsc(name))
					.append("\",\"phone\":\"").append(jsonEsc(phone))
					.append("\",\"status\":\"").append(jsonEsc(status))
					.append("\",\"by\":\"").append(jsonEsc(by))
					.append("\",\"message\":\"").append(jsonText(message))
					.append("\"}");
		}
		return "{\"count\":" + resultList.size() + ",\"sent\":" + sent
				+ ",\"failed\":" + failed + ",\"rows\":[" + rows + "]}";
	}

	private boolean isFailedSms(String status) {
		String value = status == null ? "" : status.toLowerCase();
		return value.length() == 0 || value.contains("fail")
				|| value.contains("undeliver") || "mobile".equals(value);
	}

	private String text(List row, int index) {
		return row.get(index) == null ? "" : row.get(index).toString().trim();
	}

	private String digits(String value) {
		return value == null ? "" : value.replaceAll("\\D", "");
	}

	private String jsonEsc(String value) {
		return value.replace("\\", "\\\\").replace("\"", "\\\"")
				.replace("\r", " ").replace("\n", " ");
	}

	private String jsonText(String value) {
		return value.replace("\\", "\\\\").replace("\"", "\\\"")
				.replace("\r", "").replace("\n", "\\n");
	}

	private String statusXml(String status, String mesg) {
		return "<statusResp><status>" + xml(status) + "</status><mesg>"
				+ xml(mesg) + "</mesg></statusResp>";
	}

	private String xml(String value) {
		return value.replace("&", "&amp;").replace("<", "&lt;")
				.replace(">", "&gt;");
	}
}
