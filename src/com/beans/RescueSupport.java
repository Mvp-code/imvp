package com.beans;

import java.util.ArrayList;
import java.util.List;

public class RescueSupport extends MainBean {

	public RescueSupport() {
		setDisplayName("Rescue Support");
		setController("RescueSupport");
	}

	@Override
	public List<String> getBeanAttributes() {
		List<String> beanAttributes = new ArrayList<String>();
		beanAttributes.add("entityID");
		beanAttributes.add("createUser");
		beanAttributes.add("createDate");
		beanAttributes.add("updateUser");
		beanAttributes.add("updateDate");
		beanAttributes.add("status");
		return beanAttributes;
	}
}
