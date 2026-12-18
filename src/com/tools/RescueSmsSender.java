package com.tools;

import java.util.Properties;

import com.beans.AdminConfiguration;
import com.dataobjects.AdminConfigurationDAO;
import com.rescue.PhoneNormalizer;
import com.rescue.RescueRules;

/**
 * Dispatch SMS for rescue alerts. Uses the existing Twilio gateway
 * (Admin Configuration SMS properties, then environment variables).
 * With no credentials the message is logged and not sent.
 */
public class RescueSmsSender {

	public static final class Result {
		public final boolean delivered;
		public final String mode;
		public final String detail;

		public Result(boolean delivered, String mode, String detail) {
			this.delivered = delivered;
			this.mode = mode;
			this.detail = detail == null ? "" : detail;
		}
	}

	public Result send(String toRaw, String body, String entityID) {
		String to = PhoneNormalizer.e164(toRaw);
		String text = body == null ? "" : body.trim();
		if (to.length() == 0)
			return new Result(false, "failed", "Test number must be a 10-digit US mobile");
		if (text.length() == 0)
			return new Result(false, "failed", "Message is empty");
		if (text.length() > 320)
			text = text.substring(0, 320);

		Properties prop = new Properties();
		if (dbConfigAvailable()) {
			try {
				String ent = entityID == null || !entityID.matches("[0-9]+") ? "1" : entityID;
				prop = new AdminConfigurationDAO().getProperties(
						AdminConfiguration.enumCategorys.SMS.toString(), null, ent);
			} catch (Exception ex) {
				System.out.println("RescueSmsSender config read failed: " + ex.getClass().getSimpleName());
			}
		}
		if (prop == null)
			prop = new Properties();
		putIfBlank(prop, AdminConfiguration.enumSMS.TwilioAccountSID.toString(), env("TWILIO_ACCOUNT_SID"));
		putIfBlank(prop, AdminConfiguration.enumSMS.TwilioAuthToken.toString(), env("TWILIO_AUTH_TOKEN"));
		putIfBlank(prop, AdminConfiguration.enumSMS.TwilioPrimaryNum.toString(), firstEnv("TWILIO_FROM_NUMBER", "TWILIO_PHONE_NUMBER"));
		String sid = prop.getProperty(AdminConfiguration.enumSMS.TwilioAccountSID.toString(), "");
		String token = prop.getProperty(AdminConfiguration.enumSMS.TwilioAuthToken.toString(), "");
		String from = prop.getProperty(AdminConfiguration.enumSMS.TwilioPrimaryNum.toString(), "");
		if (sid.trim().length() == 0 || token.trim().length() == 0 || from.trim().length() == 0) {
			System.out.println("RescueSmsSender dry-run :: to=" + to + " :: " + text);
			return new Result(false, "dry-run",
					"Twilio is not configured. Message was logged only. Set SMS gateway values in Admin Configuration or TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, and TWILIO_FROM_NUMBER.");
		}
		if (prop.getProperty(AdminConfiguration.enumSMS.SMS_GATEWAY.toString(), "").trim().length() == 0)
			prop.setProperty(AdminConfiguration.enumSMS.SMS_GATEWAY.toString(), "Twilio");
		try {
			Object[] ret = new SMS().sendSMS(0, "", to, text, "", prop, entityID == null ? "1" : entityID);
			boolean sent = ret != null && ret.length > 0 && Boolean.TRUE.equals(ret[0]);
			if (sent)
				return new Result(true, "sent", "Sent to " + PhoneNormalizer.digits(toRaw));
			return new Result(false, "failed", "Twilio did not accept the message");
		} catch (Exception ex) {
			System.out.println("RescueSmsSender failed :: " + ex.getClass().getSimpleName());
			return new Result(false, "failed", safeDetail(ex.getMessage()));
		}
	}

	public static String testBody() {
		return "MVPx Rescue Support test from DNK7. This confirms SMS delivery to "
				+ RescueRules.DEFAULT_TEST_SMS + ".";
	}

	private static boolean dbConfigAvailable() {
		try {
			new javax.naming.InitialContext().lookup("java:comp/env/jdbc/MVPGDB");
			return true;
		} catch (Exception ex) {
			return false;
		}
	}

	private static void putIfBlank(Properties prop, String key, String value) {
		String cur = prop.getProperty(key);
		if ((cur == null || cur.trim().length() == 0) && value != null && value.trim().length() > 0)
			prop.setProperty(key, value.trim());
	}

	private static String env(String name) {
		String v = System.getenv(name);
		return v == null ? "" : v.trim();
	}

	private static String firstEnv(String a, String b) {
		String v = env(a);
		return v.length() > 0 ? v : env(b);
	}

	public static String safeDetail(String msg) {
		if (msg == null || msg.trim().length() == 0)
			return "SMS send failed";
		String s = msg.replaceAll("AC[0-9a-fA-F]{32}", "AC…");
		s = s.replaceAll("(?i)(auth[_ ]?token[=: ]+)\\S+", "$1…");
		if (s.length() > 180)
			s = s.substring(0, 180);
		return s;
	}
}
