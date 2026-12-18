package com.rescue;

import java.util.ArrayList;
import java.util.List;

/** Station summary plus the driver rows captured with it. */
public class CortexSnapshot {

	public String serviceArea = "";
	public String date = "";
	public String capturedAt = "";
	public int totalDas;
	public int inProgress;
	public int onBreak;
	public int noBreaksTaken;
	public int inactive;
	public int aheadCount;
	public int atRiskCount;
	public int behindCount;
	public double stopsPct;
	public double packagesPct;
	public double attemptSuccessPct;
	public int remainingPackages;
	public int reattemptablePackages;
	public int undeliverablePackages;
	public int missingPackages;
	public int rtsPackages;
	public List<CortexDriver> drivers = new ArrayList<CortexDriver>();
}
