package com.rescue;

import java.util.Locale;

/**
 * First/last comparison key. Lowercases, drops punctuation, flips
 * "Last, First", and ignores jr/sr/ii so Cortex display names line up
 * with EMPLOYEE.FIRSTNAME + LASTNAME / FULLNAME.
 */
public final class NameNormalizer {

	private static final String[] SUFFIXES = { " jr", " sr", " ii", " iii", " iv" };

	private NameNormalizer() {
	}

	public static String normalize(String raw) {
		if (raw == null)
			return "";
		String s = raw.trim().toLowerCase(Locale.US).replace("'", "").replace("\u2019", "");
		StringBuilder b = new StringBuilder();
		boolean space = false;
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) {
				b.append(c);
				space = false;
			} else if (c == ',') {
				b.append(',');
				space = false;
			} else if (Character.isWhitespace(c) || c == '-' || c == '.') {
				if (!space && b.length() > 0) {
					b.append(' ');
					space = true;
				}
			}
		}
		String out = trimSpace(b.toString());
		boolean changed = true;
		while (changed) {
			changed = false;
			for (int i = 0; i < SUFFIXES.length; i++) {
				if (out.endsWith(SUFFIXES[i])) {
					out = out.substring(0, out.length() - SUFFIXES[i].length()).trim();
					changed = true;
				}
			}
		}
		return out;
	}

	public static String personKey(String display) {
		String n = normalize(display);
		int c = n.indexOf(',');
		if (c >= 0) {
			String last = n.substring(0, c).trim();
			String first = n.substring(c + 1).trim();
			return trimSpace((first + " " + last).trim());
		}
		return n;
	}

	public static String personKey(String first, String last, String full) {
		String f = normalize(first);
		String l = normalize(last);
		if (f.length() > 0 && l.length() > 0)
			return trimSpace(f + " " + l);
		if (full != null && full.trim().length() > 0)
			return personKey(full);
		return trimSpace((f + " " + l).trim());
	}

	private static String trimSpace(String s) {
		StringBuilder b = new StringBuilder();
		boolean space = false;
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if (c == ' ') {
				if (!space && b.length() > 0) {
					b.append(' ');
					space = true;
				}
			} else {
				b.append(c);
				space = false;
			}
		}
		return b.toString().trim();
	}
}
