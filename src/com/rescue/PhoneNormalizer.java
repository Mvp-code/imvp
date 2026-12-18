package com.rescue;

/**
 * Phone matching and Twilio addressing. Compares the last 10 digits so
 * "(908) 296-0064", "908-296-0064", and "+1 9082960064" are the same DA.
 */
public final class PhoneNormalizer {

	private PhoneNormalizer() {
	}

	public static String digits(String raw) {
		if (raw == null)
			return "";
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < raw.length(); i++) {
			char c = raw.charAt(i);
			if (c >= '0' && c <= '9')
				b.append(c);
		}
		String d = b.toString();
		if (d.length() == 11 && d.charAt(0) == '1')
			d = d.substring(1);
		if (d.length() > 10)
			d = d.substring(d.length() - 10);
		return d;
	}

	/** +1 and a 10-digit NANP number, or empty when the input is not dialable. */
	public static String e164(String raw) {
		String d = digits(raw);
		if (d.length() != 10)
			return "";
		return "+1" + d;
	}
}
